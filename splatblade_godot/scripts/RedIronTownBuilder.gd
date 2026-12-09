extends Node3D
class_name RedIronTownBuilder

# Builds Act I: Grand 6-District Multi-Elevation Red Iron Town (~96m x 40m walkable hub)
# Route A HD-2D PBR Overhaul:
#   - Weathered damp cobblestone & stone masonry PBR (albedo + normal + roughness) — zero flat untextured BoxMesh slabs
#   - Animated reflective canal water using hd2d_water.gdshader + PBR stone quay embankments + timber arched bridges with railings
#   - Carved PBR stone staircases & balustrades up to North Guild Terrace
#   - Balanced Great Furnace masonry hearth & proportional chimney (no oversized leaning chimney blocking the camera)

var _scene_cache: Dictionary = {}
var _flicker_lights: Array[OmniLight3D] = []
var _molten_mat: StandardMaterial3D
var _canal_shader_mat: ShaderMaterial
var _time: float = 0.0

var _mat_window_warm: StandardMaterial3D
var _mat_window_dim: StandardMaterial3D
var _mat_interior_dark: StandardMaterial3D
var _mat_iron_dark: StandardMaterial3D
var _mat_lantern_glass: StandardMaterial3D
var _mat_stone_wall: StandardMaterial3D
var _mat_stone_step: StandardMaterial3D
var _mat_wood_plank: StandardMaterial3D
var _mat_wood_dark: StandardMaterial3D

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
	if z <= -8.4:
		return 1.85
	if (absf(x - 4.2) <= 1.85 or absf(x + 12.2) <= 1.85) and z < -4.3 and z > -8.4:
		var t: float = clampf((-4.3 - z) / 4.1, 0.0, 1.0)
		return t * 1.85
	if z > 11.2 and z < 16.4:
		var bt: float = (z - 11.2) / 5.2
		return sin(bt * PI) * 0.48
	return 0.0

static func is_walkable(pos: Vector3) -> bool:
	var x: float = pos.x
	var z: float = pos.z

	for obs: Array in STATIC_OBSTACLES:
		var ox: float = float(obs[0])
		var oz: float = float(obs[1])
		var rad: float = float(obs[2])
		var dx: float = x - ox
		var dz: float = z - oz
		if dx * dx + dz * dz < rad * rad:
			return false

	if x >= -46.5 and x <= 46.5 and z >= -3.55 and z <= 4.35:
		return true
	if x >= -5.2 and x <= 6.2 and z >= -4.45 and z <= 4.35:
		return true
	if absf(x - 4.2) <= 1.55 and z >= -9.0 and z <= -3.5:
		return true
	if absf(x + 12.2) <= 1.55 and z >= -9.0 and z <= -3.5:
		return true
	if x >= -24.0 and x <= 24.0 and z >= -10.4 and z <= -8.3:
		return true
	if x >= 0.6 and x <= 3.0 and z >= -10.9 and z <= -8.3:
		return true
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
	for cx: float in [-32.0, -16.0, 0.0, 16.0, 32.0]:
		if absf(x - cx) <= 2.4 and z >= 4.0 and z <= 10.6:
			return true
	if x >= -38.0 and x <= 38.0 and z >= 7.3 and z <= 10.6:
		return true
	for bx: float in [-18.0, 0.0, 18.0]:
		if absf(x - bx) <= 2.0 and z >= 10.4 and z <= 17.2:
			return true
	if x >= -35.0 and x <= 35.0 and z >= 16.8 and z <= 22.4:
		return true
	if x >= -10.2 and x <= -6.8 and z >= 14.8 and z <= 17.2:
		return true
	return false

func _make_pbr_mat(base_name: String, tint: Color, uv_scale: Vector3, rough_val: float = 0.80, triplanar: bool = true) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough_val
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_triplanar = triplanar
	m.uv1_scale = uv_scale
	var alb: String = "res://assets/textures/" + base_name + "_albedo.png"
	var nrm: String = "res://assets/textures/" + base_name + "_normal.png"
	var rgh: String = "res://assets/textures/" + base_name + "_roughness.png"
	if ResourceLoader.exists(alb):
		m.albedo_texture = load(alb) as Texture2D
	if ResourceLoader.exists(nrm):
		m.normal_enabled = true
		m.normal_texture = load(nrm) as Texture2D
		m.normal_scale = 1.15
	if ResourceLoader.exists(rgh):
		m.roughness_texture = load(rgh) as Texture2D
	return m

