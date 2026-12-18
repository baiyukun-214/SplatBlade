extends Node3D
class_name BridgeDioramaBuilder

# Upgraded HD-2D Border Bridge Diorama matching Act I Red Iron Town's visual standard:
#   - Hand-painted ashlar paving with a separate slate course on the bridge sides
#   - Matte weathered slate battlements, piers & towers (zero plastic gloss!)
#   - Flowing river reflecting the painted gorge (hd2d_bridge_water.gdshader)
#   - Wrought-iron gooseneck street lamps with hexagonal lanterns & warm downward light pools
#   - Unified muted-moss 16-bit pixel-art bushes & desaturated highland pines + boundary cliff rocks

var _scene_cache: Dictionary = {}
var _mat_iron_dark: StandardMaterial3D
var _bridge_lamp_mesh: ArrayMesh
var _mat_wood_dark: StandardMaterial3D
var _mat_stone_weathered: StandardMaterial3D
var _flicker_lights: Array[OmniLight3D] = []
var _flicker_base_energies: Array[float] = []
var _time: float = 0.0
var _vista_material: ShaderMaterial
var _river_material: ShaderMaterial
var _vista_ring: MeshInstance3D
var _vista_shape: Vector4
var _fg_occluders: Array[Dictionary] = []
var _hero_ref: Node3D

func _ready() -> void:
	_init_shared_materials()
	_hide_legacy_graybox_nodes()
	_upgrade_base_bridge_materials()
	_build_bridge_architecture()
	_build_west_highland_watchtower()
	_build_east_terraced_cliffs_and_dock()
	_build_lush_nature_layers()
	_build_bridge_lamps_and_campfires()
	_build_twilight_vista_and_mist()
	add_child(preload("res://scripts/BorderRiver.gd").new())
	_hero_ref = get_parent().get_node_or_null("Party/HeroAsh") as Node3D

func _process(delta: float) -> void:
	_time += delta
	for i: int in range(_flicker_lights.size()):
		var l: OmniLight3D = _flicker_lights[i]
		if l != null:
			var be: float = _flicker_base_energies[i]
			l.light_energy = be + sin(_time * 5.6 + float(i) * 1.7) * (be * 0.07)
	# Dynamic foreground clearance: hide tall south-side props strictly between camera and party
	var cam := get_viewport().get_camera_3d()
	if cam != null and _hero_ref != null and not _fg_occluders.is_empty():
		var forward := -cam.global_basis.z
		var cam_pos := cam.global_position
		var focus_dist := cam_pos.distance_to(_hero_ref.global_position + Vector3.UP * 0.8)
		for item: Dictionary in _fg_occluders:
			var node := item["node"] as Node3D
			if not is_instance_valid(node):
				continue
			var center := item["center"] as Vector3
			var rad := float(item["radius"])
			var off := center - cam_pos
			var proj := off.dot(forward)
			var lateral := absf(off.dot(cam.global_basis.x))
			var blocking := proj > 0.4 and proj < focus_dist - 0.55 and lateral < rad + 0.95
			node.visible = not blocking

func _init_shared_materials() -> void:
	_mat_iron_dark = StandardMaterial3D.new()
	_mat_iron_dark.albedo_color = Color(0.11, 0.11, 0.13, 1.0)
	_mat_iron_dark.metallic = 0.58
	_mat_iron_dark.roughness = 0.52

	_mat_wood_dark = _make_2k_mat("T_WoodTrim", Color(0.32, 0.23, 0.17, 1.0), Vector3(0.65, 0.65, 0.65), 0.88)
	_mat_stone_weathered = _make_2k_mat("T_RockTrim", Color(0.46, 0.48, 0.53, 1.0), Vector3(0.55, 0.55, 0.55), 0.88)

