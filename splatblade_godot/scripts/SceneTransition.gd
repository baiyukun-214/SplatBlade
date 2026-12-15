extends CanvasLayer

## Persistent scene loader used by mobile scene changes.
## Keeps the current frame visible while the next PackedScene is loaded off the main thread,
## then holds the veil while the new scene builds itself. That build can take tens of
## seconds on a phone with a cold shader cache, so the veil says what is happening.

## A threaded load that has not finished by then is retried synchronously instead of
## leaving the veil up forever.
const LOAD_TIMEOUT_SEC: float = 20.0

const Art := preload("res://scripts/ExpeditionArt.gd")
var _root := Control.new()
var _title := ""
var _progress := ""
var _hint := ""
var _fade: Tween
var _amount := 0.
var _time := 0.
var _loading := false
var _swap_queued := false
var _pending_path := ""
var _battle_retry := false
# Load the scripts with shared UI and battle dependencies on the main thread.
# First-time compilation on a worker leaves zero-reference objects in Godot 4.8.
const SCENE_CONTROLLERS := {
	"res://scenes/title/title_screen.tscn": [
		"res://scripts/TitleScreenController.gd", "res://scripts/TitleFxLayer.gd",
		"res://scripts/TitleAstrolabeCanvas.gd",
	],
	"res://scenes/world/act2_frostlake_battle.tscn": ["res://scripts/FrostlakeTacticsManager.gd"],
	"res://scenes/world/act_wilderness_frontier.tscn": ["res://scripts/WildernessController.gd"],
	"res://scenes/world/act_wilderness_battle.tscn": ["res://scripts/WildernessBattleManager.gd", "res://scripts/RiftArenaBuilder.gd"],
	"res://scenes/world/act1_red_iron_town.tscn": ["res://scripts/TownNpcController.gd", "res://scripts/RedIronTownBuilder.gd"],
	"res://scenes/world/act1_red_iron_depths.tscn": ["res://scripts/RedIronDepthsController.gd", "res://scripts/RedIronDepthsBuilder.gd"],
	"res://scenes/world/act1_town_interior.tscn": ["res://scripts/TownInteriorController.gd"],
	"res://scenes/world/m0_border_bridge.tscn": ["res://scripts/BridgeTacticsManager.gd"],
	"res://scenes/world/act1_red_iron_mine.tscn": ["res://scripts/ElevationTacticsManager.gd"],
	"res://scenes/world/act1_furnace_boss.tscn": ["res://scripts/FurnaceBossManager.gd"],
	"res://scenes/world/act2_frostlake_village.tscn": ["res://scripts/FrostlakeNpcController.gd"],
	"res://scenes/world/act2_frostlake_underbridge.tscn": ["res://scripts/FrostlakeUnderbridgeController.gd", "res://scripts/FrostlakeUnderbridgeBuilder.gd"],
	"res://scenes/world/act_rift_bell_gallery.tscn": ["res://scripts/RiftBellGalleryController.gd", "res://scripts/RiftBellGalleryBuilder.gd"],
}
const TITLE_PATH := "res://scenes/title/title_screen.tscn"
var _demo_title: PackedScene
var _pending_controllers: Array[Script] = []
var _load_started_msec := 0

func _ready() -> void:
	# Keep only the packed resource. Each visit still creates a fresh menu
	# and re-reads the saves. Avoid reloading the same textures on a worker.
	if OS.has_feature("steam_demo"):
		_demo_title = load(TITLE_PATH) as PackedScene
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.hide()
	_root.draw.connect(_draw_transition)
	GameState.register_exploration_modal(_root)
	add_child(_root)

func _exit_tree() -> void:
	if _fade != null:
		_fade.kill()
		_fade = null
	_pending_controllers.clear()
	_demo_title = null

func _draw_transition() -> void:
	var w := _root.size.x
	var h := _root.size.y
	var center := Vector2(w*.5,h*.5)
	Art.wash(_root,Rect2(0,0,w,h),Color("142b3af7"),Color("050d1afc"),true)
	Art.compass(_root,center,h*.62,Color("b7dfe00d"))
	var pivot := center-Vector2(0,136)
	Art.compass(_root,pivot,88.,Art.BRASS)
	_root.draw_set_transform(pivot,_time*.51)
	Art.star(_root,Vector2.ZERO,66.)
	_root.draw_set_transform(Vector2.ZERO)
	Art.caption(_root,_title,Rect2(center.x-540,center.y-20,1080,86),51,Art.IVORY)
	var bar := Rect2(center.x-311,center.y+95,622,3)
	_root.draw_rect(bar,Color("485161"))
	bar.size.x *= _amount
	_root.draw_rect(bar,Art.GOLD)
	Art.star(_root,bar.end,10.)
	Art.caption(_root,_progress,Rect2(center.x-420,center.y+122,840,50),26,Art.GOLD)
	Art.caption(_root,_hint,Rect2(center.x-530,center.y+189,1060,54),23,Art.MUTED)

