extends Node3D
class_name AstralDragon3D

# HD-2D Octopath-Style Colossal Boss Rig for Elder Astral Dragon Valhara (苍穹星龙 · 瓦尔哈拉)
# Combines the high-resolution transparent pixel-art Boss sprite (dragon_astral_valhara.png)
# with real 3D environmental lighting, rotating astral halo behind the wings,
# organic breathing/hover/roar animation, and rising starlight ember particles.

@export var dragon_scale: float = 1.0
@export var hover_height: float = 2.65

var _visual_root: Node3D
var _dragon_sprite: Sprite3D
var _core_light: OmniLight3D
var _halo_ring: MeshInstance3D
var _roar_ring: MeshInstance3D
var _roar_ring_mat: StandardMaterial3D

var _time: float = 0.0
var _roar_timer: float = 0.0
var _roar_duration: float = 1.1

func _ready() -> void:
	scale = Vector3.ONE * dragon_scale
	_build_hd2d_dragon()

func play_roar(duration: float = 1.1) -> void:
	_roar_duration = maxf(0.35, duration)
	_roar_timer = maxf(_roar_timer, _roar_duration)

func _build_hd2d_dragon() -> void:
	_visual_root = Node3D.new()
	_visual_root.position = Vector3(0.0, hover_height, 0.0)
	add_child(_visual_root)

	# 1. High-Resolution HD-2D Boss Sprite
	_dragon_sprite = Sprite3D.new()
	_dragon_sprite.name = "DragonSprite"
	_dragon_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_dragon_sprite.shaded = true
	_dragon_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_dragon_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	_dragon_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_dragon_sprite.modulate = Color(1.04, 1.06, 1.10, 1.0)

	var tex_path: String = "res://assets/sprites/dragon_astral_valhara.png"
	if ResourceLoader.exists(tex_path):
		var tex: Texture2D = load(tex_path) as Texture2D
		if tex != null:
			_dragon_sprite.texture = tex
			# ~5.3m tall colossal boss wingspan at dragon_scale = 1.0
			_dragon_sprite.pixel_size = 5.3 / float(maxi(tex.get_height(), 256))
	_visual_root.add_child(_dragon_sprite)

	# 2. Real-time Cyan Starlight Core Light illuminating the stone altar & nearby heroes
	_core_light = OmniLight3D.new()
	_core_light.position = Vector3(0.0, 0.15, 1.2)
	_core_light.light_color = Color(0.50, 0.90, 1.0, 1.0)
	_core_light.light_energy = 3.8
	_core_light.omni_range = 14.0
	_visual_root.add_child(_core_light)

	# 3. Rotating Astral Halo Ring behind the Dragon's shoulders
	_halo_ring = MeshInstance3D.new()
	var halo_m: TorusMesh = TorusMesh.new()
	halo_m.inner_radius = 1.95
	halo_m.outer_radius = 2.04
	halo_m.rings = 48
	var hmat: StandardMaterial3D = StandardMaterial3D.new()
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hmat.albedo_color = Color(0.58, 0.92, 1.0, 0.42)
	hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo_m.material = hmat
	_halo_ring.mesh = halo_m
	_halo_ring.position = Vector3(0.0, 0.35, -0.55)
	_halo_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_halo_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(_halo_ring)

	# 4. Expanding Shockwave Ring for Roar / Attack Feedback
	_roar_ring = MeshInstance3D.new()
	var rm: TorusMesh = TorusMesh.new()
	rm.inner_radius = 0.85
	rm.outer_radius = 1.0
	rm.rings = 36
	_roar_ring_mat = StandardMaterial3D.new()
	_roar_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_roar_ring_mat.albedo_color = Color(0.65, 0.96, 1.0, 0.0)
	_roar_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_roar_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rm.material = _roar_ring_mat
	_roar_ring.mesh = rm
	_roar_ring.position = Vector3(0.0, 0.1, 0.25)
	_roar_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_roar_ring.visible = false
	_roar_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(_roar_ring)

	# 5. Rising Starlight Ember Particles around Wings
	var embers: GPUParticles3D = GPUParticles3D.new()
	embers.position = Vector3(0.0, -0.6, 0.0)
	embers.amount = 34
	embers.lifetime = 2.8
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(3.2, 1.6, 0.8)
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 32.0
	pm.initial_velocity_min = 0.45
	pm.initial_velocity_max = 1.25
	pm.gravity = Vector3(0.0, 0.14, 0.0)
	embers.process_material = pm
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.11, 0.11)
	var emat: StandardMaterial3D = StandardMaterial3D.new()
	emat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	emat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	emat.albedo_color = Color(0.66, 0.94, 1.0, 0.90)
	emat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = emat
	embers.draw_pass_1 = q
	_visual_root.add_child(embers)

func _process(delta: float) -> void:
	_time += delta
	var roar_t: float = 0.0
	var roar_pulse: float = 0.0
	if _roar_timer > 0.0:
		_roar_timer = maxf(0.0, _roar_timer - delta)
		roar_t = 1.0 - clampf(_roar_timer / _roar_duration, 0.0, 1.0)
		roar_pulse = sin(roar_t * PI)

	# 1. Majestic hovering & organic HD-2D breathing/wing-swell
	if _visual_root != null:
		_visual_root.position.y = hover_height + sin(_time * 1.75) * 0.22 + roar_pulse * 0.34
	if _dragon_sprite != null:
		var sx: float = 1.0 + sin(_time * 2.15) * 0.026 + roar_pulse * 0.10
		var sy: float = 1.0 + cos(_time * 2.15) * 0.018 + roar_pulse * 0.08
		_dragon_sprite.scale = Vector3(sx, sy, 1.0)
		var glow_boost: float = roar_pulse * 0.35
		_dragon_sprite.modulate = Color(1.04 + glow_boost, 1.06 + glow_boost * 1.15, 1.10 + glow_boost * 1.3, 1.0)

	# 2. Rotating Astral Halo & Starlight Core Pulse
	if _halo_ring != null:
		_halo_ring.rotation_degrees.y = _time * 22.0
		var hs: float = 1.0 + sin(_time * 2.4) * 0.04 + roar_pulse * 0.16
		_halo_ring.scale = Vector3(hs, hs, hs)
	if _core_light != null:
		_core_light.light_energy = 3.8 + sin(_time * 3.4) * 0.8 + roar_pulse * 6.5

	# 3. Roar Shockwave Ring expansion
	if _roar_ring != null and _roar_ring_mat != null:
		if roar_pulse > 0.01:
			_roar_ring.visible = true
			var rs: float = 0.8 + roar_t * 3.4
			_roar_ring.scale = Vector3(rs, rs, rs)
			_roar_ring_mat.albedo_color.a = (1.0 - roar_t) * 0.80
		else:
			_roar_ring.visible = false