func _make_2k_mat(stem: String, tint: Color, uv_sc: Vector3, rough: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough
	m.metallic = 0.0
	m.metallic_specular = 0.20
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.uv1_triplanar = true
	m.uv1_scale = uv_sc
	var alb: String = "res://assets/models/village/" + stem + "_BaseColor.png"
	var nrm: String = "res://assets/models/village/" + stem + "_Normal.png"
	if ResourceLoader.exists(alb):
		m.albedo_texture = load(alb) as Texture2D
	if ResourceLoader.exists(nrm):
		m.normal_enabled = true
		m.normal_texture = load(nrm) as Texture2D
		m.normal_scale = 0.72
	return m

func _hide_legacy_graybox_nodes() -> void:
	var hide_names: Array[String] = [
		"ParapetNorth", "WestCheckpoint", "BridgeProps", "Foliage", "DistantCapital", "Lampposts", "BankWest", "BankEast"
	]
	for n: String in hide_names:
		var node: Node3D = get_node_or_null(n) as Node3D
		if node != null:
			node.visible = false

func _upgrade_base_bridge_materials() -> void:
	# The deck and its top course use separate UVs so the paving keeps its proportions.
	var deck := get_node_or_null("BridgeDeck") as MeshInstance3D
	if deck != null:
		deck.set_surface_override_material(0, _mat_stone_weathered)
		var paving := ShaderMaterial.new()
		paving.shader = preload("res://shaders/bridge_wet_paving.gdshader")
		paving.set_shader_parameter("stone", preload("res://assets/models/village/T_Brick_BaseColor.png"))
		paving.set_shader_parameter("relief", preload("res://assets/models/village/T_Brick_Normal.png"))
		paving.set_shader_parameter("grain", preload("res://assets/models/village/T_Brick_Roughness.png"))
		var surface := PlaneMesh.new()
		surface.size = Vector2(24.0, 5.56)
		surface.material = paving
		var top := MeshInstance3D.new()
		top.name = "BridgeDeckCobbleTop"
		top.mesh = surface
		top.position.y = 0.005
		add_child(top)

	# Match the edging to the ashlar arcade beneath the deck.
	for sname: String in ["CurbSouth", "PostSW1", "PostSE1", "PostNW1", "PostNE1"]:
		var smi: MeshInstance3D = get_node_or_null(sname) as MeshInstance3D
		if smi != null:
			smi.set_surface_override_material(0, _mat_stone_weathered)


func _spawn_glb(rel_path: String, pos: Vector3, rot_deg_y: float = 0.0, sc: Vector3 = Vector3.ONE, parent: Node3D = null, is_distant: bool = false) -> Node3D:
	var full_path: String = "res://assets/models/" + rel_path
	var packed: PackedScene = _scene_cache.get(full_path, null) as PackedScene
	if packed == null:
		if not ResourceLoader.exists(full_path):
			return null
		packed = load(full_path) as PackedScene
		if packed == null:
			return null
		_scene_cache[full_path] = packed
		PipelineGuard.drain()

	var inst: Node3D = packed.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, rot_deg_y, 0.0)
	inst.scale = sc
	_apply_weathered_town_style(inst, rel_path, is_distant)
	if parent != null:
		parent.add_child(inst)
	else:
		add_child(inst)
	return inst

func _apply_weathered_town_style(node: Node, rel_path: String, is_distant: bool) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.mesh != null:
			var surf_count: int = mi.mesh.get_surface_count()
			for i: int in range(surf_count):
				var mat: Material = mi.get_active_material(i)
				if mat is StandardMaterial3D:
					var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					dup.metallic = 0.0
					dup.metallic_specular = 0.18
					if is_distant:
						dup.albedo_color = Color(0.24, 0.25, 0.32, 1.0)
						dup.roughness = 0.94
					elif rel_path.begins_with("nature/Rock_"):
						mi.set_surface_override_material(i, _mat_stone_weathered)
						continue
					elif rel_path.begins_with("nature/"):
						var c: Color = dup.albedo_color
						var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
						var desat: Color = c.lerp(Color(lum, lum, lum, c.a), 0.44)
						dup.albedo_color = Color(desat.r * 0.42, desat.g * 0.48, desat.b * 0.40, desat.a)
						dup.roughness = 0.93
					elif rel_path.begins_with("medieval/"):
						var mname: String = dup.resource_name.to_lower()
						if mname.contains("wood") or mname.contains("barrel") or mname.contains("crate") or mname.contains("dock"):
							dup.albedo_color = dup.albedo_color * Color(0.72, 0.66, 0.60, 1.0)
						elif mname.contains("roof"):
							dup.albedo_color = Color(0.20, 0.23, 0.29, 1.0)
						else:
							dup.albedo_color = dup.albedo_color * Color(0.54, 0.56, 0.62, 1.0)
						dup.roughness = maxf(dup.roughness, 0.87)
					mi.set_surface_override_material(i, dup)
	for child: Node in node.get_children():
		_apply_weathered_town_style(child, rel_path, is_distant)