func _ready() -> void:
	_mat_window_warm = StandardMaterial3D.new()
	_mat_window_warm.albedo_color = Color(0.95, 0.72, 0.34, 1.0)
	_mat_window_warm.roughness = 0.72
	_mat_window_warm.emission_enabled = true
	_mat_window_warm.emission = Color(1.0, 0.68, 0.26, 1.0)
	_mat_window_warm.emission_energy_multiplier = 1.35

	_mat_window_dim = StandardMaterial3D.new()
	_mat_window_dim.albedo_color = Color(0.24, 0.22, 0.22, 1.0)
	_mat_window_dim.roughness = 0.85
	_mat_window_dim.emission_enabled = true
	_mat_window_dim.emission = Color(0.38, 0.28, 0.16, 1.0)
	_mat_window_dim.emission_energy_multiplier = 0.32

	_mat_interior_dark = StandardMaterial3D.new()
	_mat_interior_dark.albedo_color = Color(0.09, 0.08, 0.08, 1.0)
	_mat_interior_dark.roughness = 0.96

	_mat_iron_dark = StandardMaterial3D.new()
	_mat_iron_dark.albedo_color = Color(0.14, 0.15, 0.19, 1.0)
	_mat_iron_dark.metallic = 0.80
	_mat_iron_dark.roughness = 0.36

	_mat_lantern_glass = StandardMaterial3D.new()
	_mat_lantern_glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_lantern_glass.albedo_color = Color(1.0, 0.86, 0.48, 1.0)
	_mat_lantern_glass.emission_enabled = true
	_mat_lantern_glass.emission = Color(1.0, 0.74, 0.30, 1.0)
	_mat_lantern_glass.emission_energy_multiplier = 2.0

	# Shared Route A PBR Materials (weathered slate stone + aged oak timber)
	_mat_stone_wall = _make_pbr_mat("stone_wall", Color(0.56, 0.54, 0.56, 1.0), Vector3(0.55, 0.55, 0.55), 0.78, true)
	_mat_stone_step = _make_pbr_mat("stone_cobble", Color(0.62, 0.59, 0.58, 1.0), Vector3(0.65, 0.65, 0.65), 0.72, true)
	_mat_wood_plank = _make_pbr_mat("wood_plank", Color(0.64, 0.52, 0.42, 1.0), Vector3(0.60, 0.60, 0.60), 0.76, true)
	_mat_wood_dark = _make_pbr_mat("wood_plank", Color(0.46, 0.36, 0.28, 1.0), Vector3(0.65, 0.65, 0.65), 0.82, true)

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
			var base_e: float = 4.4 if i == 0 else 2.2
			l.light_energy = base_e + sin(_time * 6.4 + float(i) * 1.7) * 0.32
	if _molten_mat != null:
		_molten_mat.emission_energy_multiplier = 2.5 + sin(_time * 3.8) * 0.48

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
					# Subtle cool-slate toning so village terracotta roofs & brick don't clip into neon orange under dusk sun
					dup.albedo_color = dup.albedo_color * Color(0.86, 0.85, 0.88, 1.0)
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
		step_bm.size = Vector3(1.50, 0.14, 0.68)
		step_bm.material = _mat_stone_step
		step.mesh = step_bm
		step.position = Vector3(0.0, 0.07, 1.52)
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
		dl.light_color = Color(1.0, 0.76, 0.38, 1.0)
		dl.light_energy = 2.3
		dl.omni_range = 7.4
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
	_spawn_model("village/Prop_Chimney2.gltf", Vector3(-1.5, roof_y + 0.45, -0.4), 0.0, Vector3(0.95, 1.05, 0.95), h)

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

	var counter: MeshInstance3D = MeshInstance3D.new()
	var cbm: BoxMesh = BoxMesh.new()
	cbm.size = Vector3(2.1, 0.78, 0.88)
	cbm.material = _mat_wood_plank
	counter.mesh = cbm
	counter.position = Vector3(0.0, 0.39, 0.0)
	st.add_child(counter)

	for px: float in [-0.98, 0.98]:
		for pz: float in [-0.38, 0.38]:
			var post: MeshInstance3D = MeshInstance3D.new()
			var pbm: BoxMesh = BoxMesh.new()
			pbm.size = Vector3(0.10, 2.05, 0.10)
			pbm.material = _mat_wood_dark
			post.mesh = pbm
			post.position = Vector3(px, 1.02, pz)
			st.add_child(post)

	var cream_mat: StandardMaterial3D = StandardMaterial3D.new()
	cream_mat.albedo_color = Color(0.82, 0.78, 0.70, 1.0)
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

	for px: float in [-0.72, 0.72]:
		var post: MeshInstance3D = MeshInstance3D.new()
		var pm: BoxMesh = BoxMesh.new()
		pm.size = Vector3(0.12, 1.75, 0.12)
		pm.material = _mat_wood_dark
		post.mesh = pm
		post.position = Vector3(px, 0.88, 0.0)
		board.add_child(post)

	var backing: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(1.52, 0.96, 0.08)
	bm.material = _mat_wood_plank
	backing.mesh = bm
	backing.position = Vector3(0.0, 1.18, 0.0)
	board.add_child(backing)

	var cap: MeshInstance3D = MeshInstance3D.new()
	var cm: BoxMesh = BoxMesh.new()
	cm.size = Vector3(1.74, 0.10, 0.38)
	cm.material = _mat_iron_dark
	cap.mesh = cm
	cap.position = Vector3(0.0, 1.72, 0.04)
	cap.rotation_degrees.x = 12.0
	board.add_child(cap)

	var paper_mat: StandardMaterial3D = StandardMaterial3D.new()
	paper_mat.albedo_color = Color(0.90, 0.84, 0.68, 1.0)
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

	var steel_mat: StandardMaterial3D = StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.74, 0.78, 0.84, 1.0)
	steel_mat.metallic = 0.84
	steel_mat.roughness = 0.28

	for px: float in [-0.55, 0.55]:
		var side: MeshInstance3D = MeshInstance3D.new()
		var sm: BoxMesh = BoxMesh.new()
		sm.size = Vector3(0.09, 1.1, 0.38)
		sm.material = _mat_wood_dark
		side.mesh = sm
		side.position = Vector3(px, 0.55, 0.0)
		rack.add_child(side)

	var bar: MeshInstance3D = MeshInstance3D.new()
	var bbm: BoxMesh = BoxMesh.new()
	bbm.size = Vector3(1.2, 0.08, 0.08)
	bbm.material = _mat_wood_plank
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

