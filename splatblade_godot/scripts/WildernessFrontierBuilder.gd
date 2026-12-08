extends Node3D
class_name WildernessFrontierBuilder

# Free-Roam Wilderness Exploration Zone: Astral Rift Frontier (苍穹裂谷 · 野外荒原)
# Open canyon highland for random mob farming (materials), Checkpoint auto-save + full heal,
# and the Northern Ancient Dragon Altar where Elder Astral Dragon Valhara awaits!

var _scene_cache: Dictionary = {}
var _altar_lights: Array[OmniLight3D] = []
var _altar_ring: MeshInstance3D
var _time: float = 0.0

func _ready() -> void:
	_build_canyon_ground_and_altar()
	_build_wilderness_ruins_and_foliage()

func _process(delta: float) -> void:
	_time += delta
	if _altar_ring != null:
		_altar_ring.rotation.y = _time * 0.45
	for i: int in range(_altar_lights.size()):
		var l: OmniLight3D = _altar_lights[i]
		if l != null:
			l.light_energy = 3.4 + sin(_time * 2.4 + float(i) * 1.9) * 0.7

func _make_mat(col: Color, rough: float = 0.84, tex_path: String = "", norm_path: String = "", uv_sc: Vector3 = Vector3(0.28, 0.28, 0.28)) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_triplanar = true
	m.uv1_scale = uv_sc
	if tex_path != "" and ResourceLoader.exists(tex_path):
		m.albedo_texture = load(tex_path) as Texture2D
	if norm_path != "" and ResourceLoader.exists(norm_path):
		m.normal_enabled = true
		m.normal_scale = 1.0
		m.normal_texture = load(norm_path) as Texture2D
	return m

func _build_canyon_ground_and_altar() -> void:
	var root: Node3D = Node3D.new()
	root.name = "WildernessTerrain"
	add_child(root)

	# Expansive highland plateau
	var plateau_mat: StandardMaterial3D = _make_mat(
		Color(0.54, 0.52, 0.60, 1.0), 0.86,
		"res://assets/textures/stone_cobble_albedo.png",
		"res://assets/textures/stone_cobble_normal.png"
	)
	var ground: MeshInstance3D = MeshInstance3D.new()
	var gm: BoxMesh = BoxMesh.new()
	gm.size = Vector3(54.0, 2.0, 28.0)
	gm.material = plateau_mat
	ground.mesh = gm
	ground.position = Vector3(0.0, -1.0, -2.0)
	root.add_child(ground)

	# Starlight Abyss surrounding the plateau
	var abyss: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(120.0, 100.0)
	var amat: StandardMaterial3D = StandardMaterial3D.new()
	amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amat.albedo_color = Color(0.06, 0.08, 0.18, 1.0)
	pm.material = amat
	abyss.mesh = pm
	abyss.position = Vector3(0.0, -3.2, -10.0)
	root.add_child(abyss)

	# Northern Ancient Dragon Altar Dias (Z = -9.5)
	var altar_mat: StandardMaterial3D = _make_mat(
		Color(0.68, 0.76, 0.92, 1.0), 0.62,
		"res://assets/textures/stone_wall_albedo.png",
		"res://assets/textures/stone_wall_normal.png"
	)
	var dais: MeshInstance3D = MeshInstance3D.new()
	var dm: CylinderMesh = CylinderMesh.new()
	dm.top_radius = 5.4
	dm.bottom_radius = 6.2
	dm.height = 0.55
	dm.material = altar_mat
	dais.mesh = dm
	dais.position = Vector3(0.0, 0.25, -9.8)
	root.add_child(dais)

	# Glowing starlight dragon-sigil ring around the altar
	_altar_ring = MeshInstance3D.new()
	var ring_mesh: TorusMesh = TorusMesh.new()
	ring_mesh.inner_radius = 4.6
	ring_mesh.outer_radius = 4.95
	ring_mesh.rings = 48
	var rmat: StandardMaterial3D = StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(0.48, 0.90, 1.0, 0.85)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ring_mesh.material = rmat
	_altar_ring.mesh = ring_mesh
	_altar_ring.scale = Vector3(1.0, 0.16, 1.0)
	_altar_ring.position = Vector3(0.0, 0.58, -9.8)
	root.add_child(_altar_ring)

	for lp: Array in [
		[Vector3(0.0, 4.5, -9.8), Color(0.52, 0.90, 1.0), 18.0],
		[Vector3(-12.0, 3.2, -3.5), Color(0.75, 0.52, 1.0), 14.0],
		[Vector3(12.0, 3.2, -3.5), Color(0.75, 0.52, 1.0), 14.0],
	]:
		var ol: OmniLight3D = OmniLight3D.new()
		ol.position = lp[0] as Vector3
		ol.light_color = lp[1] as Color
		ol.light_energy = 3.4
		ol.omni_range = float(lp[2])
		root.add_child(ol)
		_altar_lights.append(ol)

