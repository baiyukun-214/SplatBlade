extends Node3D
class_name FrostlakeVillageBuilder

# Act II Chapter 2: Frostlake Ferry Village (霜冻之湖渡口) — Route A HD-2D PBR Overhaul
# - Real multi-part snow-dusted timber & plaster Nordic cottages with warm glowing windows
# - Stacked ancient stone observatory watchtower across the frozen bay
# - Real PineTree_1..5 & BirchTree glb forests (fixing broken Pine_1..3 & house-type01/02 paths)
# - Animated aurora-glint glacial lake using hd2d_water.gdshader + PBR timber boardwalks & pilings

var _scene_cache: Dictionary = {}
var _aurora_lights: Array[OmniLight3D] = []
var _flicker_lights: Array[OmniLight3D] = []
var _time: float = 0.0

var _mat_snow_cobble: StandardMaterial3D
var _mat_stone_wall: StandardMaterial3D
var _mat_wood_plank: StandardMaterial3D
var _mat_wood_dark: StandardMaterial3D
var _mat_window_warm: StandardMaterial3D
var _mat_interior_dark: StandardMaterial3D
var _mat_iron_dark: StandardMaterial3D
var _mat_lantern_glass: StandardMaterial3D

static func is_walkable(pos: Vector3) -> bool:
	var x: float = pos.x
	var z: float = pos.z
	# 1. Main East-West Timber-Stone Snow Promenade
	if x >= -15.4 and x <= 14.2 and z >= -0.35 and z <= 3.65:
		return true
	# 2. Watchtower Clearing Alcove (Luna)
	if x >= 1.5 and x <= 8.4 and z >= -3.4 and z <= 0.4:
		return true
	# 3. East Ferry Pier Timber Causeway (Torin + Ice-Field Departure + Supply Chest)
	if x >= 9.3 and x <= 13.7 and z >= -8.4 and z <= 0.6:
		return true
	return false

func _make_pbr_mat(base_name: String, tint: Color, uv_scale: Vector3, rough_val: float = 0.78, triplanar: bool = true) -> StandardMaterial3D:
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
		m.normal_scale = 1.1
		m.normal_texture = load(nrm) as Texture2D
	if ResourceLoader.exists(rgh):
		m.roughness_texture = load(rgh) as Texture2D
	return m

func _ready() -> void:
	_mat_snow_cobble = _make_pbr_mat("stone_cobble", Color(0.80, 0.88, 0.96, 1.0), Vector3(0.32, 0.32, 0.32), 0.72, true)
	_mat_stone_wall = _make_pbr_mat("stone_wall", Color(0.66, 0.74, 0.86, 1.0), Vector3(0.50, 0.50, 0.50), 0.76, true)
	_mat_wood_plank = _make_pbr_mat("wood_plank", Color(0.56, 0.52, 0.50, 1.0), Vector3(0.60, 0.60, 0.60), 0.80, true)
	_mat_wood_dark = _make_pbr_mat("wood_plank", Color(0.36, 0.32, 0.32, 1.0), Vector3(0.65, 0.65, 0.65), 0.86, true)

	_mat_window_warm = StandardMaterial3D.new()
	_mat_window_warm.albedo_color = Color(1.0, 0.78, 0.40, 1.0)
	_mat_window_warm.roughness = 0.70
	_mat_window_warm.emission_enabled = true
	_mat_window_warm.emission = Color(1.0, 0.70, 0.28, 1.0)
	_mat_window_warm.emission_energy_multiplier = 1.65

	_mat_interior_dark = StandardMaterial3D.new()
	_mat_interior_dark.albedo_color = Color(0.08, 0.09, 0.12, 1.0)
	_mat_interior_dark.roughness = 0.96

	_mat_iron_dark = StandardMaterial3D.new()
	_mat_iron_dark.albedo_color = Color(0.14, 0.16, 0.22, 1.0)
	_mat_iron_dark.metallic = 0.82
	_mat_iron_dark.roughness = 0.36

	_mat_lantern_glass = StandardMaterial3D.new()
	_mat_lantern_glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_lantern_glass.albedo_color = Color(1.0, 0.86, 0.48, 1.0)
	_mat_lantern_glass.emission_enabled = true
	_mat_lantern_glass.emission = Color(1.0, 0.74, 0.30, 1.0)
	_mat_lantern_glass.emission_energy_multiplier = 2.3

	_build_snow_ground_and_frozen_lake()
	_build_structured_boardwalks()
	_build_village_architecture_and_pines()
	_build_aurora_and_campfires()