func _add_warm_lamp(pos: Vector3, parent: Node3D, energy: float = 2.2, rng: float = 10.5) -> void:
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
	ol.light_color = Color(1.0, 0.72, 0.34, 1.0)
	ol.light_energy = energy
	ol.omni_range = rng
	parent.add_child(ol)
	_flicker_lights.append(ol)

func _build_sprawling_ground_and_roads() -> void:
	var root: Node3D = Node3D.new()
	root.name = "TownGround"
	add_child(root)

	# Route A damp weathered slate cobblestone plaza (cool twilight base so warm lantern pools pop!)
	var floor_mi: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(124.0, 64.0)
	var mat: StandardMaterial3D = _make_pbr_mat("stone_cobble", Color(0.56, 0.55, 0.56, 1.0), Vector3(52.0, 28.0, 1.0), 0.62, false)
	pm.material = mat
	floor_mi.mesh = pm
	floor_mi.position = Vector3(0.0, 0.0, 6.0)
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(floor_mi)

	# South Starberry Lakeside Mossy Grasslands (Z from +15.8 to +30.0)
	var garden_mi: MeshInstance3D = MeshInstance3D.new()
	var gm: PlaneMesh = PlaneMesh.new()
	gm.size = Vector2(110.0, 16.0)
	var gmat: StandardMaterial3D = _make_pbr_mat("grass_moss", Color(0.58, 0.68, 0.48, 1.0), Vector3(42.0, 6.5, 1.0), 0.88, false)
	gm.material = gmat
	garden_mi.mesh = gm
	garden_mi.position = Vector3(0.0, 0.015, 22.8)
	garden_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(garden_mi)

	# Weathered stone brick walkways (replacing neon-orange Floor_RedBrick.gltf with cooler Floor_UnevenBrick / Floor_Brick)
	for ix: int in range(-23, 24):
		_spawn_model("village/Floor_UnevenBrick.gltf", Vector3(float(ix) * 2.0, 0.024, 0.6), 0.0, Vector3(1.0, 1.0, 1.0), root)
	for cx: float in [-32.0, -16.0, 0.0, 16.0, 32.0]:
		for iz: int in range(1, 5):
			_spawn_model("village/Floor_Brick.gltf", Vector3(cx, 0.024, 0.6 + float(iz) * 2.0), 0.0, Vector3(1.0, 1.0, 1.0), root)
	for ix: int in range(-19, 20):
		_spawn_model("village/Floor_Brick.gltf", Vector3(float(ix) * 2.0, 0.026, 8.8), 0.0, Vector3(1.0, 1.0, 1.0), root)
	for ix: int in range(-17, 18):
		_spawn_model("village/Floor_UnevenBrick.gltf", Vector3(float(ix) * 2.0, 0.026, 18.8), 0.0, Vector3(1.0, 1.0, 1.0), root)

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

	# Proportional stone forge tower & straight twin chimneys (removed oversized leaning Prop_Chimney.gltf)
	_spawn_model("medieval/tower-base.glb", Vector3(0.0, 0.0, 0.0), 0.0, Vector3(2.5, 1.85, 2.2), root)
	_spawn_model("village/Prop_Chimney2.gltf", Vector3(-0.35, 1.78, -0.15), 0.0, Vector3(1.18, 1.42, 1.18), root)
	_spawn_model("village/Prop_Chimney2.gltf", Vector3(0.85, 1.65, -0.25), 90.0, Vector3(0.95, 1.18, 0.95), root)

	# Textured PBR stone masonry plinth, lintel & hearth pillars
	var plinth: MeshInstance3D = MeshInstance3D.new()
	var pl_bm: BoxMesh = BoxMesh.new()
	pl_bm.size = Vector3(3.4, 0.24, 2.8)
	pl_bm.material = _mat_stone_wall
	plinth.mesh = pl_bm
	plinth.position = Vector3(0.0, 0.12, 0.65)
	root.add_child(plinth)

	var lintel: MeshInstance3D = MeshInstance3D.new()
	var lin_bm: BoxMesh = BoxMesh.new()
	lin_bm.size = Vector3(2.25, 0.30, 0.46)
	lin_bm.material = _mat_stone_wall
	lintel.mesh = lin_bm
	lintel.position = Vector3(0.0, 1.52, 1.22)
	root.add_child(lintel)

	for sx: float in [-0.96, 0.96]:
		var pil: MeshInstance3D = MeshInstance3D.new()
		var pil_bm: BoxMesh = BoxMesh.new()
		pil_bm.size = Vector3(0.28, 1.38, 0.44)
		pil_bm.material = _mat_stone_wall
		pil.mesh = pil_bm
		pil.position = Vector3(sx, 0.80, 1.22)
		root.add_child(pil)

	_molten_mat = StandardMaterial3D.new()
	_molten_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_molten_mat.albedo_color = Color(1.0, 0.48, 0.12, 1.0)
	_molten_mat.emission_enabled = true
	_molten_mat.emission = Color(1.0, 0.54, 0.14, 1.0)
	_molten_mat.emission_energy_multiplier = 2.5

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
	st_cm.material = _mat_wood_dark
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
	tr_bm.material = _mat_stone_wall
	trough.mesh = tr_bm
	trough.position = Vector3(-2.3, 0.28, 1.1)
	root.add_child(trough)

	var water: MeshInstance3D = MeshInstance3D.new()
	var wa_bm: BoxMesh = BoxMesh.new()
	wa_bm.size = Vector3(0.86, 0.06, 0.54)
	var water_mat: StandardMaterial3D = StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.22, 0.46, 0.58, 0.92)
	water_mat.roughness = 0.14
	water_mat.metallic = 0.28
	wa_bm.material = water_mat
	water.mesh = wa_bm
	water.position = Vector3(-2.3, 0.54, 1.1)
	root.add_child(water)

	var forge_light: OmniLight3D = OmniLight3D.new()
	forge_light.position = Vector3(0.0, 1.8, 2.2)
	forge_light.light_color = Color(1.0, 0.58, 0.26, 1.0)
	forge_light.light_energy = 4.4
	forge_light.omni_range = 15.0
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
	smoke.position = Vector3(-0.35, 3.65, -0.15)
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
		if absf(px - 4.2) > 1.8 and absf(px + 12.2) > 1.8:
			_spawn_model("medieval/wall-fortified.glb", Vector3(px, 0.0, -8.2), 0.0, Vector3(2.0, 1.9, 1.8), root)
		_spawn_model("village/Floor_Brick.gltf", Vector3(px, 1.85, -9.8), 0.0, Vector3(1.1, 1.0, 2.2), root)

	# Two carved PBR stone staircases with stepped masonry balustrades & base pillars
	for stair_x: float in [4.2, -12.2]:
		for si: int in range(8):
			var sy: float = 0.12 + float(si) * 0.23
			var sz: float = -4.6 - float(si) * 0.50
			var st: MeshInstance3D = MeshInstance3D.new()
			var sbm: BoxMesh = BoxMesh.new()
			sbm.size = Vector3(2.9, 0.25, 0.56)
			sbm.material = _mat_stone_step
			st.mesh = sbm
			st.position = Vector3(stair_x, sy, sz)
			root.add_child(st)

			# Stepped carved stone side cheek-walls (balustrades)
			for side_sign: float in [-1.52, 1.52]:
				var bal: MeshInstance3D = MeshInstance3D.new()
				var bbm: BoxMesh = BoxMesh.new()
				bbm.size = Vector3(0.26, sy + 0.42, 0.58)
				bbm.material = _mat_stone_wall
				bal.mesh = bbm
				bal.position = Vector3(stair_x + side_sign, (sy + 0.42) * 0.5, sz)
				root.add_child(bal)

		# Decorative stone newel posts at the foot of each staircase
		for side_sign: float in [-1.52, 1.52]:
			_spawn_model("medieval/column-wood.glb", Vector3(stair_x + side_sign, 0.0, -4.25), 0.0, Vector3(1.15, 0.92, 1.15), root)

	# Centerpiece 2-Story Guild Hall + 4 Stacked Hillside Houses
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

	_build_detailed_house(Vector3(-15.5, 0.0, -5.8), 8.0, true, true, root, true)
	_build_detailed_house(Vector3(-24.2, 0.0, -6.0), 10.0, false, true, root, true)
	_build_detailed_house(Vector3(-33.0, 0.0, -6.0), 8.0, true, true, root, false)
	_build_detailed_house(Vector3(-42.0, 0.0, -5.8), 16.0, false, false, root, false)

	_add_market_stall(Vector3(-22.0, 0.0, -3.4), 10.0, Color(0.64, 0.24, 0.22, 1.0), root)
	_add_market_stall(Vector3(-11.6, 0.0, -3.4), -6.0, Color(0.22, 0.36, 0.56, 1.0), root)
	_add_market_stall(Vector3(-32.5, 0.0, -3.4), 6.0, Color(0.72, 0.48, 0.22, 1.0), root)
	_add_weapon_rack(Vector3(-17.8, 0.0, -3.4), 12.0, root)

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

	_build_detailed_house(Vector3(15.4, 0.0, -5.8), -8.0, false, true, root, true)
	_build_detailed_house(Vector3(24.6, 0.0, -6.0), -10.0, true, true, root, true)
	_build_detailed_house(Vector3(33.5, 0.0, -6.0), -8.0, false, true, root, false)
	_build_detailed_house(Vector3(42.2, 0.0, -5.8), -16.0, true, false, root, false)
	_add_market_stall(Vector3(33.0, 0.0, -3.4), -8.0, Color(0.24, 0.46, 0.36, 1.0), root)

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

	# Animated reflective HD-2D Starberry Canal using hd2d_water.gdshader
	var canal: MeshInstance3D = MeshInstance3D.new()
	var cm: PlaneMesh = PlaneMesh.new()
	cm.size = Vector2(110.0, 5.2)
	cm.subdivide_width = 48
	cm.subdivide_depth = 8
	if ResourceLoader.exists("res://shaders/hd2d_water.gdshader"):
		_canal_shader_mat = ShaderMaterial.new()
		_canal_shader_mat.shader = load("res://shaders/hd2d_water.gdshader") as Shader
		_canal_shader_mat.set_shader_parameter("shallow_color", Vector3(0.18, 0.36, 0.48))
		_canal_shader_mat.set_shader_parameter("deep_color", Vector3(0.06, 0.14, 0.25))
		_canal_shader_mat.set_shader_parameter("sunset_glint_color", Vector3(1.0, 0.76, 0.42))
		_canal_shader_mat.set_shader_parameter("wave_speed", 0.55)
		_canal_shader_mat.set_shader_parameter("wave_scale", 7.5)
		_canal_shader_mat.set_shader_parameter("pixel_snap", 220.0)
		cm.material = _canal_shader_mat
	else:
		var fallback_mat: StandardMaterial3D = StandardMaterial3D.new()
		fallback_mat.albedo_color = Color(0.14, 0.34, 0.48, 0.92)
		fallback_mat.roughness = 0.16
		cm.material = fallback_mat
	canal.mesh = cm
	canal.position = Vector3(0.0, 0.04, 13.8)
	canal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(canal)

	# PBR Carved Stone Canal Embankments + Stone Quay Coping Cap
	for bz: float in [11.12, 16.48]:
		var bank: MeshInstance3D = MeshInstance3D.new()
		var bbm: BoxMesh = BoxMesh.new()
		bbm.size = Vector3(96.0, 0.42, 0.62)
		bbm.material = _mat_stone_wall
		bank.mesh = bbm
		bank.position = Vector3(0.0, 0.18, bz)
		root.add_child(bank)

		var coping: MeshInstance3D = MeshInstance3D.new()
		var cbm: BoxMesh = BoxMesh.new()
		cbm.size = Vector3(96.0, 0.10, 0.72)
		cbm.material = _mat_stone_step
		coping.mesh = cbm
		coping.position = Vector3(0.0, 0.41, bz)
		root.add_child(coping)

	# 3 Arched PBR Timber Footbridges with Wooden Railings & Corner Posts at X = -18, 0, +18
	for bx: float in [-18.0, 0.0, 18.0]:
		for seg: int in range(7):
			var t: float = (float(seg) + 0.5) / 7.0
			var plank_y: float = 0.10 + sin(t * PI) * 0.48
			var plank_z: float = 11.2 + t * 5.2
			var pl: MeshInstance3D = MeshInstance3D.new()
			var pbm: BoxMesh = BoxMesh.new()
			pbm.size = Vector3(3.6, 0.16, 0.76)
			pbm.material = _mat_wood_plank
			pl.mesh = pbm
			pl.position = Vector3(bx, plank_y, plank_z)
			root.add_child(pl)

			# Side timber stringer beams & handrail pickets
			for sx: float in [-1.76, 1.76]:
				var curb: MeshInstance3D = MeshInstance3D.new()
				var curb_m: BoxMesh = BoxMesh.new()
				curb_m.size = Vector3(0.14, 0.18, 0.80)
				curb_m.material = _mat_wood_dark
				curb.mesh = curb_m
				curb.position = Vector3(bx + sx, plank_y + 0.14, plank_z)
				root.add_child(curb)

				if seg == 0 or seg == 3 or seg == 6:
					var post: MeshInstance3D = MeshInstance3D.new()
					var post_m: BoxMesh = BoxMesh.new()
					post_m.size = Vector3(0.14, 0.82, 0.14)
					post_m.material = _mat_wood_dark
					post.mesh = post_m
					post.position = Vector3(bx + sx, plank_y + 0.44, plank_z)
					root.add_child(post)

				var rail: MeshInstance3D = MeshInstance3D.new()
				var rail_m: BoxMesh = BoxMesh.new()
				rail_m.size = Vector3(0.10, 0.10, 0.80)
				rail_m.material = _mat_wood_plank
				rail.mesh = rail_m
				rail.position = Vector3(bx + sx, plank_y + 0.82, plank_z)
				root.add_child(rail)

		# Bridge side lantern posts
		_add_warm_lamp(Vector3(bx - 1.9, 0.0, 11.0), root, 1.9, 9.0)
		_add_warm_lamp(Vector3(bx + 1.9, 0.0, 16.6), root, 1.9, 9.0)

	# PBR Wooden Fishing Pier with pilings jutting out over the South Canal at X = -8.5
	var pier: MeshInstance3D = MeshInstance3D.new()
	var pier_bm: BoxMesh = BoxMesh.new()
	pier_bm.size = Vector3(3.2, 0.18, 2.8)
	pier_bm.material = _mat_wood_plank
	pier.mesh = pier_bm
	pier.position = Vector3(-8.5, 0.26, 15.6)
	root.add_child(pier)
	for px: float in [-9.95, -7.05]:
		for pz: float in [14.35, 16.40]:
			var piling: MeshInstance3D = MeshInstance3D.new()
			var pil_cm: CylinderMesh = CylinderMesh.new()
			pil_cm.top_radius = 0.12
			pil_cm.bottom_radius = 0.14
			pil_cm.height = 0.90
			pil_cm.material = _mat_wood_dark
			piling.mesh = pil_cm
			piling.position = Vector3(px, 0.30, pz)
			root.add_child(piling)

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
		camp_light.light_color = Color(1.0, 0.64, 0.28, 1.0)
		camp_light.light_energy = 2.5
		camp_light.omni_range = 10.0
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
		_add_warm_lamp(p, root, 2.2, 10.5)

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