func _build_bridge_architecture() -> void:
	var root: Node3D = Node3D.new()
	root.name = "ModularBridge"
	add_child(root)

	# The two cargo bays and the stonework share a baked texture atlas.
	var fittings := preload("res://assets/props/border_bridge_workmanship.glb").instantiate()
	root.add_child(fittings)
	for post_name in ["PostNW1", "PostNE1", "PostSW1", "PostSE1"]:
		var post := get_node_or_null(NodePath(post_name)) as Node3D
		if post != null:
			post.hide()

const Riverbank := preload("res://scripts/BridgeRiverbank.gd")

func _bank_block(parent: Node3D, label: String, center: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
	var geometry := BoxMesh.new()
	geometry.size = dimensions
	var piece := MeshInstance3D.new()
	piece.name = label
	piece.mesh = geometry
	piece.material_override = material
	piece.position = center
	parent.add_child(piece)
	return piece

func _build_west_highland_watchtower() -> void:
	var root := Node3D.new()
	root.name = "WestHighland"
	add_child(root)
	Riverbank.make_terrain(-1, root)

	var masonry := StandardMaterial3D.new()
	masonry.albedo_texture = preload("res://assets/models/village/T_Brick_BaseColor.png")
	masonry.normal_texture = preload("res://assets/models/village/T_Brick_Normal.png")
	masonry.roughness_texture = preload("res://assets/models/village/T_Brick_Roughness.png")
	masonry.normal_enabled = true
	masonry.normal_scale = 0.84
	masonry.albedo_color = Color("a9acb1")
	masonry.metallic_specular = 0.27
	masonry.roughness = 0.82
	masonry.uv1_triplanar = true
	masonry.uv1_scale = Vector3.ONE * 0.38
	masonry.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var stone := _mat_stone_weathered.duplicate() as StandardMaterial3D
	stone.albedo_color = Color("a6a49f")
	stone.roughness = 0.74
	var tower := preload("res://scripts/BridgeSignalTower.gd").new()
	tower.name = "GateWatch"
	tower.position = Riverbank.ground(-15.7, -4.5)
	tower.rotation_degrees.y = 9.0
	root.add_child(tower)
	tower.build(masonry, stone, _mat_wood_dark)
	for index in 4:
		var local_z := 1.52 + index * 0.34
		var step := tower.position + tower.basis * Vector3(-0.12, 0, local_z)
		var top := maxf(Riverbank.height_at(step.x, step.z) + 0.04, tower.position.y + 0.37 - 0.15 * index)
		var bottom := Riverbank.height_at(step.x, step.z) - 0.65
		var slab := _bank_block(root, "WatchSteps", Vector3(step.x, (top + bottom) * 0.5, step.z), Vector3(1.22, top - bottom, 0.36), stone)
		slab.rotation.y = tower.rotation.y
	var beacon := OmniLight3D.new()
	beacon.name = "BrazierLight"
	beacon.position = Vector3(0, 3.93, 0.19)
	beacon.light_color = Color("ffb259")
	beacon.light_energy = 2.1
	beacon.omni_range = 5.3
	tower.add_child(beacon)
	_flicker_lights.append(beacon)
	_flicker_base_energies.append(beacon.light_energy)

func _build_east_terraced_cliffs_and_dock() -> void:
	var root := Node3D.new()
	root.name = "EastHighlandAndDock"
	add_child(root)
	Riverbank.make_terrain(1, root)
	var dock_z := 5.4
	var shore := Riverbank.shore_x(1, dock_z)
	var deck_height := -1.52
	for row in 12:
		var x := shore - 2.8 + row * 0.22
		_bank_block(root, "FerryLandingPlank", Vector3(x, deck_height, dock_z), Vector3(0.209, 0.13, 1.52), _mat_wood_dark)
	for x: float in [shore - 2.66, shore - 0.60]:
		for z: float in [dock_z - 0.65, dock_z + 0.65]:
			_bank_block(root, "FerryPile", Vector3(x, -2.67, z), Vector3(0.14, 2.97, 0.14), _mat_wood_dark)
	for z: float in [dock_z - 0.54, dock_z + 0.54]:
		_bank_block(root, "LandingJoist", Vector3(shore - 1.55, -1.67, z), Vector3(2.68, 0.16, 0.12), _mat_wood_dark)
	for index in 8:
		var x := shore - 0.30 + index * 0.31
		var top := maxf(deck_height + 0.08 + index * 0.22, Riverbank.height_at(x, dock_z) + 0.07)
		var bottom := minf(top - 0.38, Riverbank.height_at(x, dock_z) - 0.93)
		_bank_block(root, "WaterStair", Vector3(x, (top + bottom) * 0.5, dock_z), Vector3(0.33, top - bottom, 1.30), _mat_stone_weathered)

func _build_lush_nature_layers() -> void:
	var root := Node3D.new()
	root.name = "ShoreVegetation"
	add_child(root)
	var alder_texture := preload("res://assets/textures/bridge_shore/alder_bough.webp")
	var birch_texture := preload("res://assets/textures/bridge_shore/birch_bough.webp")
	var tree_sites := [
		Vector3(-13.3, 0.67, -6.0), Vector3(-16.8, 0.82, -9.6), Vector3(-19.1, 1.02, -6.7),
		Vector3(-14.8, 0.58, -11.0), Vector3(-19.0, 0.86, 4.2), Vector3(-22.1, 0.75, 6.4),
		Vector3(13.8, 0.72, -6.6), Vector3(16.0, 0.87, -8.8), Vector3(19.2, 1.04, -7.2),
		Vector3(18.6, 0.67, 5.4), Vector3(21.8, 0.93, 6.8), Vector3(16.8, 0.54, -12.7)
	]
	for index in tree_sites.size():
		var site: Vector3 = tree_sites[index]
		var species := index % 3
		var model: String = ["nature/PineTree_2.glb", "nature/BirchTree_3.glb", "nature/NormalTree_4.glb"][species]
		var tree := _spawn_glb(model, Riverbank.ground(site.x, site.z) - Vector3.UP * 0.09, fmod(43.0 + index * 116.0, 360.0), Vector3.ONE * site.y, root)
		if tree == null:
			continue
		for child: Node in tree.find_children("*", "MeshInstance3D", true, false):
			var part := child as MeshInstance3D
			for surface in part.mesh.get_surface_count():
				var material := part.get_active_material(surface) as StandardMaterial3D
				if material == null:
					continue
				if material.resource_name.to_lower().contains("leaves") or material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
					if species != 0:
						material.albedo_texture = birch_texture if species == 1 else alder_texture
					material.albedo_color = Color("#45666a") if species == 0 else Color("#b4b2a1")
					material.alpha_scissor_threshold = 0.38
					material.cull_mode = BaseMaterial3D.CULL_DISABLED
					material.backlight_enabled = true
					material.backlight = Color("#37362c")
				else:
					material.albedo_color = Color("#73817d")
	var stone_types := ["nature/Rock_1.glb", "nature/Rock_3.glb", "nature/Rock_2.glb"]
	for side: int in [-1, 1]:
		for index in 33:
			var z := -15.4 + index * 0.93
			if absf(z) < 3.1 or (side == 1 and absf(z - 5.4) < 1.35):
				continue
			var x := side * (Riverbank.shore_x(side, z) - 0.40 + sin(index * 2.93) * 0.93)
			var size_factor := 0.50 + absf(sin(index * 1.81)) * 0.93
			var boulder := _spawn_glb(stone_types[index % 3], Riverbank.ground(x, z) - Vector3.UP * 0.31, index * 47.0, Vector3(1.38, 0.68, 1.02) * size_factor, root)
			if boulder != null:
				for child: Node in boulder.find_children("*", "MeshInstance3D", true, false):
					var part := child as MeshInstance3D
					for surface in part.mesh.get_surface_count():
						part.set_surface_override_material(surface, null)
		for index in 26:
			var z := -13.8 + index * 0.95
			if absf(z) < 2.65 or (side == 1 and absf(z - 5.4) < 1.3):
				continue
			var x := side * (Riverbank.shore_x(side, z) + 1.48 + 1.14 * sin(index * 1.97))
			var shrub := index % 3 == 0
			var plant := "nature/Bush_Small.glb" if shrub else "nature/Grass_Small.glb"
			var tuft := _spawn_glb(plant, Riverbank.ground(x, z) - Vector3.UP * 0.04, index * 133.0, Vector3.ONE * (0.79 + 0.41 * absf(sin(index * 0.98))), root)
			if tuft == null:
				continue
			for child: Node in tuft.find_children("*", "MeshInstance3D", true, false):
				var part := child as MeshInstance3D
				var mat := part.get_active_material(0) as StandardMaterial3D
				if mat != null:
					mat.albedo_color = Color("#898774") if shrub else Color("#9f9766")
					if shrub:
						mat.albedo_texture = alder_texture

func _build_bridge_lamps_and_campfires() -> void:
	var root: Node3D = Node3D.new()
	root.name = "WroughtIronBridgeLamps"
	add_child(root)

	# Replace old yellow cube lampposts with Red Iron Town gooseneck hexagonal iron lanterns
	var lamps: Array = [
		[Vector3(-10.5, 0.0, -2.18), 1.0],
		[Vector3(-6.0, 0.0, -2.18), 1.0],
		[Vector3(0.0, 0.0, -2.18), 1.0],
		[Vector3(6.0, 0.0, -2.18), -1.0],
		[Vector3(10.5, 0.0, -2.18), -1.0],
	]
	for lp: Array in lamps:
		_add_bridge_lamp(lp[0] as Vector3, float(lp[1]), root)

	# Authentic Stone-Ring Log Campfire on West Bridgehead (-13.1, 0.0, 2.0)
	_add_stone_campfire(Vector3(-13.1, 0.0, 2.0), root)

# All five lanterns share these three surfaces, including brackets, ribs and bolts.
func _lamp_taper(part: SurfaceTool, start: Vector3, end: Vector3, foot_radius: float, head_radius: float, sides := 10) -> void:
	var axis := end - start
	var tube := CylinderMesh.new()
	tube.radial_segments = sides
	tube.rings = 0
	tube.bottom_radius = foot_radius
	tube.top_radius = head_radius
	tube.height = axis.length()
	var orientation := Basis(Quaternion(Vector3.UP, axis.normalized()))
	part.append_from(tube, 0, Transform3D(orientation, (start + end) * 0.5))

func _lamp_curve(part: SurfaceTool, line: Curve2D, radius: float) -> void:
	# Sweep a continuous hexagonal rod along the bend in the vertical plane.
	var rod := SurfaceTool.new()
	rod.begin(Mesh.PRIMITIVE_TRIANGLES)
	var intervals := ceili(line.get_baked_length() / 0.055)
	var previous := PackedVector3Array()
	for i in range(intervals + 1):
		var distance := line.get_baked_length() * i / intervals
		var centre := line.sample_baked(distance)
		var direction := line.sample_baked(distance + 0.008) - line.sample_baked(distance - 0.008)
		var normal := Vector3(-direction.y, direction.x, 0).normalized()
		var ring := PackedVector3Array()
		for j in 6:
			var angle := TAU * j / 6.0
			ring.append(Vector3(centre.x, centre.y, 0) + radius * (normal * cos(angle) + Vector3.BACK * sin(angle)))
		if i > 0:
			for j in 6:
				var k := (j + 1) % 6
				var face_normal := (previous[k] - previous[j]).cross(ring[j] - previous[j]).normalized()
				for point: Vector3 in [previous[j], ring[j], previous[k], ring[j], ring[k], previous[k]]:
					rod.set_normal(face_normal)
					rod.set_uv(Vector2.ZERO)
					rod.set_tangent(Plane(Vector3.FORWARD, 1.0))
					rod.add_vertex(point)
		previous = ring
	rod.index()
	part.append_from(rod.commit(), 0, Transform3D.IDENTITY)

func _bridge_lantern_mesh() -> ArrayMesh:
	var iron := SurfaceTool.new()
	var bronze := SurfaceTool.new()
	var panes := SurfaceTool.new()
	for part: SurfaceTool in [iron, bronze, panes]:
		part.begin(Mesh.PRIMITIVE_TRIANGLES)
	var patina := StandardMaterial3D.new()
	patina.albedo_color = Color("6e5137")
	patina.roughness = 0.62
	patina.metallic = 0.55
	var blacksmith := _mat_iron_dark.duplicate() as StandardMaterial3D
	blacksmith.albedo_color = Color("393637")
	blacksmith.metallic = 0.54
	blacksmith.roughness = 0.55
	iron.set_material(blacksmith)
	bronze.set_material(patina)

	# Two anchor courses, a flared foot and a tapered upper shaft.
	for section: Vector4 in [
		Vector4(0.002, 0.055, 0.21, 0.21), Vector4(0.055, 0.095, 0.18, 0.15),
		Vector4(0.095, 0.32, 0.142, 0.098), Vector4(0.32, 0.42, 0.115, 0.084),
		Vector4(0.42, 0.94, 0.076, 0.061), Vector4(0.94, 2.57, 0.061, 0.042),
	]:
		_lamp_taper(iron, Vector3.UP * section.x, Vector3.UP * section.y, section.z, section.w)
	for collar: Vector3 in [Vector3(0.09, 0.024, 0.16), Vector3(0.34, 0.035, 0.121), Vector3(0.91, 0.045, 0.081), Vector3(2.20, 0.045, 0.064), Vector3(2.52, 0.06, 0.063)]:
		_lamp_taper(bronze, Vector3.UP * collar.x, Vector3.UP * (collar.x + collar.y), collar.z, collar.z * 0.95)
	for i in 4:
		var angle := (i + 0.5) * PI * 0.5
		var bolt := Vector3(cos(angle) * 0.166, 0.053, sin(angle) * 0.166)
		_lamp_taper(bronze, bolt, bolt + Vector3.UP * 0.024, 0.025, 0.024, 6)

	var arm := Curve2D.new()
	arm.add_point(Vector2(0, 2.53), Vector2.ZERO, Vector2(0, 0.25))
	arm.add_point(Vector2(0.41, 2.95), Vector2(-0.19, 0), Vector2(0.15, 0))
	arm.add_point(Vector2(0.60, 2.73), Vector2(0, 0.12))
	_lamp_curve(iron, arm, 0.039)
	var brace := Curve2D.new()
	brace.add_point(Vector2(0.018, 2.22), Vector2.ZERO, Vector2(0.13, 0.0))
	brace.add_point(Vector2(0.23, 2.69), Vector2(-0.075, -0.12), Vector2(0.05, 0.085))
	brace.add_point(Vector2(0.34, 2.94), Vector2(0, -0.12))
	_lamp_curve(iron, brace, 0.024)

	# A hanging spindle, vented hood, paired rims and a finial close the lantern cage.
	var head := Vector3(0.60, 0, 0)
	for section: Vector4 in [
		Vector4(2.617, 2.75, 0.041, 0.032), Vector4(2.595, 2.66, 0.066, 0.049),
		Vector4(2.47, 2.615, 0.22, 0.048), Vector4(2.443, 2.48, 0.212, 0.226),
		Vector4(2.094, 2.132, 0.132, 0.15), Vector4(2.024, 2.096, 0.050, 0.13),
		Vector4(1.96, 2.038, 0.015, 0.048),
	]:
		_lamp_taper(iron, head + Vector3.UP * section.x, head + Vector3.UP * section.y, section.z, section.w, 6)
	for rim: Vector3 in [Vector3(2.438, 0.026, 0.20), Vector3(2.114, 0.025, 0.153), Vector3(2.645, 0.022, 0.055)]:
		_lamp_taper(bronze, head + Vector3.UP * rim.x, head + Vector3.UP * (rim.x + rim.y), rim.z, rim.z, 6)
	for i in 6:
		var dir := Vector3(sin(TAU * i / 6), 0, cos(TAU * i / 6))
		_lamp_taper(iron, head + dir * 0.139 + Vector3.UP * 2.12, head + dir * 0.182 + Vector3.UP * 2.45, 0.015, 0.016, 6)

	var warmth := Gradient.new()
	warmth.offsets = PackedFloat32Array([0.0, 0.44, 0.72, 1.0])
	warmth.colors = PackedColorArray([Color("db944b"), Color("ffe8a9"), Color("ffcc78"), Color("ca8240")])
	var glass_tone := GradientTexture2D.new()
	glass_tone.width = 8
	glass_tone.height = 64
	glass_tone.fill_from = Vector2(0.5, 0.0)
	glass_tone.fill_to = Vector2(0.5, 1.0)
	glass_tone.gradient = warmth
	var glass := StandardMaterial3D.new()
	glass.albedo_texture = glass_tone
	glass.emission_enabled = true
	glass.emission = Color.WHITE
	glass.emission_texture = glass_tone
	glass.emission_energy_multiplier = 0.86
	glass.roughness = 0.42
	panes.set_material(glass)
	_lamp_taper(panes, head + Vector3.UP * 2.12, head + Vector3.UP * 2.45, 0.136, 0.179, 6)

	var lantern_mesh := ArrayMesh.new()
	for part: SurfaceTool in [iron, bronze, panes]:
		part.commit(lantern_mesh)
	return lantern_mesh

func _add_bridge_lamp(pos: Vector3, arm_dir: float, parent: Node3D) -> void:
	var lamp := MeshInstance3D.new()
	lamp.name = "BridgeLantern"
	if _bridge_lamp_mesh == null:
		_bridge_lamp_mesh = _bridge_lantern_mesh()
	lamp.mesh = _bridge_lamp_mesh
	lamp.position = pos
	lamp.rotation.y = deg_to_rad(-12.0 if arm_dir > 0.0 else 192.0)
	parent.add_child(lamp)
	if pos.z > 1.8:
		_fg_occluders.append({"node": lamp, "center": pos + Vector3.UP * 1.3, "radius": 0.72})
	var head_pos := Vector3(0.60, 2.285, 0.0)

	var ol: OmniLight3D = OmniLight3D.new()
	ol.position = head_pos + Vector3(0.0, -0.04, 0.10)
	ol.light_color = Color(1.0, 0.78, 0.44, 1.0)
	ol.light_energy = 1.05
	ol.omni_range = 6.8
	ol.omni_attenuation = 1.40
	lamp.add_child(ol)
	_flicker_lights.append(ol)
	_flicker_base_energies.append(1.05)

	var spot: SpotLight3D = SpotLight3D.new()
	spot.position = head_pos + Vector3(0.0, -0.08, 0.0)
	spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	spot.light_color = Color(1.0, 0.76, 0.42, 1.0)
	spot.light_energy = 1.15
	spot.spot_range = 4.2
	spot.spot_angle = 42.0
	spot.spot_attenuation = 1.45
	lamp.add_child(spot)

func _add_stone_campfire(pos: Vector3, parent: Node3D) -> void:
	var cf: Node3D = Node3D.new()
	cf.position = pos
	parent.add_child(cf)
	for si: int in range(8):
		var ang: float = float(si) / 8.0 * TAU
		var st: MeshInstance3D = MeshInstance3D.new()
		var sbm: BoxMesh = BoxMesh.new()
		sbm.size = Vector3(0.18, 0.12, 0.15)
		sbm.material = _mat_stone_weathered
		st.mesh = sbm
		st.position = Vector3(cos(ang) * 0.34, 0.06, sin(ang) * 0.34)
		st.rotation_degrees.y = -rad_to_deg(ang)
		cf.add_child(st)
	var logs: Array[MeshInstance3D] = []
	for li: int in range(3):
		var log_m: MeshInstance3D = MeshInstance3D.new()
		var lcm: CylinderMesh = CylinderMesh.new()
		lcm.top_radius = 0.055
		lcm.bottom_radius = 0.06
		lcm.height = 0.48
		lcm.material = _mat_wood_dark
		log_m.mesh = lcm
		log_m.position = Vector3(0.0, 0.10, 0.0)
		log_m.rotation_degrees = Vector3(68.0, float(li) * 60.0, 12.0)
		cf.add_child(log_m)
		logs.append(log_m)
	var fl: OmniLight3D = OmniLight3D.new()
	fl.position = Vector3(0.0, 0.45, 0.0)
	fl.light_color = Color(1.0, 0.58, 0.22, 1.0)
	fl.light_energy = 2.4
	fl.omni_range = 7.5
	cf.add_child(fl)
	_flicker_lights.append(fl)
	_flicker_base_energies.append(2.4)

	var pt: GPUParticles3D = GPUParticles3D.new()
	pt.position = Vector3(0.0, 0.14, 0.0)
	pt.amount = 16
	pt.lifetime = 0.72
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 20.0
	pm.initial_velocity_min = 0.55
	pm.initial_velocity_max = 1.05
	pm.gravity = Vector3(0.0, 0.45, 0.0)
	pt.process_material = pm
	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(0.14, 0.14)
	var fmat: StandardMaterial3D = StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fmat.albedo_color = Color(1.0, 0.62, 0.22, 0.92)
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	qm.material = fmat
	pt.draw_pass_1 = qm
	cf.add_child(pt)
	PixelBurnFx.upgrade_stone_campfire(logs, pt, true)

func _frame_vista_for_camera(mode: Hd2dCameraRig.Mode) -> void:
	if _vista_material == null:
		return
	# Frame the castle between the initiative rail and the bridge in the tactical shot.
	var tactical := mode == Hd2dCameraRig.Mode.TACTICS
	var arc := deg_to_rad(65.0 if tactical else 132.0)
	var framing := Vector2(deg_to_rad(11.0), 0.25) if tactical else Vector2(0.0, 1.0)
	var radius_scale := 0.52 if tactical else 1.0
	_vista_ring.scale = Vector3(radius_scale, 1.0, radius_scale)
	_vista_ring.position.z = _vista_shape.y * (1.0 - radius_scale)
	var shape := _vista_shape
	shape.x *= radius_scale
	_river_material.set_shader_parameter("vista_shape", shape)
	for material: ShaderMaterial in [_vista_material, _river_material]:
		material.set_shader_parameter("vista_arc", arc)
		material.set_shader_parameter("vista_framing", framing)

func _build_twilight_vista_and_mist() -> void:
	var root: Node3D = Node3D.new()
	root.name = "TwilightVistaBackdrop"
	add_child(root)

	# 1. Curved HD-2D panoramic cyclorama behind the gorge river (replaces scaled low-poly rocks & blocky towers)
	if ResourceLoader.exists("res://shaders/hd2d_bridge_backdrop.gdshader"):
		var bmat: ShaderMaterial = ShaderMaterial.new()
		# The ring surrounds the camera. Distance sorting its centre can cover distant flares.
		bmat.render_priority = Material.RENDER_PRIORITY_MIN
		bmat.shader = load("res://shaders/hd2d_bridge_backdrop.gdshader") as Shader
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs: int = 112
		var radius: float = 60.0
		var y_bottom: float = -3.4
		var y_top: float = 28.5
		var center_z: float = 6.0
		var river := get_node("RiverSurface") as MeshInstance3D
		var water := river.get_active_material(0) as ShaderMaterial
		_vista_shape = Vector4(radius, center_z, y_bottom, y_top - y_bottom)
		_vista_material = bmat
		_river_material = water
		var painting := water.get_shader_parameter("vista_tex") as Texture2D
		bmat.set_shader_parameter("use_vista_tex", painting != null)
		bmat.set_shader_parameter("vista_tex", painting)

		for i: int in range(segs):
			var u0: float = float(i) / float(segs)
			var u1: float = float(i + 1) / float(segs)
			var a0: float = (u0 - 0.5) * TAU
			var a1: float = (u1 - 0.5) * TAU
			var x0: float = sin(a0) * radius
			var z0: float = center_z - cos(a0) * radius
			var x1: float = sin(a1) * radius
			var z1: float = center_z - cos(a1) * radius
			var v00 := Vector3(x0, y_bottom, z0)
			var v10 := Vector3(x1, y_bottom, z1)
			var v01 := Vector3(x0, y_top, z0)
			var v11 := Vector3(x1, y_top, z1)
			st.set_uv(Vector2(u0, 1.0)); st.add_vertex(v00)
			st.set_uv(Vector2(u1, 1.0)); st.add_vertex(v10)
			st.set_uv(Vector2(u1, 0.0)); st.add_vertex(v11)
			st.set_uv(Vector2(u0, 1.0)); st.add_vertex(v00)
			st.set_uv(Vector2(u1, 0.0)); st.add_vertex(v11)
			st.set_uv(Vector2(u0, 0.0)); st.add_vertex(v01)
		var vista_mi: MeshInstance3D = MeshInstance3D.new()
		vista_mi.name = "TwilightCyclorama"
		vista_mi.mesh = st.commit()
		vista_mi.material_override = bmat
		vista_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(vista_mi)
		_vista_ring = vista_mi
		_frame_vista_for_camera(Hd2dCameraRig.Mode.EXPLORE)

	# 2. Layered drifting twilight river mist ribbons veiling the water-to-mountain horizon seam
	if ResourceLoader.exists("res://shaders/hd2d_river_mist.gdshader"):
		var mist_shader: Shader = load("res://shaders/hd2d_river_mist.gdshader") as Shader
		var mist_layers: Array = [
			[Vector3(0.0, -1.6, -18.0), Vector2(64.0, 6.5), 0.22, 0.020, 3.2],
			[Vector3(4.0, -1.2, -33.0), Vector2(88.0, 9.5), 0.34, -0.015, 2.6],
			[Vector3(0.0, -0.6, -47.0), Vector2(112.0, 13.5), 0.48, 0.011, 2.1],
		]
		for idx: int in range(mist_layers.size()):
			var cfg: Array = mist_layers[idx]
			var mmat: ShaderMaterial = ShaderMaterial.new()
			mmat.shader = mist_shader
			mmat.set_shader_parameter("mist_color", Color("#465868"))
			mmat.set_shader_parameter("warm_tint", Color("#626e75"))
			mmat.set_shader_parameter("opacity", float(cfg[2]))
			mmat.set_shader_parameter("drift_speed", float(cfg[3]))
			mmat.set_shader_parameter("noise_scale", float(cfg[4]))
			var mmi: MeshInstance3D = MeshInstance3D.new()
			mmi.name = "RiverMistLayer_%d" % idx
			var qm: QuadMesh = QuadMesh.new()
			qm.size = cfg[1] as Vector2
			qm.material = mmat
			mmi.mesh = qm
			mmi.position = cfg[0] as Vector3
			mmi.rotation_degrees = Vector3(-12.0, 0.0, 0.0)
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mmi)
