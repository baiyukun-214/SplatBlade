extends Node3D
class_name RedIronMineBuilder

# Builds Act I Chapter 1: Red Iron Lower Mine (红铁下层矿道) — a true 3-tier multi-elevation
# HD-2D tactical battlefield (Levels 0 / 1 / 2) with molten channels, stepped stone terraces,
# mine timber props, and atmospheric ember lighting.

const GRID_W: int = 10
const GRID_H: int = 6
const CELL_SIZE: float = 1.45
const ORIGIN_X: float = -6.525
const ORIGIN_Z: float = -3.625
const STEP_HEIGHT: float = 0.92

# 10x6 Elevation Map (z=0 is North back, z=5 is South front; x=0 is West, x=9 is East)
# Level 0 = 0.0m, Level 1 = 0.92m, Level 2 = 1.84m
const ELEVATION_MAP: Array = [
	[2, 2, 2, 1, 1, 1, 1, 2, 2, 2], # z=0 (North cliff ledges & central ridge)
	[2, 2, 1, 1, 0, 0, 1, 1, 2, 2], # z=1 (Stepped flanks descending to center)
	[2, 1, 1, 0, 0, 0, 0, 1, 1, 1], # z=2 (West vantage ledge -> central pit -> East ramp)
	[1, 1, 0, 0, 0, 0, 0, 0, 1, 1], # z=3 (Main mine floor & ramp)
	[1, 0, 0, 0, 1, 1, 0, 0, 0, 1], # z=4 (South central raised ore dais!)
	[0, 0, 0, 0, 1, 1, 0, 0, 0, 0], # z=5 (South mine walkway)
]

static func get_cell_elevation(cell: Vector2i) -> int:
	if cell.x < 0 or cell.x >= GRID_W or cell.y < 0 or cell.y >= GRID_H:
		return 0
	var row: Array = ELEVATION_MAP[cell.y]
	return int(row[cell.x])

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
var _lava_lights: Array[OmniLight3D] = []
var _time: float = 0.0

func _ready() -> void:
	_build_stepped_terrain()
	_build_molten_pit_and_lighting()
	_build_mine_architecture_and_props()

func _process(delta: float) -> void:
	_time += delta
	for i: int in range(_lava_lights.size()):
		var l: OmniLight3D = _lava_lights[i]
		if l != null:
			l.light_energy = 3.8 + sin(_time * 5.2 + float(i) * 1.9) * 0.55

func _make_pbr_mat(albedo_path: String, normal_path: String, tint: Color, uv_sc: Vector3) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.88
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_triplanar = true
	m.uv1_scale = uv_sc
	if ResourceLoader.exists(albedo_path):
		m.albedo_texture = load(albedo_path) as Texture2D
	if ResourceLoader.exists(normal_path):
		m.normal_enabled = true
		m.normal_scale = 1.15
		m.normal_texture = load(normal_path) as Texture2D
	return m

func _build_stepped_terrain() -> void:
	var root: Node3D = Node3D.new()
	root.name = "SteppedMineTerrain"
	add_child(root)

	var mat_l0: StandardMaterial3D = _make_pbr_mat(
		"res://assets/textures/stone_cobble_albedo.png",
		"res://assets/textures/stone_cobble_normal.png",
		Color(0.56, 0.50, 0.48, 1.0),
		Vector3(0.42, 0.42, 0.42)
	)
	var mat_l1: StandardMaterial3D = _make_pbr_mat(
		"res://assets/textures/stone_wall_albedo.png",
		"res://assets/textures/stone_wall_normal.png",
		Color(0.68, 0.58, 0.52, 1.0),
		Vector3(0.45, 0.45, 0.45)
	)
	var mat_l2: StandardMaterial3D = _make_pbr_mat(
		"res://assets/textures/wood_plank_albedo.png",
		"res://assets/textures/wood_plank_normal.png",
		Color(0.76, 0.62, 0.50, 1.0),
		Vector3(0.55, 0.55, 0.55)
	)

	var base_depth: float = 2.6
	for x: int in range(GRID_W):
		for z: int in range(GRID_H):
			var c: Vector2i = Vector2i(x, z)
			var elev: int = get_cell_elevation(c)
			var top_y: float = elevation_to_y(elev)
			var total_h: float = base_depth + top_y

			var col_mi: MeshInstance3D = MeshInstance3D.new()
			var bm: BoxMesh = BoxMesh.new()
			bm.size = Vector3(CELL_SIZE + 0.02, total_h, CELL_SIZE + 0.02)
			if elev == 0:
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

