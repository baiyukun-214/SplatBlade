extends Node3D
class_name RedIronTownBuilder

# Builds Act I: Grand 6-District Multi-Elevation Red Iron Town (~96m x 40m walkable hub)
# Districts:
#   1. 中央 · 大熔炉广场 (Central Great Forge Plaza)
#   2. 北区 · 自由同盟高台 (+1.85m Walkable Elevated Terrace via 2 Stone Staircases!)
#   3. 西区 · 矿石集市与西城门 (Extended West Ore Market & Caravan Camp, X to -46.5)
#   4. 东区 · 旅店与蒸汽工坊区 (Extended East Tavern, Steam Yard & East Gate, X to +46.5)
#   5. 南岸 · 枫林步道与星莓运河 (Maple Promenade + Shimmering Canal with 3 Bridges)
#   6. 河畔 · 老码头与星莓花园 (South Lakeside Pier, Fisherman's Hut & Starberry Park, Z to +22.5)

var _scene_cache: Dictionary = {}
var _flicker_lights: Array[OmniLight3D] = []
var _molten_mat: StandardMaterial3D
var _canal_mat: StandardMaterial3D
var _time: float = 0.0
var _mat_window_warm: StandardMaterial3D
var _mat_window_dim: StandardMaterial3D
var _mat_interior_dark: StandardMaterial3D
var _mat_iron_dark: StandardMaterial3D
var _mat_lantern_glass: StandardMaterial3D

# Static circular obstacle exclusions (x, z, radius) inside walkable zones
const STATIC_OBSTACLES: Array = [
	# Central Great Forge plinth & hearth apron
	[-1.8, -4.2, 2.35],
	[-4.1, -3.5, 0.95],
	[0.45, -3.6, 0.85],
	# Ore Market Cargo Wagons, Stalls & Props
	[-19.2, -2.5, 1.45],
	[-13.8, -2.6, 0.90],
	[-14.8, -1.8, 0.85],
	[-25.8, 2.6, 0.80],
	[-27.2, 3.2, 0.95],
	[-36.5, -2.2, 1.45],
	[-41.5, 2.4, 1.15],
	[-22.0, -3.4, 1.25],
	[-11.6, -3.4, 1.20],
	[-17.8, -3.4, 0.75],
	[-32.5, -3.4, 1.25],
	# Plaza Bounty Board & Barrels
	[8.2, -3.4, 1.15],
	[7.0, -3.2, 0.90],
	# East Quarter Wagons, Stalls & Barrels
	[11.4, -2.5, 1.45],
	[28.6, -2.8, 0.95],
	[27.4, -2.0, 0.85],
	[36.8, -2.4, 1.45],
	[41.0, 2.6, 1.10],
	[33.0, -3.4, 1.25],
	# South Campfire & Pier Campfire
	[-1.2, 9.4, 0.85],
	[12.0, 19.6, 0.85],
	# Street Lamp Poles
	[-38.0, -1.6, 0.45],
	[-26.0, -1.6, 0.45],
	[-18.0, -1.6, 0.45],
	[-10.5, -1.6, 0.45],
	[10.5, -1.6, 0.45],
	[18.5, -1.6, 0.45],
	[26.5, -1.6, 0.45],
	[38.0, -1.6, 0.45],
	[-14.0, 6.2, 0.45],
	[14.0, 6.2, 0.45],
]

static func get_ground_y(pos: Vector3) -> float:
	var x: float = pos.x
	var z: float = pos.z
	# North Guild Terrace (+1.85m elevation)
	if z <= -8.4:
		return 1.85
	# Two Stone Staircases rising smoothly from Z = -4.3 (0.0m) to Z = -8.4 (+1.85m)
	if (absf(x - 4.2) <= 1.85 or absf(x + 12.2) <= 1.85) and z < -4.3 and z > -8.4:
		var t: float = clampf((-4.3 - z) / 4.1, 0.0, 1.0)
		return t * 1.85
	# Slight arched rise over the 3 South Canal footbridges (Z in [11.2, 16.4])
	if z > 11.2 and z < 16.4:
		var bt: float = (z - 11.2) / 5.2
		return sin(bt * PI) * 0.48
	return 0.0

static func is_walkable(pos: Vector3) -> bool:
	var x: float = pos.x
	var z: float = pos.z

	# Reject static obstacles first
	for obs: Array in STATIC_OBSTACLES:
		var ox: float = float(obs[0])
		var oz: float = float(obs[1])
		var rad: float = float(obs[2])
		var dx: float = x - ox
		var dz: float = z - oz
		if dx * dx + dz * dz < rad * rad:
			return false

	# 1. Extended Main East-West Red-Brick Boulevard (93m wide!)
	if x >= -46.5 and x <= 46.5 and z >= -3.55 and z <= 4.35:
		return true
	# 2. Central Great Forge Plaza
	if x >= -5.2 and x <= 6.2 and z >= -4.45 and z <= 4.35:
		return true
	# 3. Two North Stone Staircases leading up to the Elevated Guild Terrace (+1.85m)
	if absf(x - 4.2) <= 1.55 and z >= -9.0 and z <= -3.5:
		return true
	if absf(x + 12.2) <= 1.55 and z >= -9.0 and z <= -3.5:
		return true
	# 4. Walkable North Hillside Guild Terrace Walkway (+1.85m) & Guild Hall Door Alcove
	if x >= -24.0 and x <= 24.0 and z >= -10.4 and z <= -8.3:
		return true
	if x >= 0.6 and x <= 3.0 and z >= -10.9 and z <= -8.3:
		return true
	# 5. North Enterable Building Doorway Alcoves (tight clearance, zero wall clipping)
	if x >= -16.4 and x <= -14.2 and z >= -4.25 and z <= -3.2:
		return true
	if x >= -25.4 and x <= -23.0 and z >= -4.45 and z <= -3.2:
		return true
	if x >= 14.2 and x <= 16.4 and z >= -4.25 and z <= -3.2:
		return true
	if x >= 23.5 and x <= 25.7 and z >= -4.45 and z <= -3.2:
		return true
	if x >= -30.2 and x <= -27.6 and z >= -4.55 and z <= -3.2:
		return true
	# 6. Five North-South Crosswalks linking Main Boulevard to South Maple Promenade
	for cx: float in [-32.0, -16.0, 0.0, 16.0, 32.0]:
		if absf(x - cx) <= 2.4 and z >= 4.0 and z <= 10.6:
			return true
	# 7. Extended South Maple Promenade Walkway (76m wide)
	if x >= -38.0 and x <= 38.0 and z >= 7.3 and z <= 10.6:
		return true
	# 8. Three Arched Canal Bridges crossing the South Starberry Canal (Z in [10.4, 17.2])
	for bx: float in [-18.0, 0.0, 18.0]:
		if absf(x - bx) <= 2.0 and z >= 10.4 and z <= 17.2:
			return true
	# 9. Brand-new South Lakeside Park, Starberry Garden & Old Pier Promenade (Z in [16.8, 22.6])
	if x >= -35.0 and x <= 35.0 and z >= 16.8 and z <= 22.4:
		return true
	# 10. Wooden Fishing Pier jutting into the canal at X = -8.5
	if x >= -10.2 and x <= -6.8 and z >= 14.8 and z <= 17.2:
		return true
	return false

