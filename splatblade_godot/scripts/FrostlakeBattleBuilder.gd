extends Node3D
class_name FrostlakeBattleBuilder

# Act II Chapter 2: Frostlake Ice-Field Tactical Arena (霜冻之湖·冰原古塔)
# 10x6 3-tier elevation glacier & frozen lake battlefield with slippery Ice Cells:
# - Knockback onto an Ice Cell slides an extra 1 tile!
# - Elemental skills (Lyra Thunder / Luna Frost Arrow) hitting targets on Ice trigger -10 Ice Shatter bonus!

const GRID_W: int = 10
const GRID_H: int = 6
const CELL_SIZE: float = 1.46
const ORIGIN_X: float = -6.57
const ORIGIN_Z: float = -3.65
const STEP_HEIGHT: float = 0.88

# Level 0 = Frozen Lake surface, Level 1 = Snowbank shelf, Level 2 = Glacier sniper ridge
const ELEVATION_MAP: Array = [
	[2, 2, 1, 0, 0, 0, 0, 1, 2, 2], # z=0 (North glacier cliffs flanking frozen lake)
	[2, 1, 0, 0, 0, 0, 0, 0, 1, 2], # z=1
	[1, 1, 0, 0, 0, 0, 0, 0, 1, 1], # z=2 (Wide central frozen lake expanse)
	[1, 0, 0, 0, 0, 0, 0, 0, 1, 1], # z=3
	[1, 0, 0, 0, 1, 1, 0, 0, 1, 2], # z=4 (South central ice island + East sniper ridge)
	[0, 0, 0, 0, 1, 1, 0, 0, 1, 2], # z=5
]

static func get_cell_elevation(cell: Vector2i) -> int:
	if cell.x < 0 or cell.x >= GRID_W or cell.y < 0 or cell.y >= GRID_H:
		return 0
	var row: Array = ELEVATION_MAP[cell.y]
	return int(row[cell.x])

# All Level 0 tiles in the Frostlake arena are mirror-smooth Frozen Lake Ice!
static func is_ice_cell(cell: Vector2i) -> bool:
	return get_cell_elevation(cell) == 0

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
var _aurora_lights: Array[OmniLight3D] = []
var _time: float = 0.0

func _ready() -> void:
	_build_glacier_terrain()
	_build_aurora_and_ice_tower()

func _process(delta: float) -> void:
	_time += delta
	for i: int in range(_aurora_lights.size()):
		var l: OmniLight3D = _aurora_lights[i]
		if l != null:
			l.light_energy = 3.2 + sin(_time * 2.2 + float(i) * 1.8) * 0.7

func _build_glacier_terrain() -> void:
	var root: Node3D = Node3D.new()
	root.name = "FrostlakeArenaTerrain"
	add_child(root)

	var mat_ice: StandardMaterial3D = StandardMaterial3D.new()
	mat_ice.albedo_color = Color(0.46, 0.80, 0.98, 1.0)
	mat_ice.roughness = 0.14
	mat_ice.metallic = 0.35
	mat_ice.emission_enabled = true
	mat_ice.emission = Color(0.18, 0.48, 0.78, 1.0)
	mat_ice.emission_energy_multiplier = 0.48

	var mat_snow: StandardMaterial3D = StandardMaterial3D.new()
	mat_snow.albedo_color = Color(0.84, 0.92, 0.99, 1.0)
	mat_snow.roughness = 0.76
	mat_snow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/textures/stone_cobble_albedo.png"):
		mat_snow.albedo_texture = load("res://assets/textures/stone_cobble_albedo.png") as Texture2D
		mat_snow.uv1_triplanar = true
		mat_snow.uv1_scale = Vector3(0.4, 0.4, 0.4)

	var mat_ridge: StandardMaterial3D = StandardMaterial3D.new()
	mat_ridge.albedo_color = Color(0.68, 0.80, 0.95, 1.0)
	mat_ridge.roughness = 0.65
	mat_ridge.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/textures/stone_wall_albedo.png"):
		mat_ridge.albedo_texture = load("res://assets/textures/stone_wall_albedo.png") as Texture2D
		mat_ridge.uv1_triplanar = true
		mat_ridge.uv1_scale = Vector3(0.45, 0.45, 0.45)

	var base_depth: float = 2.4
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
				bm.material = mat_ice
			elif elev == 1:
				bm.material = mat_snow
			else:
				bm.material = mat_ridge
			col_mi.mesh = bm
			var wpos: Vector3 = grid_to_world(c)
			col_mi.position = Vector3(wpos.x, top_y - total_h * 0.5, wpos.z)
			col_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			root.add_child(col_mi)

func _build_aurora_and_ice_tower() -> void:
	var root: Node3D = Node3D.new()
	root.name = "FrostlakeBackdrop"
	add_child(root)

	# Deep icy lake surround
	var sea: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(72.0, 62.0)
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.albedo_color = Color(0.24, 0.48, 0.74, 1.0)
	smat.roughness = 0.16
	smat.metallic = 0.42
	pm.material = smat
	sea.mesh = pm
	sea.position = Vector3(0.0, -1.6, -4.0)
	root.add_child(sea)

	var props: Array = [
		["medieval/tower-square-build-d.glb", Vector3(-9.5, 0.8, -5.5), 18.0, Vector3(2.8, 3.8, 2.8)],
		["nature/Pine_1.glb", Vector3(-10.5, 0.6, 2.5), 30.0, Vector3(2.6, 3.0, 2.6)],
		["nature/Pine_2.glb", Vector3(10.4, 0.8, -4.8), -20.0, Vector3(2.6, 3.0, 2.6)],
		["nature/Pine_3.glb", Vector3(11.0, 0.5, 3.2), 45.0, Vector3(2.4, 2.8, 2.4)],
		["nature/Rock_5.glb", Vector3(-4.2, 0.0, -9.5), 12.0, Vector3(5.6, 6.2, 4.4)],
		["nature/Rock_4.glb", Vector3(4.8, 0.0, -9.8), -15.0, Vector3(5.8, 6.5, 4.4)],
	]
	for item: Array in props:
		_spawn_model(str(item[0]), item[1] as Vector3, float(item[2]), item[3] as Vector3, root)

	for i: int in range(3):
		var ol: OmniLight3D = OmniLight3D.new()
		ol.position = Vector3(-7.0 + float(i) * 7.0, 4.8, -4.5)
		ol.light_color = Color(0.44, 0.90, 1.0) if i % 2 == 0 else Color(0.68, 0.46, 1.0)
		ol.light_energy = 3.2
		ol.omni_range = 16.0
		root.add_child(ol)
		_aurora_lights.append(ol)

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
	_apply_frost(inst)
	parent.add_child(inst)

func _apply_frost(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.mesh != null:
			for i: int in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(i)
				if mat is StandardMaterial3D:
					var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					dup.albedo_color = dup.albedo_color.lerp(Color(0.82, 0.92, 1.0, 1.0), 0.34)
					mi.set_surface_override_material(i, dup)
	for c: Node in node.get_children():
		_apply_frost(c)