# Transient during installation. Never serialize retries or skip a new visit's story.
func is_battle_retry() -> bool:
	return _battle_retry and get_tree().current_scene != null and get_tree().current_scene.scene_file_path == _pending_path

func change_scene(path: String, label: String = "正在前往下一幕", retry := false) -> void:
	if _loading or path == "" or not ResourceLoader.exists(path):
		return
	_loading = true
	_swap_queued = false
	_pending_path = path
	_battle_retry = retry
	_load_started_msec = Time.get_ticks_msec()
	_title = label
	_time = 0.
	_amount = 0.
	_progress = "正在前往"
	_hint = ""
	_root.visible = true
	_root.modulate.a = 0.0
	if _fade: _fade.kill()
	_fade = create_tween()
	_fade.tween_property(_root, "modulate:a", 1.0, 0.18)
	# Retain the scripts only until the scene owns them. The arena builder also
	# compiles dependencies (star chart material) during the first rift load.
	_pending_controllers.clear()
	if path == TITLE_PATH and _demo_title:
		_swap_queued = true
		call_deferred("_swap_scene")
		return
	for script_path: String in SCENE_CONTROLLERS.get(path, []):
		_pending_controllers.append(load(script_path) as Script)
	var request := ResourceLoader.load_threaded_request(path, "PackedScene", true)
	if request != OK:
		_fail()

func _process(delta: float) -> void:
	if _root.visible:
		_time += delta
		_root.queue_redraw()
	if not _loading or _swap_queued:
		return
	var progress: Array = []
	var status := ResourceLoader.load_threaded_get_status(_pending_path, progress)
	if not progress.is_empty():
		_amount = clampf(float(progress[0]),0.,1.)
		_progress = "正在前往  ·  %d%%" % roundi(_amount*100.)
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		_swap_queued = true
		call_deferred("_swap_scene")
	elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_fail()
	elif Time.get_ticks_msec() - _load_started_msec > int(LOAD_TIMEOUT_SEC * 1000.0):
		_swap_queued = true
		call_deferred("_swap_scene_sync")

func _fail() -> void:
	_pending_controllers.clear()
	_loading = false
	_swap_queued = false
	_progress = "场景载入失败"
	push_error("Unable to load scene: " + _pending_path)
	if _fade: _fade.kill()
	_fade = create_tween()
	_fade.tween_property(_root, "modulate:a", 0.0, 0.30).finished.connect(_hide_overlay)

func _swap_scene() -> void:
	# The new scene builds synchronously inside the frame it is added in, so nothing
	# drawn after this point reaches the screen until it is done. Say what is going on
	# and let that frame render first.
	_progress = "即将抵达"
	if not PipelineGuard.is_scene_warmed(_pending_path):
		_hint = "初次抵达，准备画面需要一点时间。"
	_amount = 1.
	_root.queue_redraw()
	if DisplayServer.get_name() != "headless":
		# Cached scenes can be ready before the first frame of the fade.
		if _fade != null and _fade.is_running():
			await _fade.finished
		await RenderingServer.frame_post_draw
	if not _loading:
		return
	# Start the build with an idle worker pool (see PipelineGuard).
	PipelineGuard.drain()
	var packed := _demo_title if _pending_path == TITLE_PATH else null
	if not packed: packed = ResourceLoader.load_threaded_get(_pending_path) as PackedScene
	if packed == null:
		_fail()
		return
	_install(packed)

func _swap_scene_sync() -> void:
	if not ResourceLoader.exists(_pending_path):
		_fail()
		return
	var packed := load(_pending_path) as PackedScene
	if packed == null:
		_fail()
		return
	_install(packed)

func _install(packed: PackedScene) -> void:
	_pending_controllers.clear()
	if get_tree().change_scene_to_packed(packed) != OK:
		_fail()
		return
	PipelineGuard.mark_scene_warmed(_pending_path)
	await get_tree().process_frame
	_loading = false
	_swap_queued = false
	_hint = ""
	if _fade: _fade.kill()
	_fade = create_tween()
	_fade.tween_property(_root, "modulate:a", 0.0, 0.24).finished.connect(_hide_overlay)

func _hide_overlay() -> void:
	_battle_retry = false
	_pending_path = ""
	_root.hide()