func _build_molten_pit_and_lighting() -> void:
	var root: Node3D = Node3D.new()
	root.name = "MoltenAbyss"
	add_child(root)

	# Glowing molten iron river deep below the mine platforms
	var lava: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(52.0, 42.0)
	var lmat: StandardMaterial3D = StandardMaterial3D.new()
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lmat.albedo_color = Color(0.95, 0.30, 0.08, 1.0)
	lmat.emission_enabled = true
	lmat.emission = Color(1.0, 0.34, 0.08, 1.0)
	lmat.emission_energy_multiplier = 2.4
	pm.material = lmat
	lava.mesh = pm
	lava.position = Vector3(0.0, -2.45, -2.0)
	lava.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lava)

	# Warm molten under-lights illuminating the cliff faces
	var light_positions: Array[Vector3] = [
		Vector3(-7.5, 2.4, -3.5),
		Vector3(0.0, 1.8, -5.2),
		Vector3(7.5, 2.4, -3.5),
		Vector3(0.0, 1.6, 4.8),
	]
	for p: Vector3 in light_positions:
		var ol: OmniLight3D = OmniLight3D.new()
		ol.position = p
		ol.light_color = Color(1.0, 0.52, 0.20, 1.0)
		ol.light_energy = 3.8
		ol.omni_range = 13.0
		root.add_child(ol)
		_lava_lights.append(ol)

func _build_mine_architecture_and_props() -> void:
	var root: Node3D = Node3D.new()
	root.name = "MineProps"
	add_child(root)

	# Flanking cavern rock walls & iron watch-arches framing the arena
	var props: Array = [
		["nature/Rock_3.glb", Vector3(-10.8, -0.2, -4.8), 25.0, Vector3(4.2, 4.6, 3.8)],
		["nature/Rock_1.glb", Vector3(-11.2, -0.6, 2.2), 110.0, Vector3(3.8, 3.6, 3.6)],
		["nature/Rock_2.glb", Vector3(10.8, -0.2, -4.6), -35.0, Vector3(4.2, 4.6, 3.8)],
		["nature/Rock_4.glb", Vector3(11.4, -0.6, 2.4), 60.0, Vector3(3.8, 3.4, 3.6)],
		["nature/Rock_5.glb", Vector3(-3.8, 0.6, -7.8), 15.0, Vector3(5.2, 5.4, 4.0)],
		["nature/Rock_3.glb", Vector3(4.2, 0.6, -8.0), -20.0, Vector3(5.4, 5.2, 4.0)],
		["medieval/wall-fortified-gate.glb", Vector3(0.0, 0.85, -6.2), 0.0, Vector3(2.8, 2.6, 2.2)],
		["medieval/column.glb", Vector3(-8.4, 1.84, -4.6), 0.0, Vector3(1.5, 2.2, 1.5)],
		["medieval/column.glb", Vector3(8.4, 1.84, -4.6), 0.0, Vector3(1.5, 2.2, 1.5)],
		["medieval/barrels.glb", Vector3(-7.6, 1.84, -2.8), 20.0, Vector3(1.3, 1.3, 1.3)],
		["medieval/detail-crate-ropes.glb", Vector3(7.6, 1.84, -2.8), -18.0, Vector3(1.3, 1.3, 1.3)],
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
