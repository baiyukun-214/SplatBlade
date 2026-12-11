extends Node3D
class_name WildernessFrontierBuilder

# Free-Roam Wilderness Exploration Zone: Astral Rift Frontier (苍穹裂谷 · 野外荒原)
# Structured HD-2D Causeway & Courtyard layout:
#   - South Entrance & Checkpoint -> Central Grand Dragon Causeway (paved corridor lined with stone curbs, columns & astral braziers)
#   - West Corridor -> West Hunting Courtyard (Raider, Magma Golem & Star Iron Vein)
#   - East Corridor -> East Frost-Rift Courtyard (Frost Wraith & Dragon Scale Vein)
#   - North Stone Steps -> Raised Ancient Dragon Altar Dais (Elder Astral Dragon Valhara)

const ALTAR_CENTER: Vector2 = Vector2(0.0, -9.8)
const ALTAR_TOP_Y: float = 0.525
const ALTAR_INNER_R: float = 5.45
const ALTAR_OUTER_R: float = 6.45

var _scene_cache: Dictionary = {}
var _altar_lights: Array[OmniLight3D] = []
var _altar_ring: MeshInstance3D
var _time: float = 0.0

static func is_walkable(pos: Vector3) -> bool:
	var x: float = pos.x
	var z: float = pos.z
	# 1. Central North-South Grand Dragon Causeway (Entrance -> Checkpoint -> Crossroads -> Altar Steps)
	if absf(x) <= 2.65 and z >= -5.2 and z <= 8.8:
		return true
	# 2. Northern Ancient Dragon Altar Dais
	if Vector2(x, z).distance_to(ALTAR_CENTER) <= 5.15:
		return true
	# 3. East-West Connecting Stone Corridors
	if absf(x) <= 16.8 and z >= -0.75 and z <= 3.15:
		return true
	# 4. West Hunting Courtyard (Raider + Magma Golem + Star Iron Vein)
	if x >= -16.8 and x <= -8.0 and z >= -5.6 and z <= 4.3:
		return true
	# 5. East Frost-Rift Courtyard (Frost Wraith + Dragon Scale Vein)
	if x >= 8.0 and x <= 16.8 and z >= -4.8 and z <= 4.3:
		return true
	return false

static func get_ground_y(pos: Vector3) -> float:
	var dist: float = Vector2(pos.x, pos.z).distance_to(ALTAR_CENTER)
	if dist <= ALTAR_INNER_R:
		return ALTAR_TOP_Y
	if dist < ALTAR_OUTER_R:
		var t: float = (ALTAR_OUTER_R - dist) / (ALTAR_OUTER_R - ALTAR_INNER_R)
		return ALTAR_TOP_Y * clampf(t, 0.0, 1.0)
	return 0.0

func _ready() -> void:
	_build_canyon_ground_and_altar()
	_build_structured_corridors()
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

func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
	return mi

func _build_canyon_ground_and_altar() -> void:
	var root: Node3D = Node3D.new()
	root.name = "WildernessTerrain"
	add_child(root)

	# Dark basalt canyon shelf beneath the carved ruin walkways
	var cliff_mat: StandardMaterial3D = _make_mat(
		Color(0.30, 0.29, 0.36, 1.0), 0.92,
		"res://assets/textures/stone_cobble_albedo.png",
		"res://assets/textures/stone_cobble_normal.png"
	)
	_add_box(root, Vector3(54.0, 2.0, 28.0), Vector3(0.0, -1.04, -2.0), cliff_mat)

	# Starlight Abyss surrounding the plateau
	var abyss: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(120.0, 100.0)
	var amat: StandardMaterial3D = StandardMaterial3D.new()
	amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amat.albedo_color = Color(0.05, 0.07, 0.16, 1.0)
	pm.material = amat
	abyss.mesh = pm
	abyss.position = Vector3(0.0, -3.2, -10.0)
	root.add_child(abyss)

	# Northern Ancient Dragon Altar Dais (Z = -9.8, Top at Y = 0.525m)
	var altar_mat: StandardMaterial3D = _make_mat(
		Color(0.68, 0.76, 0.92, 1.0), 0.62,
		"res://assets/textures/stone_wall_albedo.png",
		"res://assets/textures/stone_wall_normal.png"
	)
	var dais: MeshInstance3D = MeshInstance3D.new()
	var dm: CylinderMesh = CylinderMesh.new()
	dm.top_radius = 5.45
	dm.bottom_radius = 6.35
	dm.height = 0.55
	dm.material = altar_mat
	dais.mesh = dm
	dais.position = Vector3(0.0, 0.25, -9.8)
	root.add_child(dais)

	# Carved South Stone Steps leading cleanly onto the Dragon Altar
	for s: int in range(3):
		_add_box(
			root,
			Vector3(3.6 - float(s) * 0.25, 0.18, 0.54),
			Vector3(0.0, 0.09 + float(s) * 0.17, -3.75 - float(s) * 0.42),
			altar_mat
		)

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
	_altar_ring.position = Vector3(0.0, 0.54, -9.8)
	root.add_child(_altar_ring)

	for lp: Array in [
		[Vector3(0.0, 4.5, -9.8), Color(0.52, 0.90, 1.0), 18.0],
		[Vector3(-12.5, 3.2, -0.5), Color(0.75, 0.52, 1.0), 14.0],
		[Vector3(12.5, 3.2, -0.5), Color(0.52, 0.84, 1.0), 14.0],
	]:
		var ol: OmniLight3D = OmniLight3D.new()
		ol.position = lp[0] as Vector3
		ol.light_color = lp[1] as Color
		ol.light_energy = 3.4
		ol.omni_range = float(lp[2])
		root.add_child(ol)
		_altar_lights.append(ol)

