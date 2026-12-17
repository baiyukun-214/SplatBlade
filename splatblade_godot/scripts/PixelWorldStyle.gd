extends Node
## Global Never's End inspired 3D pixel-world renderer (Autoload: PixelWorldStyle).
## Automatically attaches a lightweight 1px silhouette outline quad to active 3D world cameras
## and snaps the 3D scene onto an integer retro pixel grid on CanvasLayer(0) while keeping all HUD crisp.

const OUTLINE_SHADER_PATH := "res://shaders/pixel_world_outline.gdshader"
const POST2D_SHADER_PATH := "res://shaders/pixel_world_post2d.gdshader"

var _post_layer: CanvasLayer = null
var _post_rect: ColorRect = null
var _post_mat: ShaderMaterial = null
var _outline_shader: Shader = null
var _outline_quad: MeshInstance3D = null
var _outline_mat: ShaderMaterial = null
var _attached_cam: WeakRef = null
var _applied_mode: int = -1
var _last_vp_h: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_outline_shader = load(OUTLINE_SHADER_PATH) as Shader
	var post_shader := load(POST2D_SHADER_PATH) as Shader
	if post_shader == null:
		return
	_post_layer = CanvasLayer.new()
	_post_layer.name = "PixelWorldPostLayer"
	_post_layer.layer = 0
	_post_rect = ColorRect.new()
	_post_rect.name = "PixelWorldRect"
	_post_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_mat = ShaderMaterial.new()
	_post_mat.shader = post_shader
	_post_rect.material = _post_mat
	_post_rect.visible = false
	_post_layer.add_child(_post_rect)
	add_child(_post_layer)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9:
		GameState.cycle_pixel_world_mode()
		_applied_mode = -1

func _process(_delta: float) -> void:
	var mode: int = GameState.pixel_world_mode
	var active_cam := _find_world_camera()
	var enable := (mode != GameState.PixelWorldMode.OFF) and (active_cam != null)

	if not enable:
		if _post_rect != null:
			_post_rect.visible = false
		_detach_outline()
		return

	if _post_rect != null:
		_post_rect.visible = true

	var cur_cam: Camera3D = _attached_cam.get_ref() as Camera3D if _attached_cam != null else null
	if cur_cam != active_cam or not is_instance_valid(_outline_quad):
		_attach_outline(active_cam)

	var vp_h: int = maxi(1, int(get_viewport().get_visible_rect().size.y))
	if _applied_mode != mode or _last_vp_h != vp_h:
		_apply_mode_params(mode, vp_h)

func _find_world_camera() -> Camera3D:
	var tree := get_tree()
	if tree == null:
		return null
	var cur: Node = tree.current_scene
	if cur == null:
		return null
	var sf: String = cur.scene_file_path
	# Never pixelate the 2D title screen or full-screen opening video CG
	if sf == "res://scenes/title/title_screen.tscn":
		return null
	var vp := get_viewport()
	if vp == null:
		return null
	var cam := vp.get_camera_3d()
	if cam == null or not cam.is_inside_tree():
		return null
	return cam

func _attach_outline(cam: Camera3D) -> void:
	_detach_outline()
	if cam == null or _outline_shader == null:
		return
	_outline_quad = MeshInstance3D.new()
	_outline_quad.name = "_PixelWorldOutlineQuad"
	var qm := QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)
	_outline_quad.mesh = qm
	_outline_quad.extra_cull_margin = 16384.0
	_outline_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outline_mat = ShaderMaterial.new()
	_outline_mat.shader = _outline_shader
	_outline_mat.render_priority = -60
	_outline_quad.material_override = _outline_mat
	cam.add_child(_outline_quad)
	_attached_cam = weakref(cam)
	_applied_mode = -1

func _detach_outline() -> void:
	if is_instance_valid(_outline_quad):
		_outline_quad.queue_free()
	_outline_quad = null
	_outline_mat = null
	_attached_cam = null

func _apply_mode_params(mode: int, vp_h: int) -> void:
	_applied_mode = mode
	_last_vp_h = vp_h
	# Match hero native 80x80 screen pixel density (~405p for 2x crisp retro, ~540p for 1.5x fine)
	var scale_val: float = 2.0
	if mode == GameState.PixelWorldMode.PIXEL_2X:
		scale_val = clampf(round(float(vp_h) / 405.0), 1.5, 3.0)
	elif mode == GameState.PixelWorldMode.PIXEL_1_5X:
		scale_val = clampf(float(vp_h) / 540.0, 1.25, 2.0)

	if _outline_mat != null:
		_outline_mat.set_shader_parameter("pixel_scale", scale_val)
		if mode == GameState.PixelWorldMode.PIXEL_2X:
			_outline_mat.set_shader_parameter("dark_outline_strength", 0.48)
			_outline_mat.set_shader_parameter("light_highlight_strength", 0.14)
		else:
			_outline_mat.set_shader_parameter("dark_outline_strength", 0.42)
			_outline_mat.set_shader_parameter("light_highlight_strength", 0.12)

	if _post_mat != null:
		_post_mat.set_shader_parameter("pixel_scale", scale_val)
		if mode == GameState.PixelWorldMode.PIXEL_2X:
			_post_mat.set_shader_parameter("color_steps", 13.0)
			_post_mat.set_shader_parameter("quantize_mix", 0.40)
			_post_mat.set_shader_parameter("shadow_lift", 0.032)
		else:
			_post_mat.set_shader_parameter("color_steps", 15.0)
			_post_mat.set_shader_parameter("quantize_mix", 0.34)
			_post_mat.set_shader_parameter("shadow_lift", 0.028)

func _exit_tree() -> void:
	_detach_outline()
