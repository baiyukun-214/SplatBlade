extends Node3D
class_name Hd2dOverheadHpBar

# Unified HD-2D Overhead Character HP Bar (4-Tier Classical Gold/Iron Filigree + SP Diamonds + Lag Trail + Forecast Preview)

const HP_BAR_SHADER := preload("res://shaders/hd2d_overhead_hp_bar.gdshader")

var _mat: ShaderMaterial
var _mesh_node: MeshInstance3D
var _hp_ratio: float = 1.0
var _trail_ratio: float = 1.0
var _trail_tween: Tween
var _flash_tween: Tween

static func attach(parent: Node3D, is_player: bool, tier: String = "normal", bar_y: float = 1.56, sp: int = 0, max_sp: int = 4, custom_scale: float = 1.0) -> Hd2dOverheadHpBar:
	if parent == null:
		return null
	var bar := Hd2dOverheadHpBar.new()
	bar.name = "OverheadHpBar"
	bar.position = Vector3(0.0, bar_y, 0.0)
	parent.add_child(bar)
	bar.setup(is_player, tier, sp, max_sp, custom_scale)
	return bar

func setup(is_player: bool, tier: String = "normal", sp: int = 0, max_sp: int = 4, custom_scale: float = 1.0) -> void:
	var style_tier: int = 0
	var q_size: Vector2 = Vector2(1.06, 0.30)
	if is_player:
		style_tier = 0
		q_size = Vector2(1.06, 0.30)
	elif tier == "dragon":
		style_tier = 3
		q_size = Vector2(2.60, 0.50)
	elif tier == "boss":
		style_tier = 3
		q_size = Vector2(1.52, 0.36)
	elif tier == "elite" or tier == "heavy":
		style_tier = 2
		q_size = Vector2(1.14, 0.27)
	else:
		style_tier = 1
		q_size = Vector2(0.94, 0.22)

	q_size *= custom_scale

	_mesh_node = MeshInstance3D.new()
	_mesh_node.name = "HpQuad"
	var quad := QuadMesh.new()
	quad.size = q_size
	_mesh_node.mesh = quad
	_mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_mat = ShaderMaterial.new()
	_mat.shader = HP_BAR_SHADER
	_mat.render_priority = 4
	_mat.set_shader_parameter("style_tier", style_tier)
	_mat.set_shader_parameter("quad_size", q_size)
	_mat.set_shader_parameter("hp_ratio", 1.0)
	_mat.set_shader_parameter("trail_ratio", 1.0)
	_mat.set_shader_parameter("preview_ratio", 1.0)
	_mat.set_shader_parameter("preview_active", 0.0)
	_mat.set_shader_parameter("sp_count", float(sp) if is_player else 0.0)
	_mat.set_shader_parameter("max_sp", float(max_sp) if is_player else 0.0)
	_mat.set_shader_parameter("is_active", 0.0)
	_mat.set_shader_parameter("hit_flash", 0.0)

	if tier == "dragon":
		_mat.set_shader_parameter("use_custom_fill", 1.0)
		_mat.set_shader_parameter("custom_fill_hi", Vector3(0.46, 0.92, 1.0))
		_mat.set_shader_parameter("custom_fill_lo", Vector3(0.16, 0.48, 0.88))

	_mesh_node.material_override = _mat
	add_child(_mesh_node)

func set_hp(hp: int, max_hp: int, animate: bool = true) -> void:
	if _mat == null:
		return
	var next_ratio: float = clampf(float(hp) / float(maxi(max_hp, 1)), 0.0, 1.0)
	var prev_ratio: float = _hp_ratio
	_hp_ratio = next_ratio
	_mat.set_shader_parameter("hp_ratio", next_ratio)

	if _trail_tween != null:
		_trail_tween.kill()

	if animate and next_ratio < prev_ratio - 0.002 and is_inside_tree():
		# Trigger crisp white-gold impact flash + delayed damage lag trail
		_trail_ratio = maxf(_trail_ratio, prev_ratio)
		_mat.set_shader_parameter("trail_ratio", _trail_ratio)
		_trail_tween = create_tween()
		_trail_tween.tween_interval(0.18)
		_trail_tween.tween_method(_set_trail_ratio, _trail_ratio, next_ratio, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

		if _flash_tween != null:
			_flash_tween.kill()
		_mat.set_shader_parameter("hit_flash", 1.0)
		_flash_tween = create_tween()
		_flash_tween.tween_method(func(v: float) -> void: _mat.set_shader_parameter("hit_flash", v), 1.0, 0.0, 0.16)
	else:
		_trail_ratio = next_ratio
		_mat.set_shader_parameter("trail_ratio", next_ratio)

func _set_trail_ratio(v: float) -> void:
	_trail_ratio = v
	if _mat != null:
		_mat.set_shader_parameter("trail_ratio", v)

func set_sp(sp: int, max_sp: int = 4) -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter("sp_count", float(clampi(sp, 0, max_sp)))
	_mat.set_shader_parameter("max_sp", float(max_sp))

func set_preview_hp(preview_hp: int, max_hp: int) -> void:
	if _mat == null:
		return
	var p_ratio: float = clampf(float(preview_hp) / float(maxi(max_hp, 1)), 0.0, 1.0)
	_mat.set_shader_parameter("preview_ratio", p_ratio)
	_mat.set_shader_parameter("preview_active", 1.0)

func clear_preview() -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter("preview_active", 0.0)

func set_active(active: bool) -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter("is_active", 1.0 if active else 0.0)