func _ready() -> void:
	_mat_window_warm = StandardMaterial3D.new()
	_mat_window_warm.albedo_color = Color(0.95, 0.66, 0.28, 1.0)
	_mat_window_warm.roughness = 0.75
	_mat_window_warm.emission_enabled = true
	_mat_window_warm.emission = Color(1.0, 0.64, 0.22, 1.0)
	_mat_window_warm.emission_energy_multiplier = 1.25

	_mat_window_dim = StandardMaterial3D.new()
	_mat_window_dim.albedo_color = Color(0.28, 0.22, 0.18, 1.0)
	_mat_window_dim.roughness = 0.85
	_mat_window_dim.emission_enabled = true
	_mat_window_dim.emission = Color(0.42, 0.28, 0.14, 1.0)
	_mat_window_dim.emission_energy_multiplier = 0.35

	_mat_interior_dark = StandardMaterial3D.new()
	_mat_interior_dark.albedo_color = Color(0.11, 0.08, 0.065, 1.0)
	_mat_interior_dark.roughness = 0.96

	_mat_iron_dark = StandardMaterial3D.new()
	_mat_iron_dark.albedo_color = Color(0.14, 0.14, 0.17, 1.0)
	_mat_iron_dark.metallic = 0.78
	_mat_iron_dark.roughness = 0.38

	_mat_lantern_glass = StandardMaterial3D.new()
	_mat_lantern_glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_lantern_glass.albedo_color = Color(1.0, 0.84, 0.44, 1.0)
	_mat_lantern_glass.emission_enabled = true
	_mat_lantern_glass.emission = Color(1.0, 0.70, 0.24, 1.0)
	_mat_lantern_glass.emission_energy_multiplier = 2.1

	_build_sprawling_ground_and_roads()
	_build_central_great_forge()
	_build_north_hillside_skyline()
	_build_west_smithy_and_ore_market()
	_build_east_tavern_and_steam_quarter()
	_build_south_canal_bridges_and_lakeside_park()
	_build_street_lanterns_and_perimeter_cliffs()

func _process(delta: float) -> void:
	_time += delta
	for i: int in range(_flicker_lights.size()):
		var l: OmniLight3D = _flicker_lights[i]
		if l != null:
			var base_e: float = 4.8 if i == 0 else 2.4
			l.light_energy = base_e + sin(_time * 6.4 + float(i) * 1.7) * 0.38
	if _molten_mat != null:
		_molten_mat.emission_energy_multiplier = 2.6 + sin(_time * 3.8) * 0.55
	if _canal_mat != null:
		_canal_mat.uv1_offset.x = _time * 0.035

func _spawn_model(rel_path: String, pos: Vector3, rot_deg_y: float = 0.0, sc: Vector3 = Vector3.ONE, parent: Node3D = null) -> Node3D:
	var full_path: String = "res://assets/models/" + rel_path
	var packed: PackedScene = _scene_cache.get(full_path, null) as PackedScene
	if packed == null:
		if not ResourceLoader.exists(full_path):
			return null
		packed = load(full_path) as PackedScene
		if packed == null:
			return null
		_scene_cache[full_path] = packed

	var inst: Node3D = packed.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, rot_deg_y, 0.0)
	inst.scale = sc
	_apply_hd2d_nearest(inst)
	if parent != null:
		parent.add_child(inst)
	else:
		add_child(inst)
	return inst

