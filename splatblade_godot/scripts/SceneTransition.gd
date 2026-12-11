extends CanvasLayer

## Persistent scene loader used by mobile scene changes.
## Keeps the current frame visible while the next PackedScene is loaded off the main thread,
## then holds the veil while the new scene builds itself. That build can take tens of
## seconds on a phone with a cold shader cache, so the veil says what is happening.

## A threaded load that has not finished by then is retried synchronously instead of
## leaving the veil up forever.
const LOAD_TIMEOUT_SEC: float = 20.0

var _root: Control
var _veil: ColorRect
var _panel: PanelContainer
var _title: Label
var _progress: Label
var _hint: Label
var _loading := false
var _swap_queued := false
var _pending_path := ""
var _load_started_msec := 0

func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.visible = false
	add_child(_root)

	_veil = ColorRect.new()
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.color = Color(0.015, 0.02, 0.045, 0.96)
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_veil)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -300
	_panel.offset_right = 300
	_panel.offset_top = -86
	_panel.offset_bottom = 86
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.075, 0.12, 0.96)
	style.border_color = Color(0.82, 0.70, 0.42, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	_panel.add_theme_stylebox_override("panel", style)
	_root.add_child(_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_color_override("font_color", Color(1.0, 0.91, 0.64))
	_title.add_theme_font_size_override("font_size", 28)
	box.add_child(_title)
	_progress = Label.new()
	_progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress.add_theme_color_override("font_color", Color(0.70, 0.82, 0.84))
	_progress.add_theme_font_size_override("font_size", 19)
	box.add_child(_progress)
	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.text = "首次进入新场景需要预编译着色器，画面会停留片刻，请勿退出"
	_hint.add_theme_color_override("font_color", Color(0.78, 0.74, 0.66, 0.90))
	_hint.add_theme_font_size_override("font_size", 17)
	_hint.visible = false
	box.add_child(_hint)

func change_scene(path: String, label: String = "正在前往下一幕") -> void:
	if _loading or path == "" or not ResourceLoader.exists(path):
		return
	_loading = true
	_swap_queued = false
	_pending_path = path
	_load_started_msec = Time.get_ticks_msec()
	_title.text = label
	_progress.text = "正在准备场景 · 0%"
	_hint.visible = false
	_root.visible = true
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.18)
	var request := ResourceLoader.load_threaded_request(path, "PackedScene", true)
	if request != OK:
		_fail()

func _process(_delta: float) -> void:
	if not _loading or _swap_queued:
		return
	var progress: Array = []
	var status := ResourceLoader.load_threaded_get_status(_pending_path, progress)
	if not progress.is_empty():
		_progress.text = "正在准备场景 · %d%%" % roundi(float(progress[0]) * 100.0)
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		_swap_queued = true
		call_deferred("_swap_scene")
	elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_fail()
	elif Time.get_ticks_msec() - _load_started_msec > int(LOAD_TIMEOUT_SEC * 1000.0):
		_swap_queued = true
		call_deferred("_swap_scene_sync")

func _fail() -> void:
	_loading = false
	_swap_queued = false
	_progress.text = "场景载入失败"
	push_error("Unable to load scene: " + _pending_path)
	create_tween().tween_property(_root, "modulate:a", 0.0, 0.30).finished.connect(_hide_overlay)

func _swap_scene() -> void:
	# The new scene builds synchronously inside the frame it is added in, so nothing
	# drawn after this point reaches the screen until it is done. Say what is going on
	# and let that frame render first.
	_progress.text = "正在搭建场景 · 请稍候"
	_hint.visible = not PipelineGuard.is_scene_warmed(_pending_path)
	await RenderingServer.frame_post_draw
	if not _loading:
		return
	# Start the build with an idle worker pool (see PipelineGuard).
	PipelineGuard.drain()
	var packed := ResourceLoader.load_threaded_get(_pending_path) as PackedScene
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
	get_tree().change_scene_to_packed(packed)
	PipelineGuard.mark_scene_warmed(_pending_path)
	await get_tree().process_frame
	_loading = false
	_swap_queued = false
	_hint.visible = false
	create_tween().tween_property(_root, "modulate:a", 0.0, 0.24).finished.connect(_hide_overlay)

func _hide_overlay() -> void:
	_root.visible = false
