extends Node3D
class_name AstralCheckpointNode

# Drop-in HD-2D Medieval Carved Stone Wayside Shrine Checkpoint:
# When the party walks past this node, it automatically restores full party HP & SP,
# plays a radiant starlight burst + chime, and triggers an Auto-Save!

@export var checkpoint_name: String = "星辉路龛"
@export var trigger_radius: float = 2.6
@export var cooldown_sec: float = 12.0
@export var passive_trigger: bool = true

# An offset lets a roadside shrine keep its trigger on the center of the path.
var trigger_offset:=Vector3.ZERO
var _hero: Node3D
var _vfx: Hd2dCombatVfx
var _sfx: SfxManager
var _ring: MeshInstance3D
var _crystal: Node3D
var _light: OmniLight3D
var _label: Label3D
var _time: float = 0.0
var _cooldown_left: float = 0.0
var _inside := false

func setup(hero_node: Node3D, cp_name: String, world_pos: Vector3) -> void:
	_hero = hero_node
	checkpoint_name = cp_name
	position = world_pos

func _ready() -> void:
	_vfx = Hd2dCombatVfx.new()
	add_child(_vfx)
	_sfx = SfxManager.new()
	add_child(_sfx)
	_build_visuals()

func _make_weathered_stone_mat() -> StandardMaterial3D:
	var sm: StandardMaterial3D = StandardMaterial3D.new()
	sm.albedo_color = Color(0.58, 0.60, 0.64, 1.0)
	sm.roughness = 0.88
	sm.metallic = 0.0
	sm.metallic_specular = 0.24
	sm.uv1_triplanar = true
	sm.uv1_scale = Vector3(0.75, 0.75, 0.75)
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var alb: String = "res://assets/models/village/T_RockTrim_BaseColor.png"
	var nrm: String = "res://assets/models/village/T_RockTrim_Normal.png"
	if ResourceLoader.exists(alb):
		sm.albedo_texture = load(alb) as Texture2D
	if ResourceLoader.exists(nrm):
		sm.normal_enabled = true
		sm.normal_texture = load(nrm) as Texture2D
		sm.normal_scale = 0.72
	return sm

func _add_box_part(size: Vector3, pos: Vector3, mat: Material, parent: Node3D, rot_y_deg: float = 0.0) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees.y = rot_y_deg
	parent.add_child(mi)
	return mi