func _apply_hd2d_nearest(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.mesh != null:
			var scount: int = mi.mesh.get_surface_count()
			for i: int in range(scount):
				var mat: Material = mi.get_active_material(i)
				if mat is StandardMaterial3D:
					var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					mi.set_surface_override_material(i, dup)
	for child: Node in node.get_children():
		_apply_hd2d_nearest(child)

func _build_detailed_house(pos: Vector3, rot_y: float, is_brick: bool, two_story: bool, parent: Node3D, enterable: bool = false) -> void:
	var h: Node3D = Node3D.new()
	h.position = pos
	h.rotation_degrees.y = rot_y
	parent.add_child(h)

	if is_brick:
		_spawn_model("village/Wall_UnevenBrick_Door_Round.gltf", Vector3(0.0, 0.0, 1.2), 0.0, Vector3(1.0, 1.0, 1.0), h)
		_spawn_model("village/Wall_UnevenBrick_Window_Wide_Round.gltf", Vector3(-2.0, 0.0, 1.2), 0.0, Vector3(1.0, 1.0, 1.0), h)
		_spawn_model("village/Wall_UnevenBrick_Window_Wide_Round.gltf", Vector3(2.0, 0.0, 1.2), 0.0, Vector3(1.0, 1.0, 1.0), h)
	else:
		_spawn_model("village/Wall_Plaster_Door_Flat.gltf", Vector3(0.0, 0.0, 1.2), 0.0, Vector3(1.0, 1.0, 1.0), h)
		_spawn_model("village/Wall_Plaster_Window_Wide_Flat.gltf", Vector3(-2.0, 0.0, 1.2), 0.0, Vector3(1.0, 1.0, 1.0), h)
		_spawn_model("village/Wall_Plaster_Window_Wide_Flat.gltf", Vector3(2.0, 0.0, 1.2), 0.0, Vector3(1.0, 1.0, 1.0), h)

	_spawn_model("village/Wall_Plaster_Straight.gltf", Vector3(-3.0, 0.0, -0.2), 90.0, Vector3(1.0, 1.0, 1.0), h)
	_spawn_model("village/Wall_Plaster_Straight.gltf", Vector3(3.0, 0.0, -0.2), -90.0, Vector3(1.0, 1.0, 1.0), h)

	var interior_h: float = 5.05 if two_story else 2.60
	var backing: MeshInstance3D = MeshInstance3D.new()
	var back_box: BoxMesh = BoxMesh.new()
	back_box.size = Vector3(5.65, interior_h, 2.2)
	back_box.material = _mat_interior_dark
	backing.mesh = back_box
	backing.position = Vector3(0.0, interior_h * 0.5, -0.15)
	h.add_child(backing)

	_add_recessed_window_glow(Vector3(-2.0, 1.24, 1.04), h, enterable)
	_add_recessed_window_glow(Vector3(2.0, 1.24, 1.04), h, enterable)

	if enterable:
		var step: MeshInstance3D = MeshInstance3D.new()
		var step_bm: BoxMesh = BoxMesh.new()
		step_bm.size = Vector3(1.45, 0.12, 0.65)
		var step_mat: StandardMaterial3D = StandardMaterial3D.new()
		step_mat.albedo_color = Color(0.42, 0.30, 0.20, 1.0)
		step_mat.roughness = 0.88
		step_bm.material = step_mat
		step.mesh = step_bm
		step.position = Vector3(0.0, 0.06, 1.52)
		h.add_child(step)

		var bracket: MeshInstance3D = MeshInstance3D.new()
		var br_bm: BoxMesh = BoxMesh.new()
		br_bm.size = Vector3(0.08, 0.08, 0.52)
		br_bm.material = _mat_iron_dark
		bracket.mesh = br_bm
		bracket.position = Vector3(0.75, 2.15, 1.48)
		h.add_child(bracket)

		var lantern: MeshInstance3D = MeshInstance3D.new()
		var lan_bm: BoxMesh = BoxMesh.new()
		lan_bm.size = Vector3(0.22, 0.30, 0.22)
		lan_bm.material = _mat_lantern_glass
		lantern.mesh = lan_bm
		lantern.position = Vector3(0.75, 1.94, 1.66)
		lantern.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		h.add_child(lantern)

		var dl: OmniLight3D = OmniLight3D.new()
		dl.position = Vector3(0.4, 1.95, 2.15)
		dl.light_color = Color(1.0, 0.74, 0.32, 1.0)
		dl.light_energy = 2.4
		dl.omni_range = 7.2
		h.add_child(dl)
		_flicker_lights.append(dl)

	var roof_y: float = 2.7
	if two_story:
		_spawn_model("village/Wall_Plaster_WoodGrid.gltf", Vector3(-2.0, 2.55, 1.3), 0.0, Vector3(1.0, 1.0, 1.0), h)
		_spawn_model("village/Wall_Plaster_Window_Wide_Round.gltf", Vector3(0.0, 2.55, 1.3), 0.0, Vector3(1.0, 1.0, 1.0), h)
		_spawn_model("village/Wall_Plaster_WoodGrid.gltf", Vector3(2.0, 2.55, 1.3), 0.0, Vector3(1.0, 1.0, 1.0), h)
		_spawn_model("village/Balcony_Simple_Straight.gltf", Vector3(0.0, 2.55, 1.95), 0.0, Vector3(1.0, 1.0, 1.0), h)
		_add_recessed_window_glow(Vector3(0.0, 3.74, 1.12), h, enterable)
		roof_y = 5.15

	_spawn_model("village/Roof_RoundTiles_6x8.gltf", Vector3(0.0, roof_y, -0.4), 90.0, Vector3(1.0, 1.0, 1.0), h)
	_spawn_model("village/Prop_Chimney.gltf", Vector3(-1.5, roof_y + 0.55, -0.4), 0.0, Vector3(1.1, 1.2, 1.1), h)

func _add_recessed_window_glow(pos: Vector3, parent: Node3D, bright: bool) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.74, 0.78)
	q.material = _mat_window_warm if bright else _mat_window_dim
	mi.mesh = q
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

func _add_market_stall(pos: Vector3, rot_y: float, primary_col: Color, parent: Node3D) -> void:
	var st: Node3D = Node3D.new()
	st.position = pos
	st.rotation_degrees.y = rot_y
	parent.add_child(st)

	var wood_mat: StandardMaterial3D = StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.38, 0.25, 0.16, 1.0)
	wood_mat.roughness = 0.88

	var counter: MeshInstance3D = MeshInstance3D.new()
	var cbm: BoxMesh = BoxMesh.new()
	cbm.size = Vector3(2.1, 0.78, 0.88)
	cbm.material = wood_mat
	counter.mesh = cbm
	counter.position = Vector3(0.0, 0.39, 0.0)
	st.add_child(counter)

	for px: float in [-0.98, 0.98]:
		for pz: float in [-0.38, 0.38]:
			var post: MeshInstance3D = MeshInstance3D.new()
			var pbm: BoxMesh = BoxMesh.new()
			pbm.size = Vector3(0.09, 2.05, 0.09)
			pbm.material = wood_mat
			post.mesh = pbm
			post.position = Vector3(px, 1.02, pz)
			st.add_child(post)

	var cream_mat: StandardMaterial3D = StandardMaterial3D.new()
	cream_mat.albedo_color = Color(0.86, 0.80, 0.68, 1.0)
	cream_mat.roughness = 0.90
	var stripe_mat: StandardMaterial3D = StandardMaterial3D.new()
	stripe_mat.albedo_color = primary_col
	stripe_mat.roughness = 0.86

	for idx: int in range(5):
		var panel: MeshInstance3D = MeshInstance3D.new()
		var pbm: BoxMesh = BoxMesh.new()
		pbm.size = Vector3(0.46, 0.06, 1.18)
		pbm.material = stripe_mat if idx % 2 == 0 else cream_mat
		panel.mesh = pbm
		panel.position = Vector3(-0.92 + float(idx) * 0.46, 2.05, 0.05)
		panel.rotation_degrees.x = 14.0
		st.add_child(panel)