func _process(delta: float) -> void:
	_time += delta
	for i: int in range(_aurora_lights.size()):
		var l: OmniLight3D = _aurora_lights[i]
		if l != null:
			l.light_energy = 2.3 + sin(_time * 1.7 + float(i) * 2.1) * 0.55
	for i: int in range(_flicker_lights.size()):
		var fl: OmniLight3D = _flicker_lights[i]
		if fl != null:
			fl.light_energy = 2.6 + sin(_time * 6.0 + float(i) * 1.9) * 0.32

func _build_snow_ground_and_frozen_lake() -> void:
	var root: Node3D = Node3D.new()
	root.name = "FrostlakeTerrain"
	add_child(root)

	# Snow-blanketed stone quay terrace with PBR stone masonry retaining edge
	var ground: MeshInstance3D = MeshInstance3D.new()
	var gm: BoxMesh = BoxMesh.new()
	gm.size = Vector3(44.0, 1.4, 15.0)
	gm.material = _mat_snow_cobble
	ground.mesh = gm
	ground.position = Vector3(0.0, -0.7, 1.0)
	root.add_child(ground)

	# Stone quay seawall coping along the lake edge
	var quay: MeshInstance3D = MeshInstance3D.new()
	var qm: BoxMesh = BoxMesh.new()
	qm.size = Vector3(44.2, 0.85, 0.65)
	qm.material = _mat_stone_wall
	quay.mesh = qm
	quay.position = Vector3(0.0, -0.35, -6.4)
	root.add_child(quay)

	# Frozen mirror-ice glacial lake with aurora glint using hd2d_water.gdshader
	var lake: MeshInstance3D = MeshInstance3D.new()
	var lm: PlaneMesh = PlaneMesh.new()
	lm.size = Vector2(110.0, 88.0)
	lm.subdivide_width = 48
	lm.subdivide_depth = 32
	if ResourceLoader.exists("res://shaders/hd2d_water.gdshader"):
		var wmat: ShaderMaterial = ShaderMaterial.new()
		wmat.shader = load("res://shaders/hd2d_water.gdshader") as Shader
		wmat.set_shader_parameter("shallow_color", Vector3(0.26, 0.54, 0.74))
		wmat.set_shader_parameter("deep_color", Vector3(0.06, 0.14, 0.28))
		wmat.set_shader_parameter("sunset_glint_color", Vector3(0.46, 0.94, 0.88))
		wmat.set_shader_parameter("foam_color", Vector3(0.86, 0.96, 1.0))
		wmat.set_shader_parameter("wave_speed", 0.20)
		wmat.set_shader_parameter("wave_scale", 6.5)
		wmat.set_shader_parameter("pixel_snap", 220.0)
		lm.material = wmat
	else:
		var ice_mat: StandardMaterial3D = StandardMaterial3D.new()
		ice_mat.albedo_color = Color(0.32, 0.64, 0.86, 0.94)
		ice_mat.roughness = 0.14
		ice_mat.metallic = 0.35
		lm.material = ice_mat
	lake.mesh = lm
	lake.position = Vector3(0.0, -0.32, -12.0)
	lake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lake)

	# Drifting snow-capped ice floes on the lake for Route A depth
	var floe_defs: Array = [
		[Vector3(-12.5, -0.24, -12.8), Vector3(4.6, 0.24, 3.2), 14.0],
		[Vector3(-2.8, -0.24, -15.2), Vector3(5.4, 0.26, 3.6), -18.0],
		[Vector3(16.8, -0.24, -13.6), Vector3(4.2, 0.24, 3.0), 22.0],
		[Vector3(5.6, -0.24, -17.5), Vector3(6.2, 0.28, 3.8), -8.0],
	]
	for fd: Array in floe_defs:
		var floe: MeshInstance3D = MeshInstance3D.new()
		var fm: BoxMesh = BoxMesh.new()
		fm.size = fd[1] as Vector3
		fm.material = _mat_snow_cobble
		floe.mesh = fm
		floe.position = fd[0] as Vector3
		floe.rotation_degrees.y = float(fd[2])
		root.add_child(floe)

	# Timber ferry pier jutting into the frozen lake (East side) with wooden pilings
	var pier: MeshInstance3D = MeshInstance3D.new()
	var pm: BoxMesh = BoxMesh.new()
	pm.size = Vector3(4.4, 0.24, 8.8)
	pm.material = _mat_wood_plank
	pier.mesh = pm
	pier.position = Vector3(11.5, -0.04, -5.2)
	root.add_child(pier)

	for px: float in [9.45, 13.55]:
		for pz: float in [-1.5, -4.5, -7.5, -9.2]:
			var pil: MeshInstance3D = MeshInstance3D.new()
			var pcm: CylinderMesh = CylinderMesh.new()
			pcm.top_radius = 0.14
			pcm.bottom_radius = 0.16
			pcm.height = 1.15
			pcm.material = _mat_wood_dark
			pil.mesh = pcm
			pil.position = Vector3(px, -0.22, pz)
			root.add_child(pil)

