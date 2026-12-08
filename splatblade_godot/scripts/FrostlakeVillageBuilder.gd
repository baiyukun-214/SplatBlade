extends Node3D
class_name FrostlakeVillageBuilder

# Act II Chapter 2: Frostlake Ferry Village (霜冻之湖渡口)
# Glacier-blue & aurora-violet HD-2D northern frontier settlement:
# - Reflective frozen lake expanse with ice floes
# - Snow-blanketed stone quay, timber cottages, pine woods, and ancient watchtower
# - Shimmering overhead aurora ribbons & warm hearth campfires

var _scene_cache: Dictionary = {}
var _aurora_lights: Array[OmniLight3D] = []
var _time: float = 0.0

static func is_walkable(pos: Vector3) -> bool:
	var x: float = pos.x
	var z: float = pos.z
	# 1. Main East-West Timber-Stone Snow Promenade
	if x >= -15.4 and x <= 14.2 and z >= -0.35 and z <= 3.65:
		return true
	# 2. Watchtower Clearing Alcove (Luna)
	if x >= 1.5 and x <= 8.4 and z >= -3.4 and z <= 0.4:
		return true
	# 3. East Ferry Pier Timber Causeway (Torin + Pier Supply Chest)
	if x >= 9.3 and x <= 13.7 and z >= -8.4 and z <= 0.6:
		return true
	return false

func _ready() -> void:
	_build_snow_ground_and_frozen_lake()
	_build_structured_boardwalks()
	_build_village_architecture_and_pines()
	_build_aurora_and_campfires()

func _process(delta: float) -> void:
	_time += delta
	for i: int in range(_aurora_lights.size()):
		var l: OmniLight3D = _aurora_lights[i]
		if l != null:
			l.light_energy = 2.6 + sin(_time * 1.8 + float(i) * 2.1) * 0.65

func _make_mat(col: Color, rough: float = 0.78, metal: float = 0.05, tex_path: String = "", norm_path: String = "", uv_sc: Vector3 = Vector3(0.3, 0.3, 0.3)) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_triplanar = true
	m.uv1_scale = uv_sc
	if tex_path != "" and ResourceLoader.exists(tex_path):
		m.albedo_texture = load(tex_path) as Texture2D
	if norm_path != "" and ResourceLoader.exists(norm_path):
		m.normal_enabled = true
		m.normal_scale = 0.9
		m.normal_texture = load(norm_path) as Texture2D
	return m

func _build_snow_ground_and_frozen_lake() -> void:
	var root: Node3D = Node3D.new()
	root.name = "FrostlakeTerrain"
	add_child(root)

	# Main snow-dusted stone village terrace
	var snow_mat: StandardMaterial3D = _make_mat(
		Color(0.84, 0.91, 0.98, 1.0), 0.72, 0.05,
		"res://assets/textures/stone_cobble_albedo.png",
		"res://assets/textures/stone_cobble_normal.png",
		Vector3(0.26, 0.26, 0.26)
	)
	var ground: MeshInstance3D = MeshInstance3D.new()
	var gm: BoxMesh = BoxMesh.new()
	gm.size = Vector3(44.0, 1.4, 15.0)
	gm.material = snow_mat
	ground.mesh = gm
	ground.position = Vector3(0.0, -0.7, 1.0)
	root.add_child(ground)

	# Frozen mirror-ice lake stretching North & South
	var ice_mat: StandardMaterial3D = StandardMaterial3D.new()
	ice_mat.albedo_color = Color(0.42, 0.74, 0.94, 0.94)
	ice_mat.roughness = 0.14
	ice_mat.metallic = 0.38
	ice_mat.emission_enabled = true
	ice_mat.emission = Color(0.18, 0.44, 0.72, 1.0)
	ice_mat.emission_energy_multiplier = 0.42
	var lake: MeshInstance3D = MeshInstance3D.new()
	var lm: PlaneMesh = PlaneMesh.new()
	lm.size = Vector2(96.0, 80.0)
	lm.material = ice_mat
	lake.mesh = lm
	lake.position = Vector3(0.0, -0.32, -8.0)
	root.add_child(lake)

	# Timber ferry pier jutting into the frozen lake (East side)
	var wood_mat: StandardMaterial3D = _make_mat(
		Color(0.62, 0.66, 0.74, 1.0), 0.85, 0.04,
		"res://assets/textures/wood_plank_albedo.png",
		"res://assets/textures/wood_plank_normal.png",
		Vector3(0.55, 0.55, 0.55)
	)
	var pier: MeshInstance3D = MeshInstance3D.new()
	var pm: BoxMesh = BoxMesh.new()
	pm.size = Vector3(4.2, 0.28, 7.5)
	pm.material = wood_mat
	pier.mesh = pm
	pier.position = Vector3(11.5, -0.08, -9.2)
	root.add_child(pier)