func _add_bounty_board(pos: Vector3, parent: Node3D) -> void:
	var board: Node3D = Node3D.new()
	board.position = pos
	parent.add_child(board)

	var wood_mat: StandardMaterial3D = StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.34, 0.22, 0.14, 1.0)
	wood_mat.roughness = 0.90

	for px: float in [-0.72, 0.72]:
		var post: MeshInstance3D = MeshInstance3D.new()
		var pm: BoxMesh = BoxMesh.new()
		pm.size = Vector3(0.11, 1.75, 0.11)
		pm.material = wood_mat
		post.mesh = pm
		post.position = Vector3(px, 0.88, 0.0)
		board.add_child(post)

	var backing: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(1.52, 0.96, 0.08)
	bm.material = wood_mat
	backing.mesh = bm
	backing.position = Vector3(0.0, 1.18, 0.0)
	board.add_child(backing)

	var cap: MeshInstance3D = MeshInstance3D.new()
	var cm: BoxMesh = BoxMesh.new()
	cm.size = Vector3(1.70, 0.10, 0.36)
	cm.material = _mat_iron_dark
	cap.mesh = cm
	cap.position = Vector3(0.0, 1.72, 0.04)
	cap.rotation_degrees.x = 12.0
	board.add_child(cap)

	var paper_mat: StandardMaterial3D = StandardMaterial3D.new()
	paper_mat.albedo_color = Color(0.90, 0.82, 0.64, 1.0)
	paper_mat.roughness = 0.85
	for flyer_pos: Vector3 in [Vector3(-0.42, 1.28, 0.055), Vector3(0.06, 1.14, 0.055), Vector3(0.45, 1.24, 0.055)]:
		var fl: MeshInstance3D = MeshInstance3D.new()
		var fm: BoxMesh = BoxMesh.new()
		fm.size = Vector3(0.28, 0.34, 0.015)
		fm.material = paper_mat
		fl.mesh = fm
		fl.position = flyer_pos
		board.add_child(fl)

func _add_weapon_rack(pos: Vector3, rot_y: float, parent: Node3D) -> void:
	var rack: Node3D = Node3D.new()
	rack.position = pos
	rack.rotation_degrees.y = rot_y
	parent.add_child(rack)

	var wood_mat: StandardMaterial3D = StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.36, 0.24, 0.15, 1.0)
	wood_mat.roughness = 0.88

	var steel_mat: StandardMaterial3D = StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.72, 0.75, 0.80, 1.0)
	steel_mat.metallic = 0.82
	steel_mat.roughness = 0.30

	for px: float in [-0.55, 0.55]:
		var side: MeshInstance3D = MeshInstance3D.new()
		var sm: BoxMesh = BoxMesh.new()
		sm.size = Vector3(0.08, 1.1, 0.38)
		sm.material = wood_mat
		side.mesh = sm
		side.position = Vector3(px, 0.55, 0.0)
		rack.add_child(side)

	var bar: MeshInstance3D = MeshInstance3D.new()
	var bbm: BoxMesh = BoxMesh.new()
	bbm.size = Vector3(1.2, 0.08, 0.08)
	bbm.material = wood_mat
	bar.mesh = bbm
	bar.position = Vector3(0.0, 0.82, 0.04)
	rack.add_child(bar)

	for i: int in range(3):
		var blade: MeshInstance3D = MeshInstance3D.new()
		var blm: BoxMesh = BoxMesh.new()
		blm.size = Vector3(0.06, 1.25, 0.025)
		blm.material = steel_mat
		blade.mesh = blm
		blade.position = Vector3(-0.32 + float(i) * 0.32, 0.72, 0.08)
		blade.rotation_degrees.x = -8.0
		rack.add_child(blade)

func _add_warm_lamp(pos: Vector3, parent: Node3D, energy: float = 2.4, rng: float = 11.0) -> void:
	var pole: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.055
	cm.bottom_radius = 0.075
	cm.height = 2.3
	cm.material = _mat_iron_dark
	pole.mesh = cm
	pole.position = pos + Vector3(0.0, 1.15, 0.0)
	parent.add_child(pole)

	var glass: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.24, 0.32, 0.24)
	bm.material = _mat_lantern_glass
	glass.mesh = bm
	glass.position = pos + Vector3(0.0, 2.36, 0.0)
	parent.add_child(glass)

	var ol: OmniLight3D = OmniLight3D.new()
	ol.position = pos + Vector3(0.0, 2.32, 0.2)
	ol.light_color = Color(1.0, 0.68, 0.30, 1.0)
	ol.light_energy = energy
	ol.omni_range = rng
	parent.add_child(ol)
	_flicker_lights.append(ol)

func _build_sprawling_ground_and_roads() -> void:
	var root: Node3D = Node3D.new()
	root.name = "TownGround"
	add_child(root)

	# Massive cobblestone town ground (124m x 64m)
	var floor_mi: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(124.0, 64.0)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.74, 0.64, 0.56, 1.0)
	mat.roughness = 0.88
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/textures/stone_cobble_albedo.png"):
		mat.albedo_texture = load("res://assets/textures/stone_cobble_albedo.png") as Texture2D
		mat.uv1_scale = Vector3(52.0, 28.0, 1.0)
	if ResourceLoader.exists("res://assets/textures/stone_cobble_normal.png"):
		mat.normal_enabled = true
		mat.normal_texture = load("res://assets/textures/stone_cobble_normal.png") as Texture2D
	pm.material = mat
	floor_mi.mesh = pm
	floor_mi.position = Vector3(0.0, 0.0, 6.0)
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(floor_mi)

	# South Starberry Lakeside Grasslands (Z from +15.8 to +30.0)
	var garden_mi: MeshInstance3D = MeshInstance3D.new()
	var gm: PlaneMesh = PlaneMesh.new()
	gm.size = Vector2(110.0, 16.0)
	var gmat: StandardMaterial3D = StandardMaterial3D.new()
	gmat.albedo_color = Color(0.66, 0.74, 0.52, 1.0)
	gmat.roughness = 0.92
	gmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/textures/grass_moss_albedo.png"):
		gmat.albedo_texture = load("res://assets/textures/grass_moss_albedo.png") as Texture2D
		gmat.uv1_scale = Vector3(42.0, 6.5, 1.0)
	gm.material = gmat
	garden_mi.mesh = gm
	garden_mi.position = Vector3(0.0, 0.015, 22.8)
	garden_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(garden_mi)

	# Continuous Extended Red-Brick Boulevard East-West (-46 to +46) & 5 Crosswalks + South Promenade
	for ix: int in range(-23, 24):
		_spawn_model("village/Floor_RedBrick.gltf", Vector3(float(ix) * 2.0, 0.025, 0.6), 0.0, Vector3(1.0, 1.0, 1.0), root)
	for cx: float in [-32.0, -16.0, 0.0, 16.0, 32.0]:
		for iz: int in range(1, 5):
			_spawn_model("village/Floor_RedBrick.gltf", Vector3(cx, 0.025, 0.6 + float(iz) * 2.0), 0.0, Vector3(1.0, 1.0, 1.0), root)
	for ix: int in range(-19, 20):
		_spawn_model("village/Floor_RedBrick.gltf", Vector3(float(ix) * 2.0, 0.028, 8.8), 0.0, Vector3(1.0, 1.0, 1.0), root)
	# Lakeside Promenade Cobble Strip (Z = 18.8)
	for ix: int in range(-17, 18):
		_spawn_model("village/Floor_RedBrick.gltf", Vector3(float(ix) * 2.0, 0.028, 18.8), 0.0, Vector3(1.0, 1.0, 1.0), root)

	# Ornamental iron fences along the north edge of the promenade (leaving 5 crosswalk openings)
	for ix: int in range(-19, 20):
		var px: float = float(ix) * 2.2
		var near_cross: bool = false
		for cx: float in [-32.0, -16.0, 0.0, 16.0, 32.0]:
			if absf(px - cx) < 3.0:
				near_cross = true
				break
		if not near_cross:
			_spawn_model("village/Prop_MetalFence_Ornament.gltf", Vector3(px, 0.0, 5.6), 0.0, Vector3(1.0, 1.0, 1.0), root)