func _build_structured_corridors() -> void:
	var root: Node3D = Node3D.new()
	root.name = "WildernessCorridors"
	add_child(root)

	# Bright carved flagstone walkway material (contrasts cleanly with darker basalt plateau)
	var pave_mat: StandardMaterial3D = _make_mat(
		Color(0.68, 0.68, 0.78, 1.0), 0.72,
		"res://assets/textures/stone_cobble_albedo.png",
		"res://assets/textures/stone_cobble_normal.png",
		Vector3(0.42, 0.42, 0.42)
	)
	var wall_mat: StandardMaterial3D = _make_mat(
		Color(0.48, 0.50, 0.62, 1.0), 0.76,
		"res://assets/textures/stone_wall_albedo.png",
		"res://assets/textures/stone_wall_normal.png",
		Vector3(0.35, 0.35, 0.35)
	)
	var glow_trim_mat: StandardMaterial3D = StandardMaterial3D.new()
	glow_trim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_trim_mat.albedo_color = Color(0.54, 0.92, 1.0, 0.95)
	glow_trim_mat.emission_enabled = true
	glow_trim_mat.emission = Color(0.42, 0.86, 1.0, 1.0)
	glow_trim_mat.emission_energy_multiplier = 2.2

	# 1. Paved Walkable Surfaces (flush at Y = 0.0)
	# Central North-South Grand Dragon Causeway
	_add_box(root, Vector3(5.6, 0.08, 13.6), Vector3(0.0, -0.02, 2.2), pave_mat)
	# East-West Connecting Stone Corridors
	_add_box(root, Vector3(34.2, 0.08, 4.1), Vector3(0.0, -0.02, 1.2), pave_mat)
	# West Hunting Courtyard Pad
	_add_box(root, Vector3(9.4, 0.08, 10.4), Vector3(-12.5, -0.02, -0.6), pave_mat)
	# East Frost-Rift Courtyard Pad
	_add_box(root, Vector3(9.4, 0.08, 9.6), Vector3(12.5, -0.02, -0.2), pave_mat)

	# Subtle glowing rune guide strips along the Central Grand Causeway
	_add_box(root, Vector3(0.10, 0.03, 12.6), Vector3(-2.55, 0.02, 2.2), glow_trim_mat)
	_add_box(root, Vector3(0.10, 0.03, 12.6), Vector3(2.55, 0.02, 2.2), glow_trim_mat)

	# 2. Low Carved Stone Balustrades / Parapet Walls framing all corridors & courtyards
	# Central Causeway South Wing Walls (Z = 3.4 to 9.0)
	_add_box(root, Vector3(0.65, 0.95, 5.8), Vector3(-3.05, 0.45, 6.2), wall_mat)
	_add_box(root, Vector3(0.65, 0.95, 5.8), Vector3(3.05, 0.45, 6.2), wall_mat)
	# Central Causeway North Wing Walls (Z = -4.2 to -0.9)
	_add_box(root, Vector3(0.65, 0.95, 3.2), Vector3(-3.05, 0.45, -2.55), wall_mat)
	_add_box(root, Vector3(0.65, 0.95, 3.2), Vector3(3.05, 0.45, -2.55), wall_mat)

	# East-West Corridor Side Parapets (between Central Crossroads X = ±3.0 and Courtyards X = ±7.8)
	_add_box(root, Vector3(5.0, 0.90, 0.65), Vector3(-5.4, 0.42, -1.15), wall_mat)
	_add_box(root, Vector3(5.0, 0.90, 0.65), Vector3(-5.4, 0.42, 3.55), wall_mat)
	_add_box(root, Vector3(5.0, 0.90, 0.65), Vector3(5.4, 0.42, -1.15), wall_mat)
	_add_box(root, Vector3(5.0, 0.90, 0.65), Vector3(5.4, 0.42, 3.55), wall_mat)

	# West Courtyard Outer Parapet Borders
	_add_box(root, Vector3(9.8, 0.95, 0.70), Vector3(-12.5, 0.45, -6.0), wall_mat)
	_add_box(root, Vector3(9.8, 0.95, 0.70), Vector3(-12.5, 0.45, 4.7), wall_mat)
	_add_box(root, Vector3(0.70, 0.95, 11.2), Vector3(-17.4, 0.45, -0.6), wall_mat)

	# East Courtyard Outer Parapet Borders
	_add_box(root, Vector3(9.8, 0.95, 0.70), Vector3(12.5, 0.45, -5.2), wall_mat)
	_add_box(root, Vector3(9.8, 0.95, 0.70), Vector3(12.5, 0.45, 4.7), wall_mat)
	_add_box(root, Vector3(0.70, 0.95, 10.4), Vector3(17.4, 0.45, -0.2), wall_mat)

	# 3. Glowing Astral Stone Lantern Pedestals along the Corridor Gateways
	var lantern_positions: Array = [
		Vector3(-3.05, 0.0, 8.6), Vector3(3.05, 0.0, 8.6),
		Vector3(-3.05, 0.0, 3.55), Vector3(3.05, 0.0, 3.55),
		Vector3(-3.05, 0.0, -1.15), Vector3(3.05, 0.0, -1.15),
		Vector3(-7.9, 0.0, -1.15), Vector3(-7.9, 0.0, 3.55),
		Vector3(7.9, 0.0, -1.15), Vector3(7.9, 0.0, 3.55),
	]
	for lp: Vector3 in lantern_positions:
		_add_box(root, Vector3(0.76, 1.55, 0.76), lp + Vector3(0.0, 0.78, 0.0), wall_mat)
		var orb: MeshInstance3D = MeshInstance3D.new()
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = 0.22
		sm.height = 0.44
		sm.material = glow_trim_mat
		orb.mesh = sm
		orb.position = lp + Vector3(0.0, 1.82, 0.0)
		root.add_child(orb)