func _build_structured_boardwalks() -> void:
	var root: Node3D = Node3D.new()
	root.name = "FrostlakeBoardwalks"
	add_child(root)

	# Raised weathered timber boardwalk decks marking walkable snow corridors
	for deck: Array in [
		[Vector3(30.4, 0.08, 4.1), Vector3(-0.6, 0.01, 1.65)],
		[Vector3(7.2, 0.08, 3.6), Vector3(4.9, 0.01, -1.5)],
		[Vector3(4.4, 0.08, 8.8), Vector3(11.5, 0.02, -4.1)],
	]:
		var mi: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = deck[0] as Vector3
		bm.material = _mat_wood_plank
		mi.mesh = bm
		mi.position = deck[1] as Vector3
		root.add_child(mi)

	# PBR timber guardrails & horizontal rails framing boardwalk & ferry pier
	for rail: Array in [
		[Vector3(17.0, 0.12, 0.14), Vector3(-7.0, 0.58, -0.55)],
		[Vector3(30.6, 0.12, 0.14), Vector3(-0.6, 0.58, 3.85)],
		[Vector3(0.14, 0.12, 8.6), Vector3(9.2, 0.58, -4.4)],
		[Vector3(0.14, 0.12, 8.6), Vector3(13.8, 0.58, -4.4)],
	]:
		var rmi: MeshInstance3D = MeshInstance3D.new()
		var rbm: BoxMesh = BoxMesh.new()
		rbm.size = rail[0] as Vector3
		rbm.material = _mat_wood_dark
		rmi.mesh = rbm
		rmi.position = rail[1] as Vector3
		root.add_child(rmi)

	# Warm amber iron-bracket snow lanterns along the promenade & pier
	var lamp_pts: Array = [
		Vector3(-12.5, 0.0, 3.85), Vector3(-4.5, 0.0, 3.85), Vector3(3.5, 0.0, 3.85), Vector3(11.5, 0.0, 3.85),
		Vector3(9.2, 0.0, -0.55), Vector3(13.8, 0.0, -0.55), Vector3(9.2, 0.0, -7.8), Vector3(13.8, 0.0, -7.8),
	]
	for idx: int in range(lamp_pts.size()):
		var lp: Vector3 = lamp_pts[idx] as Vector3
		var post: MeshInstance3D = MeshInstance3D.new()
		var pm2: BoxMesh = BoxMesh.new()
		pm2.size = Vector3(0.22, 1.65, 0.22)
		pm2.material = _mat_wood_dark
		post.mesh = pm2
		post.position = lp + Vector3(0.0, 0.82, 0.0)
		root.add_child(post)

		var cap: MeshInstance3D = MeshInstance3D.new()
		var cm2: BoxMesh = BoxMesh.new()
		cm2.size = Vector3(0.36, 0.08, 0.36)
		cm2.material = _mat_iron_dark
		cap.mesh = cm2
		cap.position = lp + Vector3(0.0, 1.98, 0.0)
		root.add_child(cap)

		var orb: MeshInstance3D = MeshInstance3D.new()
		var sm: BoxMesh = BoxMesh.new()
		sm.size = Vector3(0.24, 0.30, 0.24)
		sm.material = _mat_lantern_glass
		orb.mesh = sm
		orb.position = lp + Vector3(0.0, 1.78, 0.0)
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(orb)

		if idx % 2 == 0:
			var ol: OmniLight3D = OmniLight3D.new()
			ol.position = lp + Vector3(0.0, 1.85, 0.15)
			ol.light_color = Color(1.0, 0.74, 0.36, 1.0)
			ol.light_energy = 2.4
			ol.omni_range = 9.5
			root.add_child(ol)
			_flicker_lights.append(ol)

