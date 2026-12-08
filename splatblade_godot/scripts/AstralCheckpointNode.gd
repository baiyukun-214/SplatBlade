extends Node3D
class_name AstralCheckpointNode

# Drop-in HD-2D Astral Obelisk Checkpoint:
# When the party walks past this node, it automatically restores full party HP & SP,
# plays a radiant starlight burst + chime, and triggers an Auto-Save!

@export var checkpoint_name: String = "星辉检查点"
@export var trigger_radius: float = 2.6
@export var cooldown_sec: float = 12.0

var _hero: Node3D
var _vfx: Hd2dCombatVfx
var _sfx: SfxManager
var _ring: MeshInstance3D
var _crystal: MeshInstance3D
var _light: OmniLight3D
var _time: float = 0.0
var _cooldown_left: float = 0.0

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

func _build_visuals() -> void:
	# Stone plinth
	var base: MeshInstance3D = MeshInstance3D.new()
	var bm: CylinderMesh = CylinderMesh.new()
	bm.top_radius = 0.52
	bm.bottom_radius = 0.68
	bm.height = 0.36
	var bmat: StandardMaterial3D = StandardMaterial3D.new()
	bmat.albedo_color = Color(0.45, 0.48, 0.56, 1.0)
	bmat.roughness = 0.78
	bm.material = bmat
	base.mesh = bm
	base.position = Vector3(0.0, 0.18, 0.0)
	add_child(base)

	# Floating radiant starlight obelisk crystal
	_crystal = MeshInstance3D.new()
	var cm: PrismMesh = PrismMesh.new()
	cm.size = Vector3(0.48, 1.35, 0.48)
	var cmat: StandardMaterial3D = StandardMaterial3D.new()
	cmat.albedo_color = Color(0.58, 0.94, 1.0, 1.0)
	cmat.emission_enabled = true
	cmat.emission = Color(0.42, 0.88, 1.0, 1.0)
	cmat.emission_energy_multiplier = 2.6
	cmat.roughness = 0.2
	cm.material = cmat
	_crystal.mesh = cm
	_crystal.position = Vector3(0.0, 1.25, 0.0)
	add_child(_crystal)

	# Rotating sanctuary ring on the ground
	_ring = MeshInstance3D.new()
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = 1.05
	tm.outer_radius = 1.18
	tm.rings = 32
	tm.ring_segments = 12
	var rmat: StandardMaterial3D = StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(0.55, 0.94, 1.0, 0.78)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	tm.material = rmat
	_ring.mesh = tm
	_ring.scale = Vector3(1.0, 0.18, 1.0)
	_ring.position = Vector3(0.0, 0.06, 0.0)
	add_child(_ring)

	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, 1.4, 0.0)
	_light.light_color = Color(0.54, 0.92, 1.0, 1.0)
	_light.light_energy = 2.8
	_light.omni_range = 6.5
	add_child(_light)

	var lbl: Label3D = Label3D.new()
	lbl.text = "✦ " + checkpoint_name + "\n[经过自动存档 · 全队恢复]"
	lbl.font_size = 24
	lbl.outline_size = 6
	lbl.modulate = Color(0.76, 0.96, 1.0, 0.96)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, 2.38, 0.0)
	add_child(lbl)

func _process(delta: float) -> void:
	_time += delta
	if _crystal != null:
		_crystal.position.y = 1.25 + sin(_time * 2.6) * 0.12
		_crystal.rotation.y = _time * 0.9
	if _ring != null:
		_ring.rotation.y = -_time * 0.6
	if _light != null:
		_light.light_energy = 2.6 + sin(_time * 3.4) * 0.55

	if _cooldown_left > 0.0:
		_cooldown_left = maxf(0.0, _cooldown_left - delta)
		return

	if _hero == null or not is_instance_valid(_hero):
		var cur: Node = get_tree().current_scene
		if cur != null:
			_hero = cur.get_node_or_null("Party/HeroAsh") as Node3D
		return

	if _hero.global_position.distance_to(global_position) <= trigger_radius:
		_trigger_checkpoint()

func _trigger_checkpoint() -> void:
	_cooldown_left = cooldown_sec
	_sfx.play_heal()
	_vfx.play_checkpoint_restore(global_position)
	GameState.restore_full_party_status(checkpoint_name)