func _build_central_great_forge() -> void:
	var root: Node3D = Node3D.new()
	root.name = "GreatForge"
	root.position = Vector3(-1.8, 0.0, -4.6)
	add_child(root)

	_spawn_model("medieval/tower-base.glb", Vector3(0.0, 0.0, 0.0), 0.0, Vector3(2.8, 1.9, 2.4), root)
	_spawn_model("village/Prop_Chimney.gltf", Vector3(-0.45, 1.85, -0.15), 0.0, Vector3(1.65, 2.0, 1.65), root)
	_spawn_model("village/Prop_Chimney2.gltf", Vector3(0.95, 1.75, -0.25), 0.0, Vector3(1.25, 1.55, 1.25), root)

	var stone_mat: StandardMaterial3D = StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.28, 0.25, 0.26, 1.0)
	stone_mat.roughness = 0.90

	var plinth: MeshInstance3D = MeshInstance3D.new()
	var pl_bm: BoxMesh = BoxMesh.new()
	pl_bm.size = Vector3(3.4, 0.24, 2.8)
	pl_bm.material = stone_mat
	plinth.mesh = pl_bm
	plinth.position = Vector3(0.0, 0.12, 0.65)
	root.add_child(plinth)

	var lintel: MeshInstance3D = MeshInstance3D.new()
	var lin_bm: BoxMesh = BoxMesh.new()
	lin_bm.size = Vector3(2.15, 0.28, 0.42)
	lin_bm.material = stone_mat
	lintel.mesh = lin_bm
	lintel.position = Vector3(0.0, 1.52, 1.22)
	root.add_child(lintel)

	for sx: float in [-0.96, 0.96]:
		var pil: MeshInstance3D = MeshInstance3D.new()
		var pil_bm: BoxMesh = BoxMesh.new()
		pil_bm.size = Vector3(0.26, 1.38, 0.42)
		pil_bm.material = stone_mat
		pil.mesh = pil_bm
		pil.position = Vector3(sx, 0.80, 1.22)
		root.add_child(pil)

	_molten_mat = StandardMaterial3D.new()
	_molten_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_molten_mat.albedo_color = Color(1.0, 0.46, 0.10, 1.0)
	_molten_mat.emission_enabled = true
	_molten_mat.emission = Color(1.0, 0.52, 0.12, 1.0)
	_molten_mat.emission_energy_multiplier = 2.6

	var molten_core: MeshInstance3D = MeshInstance3D.new()
	var core_bm: BoxMesh = BoxMesh.new()
	core_bm.size = Vector3(1.68, 1.15, 0.35)
	core_bm.material = _molten_mat
	molten_core.mesh = core_bm
	molten_core.position = Vector3(0.0, 0.82, 0.98)
	root.add_child(molten_core)

	for bi: int in range(5):
		var bar: MeshInstance3D = MeshInstance3D.new()
		var b_bm: CylinderMesh = CylinderMesh.new()
		b_bm.top_radius = 0.045
		b_bm.bottom_radius = 0.045
		b_bm.height = 1.24
		b_bm.material = _mat_iron_dark
		bar.mesh = b_bm
		bar.position = Vector3(-0.64 + float(bi) * 0.32, 0.82, 1.24)
		root.add_child(bar)

	var cross_bar: MeshInstance3D = MeshInstance3D.new()
	var cb_bm: BoxMesh = BoxMesh.new()
	cb_bm.size = Vector3(1.75, 0.08, 0.08)
	cb_bm.material = _mat_iron_dark
	cross_bar.mesh = cb_bm
	cross_bar.position = Vector3(0.0, 0.84, 1.25)
	root.add_child(cross_bar)

	var stump: MeshInstance3D = MeshInstance3D.new()
	var st_cm: CylinderMesh = CylinderMesh.new()
	st_cm.top_radius = 0.34
	st_cm.bottom_radius = 0.38
	st_cm.height = 0.46
	var stump_mat: StandardMaterial3D = StandardMaterial3D.new()
	stump_mat.albedo_color = Color(0.36, 0.24, 0.15, 1.0)
	stump_mat.roughness = 0.92
	st_cm.material = stump_mat
	stump.mesh = st_cm
	stump.position = Vector3(2.2, 0.23, 1.0)
	root.add_child(stump)

	var anvil: MeshInstance3D = MeshInstance3D.new()
	var an_bm: BoxMesh = BoxMesh.new()
	an_bm.size = Vector3(0.68, 0.28, 0.32)
	an_bm.material = _mat_iron_dark
	anvil.mesh = an_bm
	anvil.position = Vector3(2.2, 0.58, 1.0)
	root.add_child(anvil)

	var trough: MeshInstance3D = MeshInstance3D.new()
	var tr_bm: BoxMesh = BoxMesh.new()
	tr_bm.size = Vector3(1.05, 0.56, 0.72)
	tr_bm.material = stone_mat
	trough.mesh = tr_bm
	trough.position = Vector3(-2.3, 0.28, 1.1)
	root.add_child(trough)

	var water: MeshInstance3D = MeshInstance3D.new()
	var wa_bm: BoxMesh = BoxMesh.new()
	wa_bm.size = Vector3(0.86, 0.06, 0.54)
	var water_mat: StandardMaterial3D = StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.24, 0.46, 0.58, 0.92)
	water_mat.roughness = 0.18
	water_mat.metallic = 0.25
	wa_bm.material = water_mat
	water.mesh = wa_bm
	water.position = Vector3(-2.3, 0.54, 1.1)
	root.add_child(water)

	var forge_light: OmniLight3D = OmniLight3D.new()
	forge_light.position = Vector3(0.0, 1.8, 2.2)
	forge_light.light_color = Color(1.0, 0.54, 0.22, 1.0)
	forge_light.light_energy = 4.8
	forge_light.omni_range = 15.5
	forge_light.shadow_enabled = true
	root.add_child(forge_light)
	_flicker_lights.append(forge_light)

	var sparks: GPUParticles3D = GPUParticles3D.new()
	sparks.position = Vector3(0.0, 1.35, 1.15)
	sparks.amount = 42
	sparks.lifetime = 2.6
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 34.0
	pm.initial_velocity_min = 1.2
	pm.initial_velocity_max = 2.8
	pm.gravity = Vector3(0.18, 0.60, 0.0)
	pm.scale_min = 0.55
	pm.scale_max = 1.25
	sparks.process_material = pm
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.085, 0.085)
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.albedo_color = Color(1.0, 0.74, 0.28, 1.0)
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = smat
	sparks.draw_pass_1 = q
	root.add_child(sparks)

	var smoke: GPUParticles3D = GPUParticles3D.new()
	smoke.position = Vector3(-0.45, 3.85, -0.15)
	smoke.amount = 18
	smoke.lifetime = 3.8
	var sm_pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	sm_pm.direction = Vector3(0.15, 1.0, 0.0)
	sm_pm.spread = 22.0
	sm_pm.initial_velocity_min = 0.65
	sm_pm.initial_velocity_max = 1.15
	sm_pm.gravity = Vector3(0.12, 0.15, 0.0)
	sm_pm.scale_min = 0.6
	sm_pm.scale_max = 1.6
	smoke.process_material = sm_pm
	var sq: QuadMesh = QuadMesh.new()
	sq.size = Vector2(0.55, 0.55)
	var smoke_mat: StandardMaterial3D = StandardMaterial3D.new()
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.albedo_color = Color(0.58, 0.54, 0.52, 0.22)
	sq.material = smoke_mat
	smoke.draw_pass_1 = sq
	root.add_child(smoke)

	_build_detailed_house(Vector3(-8.2, 0.0, -5.8), 6.0, false, false, self)
	_add_bounty_board(Vector3(8.2, 0.0, -3.4), self)
	_spawn_model("medieval/barrels.glb", Vector3(7.0, 0.0, -3.2), 18.0, Vector3(1.3, 1.3, 1.3), self)