func _build_visuals() -> void:
	var stone_mat: StandardMaterial3D = _make_weathered_stone_mat()
	var iron_mat: StandardMaterial3D = StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.16, 0.17, 0.20, 1.0)
	iron_mat.metallic = 0.70
	iron_mat.roughness = 0.48

	# Compact two-step square stone plinth (~35% smaller footprint)
	_add_box_part(Vector3(0.92, 0.14, 0.92), Vector3(0.0, 0.07, 0.0), stone_mat, self)
	_add_box_part(Vector3(0.70, 0.14, 0.70), Vector3(0.0, 0.21, 0.0), stone_mat, self)

	# Carved square stone pedestal & waist molding
	_add_box_part(Vector3(0.46, 0.58, 0.46), Vector3(0.0, 0.57, 0.0), stone_mat, self)
	_add_box_part(Vector3(0.54, 0.08, 0.54), Vector3(0.0, 0.88, 0.0), stone_mat, self)
	_add_box_part(Vector3(0.49, 0.035, 0.49), Vector3(0.0, 0.935, 0.0), iron_mat, self)

	# Open 4-pillar carved stone lantern shrine housing
	for sx: float in [-0.19, 0.19]:
		for sz: float in [-0.19, 0.19]:
			_add_box_part(Vector3(0.085, 0.62, 0.085), Vector3(sx, 1.23, sz), stone_mat, self)

	# Stone cornice & 4-sided pitched stone capstone + finial orb
	_add_box_part(Vector3(0.68, 0.09, 0.68), Vector3(0.0, 1.58, 0.0), stone_mat, self)
	var roof_mi: MeshInstance3D = MeshInstance3D.new()
	var roof_m: CylinderMesh = CylinderMesh.new()
	roof_m.top_radius = 0.05
	roof_m.bottom_radius = 0.46
	roof_m.height = 0.26
	roof_m.radial_segments = 4
	roof_m.material = stone_mat
	roof_mi.mesh = roof_m
	roof_mi.position = Vector3(0.0, 1.75, 0.0)
	roof_mi.rotation_degrees.y = 45.0
	add_child(roof_mi)

	var finial: MeshInstance3D = MeshInstance3D.new()
	var fin_m: SphereMesh = SphereMesh.new()
	fin_m.radius = 0.055
	fin_m.height = 0.11
	fin_m.material = stone_mat
	finial.mesh = fin_m
	finial.position = Vector3(0.0, 1.90, 0.0)
	add_child(finial)

	# Suspended small double-faceted starlight crystal inside the shrine
	_crystal = Node3D.new()
	_crystal.position = Vector3(0.0, 1.24, 0.0)
	add_child(_crystal)

	var cry_mat: StandardMaterial3D = StandardMaterial3D.new()
	cry_mat.albedo_color = Color(0.96, 0.94, 0.84, 1.0)
	cry_mat.roughness = 0.18
	cry_mat.metallic = 0.12
	cry_mat.emission_enabled = true
	cry_mat.emission = Color(0.88, 0.90, 1.0, 1.0)
	cry_mat.emission_energy_multiplier = 1.45

	var upper_pyr: MeshInstance3D = MeshInstance3D.new()
	var up_m: CylinderMesh = CylinderMesh.new()
	up_m.top_radius = 0.0
	up_m.bottom_radius = 0.105
	up_m.height = 0.18
	up_m.radial_segments = 6
	up_m.material = cry_mat
	upper_pyr.mesh = up_m
	upper_pyr.position = Vector3(0.0, 0.09, 0.0)
	_crystal.add_child(upper_pyr)

	var lower_pyr: MeshInstance3D = MeshInstance3D.new()
	var lp_m: CylinderMesh = CylinderMesh.new()
	lp_m.top_radius = 0.0
	lp_m.bottom_radius = 0.105
	lp_m.height = 0.18
	lp_m.radial_segments = 6
	lp_m.material = cry_mat
	lower_pyr.mesh = lp_m
	lower_pyr.position = Vector3(0.0, -0.09, 0.0)
	lower_pyr.rotation_degrees.z = 180.0
	_crystal.add_child(lower_pyr)

	# Restrained faint pale-gold rune circle on the ground
	_ring = MeshInstance3D.new()
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = 0.66
	tm.outer_radius = 0.69
	tm.rings = 32
	tm.ring_segments = 8
	var rmat: StandardMaterial3D = StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(0.94, 0.82, 0.48, 0.24)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	tm.material = rmat
	_ring.mesh = tm
	_ring.scale = Vector3(1.0, 0.06, 1.0)
	_ring.position = Vector3(0.0, 0.025, 0.0)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)

	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, 1.24, 0.0)
	_light.light_color = Color(0.96, 0.88, 0.68, 1.0)
	_light.light_energy = 0.90
	_light.omni_range = 3.8
	_light.omni_attenuation = 1.4
	add_child(_light)

	_label = Label3D.new()
	_label.text = "✦ 星辉路龛"
	_label.font_size = 20
	_label.outline_size = 6
	_label.outline_modulate = Color(0.05, 0.04, 0.08, 0.0)
	_label.modulate = Color(0.96, 0.90, 0.72, 0.0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.render_priority = 4
	_label.position = Vector3(0.0, 2.38, 0.0)
	_label.visible = false
	add_child(_label)

func _process(delta: float) -> void:
	_time += delta
	if _crystal != null:
		_crystal.position.y = 1.24 + sin(_time * 2.2) * 0.035
		_crystal.rotation.y = _time * 0.45
	if _ring != null:
		_ring.rotation.y = -_time * 0.35
	if _light != null:
		_light.light_energy = 0.90 + sin(_time * 2.8) * 0.14

	if _hero == null or not is_instance_valid(_hero):
		var cur: Node = get_tree().current_scene
		if cur != null:
			_hero = cur.get_node_or_null("Party/HeroAsh") as Node3D
		if _label != null:
			_label.visible = false
		return

	var dist: float = _hero.global_position.distance_to(global_position+trigger_offset)
	if _label != null:
		if dist > 5.0:
			_label.visible = false
		else:
			_label.visible = true
			var alpha: float = clampf((5.0 - dist) / 1.2, 0.0, 1.0) * 0.90
			_label.modulate = Color(0.96, 0.90, 0.72, alpha)
			_label.outline_modulate = Color(0.05, 0.04, 0.08, alpha)

	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	if not passive_trigger:
		return
	if dist > trigger_radius + .25:
		_inside = false
	if _inside or dist > trigger_radius or GameState.exploration_blocked():
		return
	if _hero is Hd2dHeroController and (_hero.in_tactics or not _hero.input_enabled):
		return
	_inside = true
	if _cooldown_left <= 0.0:
		_trigger_checkpoint()

func _trigger_checkpoint() -> void:
	_cooldown_left = cooldown_sec
	_sfx.play_heal()
	_vfx.play_checkpoint_restore(global_position)
	GameState.restore_full_party_status(checkpoint_name)