func _build_wilderness_ruins_and_foliage() -> void:
	var root: Node3D = Node3D.new()
	root.name = "WildernessProps"
	add_child(root)

	var props: Array = [
		# Ancient ruined columns framing the Dragon Altar
		["medieval/column.glb", Vector3(-6.2, 0.0, -9.5), 0.0, Vector3(2.0, 3.6, 2.0)],
		["medieval/column.glb", Vector3(6.2, 0.0, -9.5), 0.0, Vector3(2.0, 3.6, 2.0)],
		["medieval/column.glb", Vector3(-4.6, 0.0, -14.2), 0.0, Vector3(2.2, 4.2, 2.2)],
		["medieval/column.glb", Vector3(4.6, 0.0, -14.2), 0.0, Vector3(2.2, 4.2, 2.2)],
		# Wild boulders & pine groves across East/West hunting grounds
		["nature/Rock_3.glb", Vector3(-18.5, -0.2, -6.0), 22.0, Vector3(4.2, 4.5, 3.8)],
		["nature/Rock_5.glb", Vector3(-22.0, -0.2, 2.5), -15.0, Vector3(4.8, 4.0, 4.2)],
		["nature/Rock_2.glb", Vector3(18.8, -0.2, -5.8), 40.0, Vector3(4.4, 4.6, 3.8)],
		["nature/Rock_4.glb", Vector3(22.2, -0.2, 3.0), -25.0, Vector3(4.6, 4.2, 4.0)],
		["nature/Pine_1.glb", Vector3(-15.5, 0.0, 5.2), 18.0, Vector3(2.6, 2.9, 2.6)],
		["nature/Pine_2.glb", Vector3(15.8, 0.0, 5.6), -30.0, Vector3(2.5, 2.8, 2.5)],
		["nature/Pine_3.glb", Vector3(-9.5, 0.0, -2.8), 75.0, Vector3(2.2, 2.5, 2.2)],
		["nature/Pine_1.glb", Vector3(10.2, 0.0, -3.2), -55.0, Vector3(2.2, 2.5, 2.2)],
		# Distant mountain peaks
		["nature/Rock_5.glb", Vector3(-16.0, -1.0, -24.0), 10.0, Vector3(10.0, 12.0, 7.0)],
		["nature/Rock_3.glb", Vector3(16.0, -1.0, -24.0), -20.0, Vector3(10.0, 11.5, 7.0)],
	]
	for item: Array in props:
		_spawn_model(str(item[0]), item[1] as Vector3, float(item[2]), item[3] as Vector3, root)

func _spawn_model(rel_path: String, pos: Vector3, rot_deg_y: float, sc: Vector3, parent: Node3D) -> void:
	var full_path: String = "res://assets/models/" + rel_path
	var packed: PackedScene = _scene_cache.get(full_path, null) as PackedScene
	if packed == null:
		if not ResourceLoader.exists(full_path):
			return
		packed = load(full_path) as PackedScene
		if packed == null:
			return
		_scene_cache[full_path] = packed
	var inst: Node3D = packed.instantiate() as Node3D
	if inst == null:
		return
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, rot_deg_y, 0.0)
	inst.scale = sc
	parent.add_child(inst)
