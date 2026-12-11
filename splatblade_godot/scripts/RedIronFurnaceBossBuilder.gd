extends Node3D
class_name RedIronFurnaceBossBuilder

# Act I Finale Boss Arena: Red Iron Furnace Core (红铁熔炉核心)
# 10x6 3-tier elevation tactical arena surrounded by a roaring molten iron caldera,
# with hazardous Lava Vent tiles (extra -10 burn damage on knockback/end-turn)
# and a towering Ancient Astral-Furnace Conduit looming behind the arena.

const GRID_W: int = 10
const GRID_H: int = 6
const CELL_SIZE: float = 1.48
const ORIGIN_X: float = -6.66
const ORIGIN_Z: float = -3.70
const STEP_HEIGHT: float = 0.90

# Elevation map: West altar (Level 2) for Captain Kain, central magma bridge (Level 0/1),
# East iron walkway (Level 1) for the party.
const ELEVATION_MAP: Array = [
	[2, 2, 1, 1, 0, 0, 1, 1, 1, 1], # z=0
	[2, 2, 2, 1, 1, 0, 0, 1, 1, 1], # z=1
	[2, 2, 1, 1, 1, 1, 0, 0, 1, 1], # z=2
	[2, 2, 1, 1, 1, 1, 0, 0, 1, 1], # z=3
	[2, 2, 2, 1, 1, 0, 0, 1, 1, 1], # z=4
	[2, 2, 1, 1, 0, 0, 1, 1, 1, 1], # z=5
]

# Lava Vent hazard cells (superheated grate tiles that deal -10 burn damage!)
const LAVA_CELLS: Array[Vector2i] = [
	Vector2i(4, 0), Vector2i(5, 0),
	Vector2i(5, 1), Vector2i(6, 2),
	Vector2i(6, 3), Vector2i(5, 4),
	Vector2i(4, 5), Vector2i(5, 5),
]

static func get_cell_elevation(cell: Vector2i) -> int:
	if cell.x < 0 or cell.x >= GRID_W or cell.y < 0 or cell.y >= GRID_H:
		return 0
	var row: Array = ELEVATION_MAP[cell.y]
	return int(row[cell.x])

static func is_lava_cell(cell: Vector2i) -> bool:
	return cell in LAVA_CELLS

static func elevation_to_y(elev: int) -> float:
	return float(elev) * STEP_HEIGHT

static func grid_to_world(cell: Vector2i) -> Vector3:
	var elev: int = get_cell_elevation(cell)
	return Vector3(
		ORIGIN_X + float(cell.x) * CELL_SIZE,
		elevation_to_y(elev),
		ORIGIN_Z + float(cell.y) * CELL_SIZE
	)

var _scene_cache: Dictionary = {}
var _furnace_lights: Array[OmniLight3D] = []
var _core_ring: MeshInstance3D
var _time: float = 0.0

func _ready() -> void:
	_build_stepped_furnace_arena()
	_build_molten_caldera_and_conduit()
	_build_fortress_props()

func _process(delta: float) -> void:
	_time += delta
	for i: int in range(_furnace_lights.size()):
		var l: OmniLight3D = _furnace_lights[i]
		if l != null:
			l.light_energy = 4.6 + sin(_time * 6.0 + float(i) * 1.7) * 0.85
	if _core_ring != null:
		_core_ring.rotation.y = _time * 0.65
		_core_ring.rotation.x = sin(_time * 0.9) * 0.18

func _make_pbr_mat(albedo_path: String, normal_path: String, tint: Color, uv_sc: Vector3) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.82
	m.metallic = 0.18
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_triplanar = true
	m.uv1_scale = uv_sc
	if ResourceLoader.exists(albedo_path):
		m.albedo_texture = load(albedo_path) as Texture2D
	if ResourceLoader.exists(normal_path):
		m.normal_enabled = true
		m.normal_scale = 1.2
		m.normal_texture = load(normal_path) as Texture2D
	return m

func _build_stepped_furnace_arena() -> void:
	var root: Node3D = Node3D.new()
	root.name = "FurnaceArenaTerrain"
	add_child(root)

	var mat_l0: StandardMaterial3D = _make_pbr_mat(
		"res://assets/textures/stone_cobble_albedo.png",
		"res://assets/textures/stone_cobble_normal.png",
		Color(0.36, 0.30, 0.32, 1.0),
		Vector3(0.45, 0.45, 0.45)
	)
	var mat_l1: StandardMaterial3D = _make_pbr_mat(
		"res://assets/textures/stone_wall_albedo.png",
		"res://assets/textures/stone_wall_normal.png",
		Color(0.50, 0.40, 0.38, 1.0),
		Vector3(0.45, 0.45, 0.45)
	)
	var mat_l2: StandardMaterial3D = _make_pbr_mat(
		"res://assets/textures/stone_wall_albedo.png",
		"res://assets/textures/stone_wall_normal.png",
		Color(0.62, 0.46, 0.42, 1.0),
		Vector3(0.48, 0.48, 0.48)
	)

	var mat_lava_tile: StandardMaterial3D = StandardMaterial3D.new()
	mat_lava_tile.albedo_color = Color(0.88, 0.24, 0.06, 1.0)
	mat_lava_tile.emission_enabled = true
	mat_lava_tile.emission = Color(1.0, 0.36, 0.06, 1.0)
	mat_lava_tile.emission_energy_multiplier = 2.0
	mat_lava_tile.roughness = 0.45

	var base_depth: float = 3.0
	for x: int in range(GRID_W):
		for z: int in range(GRID_H):
			var c: Vector2i = Vector2i(x, z)
			var elev: int = get_cell_elevation(c)
			var top_y: float = elevation_to_y(elev)
			var total_h: float = base_depth + top_y

			var col_mi: MeshInstance3D = MeshInstance3D.new()
			var bm: BoxMesh = BoxMesh.new()
			bm.size = Vector3(CELL_SIZE + 0.02, total_h, CELL_SIZE + 0.02)
			if is_lava_cell(c):
				bm.material = mat_lava_tile
			elif elev == 0:
				bm.material = mat_l0
			elif elev == 1:
				bm.material = mat_l1
			else:
				bm.material = mat_l2
			col_mi.mesh = bm
			var wpos: Vector3 = grid_to_world(c)
			col_mi.position = Vector3(wpos.x, top_y - total_h * 0.5, wpos.z)
			col_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			root.add_child(col_mi)