func _build_north_hillside_skyline() -> void:
	var root: Node3D = Node3D.new()
	root.name = "NorthHillsideSkyline"
	add_child(root)

	# Continuous walkable elevated North Terrace (+1.85m, X from -30 to +30)
	for ix: int in range(-16, 17):
		var px: float = float(ix) * 2.0
		# Leave stair openings at X ~ 4.2 and X ~ -12.2
		if absf(px - 4.2) > 1.8 and absf(px + 12.2) > 1.8:
			_spawn_model("medieval/wall-fortified.glb", Vector3(px, 0.0, -8.2), 0.0, Vector3(2.0, 1.9, 1.8), root)
		_spawn_model("village/Floor_Brick.gltf", Vector3(px, 1.85, -9.8), 0.0, Vector3(1.1, 1.0, 2.2), root)

	# Two walkable stone staircases up to the Guild Terrace!
	var step_mat: StandardMaterial3D = StandardMaterial3D.new()
	step_mat.albedo_color = Color(0.52, 0.46, 0.42, 1.0)
	step_mat.roughness = 0.88
	for stair_x: float in [4.2, -12.2]:
		for si: int in range(8):
			var st: MeshInstance3D = MeshInstance3D.new()
			var sbm: BoxMesh = BoxMesh.new()
			sbm.size = Vector3(2.8, 0.24, 0.56)
			sbm.material = step_mat
			st.mesh = sbm
			st.position = Vector3(stair_x, 0.12 + float(si) * 0.23, -4.6 - float(si) * 0.50)
			root.add_child(st)

	# Centerpiece 2-Story Guild Hall + 6 Stacked Hillside Houses
	_build_detailed_house(Vector3(1.8, 1.85, -12.4), 0.0, false, true, root, true)
	_build_detailed_house(Vector3(-21.0, 1.85, -12.6), 6.0, true, true, root)
	_build_detailed_house(Vector3(-10.0, 1.85, -12.4), 3.0, false, false, root)
	_build_detailed_house(Vector3(12.2, 1.85, -12.4), -3.0, true, false, root)
	_build_detailed_house(Vector3(22.2, 1.85, -12.6), -6.0, false, true, root)

	# Terrace warm lamps
	_add_warm_lamp(Vector3(-6.0, 1.85, -8.8), root, 2.2, 10.0)
	_add_warm_lamp(Vector3(9.5, 1.85, -8.8), root, 2.2, 10.0)

func _build_west_smithy_and_ore_market() -> void:
	var root: Node3D = Node3D.new()
	root.name = "WestOreMarket"
	add_child(root)

	# Enterable Red Iron Smithy (-15.5) & Miner's Hall (-24.2) + Extended West Market Row out to X = -46
	_build_detailed_house(Vector3(-15.5, 0.0, -5.8), 8.0, true, true, root, true)
	_build_detailed_house(Vector3(-24.2, 0.0, -6.0), 10.0, false, true, root, true)
	_build_detailed_house(Vector3(-33.0, 0.0, -6.0), 8.0, true, true, root, false)
	_build_detailed_house(Vector3(-42.0, 0.0, -5.8), 16.0, false, false, root, false)

	_add_market_stall(Vector3(-22.0, 0.0, -3.4), 10.0, Color(0.68, 0.22, 0.20, 1.0), root)
	_add_market_stall(Vector3(-11.6, 0.0, -3.4), -6.0, Color(0.22, 0.36, 0.56, 1.0), root)
	_add_market_stall(Vector3(-32.5, 0.0, -3.4), 6.0, Color(0.76, 0.48, 0.18, 1.0), root)
	_add_weapon_rack(Vector3(-17.8, 0.0, -3.4), 12.0, root)

	# West Frontier Watchtower & Fortified Gate pushed out to X = -50!
	_spawn_model("medieval/wall-fortified-gate.glb", Vector3(-50.0, 0.0, 0.6), -90.0, Vector3(2.5, 2.4, 2.5), root)
	_spawn_model("medieval/tower-base.glb", Vector3(-50.0, 0.0, -4.4), 0.0, Vector3(2.4, 2.2, 2.4), root)
	_spawn_model("medieval/tower.glb", Vector3(-50.0, 2.2, -4.4), 0.0, Vector3(2.4, 2.2, 2.4), root)
	_spawn_model("medieval/tower-top.glb", Vector3(-50.0, 4.4, -4.4), 0.0, Vector3(2.4, 2.2, 2.4), root)

	_spawn_model("village/Prop_Wagon.gltf", Vector3(-19.2, 0.0, -2.5), 22.0, Vector3(1.15, 1.15, 1.15), root)
	_spawn_model("village/Prop_Wagon.gltf", Vector3(-36.5, 0.0, -2.2), 14.0, Vector3(1.15, 1.15, 1.15), root)
	_spawn_model("medieval/barrels.glb", Vector3(-13.8, 0.0, -2.6), 30.0, Vector3(1.45, 1.45, 1.45), root)
	_spawn_model("medieval/detail-crate-ropes.glb", Vector3(-14.8, 0.0, -1.8), -12.0, Vector3(1.45, 1.45, 1.45), root)
	_spawn_model("village/Prop_Crate.gltf", Vector3(-25.8, 0.0, 2.6), 16.0, Vector3(1.1, 1.1, 1.1), root)
	_spawn_model("medieval/barrels.glb", Vector3(-27.2, 0.0, 3.2), -20.0, Vector3(1.4, 1.4, 1.4), root)
	_spawn_model("medieval/barrels.glb", Vector3(-41.5, 0.0, 2.4), 25.0, Vector3(1.45, 1.45, 1.45), root)