func _build_wilderness_ruins_and_foliage() -> void:
	var root: Node3D = Node3D.new()
	root.name = "WildernessProps"
	add_child(root)

	var props: Array = [
		# Ancient ruined columns framing the Dragon Altar & Central Grand Causeway
		["medieval/column.glb", Vector3(-6.2, 0.0, -9.5), 0.0, Vector3(2.0, 3.6, 2.0)],
		["medieval/column.glb", Vector3(6.2, 0.0, -9.5), 0.0, Vector3(2.0, 3.6, 2.0)],
		["medieval/column.glb", Vector3(-4.6, 0.0, -14.2), 0.0, Vector3(2.2, 4.2, 2.2)],
		["medieval/column.glb", Vector3(4.6, 0.0, -14.2), 0.0, Vector3(2.2, 4.2, 2.2)],
		["medieval/column.glb", Vector3(-3.3, 0.0, -3.9), 0.0, Vector3(1.5, 2.8, 1.5)],
		["medieval/column.glb", Vector3(3.3, 0.0, -3.9), 0.0, Vector3(1.5, 2.8, 1.5)],
		# Flanking canyon boulders & pine trees OUTSIDE the walkable corridors
		["nature/Rock_3.glb", Vector3(-19.5, -0.2, -5.8), 22.0, Vector3(4.2, 4.5, 3.8)],
		["nature/Rock_5.glb", Vector3(-21.0, -0.2, 2.5), -15.0, Vector3(4.6, 4.0, 4.2)],
		["nature/Rock_2.glb", Vector3(19.5, -0.2, -5.6), 40.0, Vector3(4.4, 4.6, 3.8)],
		["nature/Rock_4.glb", Vector3(21.0, -0.2, 3.0), -25.0, Vector3(4.6, 4.2, 4.0)],
		["nature/Rock_2.glb", Vector3(-5.8, -0.2, 6.8), 15.0, Vector3(2.8, 3.0, 2.6)],
		["nature/Rock_4.glb", Vector3(5.8, -0.2, 6.8), -35.0, Vector3(2.8, 3.0, 2.6)],
		["nature/Pine_1.glb", Vector3(-15.5, 0.0, 6.6), 18.0, Vector3(2.6, 2.9, 2.6)],
		["nature/Pine_2.glb", Vector3(15.8, 0.0, 6.6), -30.0, Vector3(2.5, 2.8, 2.5)],
		["nature/Pine_3.glb", Vector3(-6.2, 0.0, -3.2), 75.0, Vector3(2.1, 2.5, 2.1)],
		["nature/Pine_1.glb", Vector3(6.2, 0.0, -3.2), -55.0, Vector3(2.1, 2.5, 2.1)],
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
		PipelineGuard.drain()
	var inst: Node3D = packed.instantiate() as Node3D
	if inst == null:
		return
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, rot_deg_y, 0.0)
	inst.scale = sc
	parent.add_child(inst)