func _build_nordic_cottage(pos: Vector3, rot_y: float, two_story: bool, parent: Node3D) -> void:
	var h: Node3D = Node3D.new()
	h.position = pos
	h.rotation_degrees.y = rot_y
	parent.add_child(h)

	_spawn_model("village/Wall_Plaster_Door_Flat.gltf", Vector3(0.0, 0.0, 1.2), 0.0, Vector3.ONE, h)
	_spawn_model("village/Wall_Plaster_Window_Wide_Flat.gltf", Vector3(-2.0, 0.0, 1.2), 0.0, Vector3.ONE, h)
	_spawn_model("village/Wall_Plaster_Window_Wide_Flat.gltf", Vector3(2.0, 0.0, 1.2), 0.0, Vector3.ONE, h)
	_spawn_model("village/Wall_Plaster_Straight.gltf", Vector3(-3.0, 0.0, -0.2), 90.0, Vector3.ONE, h)
	_spawn_model("village/Wall_Plaster_Straight.gltf", Vector3(3.0, 0.0, -0.2), -90.0, Vector3.ONE, h)

	var interior_h: float = 5.05 if two_story else 2.60
	var backing: MeshInstance3D = MeshInstance3D.new()
	var back_box: BoxMesh = BoxMesh.new()
	back_box.size = Vector3(5.65, interior_h, 2.2)
	back_box.material = _mat_interior_dark
	backing.mesh = back_box
	backing.position = Vector3(0.0, interior_h * 0.5, -0.15)
	h.add_child(backing)

	for wx: float in [-2.0, 2.0]:
		var wmi: MeshInstance3D = MeshInstance3D.new()
		var wq: QuadMesh = QuadMesh.new()
		wq.size = Vector2(0.76, 0.78)
		wq.material = _mat_window_warm
		wmi.mesh = wq
		wmi.position = Vector3(wx, 1.24, 1.04)
		wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		h.add_child(wmi)

	var roof_y: float = 2.7
	if two_story:
		_spawn_model("village/Wall_Plaster_WoodGrid.gltf", Vector3(-2.0, 2.55, 1.3), 0.0, Vector3.ONE, h)
		_spawn_model("village/Wall_Plaster_Window_Wide_Round.gltf", Vector3(0.0, 2.55, 1.3), 0.0, Vector3.ONE, h)
		_spawn_model("village/Wall_Plaster_WoodGrid.gltf", Vector3(2.0, 2.55, 1.3), 0.0, Vector3.ONE, h)
		_spawn_model("village/Balcony_Simple_Straight.gltf", Vector3(0.0, 2.55, 1.95), 0.0, Vector3.ONE, h)
		var top_w: MeshInstance3D = MeshInstance3D.new()
		var twq: QuadMesh = QuadMesh.new()
		twq.size = Vector2(0.76, 0.78)
		twq.material = _mat_window_warm
		top_w.mesh = twq
		top_w.position = Vector3(0.0, 3.74, 1.12)
		top_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		h.add_child(top_w)
		roof_y = 5.15

	_spawn_model("village/Roof_RoundTiles_6x8.gltf", Vector3(0.0, roof_y, -0.4), 90.0, Vector3.ONE, h)
	_spawn_model("village/Prop_Chimney2.gltf", Vector3(-1.5, roof_y + 0.45, -0.4), 0.0, Vector3(0.95, 1.1, 0.95), h)

	var warm_l: OmniLight3D = OmniLight3D.new()
	warm_l.position = Vector3(0.0, 1.9, 2.4)
	warm_l.light_color = Color(1.0, 0.74, 0.34, 1.0)
	warm_l.light_energy = 2.2
	warm_l.omni_range = 8.5
	h.add_child(warm_l)
	_flicker_lights.append(warm_l)

