extends Node
## Workaround for the Forward Mobile shader-compilation deadlock in Godot 4.7.2
## (godotengine/godot#123060, fixed upstream in 4.8 by PR #123312).
##
## While a shader version is still being compiled, the engine validates it under
## the scene-shader mutex and blocks until a worker-thread-pool job finishes. If
## every pool thread is busy creating a pipeline, each of those threads parks on
## the same mutex and the compile job never gets a thread: a permanent hang on a
## black screen. Pool jobs run in the order they were queued, so the hang needs
## pipeline jobs that were queued *before* the compile job it waits on.
##
## drain() removes that precondition: it posts one no-op job per pool thread and
## waits for all of them, which can only happen once every older job has finished.
## Call it after anything that hands new meshes to the renderer (see the model
## loaders in the scene builders). The per-frame pass covers frames that queue
## pipelines while drawing.

const TASK_LABEL: String = "PipelineDrain"
const EXTRA_JOBS: int = 2
const WARM_MARKS_PATH: String = "user://pipeline_warm_scenes.json"

## True while drain() is blocking on the pool, so a nested call returns at once.
var _draining: bool = false
var _last_mesh_submissions: int = -1
## Scene paths whose shaders have finished compiling on this device at least once.
var _warm_scenes: Dictionary = {}
## Diagnostics for the verification harness.
var drain_count: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if FileAccess.file_exists(WARM_MARKS_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(WARM_MARKS_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			for key: Variant in parsed:
				_warm_scenes[str(key)] = true
	get_tree().process_frame.connect(_drain_if_pipelines_were_queued)

## Blocks until every pipeline job already queued has finished. Cheap once the
## shader and pipeline caches are warm, because each job then completes in a few
## milliseconds; on a cold cache it costs roughly one pipeline compile per call.
func drain() -> void:
	if _draining:
		return
	_draining = true
	var jobs: int = maxi(2, OS.get_processor_count()) + EXTRA_JOBS
	var released: Semaphore = Semaphore.new()
	var task_ids: PackedInt64Array = PackedInt64Array()
	for _i: int in jobs:
		task_ids.append(WorkerThreadPool.add_task(released.post, true, TASK_LABEL))
	for _i: int in jobs:
		released.wait()
	for task_id: int in task_ids:
		WorkerThreadPool.wait_for_task_completion(task_id)
	_draining = false
	drain_count += 1

## False only the first time a scene is entered on this device, which is when its
## shaders still have to be compiled and the build stalls for a long time.
func is_scene_warmed(scene_path: String) -> bool:
	return _warm_scenes.has(scene_path)

func mark_scene_warmed(scene_path: String) -> void:
	if _warm_scenes.has(scene_path):
		return
	_warm_scenes[scene_path] = true
	var file: FileAccess = FileAccess.open(WARM_MARKS_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(_warm_scenes))
		file.close()

func _drain_if_pipelines_were_queued() -> void:
	# Only the number of submitted mesh-step pipelines is observable from script.
	# A change since the last pass means jobs may still be in flight; an unchanged
	# count means nothing new was queued, so there is nothing to drain.
	var submitted: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH)
	if submitted != _last_mesh_submissions:
		_last_mesh_submissions = submitted
		drain()