func _build_molten_caldera_and_conduit() -> void:
	var root: Node3D = Node3D.new()
	root.name = "MoltenCaldera"
	add_child(root)

	# Roaring molten iron sea far below
	var lava: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(68.0, 56.0)
	var lmat: StandardMaterial3D = StandardMaterial3D.new()
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lmat.albedo_color = Color(0.98, 0.24, 0.05, 1.0)
	lmat.emission_enabled = true
	lmat.emission = Color(1.0, 0.30, 0.06, 1.0)
	lmat.emission_energy_multiplier = 2.8
	pm.material = lmat
	lava.mesh = pm
	lava.position = Vector3(0.0, -2.75, -2.0)
	lava.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lava)

	# Towering Ancient Astral-Furnace Conduit floating behind the West altar
	var core_orb: MeshInstance3D = MeshInstance3D.new()
	var sp: SphereMesh = SphereMesh.new()
	sp.radius = 1.35
	sp.height = 2.7
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.albedo_color = Color(0.95, 0.40, 0.98, 1.0)
	smat.emission_enabled = true
	smat.emission = Color(0.86, 0.30, 1.0, 1.0)
	smat.emission_energy_multiplier = 3.2
	sp.material = smat
	core_orb.mesh = sp
	core_orb.position = Vector3(-9.8, 5.2, -3.5)
	root.add_child(core_orb)

	_core_ring = MeshInstance3D.new()
	var ring_mesh: TorusMesh = TorusMesh.new()
	ring_mesh.inner_radius = 1.95
	ring_mesh.outer_radius = 2.25
	var rmat: StandardMaterial3D = StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 0.78, 0.36, 1.0)
	rmat.metallic = 0.85
	rmat.roughness = 0.25
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.62, 0.20, 1.0)
	rmat.emission_energy_multiplier = 1.6
	ring_mesh.material = rmat
	_core_ring.mesh = ring_mesh
	_core_ring.position = Vector3(-9.8, 5.2, -3.5)
	root.add_child(_core_ring)

	var light_defs: Array = [
		[Vector3(-9.2, 4.8, -3.2), Color(0.92, 0.36, 1.0), 16.0],
		[Vector3(-4.0, 2.2, -5.5), Color(1.0, 0.44, 0.14), 14.0],
		[Vector3(3.5, 2.2, -5.5), Color(1.0, 0.48, 0.16), 14.0],
		[Vector3(0.0, 1.8, 5.5), Color(1.0, 0.40, 0.14), 13.0],
	]
	for ld: Array in light_defs:
		var ol: OmniLight3D = OmniLight3D.new()
		ol.position = ld[0] as Vector3
		ol.light_color = ld[1] as Color
		ol.light_energy = 4.6
		ol.omni_range = float(ld[2])
		root.add_child(ol)
		_furnace_lights.append(ol)

func _build_fortress_props() -> void:
	var root: Node3D = Node3D.new()
	root.name = "FurnaceProps"
	add_child(root)

	var props: Array = [
		["medieval/wall-fortified-gate.glb", Vector3(-9.2, 1.8, 0.0), 90.0, Vector3(3.0, 3.2, 2.4)],
		["medieval/column.glb", Vector3(-7.6, 1.8, -4.4), 0.0, Vector3(1.8, 2.8, 1.8)],
		["medieval/column.glb", Vector3(-7.6, 1.8, 4.4), 0.0, Vector3(1.8, 2.8, 1.8)],
		["medieval/column.glb", Vector3(7.6, 0.9, -4.4), 0.0, Vector3(1.6, 2.5, 1.6)],
		["medieval/column.glb", Vector3(7.6, 0.9, 4.4), 0.0, Vector3(1.6, 2.5, 1.6)],
		["nature/Rock_3.glb", Vector3(-12.5, 0.0, -6.5), 20.0, Vector3(5.0, 5.8, 4.4)],
		["nature/Rock_2.glb", Vector3(12.0, -0.4, -6.0), -30.0, Vector3(4.8, 5.2, 4.2)],
		["nature/Rock_5.glb", Vector3(0.0, -0.5, -8.8), 10.0, Vector3(6.2, 5.4, 4.2)],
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
	_apply_nearest(inst)
	parent.add_child(inst)

func _apply_nearest(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.mesh != null:
			for i: int in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(i)
				if mat is StandardMaterial3D:
					var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					mi.set_surface_override_material(i, dup)
	for c: Node in node.get_children():
		_apply_nearest(c)