func _build_village_architecture_and_pines() -> void:
	var root: Node3D = Node3D.new()
	root.name = "FrostlakeArchitecture"
	add_child(root)

	# Real snow-dusted Nordic village cottages (replacing missing medieval/house-type01/02)
	_build_nordic_cottage(Vector3(-11.2, 0.0, -4.6), 12.0, false, root)
	_build_nordic_cottage(Vector3(-3.6, 0.0, -5.2), 2.0, true, root)

	# Ancient Frostlake Observatory Watchtower built from real stacked medieval tower pieces
	_spawn_model("medieval/tower-base.glb", Vector3(6.8, 0.0, -5.6), -15.0, Vector3(2.4, 2.2, 2.4), root)
	_spawn_model("medieval/tower.glb", Vector3(6.8, 2.2, -5.6), -15.0, Vector3(2.4, 2.2, 2.4), root)
	_spawn_model("medieval/tower-top.glb", Vector3(6.8, 4.4, -5.6), -15.0, Vector3(2.4, 2.2, 2.4), root)

	var props: Array = [
		["medieval/wall-fortified-gate.glb", Vector3(17.5, 0.0, -3.5), -25.0, Vector3(2.3, 2.4, 2.0)],
		["medieval/barrels.glb", Vector3(-6.8, 0.0, -2.5), 18.0, Vector3(1.3, 1.3, 1.3)],
		["medieval/detail-crate-ropes.glb", Vector3(9.4, 0.0, -2.6), -20.0, Vector3(1.3, 1.3, 1.3)],
		["village/Prop_Wagon.gltf", Vector3(-14.6, 0.0, -2.0), 18.0, Vector3(1.1, 1.1, 1.1)],
		# Real snow-frosted PineTree_1..5 & BirchTree models framing the settlement
		["nature/PineTree_1.glb", Vector3(-17.5, 0.0, -4.5), 20.0, Vector3(2.0, 2.3, 2.0)],
		["nature/PineTree_2.glb", Vector3(-15.0, 0.0, 5.2), 65.0, Vector3(1.9, 2.2, 1.9)],
		["nature/PineTree_3.glb", Vector3(-8.5, 0.0, 6.4), 110.0, Vector3(1.8, 2.1, 1.8)],
		["nature/PineTree_4.glb", Vector3(14.8, 0.0, 5.4), -35.0, Vector3(2.0, 2.3, 2.0)],
		["nature/PineTree_5.glb", Vector3(19.0, 0.0, -1.0), 40.0, Vector3(2.1, 2.4, 2.1)],
		["nature/BirchTree_2.glb", Vector3(2.2, 0.0, 6.0), 15.0, Vector3(1.6, 1.8, 1.6)],
		["nature/Rock_3.glb", Vector3(-18.8, -0.2, 0.5), 15.0, Vector3(3.4, 3.2, 3.0)],
		["nature/Rock_2.glb", Vector3(20.2, -0.2, 3.8), -40.0, Vector3(3.2, 2.8, 3.0)],
		# Distant glacier peaks across the frozen lake
		["nature/Rock_5.glb", Vector3(-14.0, -0.8, -24.0), 10.0, Vector3(8.5, 9.5, 6.5)],
		["nature/Rock_4.glb", Vector3(2.0, -0.8, -27.0), -18.0, Vector3(9.5, 11.0, 7.0)],
		["nature/Rock_3.glb", Vector3(18.0, -0.8, -24.5), 30.0, Vector3(8.0, 9.0, 6.5)],
	]
	for item: Array in props:
		_spawn_model(str(item[0]), item[1] as Vector3, float(item[2]), item[3] as Vector3, root)