func _build_structured_boardwalks() -> void:
	var root: Node3D = Node3D.new()
	root.name = "FrostlakeBoardwalks"
	add_child(root)

	var plank_mat: StandardMaterial3D = _make_mat(
		Color(0.56, 0.48, 0.44, 1.0), 0.84, 0.04,
		"res://assets/textures/wood_plank_albedo.png",
		"res://assets/textures/wood_plank_normal.png",
		Vector3(0.65, 0.65, 0.65)
	)
	var post_mat: StandardMaterial3D = StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.34, 0.28, 0.26, 1.0)
	post_mat.roughness = 0.88
	var lantern_mat: StandardMaterial3D = StandardMaterial3D.new()
	lantern_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lantern_mat.albedo_color = Color(1.0, 0.84, 0.44, 1.0)
	lantern_mat.emission_enabled = true
	lantern_mat.emission = Color(1.0, 0.72, 0.26, 1.0)
	lantern_mat.emission_energy_multiplier = 2.6

	# Raised dark-timber boardwalk decks marking the exact walkable corridors
	for deck: Array in [
		[Vector3(30.4, 0.08, 4.1), Vector3(-0.6, 0.01, 1.65)],
		[Vector3(7.2, 0.08, 3.6), Vector3(4.9, 0.01, -1.5)],
		[Vector3(4.4, 0.08, 8.8), Vector3(11.5, 0.01, -4.1)],
	]:
		var mi: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = deck[0] as Vector3
		bm.material = plank_mat
		mi.mesh = bm
		mi.position = deck[1] as Vector3
		root.add_child(mi)

	# Low timber guardrails & lantern posts framing the snow boardwalk & ferry pier
	for rail: Array in [
		[Vector3(17.0, 0.62, 0.18), Vector3(-7.0, 0.31, -0.55)],
		[Vector3(30.6, 0.62, 0.18), Vector3(-0.6, 0.31, 3.85)],
		[Vector3(0.18, 0.62, 8.6), Vector3(9.2, 0.31, -4.4)],
		[Vector3(0.18, 0.62, 8.6), Vector3(13.8, 0.31, -4.4)],
	]:
		var rmi: MeshInstance3D = MeshInstance3D.new()
		var rbm: BoxMesh = BoxMesh.new()
		rbm.size = rail[0] as Vector3
		rbm.material = post_mat
		rmi.mesh = rbm
		rmi.position = rail[1] as Vector3
		root.add_child(rmi)

	var lamp_pts: Array = [
		Vector3(-12.5, 0.0, 3.85), Vector3(-4.5, 0.0, 3.85), Vector3(3.5, 0.0, 3.85), Vector3(11.5, 0.0, 3.85),
		Vector3(9.2, 0.0, -0.55), Vector3(13.8, 0.0, -0.55), Vector3(9.2, 0.0, -7.8), Vector3(13.8, 0.0, -7.8),
	]
	for lp: Vector3 in lamp_pts:
		var post: MeshInstance3D = MeshInstance3D.new()
		var pm2: BoxMesh = BoxMesh.new()
		pm2.size = Vector3(0.24, 1.35, 0.24)
		pm2.material = post_mat
		post.mesh = pm2
		post.position = lp + Vector3(0.0, 0.68, 0.0)
		root.add_child(post)
		var orb: MeshInstance3D = MeshInstance3D.new()
		var sm: BoxMesh = BoxMesh.new()
		sm.size = Vector3(0.26, 0.30, 0.26)
		sm.material = lantern_mat
		orb.mesh = sm
		orb.position = lp + Vector3(0.0, 1.48, 0.0)
		root.add_child(orb)