func _build_east_tavern_and_steam_quarter() -> void:
	var root: Node3D = Node3D.new()
	root.name = "EastSteamQuarter"
	add_child(root)

	# Enterable Ember-Lantern Tavern (+15.4) & Gareth's Steam Workshop (+24.6) + Extended Caravan Row out to X = +46
	_build_detailed_house(Vector3(15.4, 0.0, -5.8), -8.0, false, true, root, true)
	_build_detailed_house(Vector3(24.6, 0.0, -6.0), -10.0, true, true, root, true)
	_build_detailed_house(Vector3(33.5, 0.0, -6.0), -8.0, false, true, root, false)
	_build_detailed_house(Vector3(42.2, 0.0, -5.8), -16.0, true, false, root, false)
	_add_market_stall(Vector3(33.0, 0.0, -3.4), -8.0, Color(0.24, 0.46, 0.36, 1.0), root)

	# East Town Gate Arch & Watchtower pushed out to X = +50!
	_spawn_model("medieval/wall-fortified-gate.glb", Vector3(50.0, 0.0, 0.6), 90.0, Vector3(2.5, 2.4, 2.5), root)
	_spawn_model("medieval/tower-base.glb", Vector3(50.0, 0.0, -4.4), 0.0, Vector3(2.4, 2.2, 2.4), root)
	_spawn_model("medieval/tower.glb", Vector3(50.0, 2.2, -4.4), 0.0, Vector3(2.4, 2.2, 2.4), root)
	_spawn_model("medieval/tower-top.glb", Vector3(50.0, 4.4, -4.4), 0.0, Vector3(2.4, 2.2, 2.4), root)

	_spawn_model("village/Prop_Wagon.gltf", Vector3(11.4, 0.0, -2.5), -22.0, Vector3(1.15, 1.15, 1.15), root)
	_spawn_model("village/Prop_Wagon.gltf", Vector3(36.8, 0.0, -2.4), -18.0, Vector3(1.15, 1.15, 1.15), root)
	_spawn_model("medieval/barrels.glb", Vector3(28.6, 0.0, -2.8), 18.0, Vector3(1.45, 1.45, 1.45), root)
	_spawn_model("medieval/detail-crate-ropes.glb", Vector3(27.4, 0.0, -2.0), -15.0, Vector3(1.45, 1.45, 1.45), root)
	_spawn_model("medieval/barrels.glb", Vector3(41.0, 0.0, 2.6), -14.0, Vector3(1.4, 1.4, 1.4), root)