func _build_aurora_and_campfires() -> void:
	var root: Node3D = Node3D.new()
	root.name = "AuroraAndCampfires"
	add_child(root)

	# Ethereal aurora ribbons high in the northern sky
	for i: int in range(3):
		var rib: MeshInstance3D = MeshInstance3D.new()
		var pm: PlaneMesh = PlaneMesh.new()
		pm.size = Vector2(38.0, 4.8)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(0.28, 0.94, 0.86, 0.24) if i % 2 == 0 else Color(0.62, 0.44, 0.98, 0.22)
		pm.material = mat
		rib.mesh = pm
		rib.position = Vector3(-6.0 + float(i) * 7.5, 12.5 + float(i) * 1.4, -23.0)
		rib.rotation_degrees = Vector3(78.0, -8.0 + float(i) * 8.0, 4.0)
		root.add_child(rib)

		var ol: OmniLight3D = OmniLight3D.new()
		ol.position = Vector3(-10.0 + float(i) * 10.0, 6.5, -6.0)
		ol.light_color = Color(0.45, 0.88, 1.0) if i % 2 == 0 else Color(0.72, 0.50, 1.0)
		ol.light_energy = 2.3
		ol.omni_range = 18.0
		root.add_child(ol)
		_aurora_lights.append(ol)

	# Warm hearth campfires with PBR stone rings contrasting the cool glacier snow
	for cf_pos: Vector3 in [Vector3(-1.5, 0.08, 1.2), Vector3(11.0, 0.08, -2.0)]:
		var ring: MeshInstance3D = MeshInstance3D.new()
		var rcm: CylinderMesh = CylinderMesh.new()
		rcm.top_radius = 0.52
		rcm.bottom_radius = 0.58
		rcm.height = 0.16
		rcm.material = _mat_stone_wall
		ring.mesh = rcm
		ring.position = cf_pos
		root.add_child(ring)

		var fire_l: OmniLight3D = OmniLight3D.new()
		fire_l.position = cf_pos + Vector3(0.0, 0.78, 0.0)
		fire_l.light_color = Color(1.0, 0.66, 0.28, 1.0)
		fire_l.light_energy = 3.0
		fire_l.omni_range = 8.0
		root.add_child(fire_l)
		_flicker_lights.append(fire_l)

		var ember: MeshInstance3D = MeshInstance3D.new()
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = 0.22
		sm.height = 0.34
		var emat: StandardMaterial3D = StandardMaterial3D.new()
		emat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		emat.albedo_color = Color(1.0, 0.74, 0.30, 1.0)
		emat.emission_enabled = true
		emat.emission = Color(1.0, 0.58, 0.18, 1.0)
		emat.emission_energy_multiplier = 2.6
		sm.material = emat
		ember.mesh = sm
		ember.position = cf_pos + Vector3(0.0, 0.22, 0.0)
		root.add_child(ember)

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
	_apply_frost_tint(inst)
	parent.add_child(inst)

func _apply_frost_tint(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.mesh != null:
			for i: int in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(i)
				if mat is StandardMaterial3D:
					var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					dup.albedo_color = dup.albedo_color.lerp(Color(0.84, 0.92, 1.0, 1.0), 0.36)
					mi.set_surface_override_material(i, dup)
	for c: Node in node.get_children():
		_apply_frost_tint(c)