func _build_village_architecture_and_pines() -> void:
	var root: Node3D = Node3D.new()
	root.name = "FrostlakeArchitecture"
	add_child(root)

	var props: Array = [
		# Northern cottages & ancient watchtower
		["medieval/house-type01.glb", Vector3(-11.0, 0.0, -4.6), 12.0, Vector3(2.2, 2.2, 2.2)],
		["medieval/house-type02.glb", Vector3(-3.5, 0.0, -5.2), 0.0, Vector3(2.3, 2.3, 2.3)],
		["medieval/tower-square-build-d.glb", Vector3(6.8, 0.0, -5.6), -15.0, Vector3(2.4, 3.0, 2.4)],
		["medieval/wall-fortified-gate.glb", Vector3(17.5, 0.0, -3.5), -25.0, Vector3(2.3, 2.4, 2.0)],
		["medieval/barrels.glb", Vector3(-6.8, 0.0, -2.5), 18.0, Vector3(1.25, 1.25, 1.25)],
		["medieval/detail-crate-ropes.glb", Vector3(9.4, 0.0, -3.2), -20.0, Vector3(1.25, 1.25, 1.25)],
		# Snow-dusted pine forest framing the settlement
		["nature/Pine_1.glb", Vector3(-17.5, 0.0, -4.5), 20.0, Vector3(2.5, 2.8, 2.5)],
		["nature/Pine_2.glb", Vector3(-15.0, 0.0, 4.8), 65.0, Vector3(2.4, 2.6, 2.4)],
		["nature/Pine_3.glb", Vector3(-8.5, 0.0, 6.2), 110.0, Vector3(2.2, 2.4, 2.2)],
		["nature/Pine_1.glb", Vector3(14.5, 0.0, 5.2), -35.0, Vector3(2.5, 2.7, 2.5)],
		["nature/Pine_2.glb", Vector3(19.0, 0.0, -1.0), 40.0, Vector3(2.6, 2.9, 2.6)],
		["nature/Rock_3.glb", Vector3(-18.8, -0.2, 0.5), 15.0, Vector3(3.4, 3.2, 3.0)],
		["nature/Rock_2.glb", Vector3(20.2, -0.2, 3.8), -40.0, Vector3(3.2, 2.8, 3.0)],
		# Distant glacier peaks across the frozen lake
		["nature/Rock_5.glb", Vector3(-14.0, -0.8, -22.0), 10.0, Vector3(8.5, 9.5, 6.5)],
		["nature/Rock_4.glb", Vector3(2.0, -0.8, -25.0), -18.0, Vector3(9.5, 11.0, 7.0)],
		["nature/Rock_3.glb", Vector3(18.0, -0.8, -22.5), 30.0, Vector3(8.0, 9.0, 6.5)],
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
		pm.size = Vector2(36.0, 4.5)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(0.28, 0.92, 0.86, 0.24) if i % 2 == 0 else Color(0.62, 0.42, 0.98, 0.22)
		pm.material = mat
		rib.mesh = pm
		rib.position = Vector3(-6.0 + float(i) * 7.5, 12.5 + float(i) * 1.4, -22.0)
		rib.rotation_degrees = Vector3(78.0, -8.0 + float(i) * 8.0, 4.0)
		root.add_child(rib)

		var ol: OmniLight3D = OmniLight3D.new()
		ol.position = Vector3(-10.0 + float(i) * 10.0, 6.5, -6.0)
		ol.light_color = Color(0.45, 0.88, 1.0) if i % 2 == 0 else Color(0.72, 0.50, 1.0)
		ol.light_energy = 2.6
		ol.omni_range = 18.0
		root.add_child(ol)
		_aurora_lights.append(ol)

	# Warm hearth campfires contrasting the cold snow
	for cf_pos: Vector3 in [Vector3(-1.5, 0.3, 1.2), Vector3(11.0, 0.3, -2.0)]:
		var fire_l: OmniLight3D = OmniLight3D.new()
		fire_l.position = cf_pos + Vector3(0.0, 0.7, 0.0)
		fire_l.light_color = Color(1.0, 0.64, 0.26, 1.0)
		fire_l.light_energy = 3.2
		fire_l.omni_range = 7.5
		root.add_child(fire_l)

		var ember: MeshInstance3D = MeshInstance3D.new()
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = 0.24
		sm.height = 0.36
		var emat: StandardMaterial3D = StandardMaterial3D.new()
		emat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		emat.albedo_color = Color(1.0, 0.72, 0.28, 1.0)
		emat.emission_enabled = true
		emat.emission = Color(1.0, 0.56, 0.16, 1.0)
		emat.emission_energy_multiplier = 2.8
		sm.material = emat
		ember.mesh = sm
		ember.position = cf_pos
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
					dup.albedo_color = dup.albedo_color.lerp(Color(0.84, 0.92, 1.0, 1.0), 0.30)
					mi.set_surface_override_material(i, dup)
	for c: Node in node.get_children():
		_apply_frost_tint(c)
