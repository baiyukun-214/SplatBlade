extends Node3D
class_name Hd2dCombatVfx

const FRAME_SIZE: int = 128
const FRAME_SECONDS: float = 1.0 / 18.0
# In both the thunder and healing drawings the ground contact is at pixel (64, 100).
const GROUND_OFFSET_PX: float = 36.0
const BASIC_SLASH: Texture2D = preload("res://assets/vfx/vfx_basic_slash.png")
const SHATTER_SLASH: Texture2D = preload("res://assets/vfx/vfx_shatter_slash.png")
const AZURE_THUNDER: Texture2D = preload("res://assets/vfx/vfx_azure_thunder.png")
const STARLIGHT_HEAL: Texture2D = preload("res://assets/vfx/vfx_starlight_heal.png")
const HIT_IMPACT: Texture2D = preload("res://assets/vfx/vfx_hit_impact.png")

var _materials: Dictionary[Texture2D, StandardMaterial3D] = {}

func _ready() -> void:
	for sheet: Texture2D in [BASIC_SLASH, SHATTER_SLASH, AZURE_THUNDER, STARLIGHT_HEAL, HIT_IMPACT]:
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_texture = sheet
		# HDR highlights pick up the bridge environment's bloom.
		material.albedo_color = Color(1.24, 1.24, 1.24, 1.0)
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		material.render_priority = 2
		_materials[sheet] = material

func play_basic_slash(target_pos: Vector3) -> void:
	_play_strip(BASIC_SLASH, target_pos + Vector3.UP * 0.92, 2.6)
	_flash(target_pos, Color("#ffe3a4"), 3.2, 3.6)

func play_shatter_slash(target_pos: Vector3) -> void:
	_play_strip(SHATTER_SLASH, target_pos + Vector3.UP * 0.98, 3.3)
	_flash(target_pos, Color("#ffbe61"), 6.8, 4.8)

func play_azure_thunder(caster_pos: Vector3, target_pos: Vector3) -> void:
	_play_strip(AZURE_THUNDER, target_pos + Vector3.UP * 0.10, 3.4, GROUND_OFFSET_PX)
	_flash(caster_pos, Color("#78c8ff"), 1.6, 2.2)
	_flash(target_pos, Color("#a0d9ff"), 7.0, 4.8)

func play_starlight_heal(target_pos: Vector3) -> void:
	_play_strip(STARLIGHT_HEAL, target_pos + Vector3.UP * 0.10, 2.95, GROUND_OFFSET_PX)
	_flash(target_pos, Color("#8bffbf"), 3.7, 3.6)

func play_hit_impact(target_pos: Vector3) -> void:
	_play_strip(HIT_IMPACT, target_pos + Vector3.UP * 0.90, 2.4)
	# The contact spark shares a frame with the main effect. Keep its light local.
	_flash(target_pos, Color("#fff0c3"), 0.85, 1.6)

func _play_strip(sheet: Texture2D, anchor_pos: Vector3, width_m: float, y_offset_px: float = 0.0) -> void:
	var sprite: Sprite3D = Sprite3D.new()
	sprite.texture = sheet
	sprite.hframes = roundi(float(sheet.get_width()) / float(FRAME_SIZE))
	sprite.pixel_size = width_m / float(FRAME_SIZE)
	sprite.offset.y = y_offset_px
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Sprite3D.frame already sets subrect UVs. The material samples the same horizontal atlas.
	sprite.material_override = _materials[sheet]
	add_child(sprite)
	sprite.global_position = anchor_pos
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		# Pull toward the lens along the sightline so the impact clears the tilted character card.
		sprite.global_position += anchor_pos.direction_to(camera.global_position) * 0.22

	var animation: Tween = sprite.create_tween()
	for next_frame: int in range(1, sprite.hframes):
		animation.tween_interval(FRAME_SECONDS)
		animation.tween_callback(sprite.set_frame.bind(next_frame))
	animation.tween_interval(FRAME_SECONDS)
	animation.tween_callback(sprite.queue_free)

func _flash(feet: Vector3, tint: Color, energy: float, radius: float) -> void:
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = radius
	add_child(light)
	light.global_position = feet + Vector3.UP * 0.95
	var decay: Tween = light.create_tween()
	decay.tween_property(light, "light_energy", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	decay.tween_callback(light.queue_free)