func _build_south_canal_bridges_and_lakeside_park() -> void:
	var root: Node3D = Node3D.new()
	root.name = "SouthCanalAndPark"
	add_child(root)

	# Shimmering South Starberry Canal (Z from 11.4 to 16.2, spanning X = -54 to +54)
	var canal: MeshInstance3D = MeshInstance3D.new()
	var cm: PlaneMesh = PlaneMesh.new()
	cm.size = Vector2(110.0, 5.0)
	_canal_mat = StandardMaterial3D.new()
	_canal_mat.albedo_color = Color(0.18, 0.42, 0.56, 0.90)
	_canal_mat.roughness = 0.16
	_canal_mat.metallic = 0.25
	_canal_mat.emission_enabled = true
	_canal_mat.emission = Color(0.12, 0.28, 0.38, 1.0)
	_canal_mat.emission_energy_multiplier = 0.35
	cm.material = _canal_mat
	canal.mesh = cm
	canal.position = Vector3(0.0, 0.04, 13.8)
	canal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(canal)

	# Stone canal embankments (North bank Z=11.1, South bank Z=16.5)
	var bank_mat: StandardMaterial3D = StandardMaterial3D.new()
	bank_mat.albedo_color = Color(0.42, 0.38, 0.36, 1.0)
	bank_mat.roughness = 0.88
	for bz: float in [11.15, 16.45]:
		var bank: MeshInstance3D = MeshInstance3D.new()
		var bbm: BoxMesh = BoxMesh.new()
		bbm.size = Vector3(96.0, 0.34, 0.55)
		bbm.material = bank_mat
		bank.mesh = bbm
		bank.position = Vector3(0.0, 0.17, bz)
		root.add_child(bank)

	# 3 Arched Wooden Footbridges crossing the Canal at X = -18, 0, +18
	var wood_mat: StandardMaterial3D = StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.44, 0.30, 0.18, 1.0)
	wood_mat.roughness = 0.86
	for bx: float in [-18.0, 0.0, 18.0]:
		for seg: int in range(7):
			var t: float = (float(seg) + 0.5) / 7.0
			var plank_y: float = 0.08 + sin(t * PI) * 0.48
			var plank_z: float = 11.2 + t * 5.2
			var pl: MeshInstance3D = MeshInstance3D.new()
			var pbm: BoxMesh = BoxMesh.new()
			pbm.size = Vector3(3.6, 0.16, 0.78)
			pbm.material = wood_mat
			pl.mesh = pbm
			pl.position = Vector3(bx, plank_y, plank_z)
			root.add_child(pl)
		# Bridge side lantern posts
		_add_warm_lamp(Vector3(bx - 1.9, 0.0, 11.0), root, 1.9, 9.0)
		_add_warm_lamp(Vector3(bx + 1.9, 0.0, 16.6), root, 1.9, 9.0)

	# Wooden Fishing Pier jutting out over the South Canal at X = -8.5
	var pier: MeshInstance3D = MeshInstance3D.new()
	var pier_bm: BoxMesh = BoxMesh.new()
	pier_bm.size = Vector3(3.2, 0.16, 2.8)
	pier_bm.material = wood_mat
	pier.mesh = pier_bm
	pier.position = Vector3(-8.5, 0.24, 15.6)
	root.add_child(pier)

	# South Lakeside Cottages & Warehouses (facing North toward the canal!)
	_build_detailed_house(Vector3(-34.0, 0.0, 24.4), 174.0, true, false, root)
	_build_detailed_house(Vector3(-12.5, 0.0, 24.8), 180.0, false, false, root)
	_build_detailed_house(Vector3(26.5, 0.0, 24.6), -174.0, true, false, root)

	# Warm Campfires (Maple Promenade & Lakeside Garden)
	for fire_p: Vector3 in [Vector3(-1.2, 0.0, 9.4), Vector3(12.0, 0.0, 19.6)]:
		var fire_core: MeshInstance3D = MeshInstance3D.new()
		var fm: BoxMesh = BoxMesh.new()
		fm.size = Vector3(0.36, 0.32, 0.36)
		fm.material = _mat_lantern_glass
		fire_core.mesh = fm
		fire_core.position = fire_p + Vector3(0.0, 0.22, 0.0)
		fire_core.rotation_degrees.y = 35.0
		root.add_child(fire_core)

		var camp_light: OmniLight3D = OmniLight3D.new()
		camp_light.position = fire_p + Vector3(0.0, 0.9, 0.0)
		camp_light.light_color = Color(1.0, 0.60, 0.24, 1.0)
		camp_light.light_energy = 2.8
		camp_light.omni_range = 10.5
		root.add_child(camp_light)
		_flicker_lights.append(camp_light)

	# Lush Maple & Birch Groves along the South Lakeside Park
	var foliage: Array = [
		["nature/MapleTree_1.glb", Vector3(-28.0, 0.0, 23.2), 20.0, Vector3(1.6, 1.7, 1.6)],
		["nature/MapleTree_2.glb", Vector3(-19.5, 0.0, 23.4), -35.0, Vector3(1.5, 1.6, 1.5)],
		["nature/BirchTree_2.glb", Vector3(-3.5, 0.0, 23.4), 45.0, Vector3(1.5, 1.65, 1.5)],
		["nature/MapleTree_4.glb", Vector3(6.8, 0.0, 23.6), -15.0, Vector3(1.65, 1.75, 1.65)],
		["nature/MapleTree_1.glb", Vector3(18.5, 0.0, 23.5), 30.0, Vector3(1.55, 1.65, 1.55)],
		["nature/BirchTree_2.glb", Vector3(34.5, 0.0, 23.0), -25.0, Vector3(1.55, 1.7, 1.55)],
		["nature/Bush_Large_Flowers.glb", Vector3(-24.2, 0.05, 18.2), 15.0, Vector3(1.35, 1.35, 1.35)],
		["nature/Bush_Flowers.glb", Vector3(-22.4, 0.05, 20.4), 70.0, Vector3(1.25, 1.25, 1.25)],
		["nature/Flower_1_Clump.glb", Vector3(-23.2, 0.05, 19.2), 0.0, Vector3(1.6, 1.6, 1.6)],
		["nature/Bush_Large.glb", Vector3(16.8, 0.05, 21.8), 40.0, Vector3(1.35, 1.35, 1.35)],
		["nature/Bush_Large_Flowers.glb", Vector3(4.5, 0.05, 21.6), -20.0, Vector3(1.25, 1.25, 1.25)],
	]
	for item: Array in foliage:
		_spawn_model(str(item[0]), item[1] as Vector3, float(item[2]), item[3] as Vector3, root)

func _build_street_lanterns_and_perimeter_cliffs() -> void:
	var root: Node3D = Node3D.new()
	root.name = "LanternsAndPerimeter"
	add_child(root)

	var lamp_positions: Array[Vector3] = [
		Vector3(-38.0, 0.0, -1.6),
		Vector3(-26.0, 0.0, -1.6),
		Vector3(-18.0, 0.0, -1.6),
		Vector3(-10.5, 0.0, -1.6),
		Vector3(10.5, 0.0, -1.6),
		Vector3(18.5, 0.0, -1.6),
		Vector3(26.5, 0.0, -1.6),
		Vector3(38.0, 0.0, -1.6),
		Vector3(-14.0, 0.0, 6.2),
		Vector3(14.0, 0.0, 6.2),
	]
	for p: Vector3 in lamp_positions:
		_add_warm_lamp(p, root, 2.3, 11.0)

	var horizon: Array = [
		["nature/Rock_3.glb", Vector3(-52.0, 0.4, -14.5), 25.0, Vector3(6.8, 6.4, 5.4)],
		["nature/Rock_1.glb", Vector3(-22.0, 0.8, -18.5), 65.0, Vector3(7.2, 6.8, 5.8)],
		["nature/Rock_2.glb", Vector3(22.0, 0.8, -18.5), -40.0, Vector3(7.2, 6.8, 5.8)],
		["nature/Rock_4.glb", Vector3(52.0, 0.4, -14.5), 110.0, Vector3(6.8, 6.4, 5.4)],
		["nature/PineTree_2.glb", Vector3(-40.0, 1.2, -15.5), 35.0, Vector3(2.2, 2.4, 2.2)],
		["nature/PineTree_3.glb", Vector3(-8.0, 1.8, -17.5), 80.0, Vector3(2.2, 2.4, 2.2)],
		["nature/PineTree_4.glb", Vector3(10.5, 1.8, -17.5), -25.0, Vector3(2.2, 2.4, 2.2)],
		["nature/PineTree_1.glb", Vector3(40.5, 1.2, -15.5), 55.0, Vector3(2.2, 2.4, 2.2)],
	]
	for item: Array in horizon:
		_spawn_model(str(item[0]), item[1] as Vector3, float(item[2]), item[3] as Vector3, root)
