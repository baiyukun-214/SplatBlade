extends Node3D
class_name RedIronTownBuilder

# Builds Act I: Octopath Traveler II-inspired Compact Deep-Perspective Red Iron Town (~56m x 32m walkable hub)
# Features:
#   - Matte weathered cobblestone + central concentric stone plaza shader (hd2d_town_cobble.gdshader)
#   - Raised stone curbstones & carved low southern stone balustrade framing the foreground
#   - Central northern grand staircase avenue ascending to Guild Terrace + layered distant rooftops & misty dusk peaks
#   - Curved wrought-iron gooseneck street lamps with hexagonal iron-framed lanterns (zero glowing yellow cubes!)
#   - Mullioned dark-oak window grids, stone-ring log campfires, striped cloth awnings, chalkboard signs & flowerboxes
#   - Sightline-clean south canal promenade & lakeside dock (tall foliage pushed strictly outside the foreground camera corridor)

var _scene_cache: Dictionary = {}
var _facade_materials := {}
var _flicker_lights: Array[OmniLight3D] = []
var _flicker_base_energies: Array[float] = []
var _fg_occluders: Array[Dictionary] = []
var _hero_ref: Node3D
var _molten_mat: StandardMaterial3D
var _cobble_shader_mat: ShaderMaterial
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
var _roof_slate_tex: Texture2D
var _roof_slate_nrm: Texture2D

static var _pixel_foliage_mats: Dictionary = {}

const ORE_CART := Vector3(-6.05, 0.0, -1.36)
const LIFT_POS := Vector3(4.38, 0.0, -3.98)
const LIFT_LANDING := LIFT_POS + Vector3(0, 0, 2.05)

# Static circular obstacle exclusions (x, z, radius) inside compact walkable zones
const STATIC_OBSTACLES: Array = [
	# Great Forge hearth & anvil/trough apron (-6.8, -4.4)
	[-6.8, -4.4, 2.25],
	[-9.1, -3.5, 0.85],
	[-4.6, -3.5, 0.80],
	# Central Plaza Bounty Board & barrels (6.6, -3.2)
	[6.6, -3.2, 1.05],
	[7.75, -3.0, 0.65],
	[LIFT_POS.x, LIFT_POS.z, 1.40],
	[ORE_CART.x, ORE_CART.z, 0.91],
	# West Market stalls, crates & wagons
	[-14.8, -2.5, 1.05],
	[-21.8, -2.5, 1.05],
	[-26.2, 0.55, 0.90],
	[-13.4, -2.9, 0.65],
	[-22.5, 2.8, 0.85],
	# East Quarter stalls, crates & wagons
	[14.8, -2.5, 1.05],
	[21.8, -2.5, 1.05],
	[26.2, 0.55, 0.90],
	[13.4, -2.9, 0.65],
	[22.5, 2.8, 0.85],
	# South Promenade & Lakeside Stone-Ring Campfires
	[-1.2, 8.8, 0.85],
	[9.8, 18.4, 0.85],
	# Wrought-iron gooseneck street lamps along main street & central stairs
	[-24.0, -1.5, 0.40],
	[-15.0, -1.5, 0.40],
	[-8.5, -1.5, 0.40],
	[8.5, -1.5, 0.40],
	[15.0, -1.5, 0.40],
	[24.0, -1.5, 0.40],
	[-2.8, -4.1, 0.38],
	[2.8, -4.1, 0.38],
	[-9.0, 6.2, 0.40],
	[9.0, 6.2, 0.40],
	[-6.2, 9.85, 0.38],
	[2.65, 15.45, 0.38],
	# Central Plaza Street Benches along inner stone balustrade
	[-7.6, 4.35, 0.70],
	[7.6, 4.35, 0.70],
	[-18.8, 4.35, 0.70],
	[18.8, 4.35, 0.70],
	# South Lakeside Benches & Street Lamps
	[-11.2, 19.6, 0.70],
	[11.8, 19.6, 0.70],
	[-17.8, 16.5, 0.40],
	[17.8, 16.5, 0.40],
	[-27.4, 2.2, 0.40],
	[27.4, 2.2, 0.40],
]

static func get_ground_y(pos: Vector3) -> float:
	var x: float = pos.x
	var z: float = pos.z
	if z <= -8.6:
		return 1.95
	if absf(x) <= 2.65 and z < -4.0 and z > -8.6:
		var t_step: float = clampf((-4.0 - z) / 4.6, 0.0, 1.0)
		return t_step * 1.95
	if z > 10.0 and z < 15.2:
		var bt: float = (z - 10.0) / 5.2
		return sin(bt * PI) * 0.46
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

	# Compact Main Street & Central Plaza (55m wide)
	if x >= -27.5 and x <= 27.5 and z >= -3.9 and z <= 4.7:
		return true
	# Doorway recesses along north main street
	for door_x: float in [-18.6, -11.8, 11.8, 18.6]:
		if absf(x - door_x) <= 1.25 and z >= -4.45 and z <= -3.4:
			return true
	# Central Northern Grand Staircase Avenue
	if absf(x) <= 2.45 and z >= -8.8 and z <= -3.7:
		return true
	# Elevated North Guild Terrace (+1.95m)
	if x >= -20.0 and x <= 20.0 and z >= -10.9 and z <= -8.5:
		return true
	if absf(x - 8.2) <= 1.6 and z >= -12.0 and z <= -8.5:
		return true
	# Southern Stair Crosswalks through Foreground Stone Balustrade
	if absf(x) <= 2.8 and z >= 4.4 and z <= 6.8:
		return true
	if absf(x + 14.0) <= 2.1 and z >= 4.4 and z <= 6.8:
		return true
	if absf(x - 14.0) <= 2.1 and z >= 4.4 and z <= 6.8:
		return true
	# South Canal Promenade
	if x >= -26.0 and x <= 26.0 and z >= 6.4 and z <= 9.7:
		return true
	# 3 Arched Timber Canal Footbridges (X = -14, 0, +14)
	for bx: float in [-14.0, 0.0, 14.0]:
		if absf(x - bx) <= 1.95 and z >= 9.5 and z <= 15.8:
			return true
	# Lakeside Park & Pier (sightline-clean south bank)
	if x >= -24.0 and x <= 24.0 and z >= 15.5 and z <= 20.5:
		return true
	if x >= -8.4 and x <= -5.2 and z >= 14.0 and z <= 16.0:
		return true
	return false

func _make_pbr_mat(base_name: String, tint: Color, uv_scale: Vector3, rough_val: float = 0.84, triplanar: bool = true) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough_val
	m.metallic = 0.0
	m.metallic_specular = 0.25
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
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
		m.normal_scale = 0.92
	if ResourceLoader.exists(rgh):
		m.roughness_texture = load(rgh) as Texture2D
	return m

func _make_village_2k_mat(tex_prefix: String, tint: Color, uv_scale: Vector3, rough_val: float = 0.84, triplanar: bool = true) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough_val
	m.metallic = 0.0
	m.metallic_specular = 0.26
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.uv1_triplanar = triplanar
	m.uv1_scale = uv_scale
	var alb: String = "res://assets/models/village/" + tex_prefix + "_BaseColor.png"
	var nrm: String = "res://assets/models/village/" + tex_prefix + "_Normal.png"
	var rgh: String = "res://assets/models/village/" + tex_prefix + "_Roughness.png"
	var orm: String = "res://assets/models/village/" + tex_prefix + "_ORM.png"
	if ResourceLoader.exists(alb):
		m.albedo_texture = load(alb) as Texture2D
	if ResourceLoader.exists(nrm):
		m.normal_enabled = true
		m.normal_texture = load(nrm) as Texture2D
		m.normal_scale = 0.72
	if ResourceLoader.exists(rgh):
		m.roughness_texture = load(rgh) as Texture2D
	elif ResourceLoader.exists(orm):
		m.roughness_texture = load(orm) as Texture2D
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.ao_enabled = true
		m.ao_texture = load(orm) as Texture2D
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	return m

func _ready() -> void:
	# The bridge shares the base resource. Keep the valley's aerial perspective local.
	var world := get_node_or_null("../WorldEnvironment") as WorldEnvironment
	if world != null and world.environment != null:
		var dusk := world.environment.duplicate() as Environment
		dusk.fog_enabled = true
		dusk.fog_mode = Environment.FOG_MODE_DEPTH
		dusk.fog_depth_begin = 15.0
		dusk.fog_depth_end = 47.0
		dusk.fog_depth_curve = 1.25
		dusk.fog_density = 0.62
		dusk.fog_light_color = Color("727ba6")
		dusk.fog_light_energy = 0.66
		dusk.fog_sky_affect = 0.18
		dusk.glow_intensity = 0.44
		dusk.glow_hdr_threshold = 1.09
		world.environment = dusk
	_mat_window_warm = StandardMaterial3D.new()
	_mat_window_warm.albedo_color = Color(0.95, 0.72, 0.36, 1.0)
	_mat_window_warm.roughness = 0.72
	_mat_window_warm.emission_enabled = true
	_mat_window_warm.emission = Color(0.96, 0.64, 0.26, 1.0)
	_mat_window_warm.emission_energy_multiplier = 1.15

	_mat_window_dim = StandardMaterial3D.new()
	_mat_window_dim.albedo_color = Color(0.28, 0.23, 0.19, 1.0)
	_mat_window_dim.roughness = 0.88
	_mat_window_dim.emission_enabled = true
	_mat_window_dim.emission = Color(0.46, 0.32, 0.16, 1.0)
	_mat_window_dim.emission_energy_multiplier = 0.42

	_mat_interior_dark = StandardMaterial3D.new()
	_mat_interior_dark.albedo_color = Color(0.08, 0.08, 0.09, 1.0)
	_mat_interior_dark.roughness = 0.96

	_mat_iron_dark = StandardMaterial3D.new()
	_mat_iron_dark.albedo_color = Color(0.14, 0.15, 0.18, 1.0)
	_mat_iron_dark.metallic = 0.72
	_mat_iron_dark.roughness = 0.46

	_mat_lantern_glass = StandardMaterial3D.new()
	_mat_lantern_glass.albedo_color = Color(1.0, 0.84, 0.50, 1.0)
	_mat_lantern_glass.roughness = 0.35
	_mat_lantern_glass.emission_enabled = true
	_mat_lantern_glass.emission = Color(1.0, 0.72, 0.32, 1.0)
	_mat_lantern_glass.emission_energy_multiplier = 2.15

	# Cool weathered slate & warm oak PBR materials (cool stone vs warm lanterns)
	_mat_stone_wall = _make_village_2k_mat("T_RockTrim", Color(0.56, 0.58, 0.62, 1.0), Vector3(0.48, 0.48, 0.48), 0.88, true)
	_mat_stone_step = _make_village_2k_mat("T_RockTrim", Color(0.58, 0.60, 0.64, 1.0), Vector3(0.60, 0.60, 0.60), 0.86, true)
	_mat_wood_plank = _make_village_2k_mat("T_WoodTrim", Color(0.54, 0.42, 0.32, 1.0), Vector3(0.55, 0.55, 0.55), 0.82, true)
	_mat_wood_dark = _make_village_2k_mat("T_WoodTrim", Color(0.32, 0.24, 0.18, 1.0), Vector3(0.60, 0.60, 0.60), 0.88, true)
	if ResourceLoader.exists("res://assets/models/village/T_RockTrim_BaseColor.png"):
		_roof_slate_tex = load("res://assets/models/village/T_RockTrim_BaseColor.png") as Texture2D
	if ResourceLoader.exists("res://assets/models/village/T_RockTrim_Normal.png"):
		_roof_slate_nrm = load("res://assets/models/village/T_RockTrim_Normal.png") as Texture2D

	_build_compact_ground_and_curbs()
	_build_central_great_forge()
	_build_mine_lift()
	_build_north_avenue_and_skyline()
	_build_west_ore_market_quarter()
	_build_east_tavern_and_workshop_quarter()
	_build_south_canal_and_lakeside_park()
	_build_street_lamps_and_distant_horizon()
	_batch_masonry()
	_facade_materials.clear()
	add_child(preload("res://scripts/RedIronStreets.gd").new())
	var hoist := preload("res://scripts/TownHoist.gd").new()
	add_child(hoist)
	hoist.install(ORE_CART, LIFT_POS)

func _batch_masonry() -> void:
	# Only opaque, static, leaf meshes. Bucket by district-sized cells to retain
	# frustum culling and keep local lights near their original geometry.
	var groups := {}
	for node in find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.get_child_count() or not mi.mesh or mi.skin or mi.material_overlay:
			continue
		if mi.mesh.get_surface_count() != 1 or mi.transparency > 0. or mi.visibility_range_end > 0.:
			continue
		var m := mi.get_active_material(0) as StandardMaterial3D
		if not m or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
			continue
		var t := mi.global_transform
		if t.basis.determinant() <= 0.: continue
		var zone := Vector2i(floori(t.origin.x / 9.), floori(t.origin.z / 9.))
		var key := [zone, mi.cast_shadow, mi.layers, m]
		# Preserve local UV projection by grouping like-sized parts only.
		if mi.mesh is BoxMesh:
			key.append((mi.mesh as BoxMesh).size)
		else:
			key.append(mi.mesh)
		if not groups.has(key): groups[key] = []
		groups[key].append(mi)
	var inv := global_transform.affine_inverse()
	for key in groups:
		var pieces: Array = groups[key]
		if pieces.size() < 3: continue
		var sample := pieces[0] as MeshInstance3D
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = sample.mesh
		batch.instance_count = pieces.size()
		var cluster := MultiMeshInstance3D.new()
		cluster.multimesh = batch
		cluster.cast_shadow = sample.cast_shadow
		cluster.layers = sample.layers
		cluster.material_override = sample.get_active_material(0)
		add_child(cluster)
		for i in pieces.size():
			var source := pieces[i] as MeshInstance3D
			batch.set_instance_transform(i, inv * source.global_transform)
			source.hide()
			source.queue_free()

func _process(delta: float) -> void:
	_time += delta
	for i: int in range(_flicker_lights.size()):
		var l: OmniLight3D = _flicker_lights[i]
		if l != null:
			var base_e: float = _flicker_base_energies[i]
			l.light_energy = base_e + sin(_time * 5.8 + float(i) * 1.7) * (base_e * 0.08)
	if _molten_mat != null:
		_molten_mat.emission_energy_multiplier = 3.2 + sin(_time * 4.2) * 0.48
	if _hero_ref == null:
		_hero_ref = get_parent().get_node_or_null("Party/HeroAsh") as Node3D
	var cam := get_viewport().get_camera_3d()
	if cam != null and _hero_ref != null and not _fg_occluders.is_empty():
		var forward := -cam.global_basis.z
		var cam_pos := cam.global_position
		var focus_dist := cam_pos.distance_to(_hero_ref.global_position + Vector3.UP * 0.85)
		for item: Dictionary in _fg_occluders:
			var node := item["node"] as Node3D
			if not is_instance_valid(node):
				continue
			var center := item["center"] as Vector3
			var rad := float(item["radius"])
			var off := center - cam_pos
			var proj := off.dot(forward)
			var lateral := absf(off.dot(cam.global_basis.x))
			node.visible = not (proj > 0.45 and proj < focus_dist - 0.55 and lateral < rad + 0.90)

func _register_flicker_light(light_node: OmniLight3D, base_energy: float) -> void:
	_flicker_lights.append(light_node)
	_flicker_base_energies.append(base_energy)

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
		PipelineGuard.drain()

	var inst: Node3D = packed.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, rot_deg_y, 0.0)
	inst.scale = sc
	var is_shutter: bool = rel_path.to_lower().contains("shutter")
	var is_roof: bool = rel_path.to_lower().contains("roof")
	_apply_octopath_matte_style(inst, is_roof, is_shutter)
	if parent != null:
		parent.add_child(inst)
	else:
		add_child(inst)
	return inst

func _apply_octopath_matte_style(node: Node, is_roof_branch: bool = false, is_shutter_branch: bool = false) -> void:
	var n_lower: String = node.name.to_lower()
	var roof_flag: bool = is_roof_branch or n_lower.contains("roof") or n_lower.contains("tile")
	var shutter_flag: bool = is_shutter_branch or n_lower.contains("shutter")
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.mesh != null:
			var scount: int = mi.mesh.get_surface_count()
			for i: int in range(scount):
				var mat: Material = mi.get_active_material(i)
				if mat is StandardMaterial3D:
					var style_key := [mat, roof_flag, shutter_flag]
					if _facade_materials.has(style_key):
						mi.set_surface_override_material(i, _facade_materials[style_key])
						continue
					var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					dup.metallic = 0.0
					dup.metallic_specular = 0.25
					var m_name: String = dup.resource_name.to_lower()
					if shutter_flag or m_name.contains("shutter"):
						# Heritage forest-green wooden shutters
						dup.albedo_color = Color(0.22, 0.36, 0.27, 1.0)
						dup.roughness = 0.78
					elif roof_flag or m_name.contains("roof") or m_name.contains("roundtile"):
						# Deep cold slate-blue Tudor roof shingles
						if _roof_slate_tex != null:
							dup.albedo_texture = _roof_slate_tex
						if _roof_slate_nrm != null:
							dup.normal_texture = _roof_slate_nrm
						dup.albedo_color = Color(0.18, 0.24, 0.35, 1.0)
						dup.roughness = 0.80
					elif m_name.contains("plaster"):
						# Clean bright ivory-cream medieval half-timbered upper plaster
						dup.albedo_color = Color(0.92, 0.90, 0.86, 1.0)
						dup.roughness = 0.88
					elif m_name.contains("uneven") or m_name.contains("brick") or m_name.contains("rock"):
						# Low-saturation weathered cool grey-taupe lower masonry
						dup.albedo_color = Color(0.56, 0.58, 0.62, 1.0)
						dup.roughness = 0.88
					else:
						dup.albedo_color = dup.albedo_color * Color(0.80, 0.78, 0.75, 1.0)
						dup.roughness = maxf(dup.roughness, 0.80)
					_facade_materials[style_key] = dup
					mi.set_surface_override_material(i, dup)
	for child: Node in node.get_children():
		_apply_octopath_matte_style(child, roof_flag, shutter_flag)

func _build_detailed_house(pos: Vector3, rot_y: float, two_story: bool, parent: Node3D, enterable: bool = false, awning_col: Color = Color(0.68, 0.26, 0.22, 1.0), has_props: bool = true) -> void:
	var h: Node3D = Node3D.new()
	h.position = pos
	h.rotation_degrees.y = rot_y
	parent.add_child(h)

	# Unified Ground Floor: weathered grey-brown uneven stone masonry + arched timber door + forest-green shutters
	_spawn_model("village/Wall_UnevenBrick_Door_Round.gltf", Vector3(0.0, 0.0, 1.2), 0.0, Vector3.ONE, h)
	_spawn_model("village/Door_2_Round.gltf", Vector3(0.0, 0.0, 1.16), 0.0, Vector3.ONE, h)
	_spawn_model("village/Wall_UnevenBrick_Window_Wide_Round.gltf", Vector3(-2.0, 0.0, 1.2), 0.0, Vector3.ONE, h)
	_spawn_model("village/Wall_UnevenBrick_Window_Wide_Round.gltf", Vector3(2.0, 0.0, 1.2), 0.0, Vector3.ONE, h)
	_spawn_model("village/WindowShutters_Wide_Round_Open.gltf", Vector3(-2.0, 0.0, 1.22), 0.0, Vector3.ONE, h)
	_spawn_model("village/WindowShutters_Wide_Round_Open.gltf", Vector3(2.0, 0.0, 1.22), 0.0, Vector3.ONE, h)

	_spawn_model("village/Wall_UnevenBrick_Straight.gltf" if ResourceLoader.exists("res://assets/models/village/Wall_UnevenBrick_Straight.gltf") else "village/Wall_Plaster_Straight.gltf", Vector3(-3.0, 0.0, -0.2), 90.0, Vector3.ONE, h)
	_spawn_model("village/Wall_UnevenBrick_Straight.gltf" if ResourceLoader.exists("res://assets/models/village/Wall_UnevenBrick_Straight.gltf") else "village/Wall_Plaster_Straight.gltf", Vector3(3.0, 0.0, -0.2), -90.0, Vector3.ONE, h)
	_spawn_model("village/Prop_Vine1.gltf", Vector3(-2.75, 0.22, 1.32), 0.0, Vector3(0.95, 0.95, 0.95), h)

	var interior_h: float = 5.05 if two_story else 2.60
	var backing: MeshInstance3D = MeshInstance3D.new()
	var back_box: BoxMesh = BoxMesh.new()
	back_box.size = Vector3(5.65, interior_h, 2.2)
	back_box.material = _mat_interior_dark
	backing.mesh = back_box
	backing.position = Vector3(0.0, interior_h * 0.5, -0.15)
	h.add_child(backing)

	# Mullioned amber windows (no flat glowing slabs!)
	_add_recessed_window_glow(Vector3(-2.0, 1.24, 1.06), h, true)
	_add_recessed_window_glow(Vector3(2.0, 1.24, 1.06), h, enterable)

	if has_props:
		_add_window_flowerbox(Vector3(-2.0, 0.78, 1.42), h)
		_add_window_flowerbox(Vector3(2.0, 0.78, 1.42), h)
		if awning_col.a > 0.05:
			_add_shop_awning(Vector3(-1.85, 2.15, 1.56), 2.1, awning_col, h)
		_add_chalkboard_sign(Vector3(1.12, 0.0, 1.65), -14.0, h)
		_add_produce_crates(Vector3(-1.35, 0.0, 1.56), h)

	if enterable:
		var step: MeshInstance3D = MeshInstance3D.new()
		var step_bm: BoxMesh = BoxMesh.new()
		step_bm.size = Vector3(1.56, 0.14, 0.70)
		step_bm.material = _mat_stone_step
		step.mesh = step_bm
		step.position = Vector3(0.0, 0.07, 1.50)
		h.add_child(step)

		# Small wrought-iron wall-mounted hex lantern beside door
		_add_wall_lantern(Vector3(0.78, 2.12, 1.32), h, 1.20, 6.0)

	var roof_y: float = 2.7
	if two_story:
		_spawn_model("village/Wall_Plaster_WoodGrid.gltf", Vector3(-2.0, 2.55, 1.3), 0.0, Vector3.ONE, h)
		_spawn_model("village/Wall_Plaster_Window_Wide_Round.gltf", Vector3(0.0, 2.55, 1.3), 0.0, Vector3.ONE, h)
		_spawn_model("village/Wall_Plaster_WoodGrid.gltf", Vector3(2.0, 2.55, 1.3), 0.0, Vector3.ONE, h)
		_spawn_model("village/WindowShutters_Wide_Round_Open.gltf", Vector3(0.0, 2.55, 1.32), 0.0, Vector3.ONE, h)
		_spawn_model("village/Balcony_Simple_Straight.gltf", Vector3(0.0, 2.55, 1.95), 0.0, Vector3.ONE, h)
		_add_recessed_window_glow(Vector3(0.0, 3.74, 1.14), h, true)
		_add_window_flowerbox(Vector3(0.0, 3.24, 1.68), h)
		roof_y = 5.15

	var roof_inst: Node3D = _spawn_model("village/Roof_RoundTiles_6x8.gltf", Vector3(0.0, roof_y, -0.4), 90.0, Vector3.ONE, h)
	if roof_inst != null:
		_apply_octopath_matte_style(roof_inst, true, false)
	var dormer: Node3D = _spawn_model("village/Roof_Dormer_RoundTile.gltf", Vector3(1.35, roof_y + 0.55, 0.95), 0.0, Vector3(0.95, 0.95, 0.95), h)
	if dormer != null:
		_apply_octopath_matte_style(dormer, true, false)
	_spawn_model("village/Prop_Chimney2.gltf", Vector3(-1.5, roof_y + 0.45, -0.4), 0.0, Vector3(0.95, 1.05, 0.95), h)

func _add_recessed_window_glow(pos: Vector3, parent: Node3D, bright: bool) -> void:
	var win_root: Node3D = Node3D.new()
	win_root.position = pos
	parent.add_child(win_root)

	var mi: MeshInstance3D = MeshInstance3D.new()
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.76, 0.80)
	q.material = _mat_window_warm if bright else _mat_window_dim
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	win_root.add_child(mi)

	# Dark oak cross mullions + outer window frame in front of warm glass
	var mullion_v: MeshInstance3D = MeshInstance3D.new()
	var mv_bm: BoxMesh = BoxMesh.new()
	mv_bm.size = Vector3(0.045, 0.82, 0.035)
	mv_bm.material = _mat_wood_dark
	mullion_v.mesh = mv_bm
	mullion_v.position = Vector3(0.0, 0.0, 0.024)
	win_root.add_child(mullion_v)

	for hy: float in [-0.12, 0.16]:
		var mullion_h: MeshInstance3D = MeshInstance3D.new()
		var mh_bm: BoxMesh = BoxMesh.new()
		mh_bm.size = Vector3(0.78, 0.042, 0.035)
		mh_bm.material = _mat_wood_dark
		mullion_h.mesh = mh_bm
		mullion_h.position = Vector3(0.0, hy, 0.024)
		win_root.add_child(mullion_h)

# Raised smelting hall in the sightline under the guild arch. The openings,
# sawtooth roof and iron tie rods are actual geometry at the far end of the valley.
func _build_foundry(block: Callable, brass: Material) -> void:
	var facade := Vector3(0, 0.85, -20.60)
	block.call(facade + Vector3(0, 2.18, -1.9), Vector3(6.34, 4.36, 3.8), _mat_stone_wall)
	for i in range(-2, 3):
		var base := facade + Vector3(i * 1.21, 1.52, 0.04)
		var peak := 1.68 + (2 - absi(i)) * 0.34
		block.call(base + Vector3.UP * peak * 0.5, Vector3(1.04, peak, 0.12), _mat_wood_dark)
		for j in 3:
			var pane := base + Vector3(0.29 * (j - 1), peak * 0.5, 0.075)
			block.call(pane, Vector3(0.235, peak - 0.19, 0.045), _mat_window_dim if (i + j) % 4 == 0 else _mat_window_warm)
		for h in [0.34, 0.68]:
			block.call(base + Vector3(0, peak * h, 0.12), Vector3(1.0, 0.067, 0.07), _mat_iron_dark)
		block.call(base + Vector3(0, -0.08, 0.08), Vector3(1.17, 0.15, 0.32), _mat_stone_step)
		block.call(base + Vector3(0, peak + 0.05, 0.07), Vector3(1.18, 0.11, 0.33), _mat_iron_dark)
	for side: float in [-1.0, 1.0]:
		var roof := facade + Vector3(side * 1.73, 4.72, -1.85)
		block.call(roof, Vector3(3.76, 0.26, 4.85), _mat_iron_dark, -side * 0.35)
		block.call(roof + Vector3(0, -0.08, 2.44), Vector3(3.75, 0.14, 0.14), brass, -side * 0.35)
		for k in 3:
			block.call(facade + Vector3(side * (0.60 + k * 1.21), 2.22, 0.16), Vector3(0.12, 4.48, 0.26), _mat_wood_dark)
		var flue := facade + Vector3(side * 2.13, 0, -1.87)
		var height := 7.0 if side < 0 else 6.1
		block.call(flue + Vector3.UP * height * 0.5, Vector3(0.84, height, 0.84), _mat_stone_wall)
		for h: float in [height - 1.05, height - 0.23, height]:
			block.call(flue + Vector3.UP * h, Vector3(1.04, 0.14, 1.04), _mat_iron_dark)
		block.call(flue + Vector3.UP * (height - 0.12), Vector3(0.96, 0.13, 0.96), _mat_window_dim)
	block.call(facade + Vector3(0, 4.21, 0.25), Vector3(6.50, 0.17, 0.36), _mat_wood_dark)

# The canopy sags between supports. Sew the scalloped valance to the same front
# edge so that even close rail-level dialogue shots have no seams between strips.
func _awning_mesh(width: float, stripe: Color) -> ArrayMesh:
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dye := StandardMaterial3D.new()
	dye.vertex_color_use_as_albedo = true
	dye.cull_mode = BaseMaterial3D.CULL_DISABLED
	dye.roughness = 0.96
	cloth.set_material(dye)
	for i in 36:
		var cream := floori(float(i) / 6.0) % 2 == 1
		cloth.set_color((Color("d7bc8e") if cream else stripe).srgb_to_linear())
		for j in 5:
			for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
				var u := (i + corner.x) / 36.0
				var v := minf(1.0, (j + corner.y) * 0.25)
				var sag := 0.09 * sin(PI * u) + 0.018 * sin(u * TAU * 6.0)
				var y := 0.12 - v * 0.40 - sag * v - 0.07 * sin(PI * v)
				if j + corner.y > 4:
					y -= 0.10 + 0.09 * absf(sin(u * PI * 6.0))
				cloth.add_vertex(Vector3((u - 0.5) * width, y, v * 0.94 - 0.12))
	cloth.generate_normals()
	cloth.index()
	return cloth.commit()

func _add_shop_awning(pos: Vector3, width: float, stripe_col: Color, parent: Node3D) -> void:
	var aw: Node3D = Node3D.new()
	aw.position = pos
	parent.add_child(aw)
	var canopy := MeshInstance3D.new()
	canopy.mesh = _awning_mesh(width, stripe_col)
	aw.add_child(canopy)

	for sx: float in [-width * 0.45, width * 0.45]:
		var brace: MeshInstance3D = MeshInstance3D.new()
		var br_m: BoxMesh = BoxMesh.new()
		br_m.size = Vector3(0.045, 0.045, 0.64)
		br_m.material = _mat_iron_dark
		brace.mesh = br_m
		brace.position = Vector3(sx, -0.26, 0.16)
		brace.rotation_degrees.x = -34.0
		aw.add_child(brace)

func _add_window_flowerbox(pos: Vector3, parent: Node3D) -> void:
	var fb: Node3D = Node3D.new()
	fb.position = pos
	parent.add_child(fb)

	var box_mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.84, 0.18, 0.24)
	bm.material = _mat_wood_dark
	box_mi.mesh = bm
	fb.add_child(box_mi)

	var leaf_mat: StandardMaterial3D = StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.24, 0.44, 0.22, 1.0)
	leaf_mat.roughness = 0.88
	var flower_red: StandardMaterial3D = StandardMaterial3D.new()
	flower_red.albedo_color = Color(0.82, 0.32, 0.24, 1.0)
	flower_red.roughness = 0.82
	var flower_gold: StandardMaterial3D = StandardMaterial3D.new()
	flower_gold.albedo_color = Color(0.92, 0.72, 0.26, 1.0)
	flower_gold.roughness = 0.82

	var bush: MeshInstance3D = MeshInstance3D.new()
	var bsm: BoxMesh = BoxMesh.new()
	bsm.size = Vector3(0.76, 0.14, 0.18)
	bsm.material = leaf_mat
	bush.mesh = bsm
	bush.position = Vector3(0.0, 0.12, 0.0)
	fb.add_child(bush)

	for fi: int in range(5):
		var fl: MeshInstance3D = MeshInstance3D.new()
		var fl_m: BoxMesh = BoxMesh.new()
		fl_m.size = Vector3(0.08, 0.08, 0.08)
		fl_m.material = flower_red if fi % 2 == 0 else flower_gold
		fl.mesh = fl_m
		fl.position = Vector3(-0.28 + float(fi) * 0.14, 0.19, 0.03 * (1.0 if fi % 2 == 0 else -1.0))
		fl.rotation_degrees.y = float(fi) * 28.0
		fb.add_child(fl)

func _add_chalkboard_sign(pos: Vector3, rot_y: float, parent: Node3D) -> void:
	var sign_root: Node3D = Node3D.new()
	sign_root.position = pos
	sign_root.rotation_degrees.y = rot_y
	parent.add_child(sign_root)

	var slate_mat: StandardMaterial3D = StandardMaterial3D.new()
	slate_mat.albedo_color = Color(0.14, 0.16, 0.18, 1.0)
	slate_mat.roughness = 0.90

	for side_dir: float in [-1.0, 1.0]:
		var leg: MeshInstance3D = MeshInstance3D.new()
		var lm: BoxMesh = BoxMesh.new()
		lm.size = Vector3(0.46, 0.72, 0.04)
		lm.material = _mat_wood_plank
		leg.mesh = lm
		leg.position = Vector3(0.0, 0.35, side_dir * 0.11)
		leg.rotation_degrees.x = side_dir * 14.0
		sign_root.add_child(leg)

	var board: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.38, 0.50, 0.025)
	bm.material = slate_mat
	board.mesh = bm
	board.position = Vector3(0.0, 0.42, 0.13)
	board.rotation_degrees.x = 14.0
	sign_root.add_child(board)

func _add_produce_crates(pos: Vector3, parent: Node3D) -> void:
	var grp: Node3D = Node3D.new()
	grp.position = pos
	parent.add_child(grp)

	var crate: MeshInstance3D = MeshInstance3D.new()
	var cm: BoxMesh = BoxMesh.new()
	cm.size = Vector3(0.56, 0.36, 0.42)
	cm.material = _mat_wood_plank
	crate.mesh = cm
	crate.position = Vector3(0.0, 0.18, 0.0)
	crate.rotation_degrees.y = 8.0
	grp.add_child(crate)

	var apple_mat: StandardMaterial3D = StandardMaterial3D.new()
	apple_mat.albedo_color = Color(0.76, 0.24, 0.18, 1.0)
	apple_mat.roughness = 0.72
	var citrus_mat: StandardMaterial3D = StandardMaterial3D.new()
	citrus_mat.albedo_color = Color(0.88, 0.56, 0.18, 1.0)
	citrus_mat.roughness = 0.74

	for px: float in [-0.14, 0.0, 0.14]:
		var fruit: MeshInstance3D = MeshInstance3D.new()
		var fm: SphereMesh = SphereMesh.new()
		fm.radius = 0.075
		fm.height = 0.14
		fm.material = apple_mat if px <= 0.0 else citrus_mat
		fruit.mesh = fm
		fruit.position = Vector3(px, 0.38, 0.02)
		grp.add_child(fruit)

func _build_hex_lantern_head(parent: Node3D, head_pos: Vector3, scale_mul: float = 1.0) -> void:
	var head: Node3D = Node3D.new()
	head.position = head_pos
	head.scale = Vector3.ONE * scale_mul
	parent.add_child(head)

	# Hexagonal lantern roof cap
	var cap: MeshInstance3D = MeshInstance3D.new()
	var cap_m: CylinderMesh = CylinderMesh.new()
	cap_m.top_radius = 0.03
	cap_m.bottom_radius = 0.21
	cap_m.height = 0.14
	cap_m.radial_segments = 6
	cap_m.material = _mat_iron_dark
	cap.mesh = cap_m
	cap.position = Vector3(0.0, 0.20, 0.0)
	head.add_child(cap)

	# Finial tip
	var finial: MeshInstance3D = MeshInstance3D.new()
	var fin_m: SphereMesh = SphereMesh.new()
	fin_m.radius = 0.04
	fin_m.height = 0.08
	fin_m.material = _mat_iron_dark
	finial.mesh = fin_m
	finial.position = Vector3(0.0, 0.29, 0.0)
	head.add_child(finial)

	# Warm amber hexagonal glass core
	var glass: MeshInstance3D = MeshInstance3D.new()
	var gl_m: CylinderMesh = CylinderMesh.new()
	gl_m.top_radius = 0.135
	gl_m.bottom_radius = 0.105
	gl_m.height = 0.26
	gl_m.radial_segments = 6
	gl_m.material = _mat_lantern_glass
	glass.mesh = gl_m
	glass.position = Vector3(0.0, 0.01, 0.0)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(glass)

	# Iron base dish
	var dish: MeshInstance3D = MeshInstance3D.new()
	var dish_m: CylinderMesh = CylinderMesh.new()
	dish_m.top_radius = 0.14
	dish_m.bottom_radius = 0.06
	dish_m.height = 0.09
	dish_m.radial_segments = 6
	dish_m.material = _mat_iron_dark
	dish.mesh = dish_m
	dish.position = Vector3(0.0, -0.15, 0.0)
	head.add_child(dish)

	# 4 dark wrought-iron vertical cage struts framing the warm lantern glass
	for idx: int in range(4):
		var ang: float = float(idx) * PI * 0.5 + PI * 0.25
		var strut: MeshInstance3D = MeshInstance3D.new()
		var st_m: CylinderMesh = CylinderMesh.new()
		st_m.top_radius = 0.014
		st_m.bottom_radius = 0.014
		st_m.height = 0.29
		st_m.material = _mat_iron_dark
		strut.mesh = st_m
		strut.position = Vector3(cos(ang) * 0.135, 0.01, sin(ang) * 0.135)
		head.add_child(strut)

func _add_wall_lantern(pos: Vector3, parent: Node3D, energy: float = 1.7, rng: float = 8.0) -> void:
	var wl: Node3D = Node3D.new()
	wl.position = pos
	parent.add_child(wl)

	var arm: MeshInstance3D = MeshInstance3D.new()
	var arm_m: BoxMesh = BoxMesh.new()
	arm_m.size = Vector3(0.055, 0.055, 0.36)
	arm_m.material = _mat_iron_dark
	arm.mesh = arm_m
	arm.position = Vector3(0.0, 0.16, 0.16)
	wl.add_child(arm)

	var brace: MeshInstance3D = MeshInstance3D.new()
	var br_m: BoxMesh = BoxMesh.new()
	br_m.size = Vector3(0.04, 0.04, 0.28)
	br_m.material = _mat_iron_dark
	brace.mesh = br_m
	brace.position = Vector3(0.0, 0.06, 0.12)
	brace.rotation_degrees.x = -38.0
	wl.add_child(brace)

	_build_hex_lantern_head(wl, Vector3(0.0, -0.04, 0.32), 0.72)

	var dl: OmniLight3D = OmniLight3D.new()
	dl.position = Vector3(0.0, -0.08, 0.48)
	dl.light_color = Color(1.0, 0.80, 0.48, 1.0)
	dl.light_energy = energy
	dl.omni_range = rng
	dl.omni_attenuation = 1.35
	wl.add_child(dl)
	_register_flicker_light(dl, energy)

func _add_warm_lamp(pos: Vector3, parent: Node3D, energy: float = 1.75, rng: float = 8.5, arm_dir_x: float = 1.0) -> void:
	# Ornate Medieval Wrought-Iron Gooseneck Lamp Post + Hexagonal Lantern (replaces plain pole + yellow box!)
	var lamp: Node3D = Node3D.new()
	lamp.position = pos
	parent.add_child(lamp)
	if pos.z >= 5.0:
		_fg_occluders.append({"node": lamp, "center": pos + Vector3.UP * 1.4, "radius": 0.78})

	var plinth: MeshInstance3D = MeshInstance3D.new()
	var pl_m: CylinderMesh = CylinderMesh.new()
	pl_m.top_radius = 0.11
	pl_m.bottom_radius = 0.17
	pl_m.height = 0.34
	pl_m.radial_segments = 8
	pl_m.material = _mat_iron_dark
	plinth.mesh = pl_m
	plinth.position = Vector3(0.0, 0.17, 0.0)
	lamp.add_child(plinth)

	var pole: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.040
	cm.bottom_radius = 0.065
	cm.height = 2.55
	cm.radial_segments = 10
	cm.material = _mat_iron_dark
	pole.mesh = cm
	pole.position = Vector3(0.0, 1.44, 0.0)
	lamp.add_child(pole)

	var collar: MeshInstance3D = MeshInstance3D.new()
	var col_m: TorusMesh = TorusMesh.new()
	col_m.inner_radius = 0.04
	col_m.outer_radius = 0.085
	col_m.material = _mat_iron_dark
	collar.mesh = col_m
	collar.position = Vector3(0.0, 2.38, 0.0)
	lamp.add_child(collar)

	# Curved gooseneck wrought-iron bracket arm
	var arm_rise: MeshInstance3D = MeshInstance3D.new()
	var ar_m: CylinderMesh = CylinderMesh.new()
	ar_m.top_radius = 0.028
	ar_m.bottom_radius = 0.034
	ar_m.height = 0.44
	ar_m.material = _mat_iron_dark
	arm_rise.mesh = ar_m
	arm_rise.position = Vector3(arm_dir_x * 0.12, 2.84, 0.0)
	arm_rise.rotation_degrees.z = -arm_dir_x * 32.0
	lamp.add_child(arm_rise)

	var arm_tip: MeshInstance3D = MeshInstance3D.new()
	var at_m: CylinderMesh = CylinderMesh.new()
	at_m.top_radius = 0.022
	at_m.bottom_radius = 0.028
	at_m.height = 0.38
	at_m.material = _mat_iron_dark
	arm_tip.mesh = at_m
	arm_tip.position = Vector3(arm_dir_x * 0.36, 2.94, 0.0)
	arm_tip.rotation_degrees.z = -arm_dir_x * 110.0
	lamp.add_child(arm_tip)

	var scroll_ring: MeshInstance3D = MeshInstance3D.new()
	var sr_m: TorusMesh = TorusMesh.new()
	sr_m.inner_radius = 0.06
	sr_m.outer_radius = 0.088
	sr_m.material = _mat_iron_dark
	scroll_ring.mesh = sr_m
	scroll_ring.rotation_degrees.x = 90.0
	scroll_ring.position = Vector3(arm_dir_x * 0.18, 2.66, 0.0)
	lamp.add_child(scroll_ring)

	_build_hex_lantern_head(lamp, Vector3(arm_dir_x * 0.50, 2.64, 0.0), 0.96)

	var ol: OmniLight3D = OmniLight3D.new()
	ol.position = Vector3(arm_dir_x * 0.50, 2.52, 0.18)
	ol.light_color = Color(1.0, 0.80, 0.48, 1.0)
	ol.light_energy = energy
	ol.omni_range = rng
	ol.omni_attenuation = 1.35
	lamp.add_child(ol)
	_register_flicker_light(ol, energy)

	# Downward warm-gold ground light pool right beneath each lantern
	var pool_spot: SpotLight3D = SpotLight3D.new()
	pool_spot.position = Vector3(arm_dir_x * 0.50, 2.38, 0.0)
	pool_spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	pool_spot.light_color = Color(1.0, 0.76, 0.40, 1.0)
	pool_spot.light_energy = 2.2
	pool_spot.spot_range = 4.6
	pool_spot.spot_angle = 48.0
	pool_spot.spot_attenuation = 1.45
	pool_spot.shadow_enabled = false
	lamp.add_child(pool_spot)

func _add_campfire(pos: Vector3, parent: Node3D) -> void:
	# Authentic stone-ring & crossed-log campfire (eliminates rotating yellow cube!)
	var cf: Node3D = Node3D.new()
	cf.position = pos
	parent.add_child(cf)

	for si: int in range(8):
		var ang: float = float(si) * PI * 0.25
		var rock: MeshInstance3D = MeshInstance3D.new()
		var rm: BoxMesh = BoxMesh.new()
		rm.size = Vector3(0.22, 0.16, 0.18)
		rm.material = _mat_stone_wall
		rock.mesh = rm
		rock.position = Vector3(cos(ang) * 0.44, 0.08, sin(ang) * 0.44)
		rock.rotation_degrees.y = rad_to_deg(ang) + float(si) * 11.0
		cf.add_child(rock)

	var ember_mat: StandardMaterial3D = StandardMaterial3D.new()
	ember_mat.albedo_color = Color(0.24, 0.09, 0.05, 1.0)
	ember_mat.emission_enabled = true
	ember_mat.emission = Color(0.95, 0.36, 0.10, 1.0)
	ember_mat.emission_energy_multiplier = 1.45

	var ember_bed: MeshInstance3D = MeshInstance3D.new()
	var em_c: CylinderMesh = CylinderMesh.new()
	em_c.top_radius = 0.28
	em_c.bottom_radius = 0.32
	em_c.height = 0.06
	em_c.material = ember_mat
	ember_bed.mesh = em_c
	ember_bed.position = Vector3(0.0, 0.03, 0.0)
	cf.add_child(ember_bed)

	var char_mat: StandardMaterial3D = StandardMaterial3D.new()
	char_mat.albedo_color = Color(0.18, 0.13, 0.10, 1.0)
	char_mat.roughness = 0.94
	for li: int in range(4):
		var ang_l: float = float(li) * PI * 0.25 + 0.3
		var wood_log: MeshInstance3D = MeshInstance3D.new()
		var lm: CylinderMesh = CylinderMesh.new()
		lm.top_radius = 0.055
		lm.bottom_radius = 0.07
		lm.height = 0.64
		lm.material = char_mat
		wood_log.mesh = lm
		wood_log.position = Vector3(cos(ang_l) * 0.08, 0.16, sin(ang_l) * 0.08)
		wood_log.rotation_degrees = Vector3(58.0, rad_to_deg(ang_l), 0.0)
		cf.add_child(wood_log)

	var flames: GPUParticles3D = GPUParticles3D.new()
	flames.position = Vector3(0.0, 0.16, 0.0)
	flames.amount = 24
	flames.lifetime = 0.95
	var f_pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	f_pm.direction = Vector3(0.0, 1.0, 0.0)
	f_pm.spread = 20.0
	f_pm.initial_velocity_min = 0.65
	f_pm.initial_velocity_max = 1.35
	f_pm.gravity = Vector3(0.0, 0.30, 0.0)
	f_pm.scale_min = 0.65
	f_pm.scale_max = 1.35
	flames.process_material = f_pm
	var fq: QuadMesh = QuadMesh.new()
	fq.size = Vector2(0.14, 0.18)
	var f_mat: StandardMaterial3D = StandardMaterial3D.new()
	f_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	f_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	f_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	f_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	f_mat.albedo_texture = _make_soft_particle_tex()
	f_mat.albedo_color = Color(1.0, 0.58, 0.20, 0.90)
	fq.material = f_mat
	flames.draw_pass_1 = fq
	cf.add_child(flames)

	var camp_light: OmniLight3D = OmniLight3D.new()
	camp_light.position = Vector3(0.0, 0.85, 0.0)
	camp_light.light_color = Color(1.0, 0.70, 0.36, 1.0)
	camp_light.light_energy = 1.45
	camp_light.omni_range = 6.8
	camp_light.omni_attenuation = 1.30
	cf.add_child(camp_light)
	_register_flicker_light(camp_light, 1.45)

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
	cream_mat.albedo_color = Color(0.84, 0.79, 0.70, 1.0)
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

	_add_produce_crates(Vector3(-0.48, 0.78, 0.08), st)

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
	paper_mat.albedo_color = Color(0.88, 0.82, 0.66, 1.0)
	paper_mat.roughness = 0.88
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
	steel_mat.albedo_color = Color(0.70, 0.74, 0.78, 1.0)
	steel_mat.metallic = 0.82
	steel_mat.roughness = 0.32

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

func _add_street_bench(pos: Vector3, rot_y: float, parent: Node3D) -> void:
	var b: Node3D = Node3D.new()
	b.position = pos
	b.rotation_degrees.y = rot_y
	parent.add_child(b)

	for sz: float in [-0.12, 0.04, 0.18]:
		var slat: MeshInstance3D = MeshInstance3D.new()
		var sm: BoxMesh = BoxMesh.new()
		sm.size = Vector3(1.36, 0.055, 0.12)
		sm.material = _mat_wood_plank
		slat.mesh = sm
		slat.position = Vector3(0.0, 0.42, sz)
		b.add_child(slat)

	for by: float in [0.64, 0.82]:
		var back_slat: MeshInstance3D = MeshInstance3D.new()
		var bsm: BoxMesh = BoxMesh.new()
		bsm.size = Vector3(1.36, 0.11, 0.05)
		bsm.material = _mat_wood_plank
		back_slat.mesh = bsm
		back_slat.position = Vector3(0.0, by, 0.24 + (by - 0.64) * 0.12)
		back_slat.rotation_degrees.x = -10.0
		b.add_child(back_slat)

	for sx: float in [-0.58, 0.58]:
		for lz: float in [-0.15, 0.19]:
			var leg: MeshInstance3D = MeshInstance3D.new()
			var lm: BoxMesh = BoxMesh.new()
			lm.size = Vector3(0.06, 0.42, 0.06)
			lm.material = _mat_iron_dark
			leg.mesh = lm
			leg.position = Vector3(sx, 0.21, lz)
			b.add_child(leg)

		var back_post: MeshInstance3D = MeshInstance3D.new()
		var bpm: BoxMesh = BoxMesh.new()
		bpm.size = Vector3(0.06, 0.48, 0.06)
		bpm.material = _mat_iron_dark
		back_post.mesh = bpm
		back_post.position = Vector3(sx, 0.64, 0.23)
		back_post.rotation_degrees.x = -10.0
		b.add_child(back_post)

		var arm: MeshInstance3D = MeshInstance3D.new()
		var am: BoxMesh = BoxMesh.new()
		am.size = Vector3(0.065, 0.05, 0.40)
		am.material = _mat_iron_dark
		arm.mesh = am
		arm.position = Vector3(sx, 0.56, 0.02)
		b.add_child(arm)

func _apply_dark_foliage_style(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			for i: int in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(i)
				if mat is StandardMaterial3D:
					var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					var c: Color = dup.albedo_color
					var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
					var desaturated: Color = c.lerp(Color(lum, lum, lum, c.a), 0.44)
					dup.albedo_color = Color(desaturated.r * 0.42, desaturated.g * 0.48, desaturated.b * 0.40, desaturated.a)
					dup.roughness = 0.93
					dup.metallic = 0.0
					mi.set_surface_override_material(i, dup)
	for c: Node in node.get_children():
		_apply_dark_foliage_style(c)

static func _get_pixel_foliage_mat(variant: String) -> StandardMaterial3D:
	if _pixel_foliage_mats.has(variant):
		return _pixel_foliage_mats[variant] as StandardMaterial3D
	var w: int = 38 if variant != "grass" else 34
	var h: int = 28 if variant != "grass" else 22
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var col_outline: Color = Color(0.08, 0.12, 0.09, 1.0)
	var col_shadow: Color = Color(0.14, 0.20, 0.14, 1.0)
	var col_mid: Color = Color(0.20, 0.28, 0.19, 1.0)
	var col_hi: Color = Color(0.28, 0.36, 0.25, 1.0)
	var col_flower: Color = Color(0.74, 0.82, 0.90, 1.0) if variant == "flower_grass" else Color(0.76, 0.72, 0.62, 1.0)
	var mask: Array = []
	for py: int in range(h):
		var row: Array = []
		for px: int in range(w):
			row.append(0)
		mask.append(row)

	if variant == "grass" or variant == "flower_grass":
		# 16-bit tufted wild grass blades with crisp 1px dark silhouette
		var blades: Array = [
			[6, -3, 12], [11, -1, 15], [16, 0, 18], [21, 1, 16], [26, 3, 12],
			[9, -2, 10], [19, 2, 11], [24, 2, 9]
		]
		for bi: int in range(blades.size()):
			var bx0: int = int(blades[bi][0])
			var lean: int = int(blades[bi][1])
			var bh: int = int(blades[bi][2])
			for step: int in range(bh):
				var sy: int = h - 2 - step
				if sy < 1 or sy >= h - 1:
					continue
				var frac: float = float(step) / float(maxi(bh, 1))
				var sx: int = clampi(bx0 + int(round(float(lean) * frac)), 2, w - 3)
				var bw: int = 2 if frac < 0.55 else 1
				for dx: int in range(-bw + 1, bw):
					var px_i: int = clampi(sx + dx, 1, w - 2)
					mask[sy][px_i] = 3 if frac > 0.65 else (2 if frac > 0.25 else 1)
	else:
		# Irregular multi-lobed pixel bush silhouette (flat ground base + organic leaf clusters)
		var lobes: Array = [
			[Vector2(19.0, 16.0), 10.5, 8.2],
			[Vector2(11.0, 18.5), 7.8, 6.8],
			[Vector2(27.0, 18.5), 7.8, 6.8],
			[Vector2(15.5, 11.5), 6.8, 6.2],
			[Vector2(22.5, 12.2), 6.5, 5.8],
		]
		for py: int in range(2, h - 1):
			for px: int in range(2, w - 2):
				var hit: bool = false
				var upper_score: float = 0.0
				for lb: Array in lobes:
					var c: Vector2 = lb[0] as Vector2
					var rx: float = float(lb[1])
					var ry: float = float(lb[2])
					var nx: float = (float(px) - c.x) / rx
					var ny: float = (float(py) - c.y) / ry
					var d2: float = nx * nx + ny * ny
					var ripple: float = sin(float(px) * 1.3 + float(py) * 0.9) * 0.14
					if d2 <= 1.0 + ripple:
						hit = true
						upper_score = maxf(upper_score, (c.y - float(py)) / ry)
				if hit:
					if py >= h - 4:
						mask[py][px] = 1
					elif upper_score > 0.30 or ((px * 5 + py * 3) % 11 == 0 and py < h - 8):
						mask[py][px] = 3
					else:
						mask[py][px] = 2

	# 1px crisp Octopath-style dark outline around filled pixels
	for py: int in range(h):
		for px: int in range(w):
			var v: int = int(mask[py][px])
			if v > 0:
				continue
			var near_fill: bool = false
			for oy: int in [-1, 0, 1]:
				for ox: int in [-1, 0, 1]:
					if ox == 0 and oy == 0:
						continue
					var ny: int = py + oy
					var nx: int = px + ox
					if ny >= 0 and ny < h and nx >= 0 and nx < w and int(mask[ny][nx]) > 0:
						near_fill = true
						break
				if near_fill:
					break
			if near_fill:
				img.set_pixel(px, py, col_outline)

	for py: int in range(h):
		for px: int in range(w):
			var v: int = int(mask[py][px])
			if v == 1:
				img.set_pixel(px, py, col_shadow)
			elif v == 2:
				img.set_pixel(px, py, col_mid)
			elif v == 3:
				img.set_pixel(px, py, col_hi)

	# Tiny muted pixel blossoms on flower_grass or non-berry shrub accents
	if variant == "flower_grass":
		for fp: Vector2i in [Vector2i(11, 8), Vector2i(17, 5), Vector2i(23, 9), Vector2i(14, 12)]:
			if fp.x >= 1 and fp.x < w - 1 and fp.y >= 1 and fp.y < h - 1:
				img.set_pixel(fp.x, fp.y, col_flower)
				img.set_pixel(fp.x + 1, fp.y, col_flower)
	elif variant == "shrub":
		for fp: Vector2i in [Vector2i(14, 11), Vector2i(23, 13), Vector2i(18, 17)]:
			img.set_pixel(fp.x, fp.y, col_flower)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.92
	mat.metallic = 0.0
	mat.metallic_specular = 0.14
	_pixel_foliage_mats[variant] = mat
	return mat

static func build_pixel_bush(variant: String, bush_scale: float, parent: Node3D, seed_idx: int = 0) -> Node3D:
	var holder: Node3D = Node3D.new()
	holder.scale = Vector3.ONE * bush_scale
	holder.rotation_degrees.y = float((seed_idx * 37) % 360)
	parent.add_child(holder)
	var mat: StandardMaterial3D = _get_pixel_foliage_mat(variant)
	var qw: float = 0.88 if variant != "grass" else 0.72
	var qh: float = 0.64 if variant != "grass" else 0.46
	var angles: Array[float] = [0.0, 58.0, -58.0]
	for i: int in range(angles.size()):
		var mi: MeshInstance3D = MeshInstance3D.new()
		var qm: QuadMesh = QuadMesh.new()
		qm.size = Vector2(qw, qh)
		qm.material = mat
		mi.mesh = qm
		mi.rotation_degrees = Vector3(-12.0, angles[i], 0.0)
		mi.position = Vector3(0.0, qh * 0.46, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		holder.add_child(mi)
	return holder

func _add_corner_shrub(rel_path: String, pos: Vector3, rot_y: float, sc: Vector3, parent: Node3D) -> void:
	var inst: Node3D = _spawn_model(rel_path, pos, rot_y, sc, parent)
	if inst != null:
		_apply_dark_foliage_style(inst)

func _add_curb_line(x0: float, x1: float, z: float, parent: Node3D, height: float = 0.075, depth: float = 0.28) -> void:
	var span: float = absf(x1 - x0)
	if span < 0.2:
		return
	var curb: MeshInstance3D = MeshInstance3D.new()
	var cbm: BoxMesh = BoxMesh.new()
	cbm.size = Vector3(span, height, depth)
	cbm.material = _mat_stone_step
	curb.mesh = cbm
	curb.position = Vector3((x0 + x1) * 0.5, height * 0.5, z)
	parent.add_child(curb)

func _add_carved_balustrade_span(x0: float, x1: float, z: float, parent: Node3D) -> void:
	var span_w: float = absf(x1 - x0)
	if span_w < 0.3:
		return
	var mid_x: float = (x0 + x1) * 0.5

	var curb: MeshInstance3D = MeshInstance3D.new()
	var cbm: BoxMesh = BoxMesh.new()
	cbm.size = Vector3(span_w, 0.42, 0.42)
	cbm.material = _mat_stone_wall
	curb.mesh = cbm
	curb.position = Vector3(mid_x, 0.21, z)
	parent.add_child(curb)

	var cap: MeshInstance3D = MeshInstance3D.new()
	var cap_bm: BoxMesh = BoxMesh.new()
	cap_bm.size = Vector3(span_w + 0.16, 0.11, 0.54)
	cap_bm.material = _mat_stone_step
	cap.mesh = cap_bm
	cap.position = Vector3(mid_x, 0.47, z)
	parent.add_child(cap)

	for ex: float in [x0, x1]:
		var pier_p: MeshInstance3D = MeshInstance3D.new()
		var pbm: BoxMesh = BoxMesh.new()
		pbm.size = Vector3(0.56, 0.72, 0.56)
		pbm.material = _mat_stone_wall
		pier_p.mesh = pbm
		pier_p.position = Vector3(ex, 0.36, z)
		parent.add_child(pier_p)

		var pier_cap: MeshInstance3D = MeshInstance3D.new()
		var pc_bm: BoxMesh = BoxMesh.new()
		pc_bm.size = Vector3(0.66, 0.10, 0.66)
		pc_bm.material = _mat_stone_step
		pier_cap.mesh = pc_bm
		pier_cap.position = Vector3(ex, 0.76, z)
		parent.add_child(pier_cap)

func _build_compact_ground_and_curbs() -> void:
	var root: Node3D = Node3D.new()
	root.name = "TownGround"
	add_child(root)

	# Cool weathered fine-stone street + subtle cobblestone base (leaves Z in [10.0, 15.2] open as canal trench!)
	var plaza_mat: Material
	var cobble_alb_tex: Texture2D = null
	var cobble_nrm_tex: Texture2D = null
	var alb_path: String = "res://assets/models/village/T_UnevenBrick_BaseColor.png"
	var nrm_path: String = "res://assets/models/village/T_UnevenBrick_Normal.png"
	if not ResourceLoader.exists(alb_path):
		alb_path = "res://assets/textures/stone_cobble_albedo.png"
	if not ResourceLoader.exists(nrm_path):
		nrm_path = "res://assets/textures/stone_cobble_normal.png"
	if ResourceLoader.exists(alb_path):
		cobble_alb_tex = load(alb_path) as Texture2D
	if ResourceLoader.exists(nrm_path):
		cobble_nrm_tex = load(nrm_path) as Texture2D

	if ResourceLoader.exists("res://shaders/hd2d_town_cobble.gdshader"):
		_cobble_shader_mat = ShaderMaterial.new()
		_cobble_shader_mat.shader = load("res://shaders/hd2d_town_cobble.gdshader") as Shader
		if cobble_alb_tex != null:
			_cobble_shader_mat.set_shader_parameter("cobble_albedo", cobble_alb_tex)
		if cobble_nrm_tex != null:
			_cobble_shader_mat.set_shader_parameter("cobble_normal", cobble_nrm_tex)
		_cobble_shader_mat.set_shader_parameter("cobble_uv_scale", 0.56)
		plaza_mat = _cobble_shader_mat
	else:
		plaza_mat = _make_pbr_mat("stone_cobble", Color(0.56, 0.58, 0.62, 1.0), Vector3(32.0, 20.0, 1.0), 0.86, false)

	# Keep cobblestone strictly inside fortified east/west town gates (X in [-30, +30]), and cover outer flanks with dark forest earth!
	var north_floor_mi: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(60.0, 28.0)
	pm.material = plaza_mat
	north_floor_mi.mesh = pm
	north_floor_mi.position = Vector3(0.0, 0.0, -4.0)
	north_floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(north_floor_mi)

	var wild_mat: StandardMaterial3D = _make_pbr_mat("grass_moss", Color(0.18, 0.21, 0.17, 1.0), Vector3(14.0, 14.0, 1.0), 0.95, false)
	for wx: float in [-44.0, 44.0]:
		var wild_mi: MeshInstance3D = MeshInstance3D.new()
		var wpm: PlaneMesh = PlaneMesh.new()
		wpm.size = Vector2(28.0, 30.0)
		wpm.material = wild_mat
		wild_mi.mesh = wpm
		wild_mi.position = Vector3(wx, -0.015, -4.5)
		wild_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(wild_mi)

	# Flush-blended 1.6cm central concentric stone medallion disc centered under party spawn (0.0, 0.008, 1.6)
	if ResourceLoader.exists("res://shaders/hd2d_plaza_medallion.gdshader"):
		var med_mat: ShaderMaterial = ShaderMaterial.new()
		med_mat.shader = load("res://shaders/hd2d_plaza_medallion.gdshader") as Shader
		if cobble_alb_tex != null:
			med_mat.set_shader_parameter("cobble_albedo", cobble_alb_tex)
		if cobble_nrm_tex != null:
			med_mat.set_shader_parameter("cobble_normal", cobble_nrm_tex)
		med_mat.set_shader_parameter("plaza_center", Vector2(0.0, 1.6))
		med_mat.set_shader_parameter("plaza_radius", 4.15)
		var med_mi: MeshInstance3D = MeshInstance3D.new()
		var med_cm: CylinderMesh = CylinderMesh.new()
		med_cm.top_radius = 4.15
		med_cm.bottom_radius = 4.20
		med_cm.height = 0.016
		med_cm.radial_segments = 64
		med_cm.material = med_mat
		med_mi.mesh = med_cm
		med_mi.position = Vector3(0.0, 0.008, 1.6)
		med_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(med_mi)

	var canal_bed_mi: MeshInstance3D = MeshInstance3D.new()
	var cb_pm: PlaneMesh = PlaneMesh.new()
	cb_pm.size = Vector2(116.0, 7.0)
	var bed_mat: StandardMaterial3D = _make_pbr_mat("stone_cobble", Color(0.08, 0.14, 0.18, 1.0), Vector3(36.0, 2.2, 1.0), 0.94, false)
	cb_pm.material = bed_mat
	canal_bed_mi.mesh = cb_pm
	canal_bed_mi.position = Vector3(0.0, -0.78, 12.6)
	canal_bed_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(canal_bed_mi)

	# South Lakeside Mossy Grasslands (Z from +15.2 to +26.2) — muted desaturated twilight moss tone
	var garden_mi: MeshInstance3D = MeshInstance3D.new()
	var gm: PlaneMesh = PlaneMesh.new()
	gm.size = Vector2(116.0, 14.0)
	var gmat: StandardMaterial3D = _make_pbr_mat("grass_moss", Color(0.20, 0.24, 0.19, 1.0), Vector3(36.0, 5.5, 1.0), 0.94, false)
	gm.material = gmat
	garden_mi.mesh = gm
	garden_mi.position = Vector3(0.0, 0.012, 22.2)
	garden_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(garden_mi)

	# Lakeside promenade stone walkway ribbon (matching south bank stone path)
	var lakeside_walk: MeshInstance3D = MeshInstance3D.new()
	var lw_bm: BoxMesh = BoxMesh.new()
	lw_bm.size = Vector3(52.0, 0.04, 3.8)
	lw_bm.material = _mat_stone_step
	lakeside_walk.mesh = lw_bm
	lakeside_walk.position = Vector3(0.0, 0.02, 18.0)
	root.add_child(lakeside_walk)

	# Raised 3D stone curbstones (6-8cm high) framing sidewalks & central avenue (replaces flat strip meshes!)
	_add_curb_line(-27.0, -3.2, -3.55, root, 0.075, 0.26)
	_add_curb_line(3.2, 27.0, -3.55, root, 0.075, 0.26)
	_add_curb_line(-27.0, -16.2, 4.72, root, 0.07, 0.24)
	_add_curb_line(-11.8, -2.9, 4.72, root, 0.07, 0.24)
	_add_curb_line(2.9, 11.8, 4.72, root, 0.07, 0.24)
	_add_curb_line(16.2, 27.0, 4.72, root, 0.07, 0.24)
	_add_curb_line(-26.0, 26.0, 6.32, root, 0.07, 0.24)
	_add_curb_line(-24.0, 24.0, 16.05, root, 0.07, 0.24)
	_add_curb_line(-24.0, 24.0, 19.95, root, 0.07, 0.24)

	# Foreground low carved stone balustrade along Z = 5.25 with 3 wide stair openings (-14, 0, +14)
	for seg: Array in [[-27.0, -16.3], [-11.7, -2.9], [2.9, 11.7], [16.3, 27.0]]:
		_add_carved_balustrade_span(float(seg[0]), float(seg[1]), 5.25, root)

	# Wide low stone steps descending from main plaza to South Canal Promenade
	for step_x: float in [-14.0, 0.0, 14.0]:
		var st_w: float = 5.6 if absf(step_x) < 0.5 else 4.2
		var step_m: MeshInstance3D = MeshInstance3D.new()
		var sbm: BoxMesh = BoxMesh.new()
		sbm.size = Vector3(st_w, 0.06, 0.92)
		sbm.material = _mat_stone_step
		step_m.mesh = sbm
		step_m.position = Vector3(step_x, 0.03, 5.45)
		root.add_child(step_m)

	# Foreground oak barrels & flower pots beside balustrade openings
	for bx_prop: float in [-3.4, 3.4, -16.8, 16.8]:
		_spawn_model("medieval/barrels.glb", Vector3(bx_prop, 0.0, 4.82), 24.0, Vector3(1.12, 1.12, 1.12), root)

	# Medieval timber-and-iron street benches along east & west plaza stone balustrade
	for bench_x: float in [-7.6, 7.6, -18.8, 18.8]:
		_add_street_bench(Vector3(bench_x, 0.0, 4.35), 180.0, root)

	# Low dark-green corner shrubs & starberry flower clumps softening stone wall junctions
	var corner_foliage: Array = [
		["nature/Bush_Flowers.glb", Vector3(-9.5, 0.0, -3.7), 18.0, Vector3(0.55, 0.48, 0.55)],
		["nature/Flower_1_Clump.glb", Vector3(-3.35, 0.0, -3.8), 10.0, Vector3(0.68, 0.58, 0.68)],
		["nature/Flower_1_Clump.glb", Vector3(3.35, 0.0, -3.8), -15.0, Vector3(0.68, 0.58, 0.68)],
		["nature/Bush_Flowers.glb", Vector3(9.2, 0.0, -3.7), -24.0, Vector3(0.55, 0.48, 0.55)],
		["nature/Flower_1_Clump.glb", Vector3(-8.7, 0.0, 4.45), 30.0, Vector3(0.65, 0.55, 0.65)],
		["nature/Flower_1_Clump.glb", Vector3(8.7, 0.0, 4.45), -20.0, Vector3(0.65, 0.55, 0.65)],
		["nature/Bush_Flowers.glb", Vector3(-16.1, 0.0, -3.7), 42.0, Vector3(0.52, 0.45, 0.52)],
		["nature/Bush_Flowers.glb", Vector3(16.1, 0.0, -3.7), -36.0, Vector3(0.52, 0.45, 0.52)],
	]
	for cf_item: Array in corner_foliage:
		_add_corner_shrub(str(cf_item[0]), cf_item[1] as Vector3, float(cf_item[2]), cf_item[3] as Vector3, root)

func _build_central_great_forge() -> void:
	# Matte hammered dark wrought-iron & stone Great Forge at plaza left (-6.8, 0.0, -4.4) with blazing recessed coal hearth!
	var root: Node3D = Node3D.new()
	root.name = "GreatForge"
	root.position = Vector3(-6.8, 0.0, -4.4)
	add_child(root)

	var mat_cast_iron: StandardMaterial3D = _make_village_2k_mat("T_RockTrim", Color(0.20, 0.19, 0.21, 1.0), Vector3(0.85, 0.85, 0.85), 0.80, true)
	mat_cast_iron.metallic = 0.18
	mat_cast_iron.metallic_specular = 0.22
	mat_cast_iron.normal_scale = 0.88

	var mat_iron_hoop: StandardMaterial3D = StandardMaterial3D.new()
	mat_iron_hoop.albedo_color = Color(0.28, 0.23, 0.20, 1.0)
	mat_iron_hoop.metallic = 0.38
	mat_iron_hoop.roughness = 0.72
	mat_iron_hoop.metallic_specular = 0.26

	var mat_banner_red: StandardMaterial3D = StandardMaterial3D.new()
	mat_banner_red.albedo_color = Color(0.50, 0.14, 0.12, 1.0)
	mat_banner_red.roughness = 0.90

	var mat_banner_gold: StandardMaterial3D = StandardMaterial3D.new()
	mat_banner_gold.albedo_color = Color(0.76, 0.60, 0.26, 1.0)
	mat_banner_gold.metallic = 0.45
	mat_banner_gold.roughness = 0.56

	var plinth: MeshInstance3D = MeshInstance3D.new()
	var pl_bm: BoxMesh = BoxMesh.new()
	pl_bm.size = Vector3(3.6, 0.28, 3.0)
	pl_bm.material = _mat_stone_wall
	plinth.mesh = pl_bm
	plinth.position = Vector3(0.0, 0.14, 0.40)
	root.add_child(plinth)

	var body_cyl: MeshInstance3D = MeshInstance3D.new()
	var bc_m: CylinderMesh = CylinderMesh.new()
	bc_m.top_radius = 1.38
	bc_m.bottom_radius = 1.52
	bc_m.height = 1.75
	bc_m.radial_segments = 24
	bc_m.material = mat_cast_iron
	body_cyl.mesh = bc_m
	body_cyl.position = Vector3(0.0, 1.12, 0.05)
	root.add_child(body_cyl)

	var dome: MeshInstance3D = MeshInstance3D.new()
	var dm_m: SphereMesh = SphereMesh.new()
	dm_m.radius = 1.38
	dm_m.height = 1.55
	dm_m.radial_segments = 24
	dm_m.rings = 12
	dm_m.material = mat_cast_iron
	dome.mesh = dm_m
	dome.position = Vector3(0.0, 1.98, 0.05)
	root.add_child(dome)

	for hoop_def: Array in [[1.42, 0.065, 1.20], [1.39, 0.075, 1.96], [0.72, 0.065, 3.20], [0.64, 0.065, 4.15]]:
		var hr: float = float(hoop_def[0])
		var hy: float = float(hoop_def[2])
		var hoop: MeshInstance3D = MeshInstance3D.new()
		var hm: TorusMesh = TorusMesh.new()
		hm.inner_radius = hr - float(hoop_def[1])
		hm.outer_radius = hr + float(hoop_def[1])
		hm.rings = 24
		hm.ring_segments = 10
		hm.material = mat_iron_hoop
		hoop.mesh = hm
		hoop.position = Vector3(0.0, hy, 0.05)
		root.add_child(hoop)

		for ri: int in range(8):
			var rang: float = float(ri) * PI * 0.25
			var rivet: MeshInstance3D = MeshInstance3D.new()
			var rvm: SphereMesh = SphereMesh.new()
			rvm.radius = 0.042
			rvm.height = 0.08
			rvm.material = _mat_iron_dark
			rivet.mesh = rvm
			rivet.position = Vector3(cos(rang) * (hr + 0.05), hy, 0.05 + sin(rang) * (hr + 0.05))
			root.add_child(rivet)

	var stack: MeshInstance3D = MeshInstance3D.new()
	var st_m: CylinderMesh = CylinderMesh.new()
	st_m.top_radius = 0.54
	st_m.bottom_radius = 0.80
	st_m.height = 2.35
	st_m.radial_segments = 20
	st_m.material = _mat_stone_wall
	stack.mesh = st_m
	stack.position = Vector3(0.0, 3.48, 0.05)
	root.add_child(stack)

	var crown_rim: MeshInstance3D = MeshInstance3D.new()
	var cr_rim_m: TorusMesh = TorusMesh.new()
	cr_rim_m.inner_radius = 0.52
	cr_rim_m.outer_radius = 0.69
	cr_rim_m.rings = 24
	cr_rim_m.ring_segments = 12
	cr_rim_m.material = mat_cast_iron
	crown_rim.mesh = cr_rim_m
	crown_rim.position = Vector3(0.0, 4.70, 0.05)
	root.add_child(crown_rim)

	var soot_mat: StandardMaterial3D = StandardMaterial3D.new()
	soot_mat.albedo_color = Color(0.05, 0.04, 0.04, 1.0)
	soot_mat.roughness = 0.96
	var crown_soot: MeshInstance3D = MeshInstance3D.new()
	var cr_soot_m: CylinderMesh = CylinderMesh.new()
	cr_soot_m.top_radius = 0.53
	cr_soot_m.bottom_radius = 0.53
	cr_soot_m.height = 0.08
	cr_soot_m.radial_segments = 20
	cr_soot_m.material = soot_mat
	crown_soot.mesh = cr_soot_m
	crown_soot.position = Vector3(0.0, 4.64, 0.05)
	root.add_child(crown_soot)

	# Hearth stone frame brought forward (z = 1.58) ahead of furnace body so molten coal fire glows clearly behind iron grate
	var lintel: MeshInstance3D = MeshInstance3D.new()
	var lin_bm: BoxMesh = BoxMesh.new()
	lin_bm.size = Vector3(2.04, 0.28, 0.56)
	lin_bm.material = _mat_stone_wall
	lintel.mesh = lin_bm
	lintel.position = Vector3(0.0, 1.50, 1.58)
	root.add_child(lintel)

	for sx: float in [-0.88, 0.88]:
		var pil: MeshInstance3D = MeshInstance3D.new()
		var pil_bm: BoxMesh = BoxMesh.new()
		pil_bm.size = Vector3(0.32, 1.34, 0.56)
		pil_bm.material = _mat_stone_wall
		pil.mesh = pil_bm
		pil.position = Vector3(sx, 0.78, 1.58)
		root.add_child(pil)

	var hearth_back: MeshInstance3D = MeshInstance3D.new()
	var hb_bm: BoxMesh = BoxMesh.new()
	hb_bm.size = Vector3(1.52, 1.12, 0.24)
	hb_bm.material = soot_mat
	hearth_back.mesh = hb_bm
	hearth_back.position = Vector3(0.0, 0.80, 1.44)
	root.add_child(hearth_back)

	_molten_mat = StandardMaterial3D.new()
	_molten_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_molten_mat.albedo_color = Color(1.0, 0.56, 0.14, 1.0)
	_molten_mat.emission_enabled = true
	_molten_mat.emission = Color(1.0, 0.46, 0.12, 1.0)
	_molten_mat.emission_energy_multiplier = 3.2

	var molten_core: MeshInstance3D = MeshInstance3D.new()
	var core_bm: BoxMesh = BoxMesh.new()
	core_bm.size = Vector3(1.36, 0.92, 0.24)
	core_bm.material = _molten_mat
	molten_core.mesh = core_bm
	molten_core.position = Vector3(0.0, 0.76, 1.48)
	root.add_child(molten_core)

	for ci: int in range(5):
		var coal: MeshInstance3D = MeshInstance3D.new()
		var cl_m: BoxMesh = BoxMesh.new()
		cl_m.size = Vector3(0.24, 0.14, 0.18)
		cl_m.material = soot_mat
		coal.mesh = cl_m
		coal.position = Vector3(-0.48 + float(ci) * 0.24, 0.36, 1.58)
		coal.rotation_degrees = Vector3(12.0, float(ci) * 28.0, 8.0)
		root.add_child(coal)

	for bi: int in range(5):
		var bar: MeshInstance3D = MeshInstance3D.new()
		var b_bm: CylinderMesh = CylinderMesh.new()
		b_bm.top_radius = 0.036
		b_bm.bottom_radius = 0.036
		b_bm.height = 1.14
		b_bm.material = _mat_iron_dark
		bar.mesh = b_bm
		bar.position = Vector3(-0.56 + float(bi) * 0.28, 0.80, 1.66)
		root.add_child(bar)

	var cross_bar: MeshInstance3D = MeshInstance3D.new()
	var cb_bm: BoxMesh = BoxMesh.new()
	cb_bm.size = Vector3(1.56, 0.075, 0.075)
	cb_bm.material = _mat_iron_dark
	cross_bar.mesh = cb_bm
	cross_bar.position = Vector3(0.0, 0.82, 1.68)
	root.add_child(cross_bar)

	# Slender guild pennants with dark-gold border & blacksmith diamond emblem
	for bx_ban: float in [-2.25, 2.25]:
		var pole: MeshInstance3D = MeshInstance3D.new()
		var pm_c: CylinderMesh = CylinderMesh.new()
		pm_c.top_radius = 0.048
		pm_c.bottom_radius = 0.058
		pm_c.height = 2.75
		pm_c.material = _mat_wood_dark
		pole.mesh = pm_c
		pole.position = Vector3(bx_ban, 1.37, 1.55)
		root.add_child(pole)

		var dir_in: float = 1.0 if bx_ban < 0.0 else -1.0
		var crossbar: MeshInstance3D = MeshInstance3D.new()
		var cr_bm: BoxMesh = BoxMesh.new()
		cr_bm.size = Vector3(0.44, 0.045, 0.045)
		cr_bm.material = _mat_iron_dark
		crossbar.mesh = cr_bm
		crossbar.position = Vector3(bx_ban + dir_in * 0.22, 2.52, 1.55)
		root.add_child(crossbar)

		var trim_flag: MeshInstance3D = MeshInstance3D.new()
		var tf_bm: BoxMesh = BoxMesh.new()
		tf_bm.size = Vector3(0.38, 1.22, 0.028)
		tf_bm.material = mat_banner_gold
		trim_flag.mesh = tf_bm
		trim_flag.position = Vector3(bx_ban + dir_in * 0.24, 1.88, 1.55)
		root.add_child(trim_flag)

		var flag: MeshInstance3D = MeshInstance3D.new()
		var fm_b: BoxMesh = BoxMesh.new()
		fm_b.size = Vector3(0.30, 1.12, 0.036)
		fm_b.material = mat_banner_red
		flag.mesh = fm_b
		flag.position = Vector3(bx_ban + dir_in * 0.24, 1.88, 1.55)
		root.add_child(flag)

		var emblem: MeshInstance3D = MeshInstance3D.new()
		var eb_bm: BoxMesh = BoxMesh.new()
		eb_bm.size = Vector3(0.14, 0.14, 0.044)
		eb_bm.material = mat_banner_gold
		emblem.mesh = eb_bm
		emblem.position = Vector3(bx_ban + dir_in * 0.24, 1.98, 1.55)
		emblem.rotation_degrees.z = 45.0
		root.add_child(emblem)

	# Anvil & quenching trough flanking the hearth (using non-conflicting local names!)
	var stump: MeshInstance3D = MeshInstance3D.new()
	var st_cm: CylinderMesh = CylinderMesh.new()
	st_cm.top_radius = 0.32
	st_cm.bottom_radius = 0.36
	st_cm.height = 0.44
	st_cm.material = _mat_wood_dark
	stump.mesh = st_cm
	stump.position = Vector3(2.2, 0.22, 0.9)
	root.add_child(stump)

	var anvil: MeshInstance3D = MeshInstance3D.new()
	var an_bm: BoxMesh = BoxMesh.new()
	an_bm.size = Vector3(0.70, 0.26, 0.32)
	an_bm.material = _mat_iron_dark
	anvil.mesh = an_bm
	anvil.position = Vector3(2.2, 0.55, 0.9)
	root.add_child(anvil)

	var stone_basin: MeshInstance3D = MeshInstance3D.new()
	var basin_bm: BoxMesh = BoxMesh.new()
	basin_bm.size = Vector3(1.02, 0.54, 0.68)
	basin_bm.material = _mat_stone_wall
	stone_basin.mesh = basin_bm
	stone_basin.position = Vector3(-2.3, 0.27, 0.9)
	root.add_child(stone_basin)

	var basin_water: MeshInstance3D = MeshInstance3D.new()
	var basin_surface := PlaneMesh.new()
	basin_surface.size = Vector2(0.88, 0.54)
	basin_surface.material = preload("res://assets/materials/quench_water.tres")
	basin_water.mesh = basin_surface
	basin_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	basin_water.position = Vector3(-2.3, 0.545, 0.9)
	root.add_child(basin_water)

	var forge_light: OmniLight3D = OmniLight3D.new()
	forge_light.position = Vector3(0.0, 1.15, 2.05)
	forge_light.light_color = Color(1.0, 0.48, 0.16, 1.0)
	forge_light.light_energy = 2.85
	forge_light.omni_range = 8.4
	forge_light.omni_attenuation = 1.28
	forge_light.shadow_enabled = true
	root.add_child(forge_light)
	_register_flicker_light(forge_light, 2.85)

	var sparks: GPUParticles3D = GPUParticles3D.new()
	sparks.position = Vector3(0.0, 1.30, 1.15)
	sparks.amount = 34
	sparks.lifetime = 2.4
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 32.0
	pm.initial_velocity_min = 1.1
	pm.initial_velocity_max = 2.4
	pm.gravity = Vector3(0.16, 0.55, 0.0)
	pm.scale_min = 0.50
	pm.scale_max = 1.10
	sparks.process_material = pm
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.075, 0.075)
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_texture = _make_soft_particle_tex()
	smat.albedo_color = Color(1.0, 0.72, 0.28, 1.0)
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = smat
	sparks.draw_pass_1 = q
	root.add_child(sparks)

	var smoke: GPUParticles3D = GPUParticles3D.new()
	smoke.position = Vector3(0.0, 4.75, 0.05)
	smoke.amount = 16
	smoke.lifetime = 3.6
	var sm_pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	sm_pm.direction = Vector3(0.18, 1.0, 0.0)
	sm_pm.spread = 20.0
	sm_pm.initial_velocity_min = 0.65
	sm_pm.initial_velocity_max = 1.15
	sm_pm.gravity = Vector3(0.10, 0.14, 0.0)
	sm_pm.scale_min = 0.55
	sm_pm.scale_max = 1.45
	smoke.process_material = sm_pm
	var sq: QuadMesh = QuadMesh.new()
	sq.size = Vector2(0.48, 0.48)
	var smoke_mat: StandardMaterial3D = StandardMaterial3D.new()
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.albedo_texture = _make_soft_particle_tex()
	smoke_mat.albedo_color = Color(0.56, 0.52, 0.50, 0.22)
	sq.material = smoke_mat
	smoke.draw_pass_1 = sq
	root.add_child(smoke)

	# Plaza East Bounty Board & Barrels (6.6, 0.0, -3.2) mirroring the Forge on the right
	_add_bounty_board(Vector3(6.6, 0.0, -3.2), self)
	_spawn_model("medieval/barrels.glb", Vector3(7.75, 0.0, -3.0), 18.0, Vector3(1.18, 1.18, 1.18), self)

# Batch the rails, lift cage and cart by material rather than creating a node per bolt.
func _build_mine_lift() -> void:
	var root := Node3D.new()
	root.name = "OreLift"
	add_child(root)
	var parts := {}
	var block := func(p: Vector3, size: Vector3, mat: Material, roll: float = 0.0, yaw: float = 0.0, pitch: float = 0.0) -> void:
		if not parts.has(mat):
			parts[mat] = []
		var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, pitch) * Basis.from_scale(size)
		parts[mat].append(Transform3D(basis, p))
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color("b17b49")
	bronze.metallic = 0.48
	bronze.roughness = 0.58
	var red := StandardMaterial3D.new()
	red.albedo_color = Color("8b3028")
	red.roughness = 0.88

	var p := LIFT_POS
	block.call(p + Vector3(0, 1.34, -0.86), Vector3(2.06, 2.68, 0.18), _mat_interior_dark)
	block.call(p + Vector3(0, 0.06, -0.18), Vector3(2.44, 0.12, 1.72), _mat_iron_dark)
	for i in range(8):
		block.call(p + Vector3(0, 0.13, 0.60 - i * 0.18), Vector3(1.88, 0.06, 0.168), _mat_wood_plank)
		block.call(p + Vector3((i - 3.5) * 0.245, 1.28, -0.71), Vector3(0.05, 2.36, 0.08), _mat_iron_dark)
	for side: float in [-1.0, 1.0]:
		var foot := p + Vector3(side * 1.04, 0, 0.28)
		block.call(foot + Vector3.UP * 1.49, Vector3(0.25, 2.98, 0.32), _mat_wood_plank)
		block.call(foot + Vector3.UP * 0.25, Vector3(0.38, 0.50, 0.44), _mat_stone_wall)
		for h: float in [0.55, 1.98, 2.55, 2.86]:
			block.call(foot + Vector3.UP * h, Vector3(0.31, 0.12, 0.38), _mat_iron_dark)
			block.call(foot + Vector3(0, h, 0.20), Vector3.ONE * 0.06, bronze)
		block.call(p + Vector3(side * 0.66, 2.25, 0.29), Vector3(0.95, 0.15, 0.21), _mat_wood_dark, side * 0.78)
		block.call(p + Vector3(side * 0.52, 3.21, 0.10), Vector3(1.54, 0.14, 0.23), _mat_wood_plank, -side * 0.76)
		block.call(p + Vector3(side * 0.48, 1.58, -0.12), Vector3(0.05, 2.98, 0.05), bronze)
		_build_hex_lantern_head(root, foot + Vector3(0, 1.58, 0.26), 0.98)
	block.call(p + Vector3(0, 2.67, 0.12), Vector3(2.74, 0.25, 0.78), _mat_wood_dark)
	block.call(p + Vector3(0, 2.69, 0.53), Vector3(2.32, 0.19, 0.05), red)
	for h: float in [2.56, 2.82]:
		block.call(p + Vector3(0, h, 0.56), Vector3(1.88, 0.05, 0.06), bronze)
	# The overhead wheel is animated by TownHoist.
	var cart := ORE_CART
	for hub: Vector3 in [cart + Vector3(-0.45, 0.26, 0.40), cart + Vector3(0.45, 0.26, 0.40)]:
		var radius := 0.19
		for i in range(16):
			var a := TAU * i / 16.0
			block.call(hub + Vector3(cos(a), sin(a), 0) * radius, Vector3(radius * 0.18, radius * 0.42, 0.12), bronze, a)
			if i % 4 == 0:
				block.call(hub, Vector3(radius * 1.9, 0.06, 0.08), _mat_iron_dark, a * 0.5)
		block.call(hub, Vector3.ONE * radius * 0.48, bronze, PI * 0.25)
	for i in range(4):
		block.call(cart + Vector3(0, 0.44 + i * 0.13, 0), Vector3(1.18 + 0.12 * i, 0.12, 0.78), _mat_wood_plank)
	for side: float in [-1.0, 1.0]:
		block.call(cart + Vector3(side * 0.50, 0.64, 0.40), Vector3(0.09, 0.58, 0.06), _mat_iron_dark, -side * 0.24)
	if not GameState.flags.get("mine_cleared", false):
		_load_ore_cart(root)
	else:
		block.call(cart+Vector3(0,.873,0), Vector3(1.456,.053,.703), _mat_wood_dark)
		for i in 4:
			block.call(cart+Vector3(-.566+i*.38,.915,0), Vector3(.328,.047,.635), _mat_wood_plank)
	_build_guild_arch(root, block, bronze, red)
	_build_foundry(block, bronze)

	# Flush tramway through the plaza, curving north into the cage.
	var path := Curve3D.new()
	path.add_point(Vector3(-7.65, 0, cart.z))
	path.add_point(Vector3(p.x - 1.58, 0, cart.z), Vector3.ZERO, Vector3(0.88, 0, 0))
	path.add_point(Vector3(p.x, 0, cart.z - 1.58), Vector3(0, 0, 0.88))
	path.add_point(p)
	var length := path.get_baked_length()
	var steps := ceili(length / 0.42)
	for i in range(steps):
		var a := path.sample_baked(length * i / steps)
		var b := path.sample_baked(length * (i + 1) / steps)
		var center := (a + b) * 0.5
		var yaw := atan2(a.z - b.z, b.x - a.x)
		block.call(center + Vector3.UP * 0.017, Vector3(0.15, 0.032, 1.07), _mat_wood_dark, 0.0, yaw)
		for side: float in [-1.0, 1.0]:
			var rail := center + Vector3(sin(yaw), 0, cos(yaw)) * side * 0.36
			block.call(rail + Vector3.UP * 0.048, Vector3(0.54, 0.049, 0.064), _mat_iron_dark, 0.0, yaw)
			block.call(rail + Vector3.UP * 0.074, Vector3(0.54, 0.008, 0.046), bronze, 0.0, yaw)
	for mat: Material in parts:
		var mesh := BoxMesh.new()
		mesh.material = mat
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = parts[mat].size()
		for i in range(batch.instance_count):
			batch.set_instance_transform(i, parts[mat][i])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = batch
		root.add_child(instance)
	var light := OmniLight3D.new()
	light.position = p + Vector3(0, 1.7, 1.0)
	light.light_color = Color("ffaf64")
	light.omni_range = 4.2
	root.add_child(light)
	_register_flicker_light(light, 1.8)

# The guild's gear and red-iron diamond repeat the motifs of the lift and the smith's brooch.
func _build_guild_arch(root: Node3D, block: Callable, brass: Material, red: Material) -> void:
	var top := Vector3(0, 5.25, -8.04)
	block.call(top, Vector3(6.92, 0.35, 0.52), _mat_wood_plank)
	block.call(top + Vector3(0, -0.19, 0.17), Vector3(6.98, 0.065, 0.30), brass)
	block.call(top + Vector3(0, 0.25, 0), Vector3(7.22, 0.17, 0.91), _mat_iron_dark)
	for side: float in [-1.0, 1.0]:
		var pier := Vector3(side * 2.84, 1.95, top.z)
		block.call(pier + Vector3.UP * 0.37, Vector3(0.74, 0.78, 0.74), _mat_stone_wall)
		block.call(pier + Vector3.UP * 1.98, Vector3(0.40, 2.76, 0.44), _mat_wood_plank)
		for h: float in [0.14, 0.77, 0.90, 2.78, 3.05]:
			var w := 0.82 if h < 0.8 else 0.51
			block.call(pier + Vector3.UP * h, Vector3(w, 0.105, w), _mat_stone_step if h < 0.8 else _mat_iron_dark)
		# Segmented oak arch with a continuous brass inner lip.
		for i in range(10):
			var a := (float(i) + 0.5) * PI / 20.0
			var joint := top + Vector3(side * (1.08 + 1.62 * sin(a)), -1.62 * (1.0 - cos(a)), 0)
			block.call(joint, Vector3(0.29, 0.26, 0.33), _mat_wood_dark, -side * a)
			block.call(joint + Vector3(-side * sin(a) * 0.11, -cos(a) * 0.11, 0.18), Vector3(0.27, 0.044, 0.042), brass, -side * a)
		block.call(top + Vector3(side * 1.62, 0.62, 0), Vector3(3.46, 0.17, 0.64), _mat_iron_dark, -side * 0.20)
		block.call(top + Vector3(side * 1.62, 0.56, 0.34), Vector3(3.44, 0.042, 0.06), brass, -side * 0.20)
		block.call(pier + Vector3(0, 2.96, 0.41), Vector3(1.04, 0.058, 0.06), brass)
		_guild_standard(root, pier + Vector3(0, 2.93, 0.42))
		for j in range(9):
			var cap := Vector3(side * 2.60, (j + 0.5) * 1.95 / 9.0 + 0.48, -4.0 - (j + 0.5) * 4.6 / 9.0)
			block.call(cap, Vector3(0.46, 0.08, 0.56), _mat_stone_step)
			if j % 2 == 0:
				block.call(cap + Vector3.UP * 0.21, Vector3(0.085, 0.56, 0.085), _mat_iron_dark)
				block.call(cap + Vector3.UP * 0.34, Vector3(0.13, 0.06, 0.13), brass)
		block.call(Vector3(side * 2.60, 1.92, -6.24), Vector3(0.13, 0.11, 5.08), _mat_wood_dark, 0.0, 0.0, atan2(1.95, 4.6))
	var crest := top + Vector3(0, 0.07, 0.45)
	for i in range(24):
		var angle := TAU * i / 24.0
		var ray := Vector3(cos(angle), sin(angle), 0)
		block.call(crest + ray * 0.61, Vector3(0.12, 0.19, 0.16), brass, angle)
		if i % 2 == 0:
			block.call(crest + ray * 0.74, Vector3(0.18, 0.15, 0.14), brass, angle)
			block.call(crest, Vector3(1.12, 0.055, 0.10), _mat_iron_dark, angle * 0.5)
	block.call(crest, Vector3(0.62, 0.62, 0.20), brass, PI * 0.25)
	block.call(crest + Vector3.BACK * 0.095, Vector3(0.48, 0.48, 0.052), red, PI * 0.25)
	block.call(crest + Vector3.BACK * 0.13, Vector3(0.20, 0.20, 0.06), _mat_lantern_glass, PI * 0.25)

# Pleated cloth with a continuous woven border and a lozenge in the same mesh.
func _guild_standard(parent: Node3D, origin: Vector3) -> void:
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dye := StandardMaterial3D.new()
	dye.vertex_color_use_as_albedo = true
	dye.cull_mode = BaseMaterial3D.CULL_DISABLED
	dye.roughness = 0.94
	cloth.set_material(dye)
	for x in range(20):
		for y in range(32):
			var u := (x + 0.5) / 20.0
			var v := (y + 0.5) / 32.0
			var d := absf(u - 0.5) + absf(v - 0.46) * 2.7
			var gold := x == 1 or x == 18 or y == 2 or y == 29 or (d < 0.37 and d > 0.23) or d < 0.12
			cloth.set_color((Color("e3a14b") if gold else Color("851e20")).srgb_to_linear())
			for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
				var t := (x + corner.x) / 20.0
				var h := (y + corner.y) / 32.0
				var drop := h * 1.89 + h * h * 0.42 * (1.0 - absf(2.0 * t - 1.0))
				cloth.add_vertex(Vector3((t - 0.5) * 0.89, -drop, 0.052 * sin(5.0 * PI * t + h) + h * 0.06))
	cloth.generate_normals()
	cloth.index()
	var banner := MeshInstance3D.new()
	banner.mesh = cloth.commit()
	banner.position = origin
	parent.add_child(banner)

func _load_ore_cart(parent: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42198
	var ore := StandardMaterial3D.new()
	ore.vertex_color_use_as_albedo = true
	ore.albedo_color = Color("a99895")
	ore.metallic = 0.18
	ore.roughness = 0.68
	var rock := RedIronMineBuilder.shale_mesh(rng, ore)
	var stones := MultiMesh.new()
	stones.transform_format = MultiMesh.TRANSFORM_3D
	stones.use_colors = true
	stones.mesh = rock
	stones.instance_count = 27
	var colors := [Color("423845"), Color("653a34"), Color("9e4a32"), Color("473f46"), Color("b45f3b")]
	for i in range(stones.instance_count):
		var angle := float(i) * 2.40
		var r := sqrt(float(i) / stones.instance_count)
		var pos := Vector3(0.62 * r * cos(angle), 1.05 - 0.24 * r, 0.29 * r * sin(angle))
		var basis := Basis.from_euler(Vector3(0.38 * sin(i * 3.45), angle, 0.47 * cos(i * 0.74))) * Basis.from_scale(Vector3(0.165, 0.24, 0.14))
		stones.set_instance_transform(i, Transform3D(basis, ORE_CART + pos))
		stones.set_instance_color(i, colors[i % colors.size()].srgb_to_linear())
	var pile := MultiMeshInstance3D.new()
	pile.multimesh = stones
	parent.add_child(pile)

func _build_north_avenue_and_skyline() -> void:
	var root: Node3D = Node3D.new()
	root.name = "NorthAvenueAndSkyline"
	add_child(root)

	# Retaining walls & elevated North Terrace (+1.95m, X from -22 to +22) leaving center [-2.6, +2.6] open for grand stair avenue!
	for ix: int in range(-11, 12):
		var px: float = float(ix) * 2.0
		if absf(px) > 2.6:
			_spawn_model("medieval/wall-fortified.glb", Vector3(px, 0.0, -8.3), 0.0, Vector3(2.0, 2.0, 1.8), root)
		var terrace_slab: MeshInstance3D = MeshInstance3D.new()
		var ts_bm: BoxMesh = BoxMesh.new()
		ts_bm.size = Vector3(2.05, 0.16, 4.4)
		ts_bm.material = _mat_stone_step
		terrace_slab.mesh = ts_bm
		terrace_slab.position = Vector3(px, 1.87, -9.9)
		root.add_child(terrace_slab)

	# Central Grand Stone Staircase Avenue ascending due north (X = 0.0, Z from -4.0 to -8.6)
	for si: int in range(9):
		var t_step: float = (float(si) + 0.5) / 9.0
		var sy: float = t_step * 1.95 - 0.11
		var sz: float = -4.0 - t_step * 4.6
		var step_mesh: MeshInstance3D = MeshInstance3D.new()
		var sbm: BoxMesh = BoxMesh.new()
		sbm.size = Vector3(4.9, 0.24, 0.58)
		sbm.material = _mat_stone_step
		step_mesh.mesh = sbm
		step_mesh.position = Vector3(0.0, sy, sz)
		root.add_child(step_mesh)

		for side_sign: float in [-2.60, 2.60]:
			var bal: MeshInstance3D = MeshInstance3D.new()
			var bbm: BoxMesh = BoxMesh.new()
			bbm.size = Vector3(0.32, sy + 0.56, 0.58)
			bbm.material = _mat_stone_wall
			bal.mesh = bbm
			bal.position = Vector3(side_sign, (sy + 0.56) * 0.5, sz)
			root.add_child(bal)

	for side_sign: float in [-2.65, 2.65]:
		var newel: MeshInstance3D = MeshInstance3D.new()
		var nbm: BoxMesh = BoxMesh.new()
		nbm.size = Vector3(0.54, 0.92, 0.54)
		nbm.material = _mat_stone_wall
		newel.mesh = nbm
		newel.position = Vector3(side_sign, 0.46, -3.75)
		root.add_child(newel)

	# Symmetric wrought-iron gooseneck street lamps lining the Central Stair Avenue!
	_add_warm_lamp(Vector3(-2.8, 0.0, -4.1), root, 1.32, 7.0, 1.0)
	_add_warm_lamp(Vector3(2.8, 0.0, -4.1), root, 1.32, 7.0, -1.0)
	_add_warm_lamp(Vector3(-2.9, 1.95, -8.7), root, 1.30, 7.0, 1.0)
	_add_warm_lamp(Vector3(2.9, 1.95, -8.7), root, 1.30, 7.0, -1.0)

	# North Guild Terrace Architecture: Open central scenic overlook [-5.8, +4.4] framing the sunset sky & distant skyline!
	_build_detailed_house(Vector3(8.2, 1.95, -13.0), -2.0, true, root, true, Color(0.68, 0.24, 0.22, 1.0), true)
	_build_detailed_house(Vector3(-9.6, 1.95, -13.0), 3.0, true, root, false, Color(0.70, 0.48, 0.22, 1.0), true)
	_build_detailed_house(Vector3(-16.8, 1.95, -12.8), 6.0, false, root, false, Color(0.66, 0.26, 0.24, 1.0), false)
	_build_detailed_house(Vector3(15.6, 1.95, -12.8), -6.0, false, root, false, Color(0.24, 0.44, 0.34, 1.0), false)

	# Carved low stone overlook balustrade & terrace banners along central terrace back edge (Z = -11.2)
	_add_carved_balustrade_span(-5.4, 4.4, -11.2, root)
	for ob_x: float in [-5.6, 4.6]:
		var b_pole: MeshInstance3D = MeshInstance3D.new()
		var bp_m: CylinderMesh = CylinderMesh.new()
		bp_m.top_radius = 0.045
		bp_m.bottom_radius = 0.055
		bp_m.height = 2.4
		bp_m.material = _mat_wood_dark
		b_pole.mesh = bp_m
		b_pole.position = Vector3(ob_x, 1.95 + 1.2, -11.2)
		root.add_child(b_pole)
		_add_warm_lamp(Vector3(ob_x + (0.6 if ob_x < 0.0 else -0.6), 1.95, -11.1), root, 1.20, 6.6, 1.0 if ob_x < 0.0 else -1.0)

	# Solid stone retaining wall behind North Terrace overlook + grounded recessed valley floor (no floating skyline houses!)
	var north_back_wall: MeshInstance3D = MeshInstance3D.new()
	var nbw_bm: BoxMesh = BoxMesh.new()
	nbw_bm.size = Vector3(46.0, 1.45, 0.90)
	nbw_bm.material = _mat_stone_wall
	north_back_wall.mesh = nbw_bm
	north_back_wall.position = Vector3(0.0, 1.22, -11.45)
	root.add_child(north_back_wall)

	var valley_floor: MeshInstance3D = MeshInstance3D.new()
	var vf_pm: PlaneMesh = PlaneMesh.new()
	vf_pm.size = Vector2(116.0, 44.0)
	vf_pm.material = _make_pbr_mat("grass_moss", Color(0.15, 0.16, 0.18, 1.0), Vector3(34.0, 14.0, 1.0), 0.95, false)
	valley_floor.mesh = vf_pm
	valley_floor.position = Vector3(0.0, 0.85, -33.0)
	valley_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(valley_floor)

	# Midground layered cottages, retaining stone walls, wood fences & ore crates closing the North Terrace gap (Z in [-14.5, -20.5])
	var bg_town: Node3D = Node3D.new()
	bg_town.name = "DistantRooftopSkyline"
	root.add_child(bg_town)

	for seg_x: Array in [[-9.2, -1.6], [1.6, 9.2]]:
		var wx0: float = float(seg_x[0])
		var wx1: float = float(seg_x[1])
		var mw_w: float = absf(wx1 - wx0)
		var mw_mid: float = (wx0 + wx1) * 0.5
		var wall_body: MeshInstance3D = MeshInstance3D.new()
		var wb_bm: BoxMesh = BoxMesh.new()
		wb_bm.size = Vector3(mw_w, 0.68, 0.38)
		wb_bm.material = _mat_stone_wall
		wall_body.mesh = wb_bm
		wall_body.position = Vector3(mw_mid, 0.85 + 0.34, -15.4)
		bg_town.add_child(wall_body)
		var wall_cap: MeshInstance3D = MeshInstance3D.new()
		var wc_bm: BoxMesh = BoxMesh.new()
		wc_bm.size = Vector3(mw_w + 0.16, 0.10, 0.48)
		wc_bm.material = _mat_stone_step
		wall_cap.mesh = wc_bm
		wall_cap.position = Vector3(mw_mid, 0.85 + 0.72, -15.4)
		bg_town.add_child(wall_cap)
	for fence_x: float in [-9.6, -6.2, -3.0, 0.2, 3.4, 6.8, 10.0]:
		_spawn_model("medieval/fence-wood.glb", Vector3(fence_x, 0.85, -17.0), 4.0 if fence_x < 0.0 else -4.0, Vector3(1.35, 1.15, 1.35), bg_town)
	_spawn_model("medieval/detail-crate-ropes.glb", Vector3(-1.4, 0.85, -15.8), 18.0, Vector3(1.15, 1.15, 1.15), bg_town)
	_spawn_model("medieval/barrels.glb", Vector3(1.5, 0.85, -16.0), -22.0, Vector3(1.15, 1.15, 1.15), bg_town)
	_add_warm_lamp(Vector3(-1.8, 0.85, -16.8), bg_town, 1.05, 6.0, 1.0)
	_add_warm_lamp(Vector3(1.8, 0.85, -16.8), bg_town, 1.05, 6.0, -1.0)

	var midground_houses: Array = [
		[Vector3(-4.8, 0.85, -18.2), 6.0, 0.64, false],
		[Vector3(3.8, 0.85, -18.6), -5.0, 0.64, false],
		[Vector3(-11.8, 0.85, -17.2), 8.0, 0.66, false],
	]
	for mh_def: Array in midground_houses:
		var m_holder: Node3D = Node3D.new()
		m_holder.position = mh_def[0] as Vector3
		m_holder.scale = Vector3.ONE * float(mh_def[2])
		bg_town.add_child(m_holder)
		_build_detailed_house(Vector3.ZERO, float(mh_def[1]), bool(mh_def[3]), m_holder, false, Color(0, 0, 0, 0), false)

	var skyline_houses: Array = [
		[Vector3(-14.5, 0.85, -22.8), 5.0, 0.72, false],
		[Vector3(-7.4, 0.85, -24.2), 3.0, 0.74, false],
		[Vector3(-1.2, 0.85, -25.8), 1.0, 0.72, false],
		[Vector3(4.8, 0.85, -25.0), -2.0, 0.74, false],
		[Vector3(12.8, 0.85, -23.0), -5.0, 0.72, false],
	]
	for sh_def: Array in skyline_houses:
		var holder: Node3D = Node3D.new()
		holder.position = sh_def[0] as Vector3
		holder.scale = Vector3.ONE * float(sh_def[2])
		bg_town.add_child(holder)
		_build_detailed_house(Vector3.ZERO, float(sh_def[1]), bool(sh_def[3]), holder, false, Color(0, 0, 0, 0), false)

	# Slender distant bell tower spires rooted firmly onto valley floor
	for tower_x: float in [-6.5, 5.5]:
		_spawn_model("village/Wall_UnevenBrick_Straight.gltf", Vector3(tower_x, 0.85, -27.2), 0.0, Vector3(0.85, 1.35, 0.85), bg_town)
		_spawn_model("village/Roof_Tower_RoundTiles.gltf", Vector3(tower_x, 4.15, -27.2), 0.0, Vector3(0.82, 0.95, 0.82), bg_town)

	# Dense grounded dark-green pine groves & rocky outcrops filling mid-to-far valley gaps
	for rock_def: Array in [
		["nature/Rock_1.glb", Vector3(-8.4, 0.55, -20.2), 25.0, Vector3(2.2, 1.6, 2.0)],
		["nature/Rock_3.glb", Vector3(0.4, 0.55, -20.8), -30.0, Vector3(2.4, 1.7, 2.1)],
		["nature/Rock_2.glb", Vector3(8.6, 0.55, -20.0), 50.0, Vector3(2.2, 1.6, 2.0)],
	]:
		var mr: Node3D = _spawn_model(str(rock_def[0]), rock_def[1] as Vector3, float(rock_def[2]), rock_def[3] as Vector3, bg_town)
		if mr != null:
			_tint_distant_peak(mr)

	var valley_pines: Array = [
		["nature/PineTree_1.glb", Vector3(-10.8, 0.85, -18.2), 15.0, Vector3(1.5, 1.7, 1.5)],
		["nature/PineTree_4.glb", Vector3(-8.0, 0.85, -15.8), 32.0, Vector3(1.25, 1.4, 1.25)],
		["nature/PineTree_2.glb", Vector3(-4.0, 0.85, -20.8), 45.0, Vector3(1.4, 1.6, 1.4)],
		["nature/PineTree_3.glb", Vector3(-3.20, 0.85, -16.8), -18.0, Vector3(1.3, 1.45, 1.3)],
		["nature/PineTree_1.glb", Vector3(4.1, 0.85, -22.0), -30.0, Vector3(1.4, 1.6, 1.4)],
		["nature/PineTree_4.glb", Vector3(9.4, 0.85, -18.6), 65.0, Vector3(1.5, 1.7, 1.5)],
		["nature/PineTree_2.glb", Vector3(7.2, 0.85, -15.6), -42.0, Vector3(1.25, 1.4, 1.25)],
		["nature/PineTree_2.glb", Vector3(-20.0, 0.85, -24.5), 10.0, Vector3(1.6, 1.8, 1.6)],
		["nature/PineTree_1.glb", Vector3(20.0, 0.85, -24.5), -20.0, Vector3(1.6, 1.8, 1.6)],
	]
	for vp: Array in valley_pines:
		_add_corner_shrub(str(vp[0]), vp[1] as Vector3, float(vp[2]), vp[3] as Vector3, bg_town)

func _build_west_ore_market_quarter() -> void:
	var root: Node3D = Node3D.new()
	root.name = "WestOreMarket"
	add_child(root)

	# Tight 3-shop row facing south onto West Main Street (-11.8 Smithy, -18.6 Miners' Hall, -25.2 West Depot)
	_build_detailed_house(Vector3(-11.8, 0.0, -5.6), 4.0, true, root, true, Color(0.68, 0.24, 0.22, 1.0), true)
	_build_detailed_house(Vector3(-18.6, 0.0, -5.6), 6.0, true, root, true, Color(0.24, 0.38, 0.56, 1.0), true)
	_build_detailed_house(Vector3(-25.2, 0.0, -5.6), 8.0, false, root, false, Color(0.70, 0.48, 0.22, 1.0), true)

	_add_market_stall(Vector3(-14.8, 0.0, -2.5), 8.0, Color(0.66, 0.24, 0.22, 1.0), root)
	_add_market_stall(Vector3(-21.8, 0.0, -2.5), -6.0, Color(0.24, 0.38, 0.56, 1.0), root)
	_add_weapon_rack(Vector3(-9.8, 0.0, -3.2), 14.0, root)

	# West fortified twin-tower city gatehouse & boundary pine/rock border
	_spawn_model("medieval/wall-fortified-gate.glb", Vector3(-30.0, 0.0, 0.4), -90.0, Vector3(2.8, 2.5, 2.8), root)
	for wz: float in [-4.2, 4.8]:
		_spawn_model("medieval/tower-base.glb", Vector3(-30.0, 0.0, wz), 0.0, Vector3(2.2, 2.1, 2.2), root)
		_spawn_model("medieval/tower.glb", Vector3(-30.0, 2.1, wz), 0.0, Vector3(2.2, 2.1, 2.2), root)
		_spawn_model("medieval/tower-top.glb", Vector3(-30.0, 4.2, wz), 0.0, Vector3(2.2, 2.1, 2.2), root)
	for wall_z: float in [-12.6, -10.4, -8.2, -6.2, 6.8, 9.0, 16.5, 19.0]:
		_spawn_model("medieval/wall-fortified.glb", Vector3(-30.0, 0.0, wall_z), 90.0, Vector3(2.2, 2.2, 2.0), root)
	_spawn_model("medieval/fence-wood.glb", Vector3(-32.8, 0.0, -3.2), 75.0, Vector3(1.4, 1.25, 1.4), root)
	_spawn_model("medieval/fence-wood.glb", Vector3(-33.5, 0.0, 2.5), -70.0, Vector3(1.4, 1.25, 1.4), root)
	_spawn_model("medieval/detail-crate-ropes.glb", Vector3(-32.4, 0.0, -0.5), 20.0, Vector3(1.25, 1.25, 1.25), root)
	_add_warm_lamp(Vector3(-27.4, 0.0, 2.2), root, 1.28, 6.8, 1.0)
	for out_p: Array in [
		["nature/PineTree_1.glb", Vector3(-33.4, 0.0, -6.8), 15.0, Vector3(1.75, 2.05, 1.75)],
		["nature/PineTree_4.glb", Vector3(-31.8, 0.0, -10.8), -32.0, Vector3(1.85, 2.15, 1.85)],
		["nature/PineTree_2.glb", Vector3(-36.2, 0.0, -10.5), 48.0, Vector3(1.9, 2.25, 1.9)],
		["nature/PineTree_3.glb", Vector3(-35.2, 0.0, -2.5), -20.0, Vector3(1.85, 2.15, 1.85)],
		["nature/PineTree_4.glb", Vector3(-39.0, 0.0, -6.5), 72.0, Vector3(2.0, 2.35, 2.0)],
		["nature/PineTree_3.glb", Vector3(-37.5, 0.0, 2.0), 40.0, Vector3(1.9, 2.2, 1.9)],
		["nature/PineTree_2.glb", Vector3(-36.0, 0.0, 8.2), -25.0, Vector3(1.7, 2.0, 1.7)],
		["nature/PineTree_4.glb", Vector3(-39.0, 0.0, 17.5), 55.0, Vector3(1.8, 2.1, 1.8)],
	]:
		_add_corner_shrub(str(out_p[0]), out_p[1] as Vector3, float(out_p[2]), out_p[3] as Vector3, root)
	for wr_def: Array in [
		["nature/Rock_2.glb", Vector3(-40.5, -0.4, -2.5), 35.0, Vector3(5.6, 4.6, 8.2)],
		["nature/Rock_1.glb", Vector3(-35.2, -0.3, -9.8), -20.0, Vector3(3.4, 2.6, 3.8)],
		["nature/Rock_3.glb", Vector3(-41.5, -0.4, -12.5), 60.0, Vector3(5.2, 4.4, 6.0)],
	]:
		var west_rock: Node3D = _spawn_model(str(wr_def[0]), wr_def[1] as Vector3, float(wr_def[2]), wr_def[3] as Vector3, root)
		if west_rock != null:
			_tint_distant_peak(west_rock)

	_spawn_model("village/Prop_Wagon.gltf", Vector3(-26.2, 0.0, 0.55), 18.0, Vector3(1.02, 1.02, 1.02), root)
	_spawn_model("village/Prop_Crate.gltf", Vector3(-13.4, 0.0, -2.9), 16.0, Vector3(0.72, 0.72, 0.72), root)
	_spawn_model("medieval/barrels.glb", Vector3(-22.5, 0.0, 2.8), -20.0, Vector3(1.25, 1.25, 1.25), root)

func _build_east_tavern_and_workshop_quarter() -> void:
	var root: Node3D = Node3D.new()
	root.name = "EastSteamQuarter"
	add_child(root)

	# Tight 3-shop row facing south onto East Main Street (11.8 Ember Tavern, 18.6 Gareth Workshop, 25.2 East Merchant)
	_build_detailed_house(Vector3(11.8, 0.0, -5.6), -4.0, true, root, true, Color(0.72, 0.44, 0.20, 1.0), true)
	_build_detailed_house(Vector3(18.6, 0.0, -5.6), -6.0, true, root, true, Color(0.24, 0.46, 0.34, 1.0), true)
	_build_detailed_house(Vector3(25.2, 0.0, -5.6), -8.0, false, root, false, Color(0.66, 0.24, 0.22, 1.0), true)

	_add_market_stall(Vector3(14.8, 0.0, -2.5), -8.0, Color(0.72, 0.48, 0.22, 1.0), root)
	_add_market_stall(Vector3(21.8, 0.0, -2.5), 6.0, Color(0.24, 0.46, 0.34, 1.0), root)

	# East fortified twin-tower city gatehouse & boundary pine/rock border
	_spawn_model("medieval/wall-fortified-gate.glb", Vector3(30.0, 0.0, 0.4), 90.0, Vector3(2.8, 2.5, 2.8), root)
	for wz: float in [-4.2, 4.8]:
		_spawn_model("medieval/tower-base.glb", Vector3(30.0, 0.0, wz), 0.0, Vector3(2.2, 2.1, 2.2), root)
		_spawn_model("medieval/tower.glb", Vector3(30.0, 2.1, wz), 0.0, Vector3(2.2, 2.1, 2.2), root)
		_spawn_model("medieval/tower-top.glb", Vector3(30.0, 4.2, wz), 0.0, Vector3(2.2, 2.1, 2.2), root)
	for wall_z: float in [-12.6, -10.4, -8.2, -6.2, 6.8, 9.0, 16.5, 19.0]:
		_spawn_model("medieval/wall-fortified.glb", Vector3(30.0, 0.0, wall_z), 90.0, Vector3(2.2, 2.2, 2.0), root)
	_spawn_model("medieval/fence-wood.glb", Vector3(32.8, 0.0, -3.2), -75.0, Vector3(1.4, 1.25, 1.4), root)
	_spawn_model("medieval/fence-wood.glb", Vector3(33.5, 0.0, 2.5), 70.0, Vector3(1.4, 1.25, 1.4), root)
	_add_warm_lamp(Vector3(27.4, 0.0, 2.2), root, 1.28, 6.8, -1.0)
	for out_p: Array in [
		["nature/PineTree_2.glb", Vector3(33.4, 0.0, -6.8), -15.0, Vector3(1.75, 2.05, 1.75)],
		["nature/PineTree_1.glb", Vector3(36.2, 0.0, -10.5), -48.0, Vector3(1.9, 2.25, 1.9)],
		["nature/PineTree_4.glb", Vector3(35.2, 0.0, -2.5), 20.0, Vector3(1.85, 2.15, 1.85)],
		["nature/PineTree_3.glb", Vector3(37.5, 0.0, 2.0), -40.0, Vector3(1.9, 2.2, 1.9)],
		["nature/PineTree_1.glb", Vector3(36.0, 0.0, 8.2), 25.0, Vector3(1.7, 2.0, 1.7)],
		["nature/PineTree_3.glb", Vector3(39.0, 0.0, 17.5), -55.0, Vector3(1.8, 2.1, 1.8)],
	]:
		_add_corner_shrub(str(out_p[0]), out_p[1] as Vector3, float(out_p[2]), out_p[3] as Vector3, root)
	for er_def: Array in [
		["nature/Rock_4.glb", Vector3(40.5, -0.4, -2.5), -35.0, Vector3(5.6, 4.6, 8.2)],
		["nature/Rock_3.glb", Vector3(35.2, -0.3, -9.8), 20.0, Vector3(3.4, 2.6, 3.8)],
	]:
		var east_rock: Node3D = _spawn_model(str(er_def[0]), er_def[1] as Vector3, float(er_def[2]), er_def[3] as Vector3, root)
		if east_rock != null:
			_tint_distant_peak(east_rock)

	_spawn_model("village/Prop_Wagon.gltf", Vector3(26.2, 0.0, 0.55), -18.0, Vector3(1.02, 1.02, 1.02), root)
	_spawn_model("village/Prop_Crate.gltf", Vector3(13.4, 0.0, -2.9), -16.0, Vector3(0.72, 0.72, 0.72), root)
	_spawn_model("medieval/barrels.glb", Vector3(22.5, 0.0, 2.8), 18.0, Vector3(1.25, 1.25, 1.25), root)

func _build_south_canal_and_lakeside_park() -> void:
	var root: Node3D = Node3D.new()
	root.name = "SouthCanalAndPark"
	add_child(root)

	var canal := MeshInstance3D.new()
	var cm := PlaneMesh.new()
	cm.size = Vector2(116.0, 5.5)
	var canal_material := ShaderMaterial.new()
	canal_material.shader = preload("res://shaders/hd2d_water.gdshader")
	# Visible water stops at the inner faces of the two damp masonry strips.
	canal_material.set_shader_parameter("shore_rect", Vector4(0.0, 0.0, 58.0, 2.37))
	cm.material = canal_material
	canal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	canal.mesh = cm
	canal.position = Vector3(0.0, -0.24, 12.6)
	root.add_child(canal)

	# Carved stone quay embankments + damp dark waterline strips along canal masonry
	var wet_line_mat: StandardMaterial3D = StandardMaterial3D.new()
	wet_line_mat.albedo_color = Color(0.15, 0.16, 0.18, 1.0)
	wet_line_mat.roughness = 0.40
	for bz: float in [9.9, 15.3]:
		var quay: MeshInstance3D = MeshInstance3D.new()
		var qbm: BoxMesh = BoxMesh.new()
		qbm.size = Vector3(116.0, 0.72, 0.56)
		qbm.material = _mat_stone_wall
		quay.mesh = qbm
		quay.position = Vector3(0.0, -0.02, bz)
		root.add_child(quay)

		var coping: MeshInstance3D = MeshInstance3D.new()
		var cbm: BoxMesh = BoxMesh.new()
		cbm.size = Vector3(116.0, 0.10, 0.68)
		cbm.material = _mat_stone_step
		coping.mesh = cbm
		coping.position = Vector3(0.0, 0.38, bz)
		root.add_child(coping)

		var wet_z: float = 10.18 if bz < 12.0 else 15.02
		var waterline: MeshInstance3D = MeshInstance3D.new()
		var wm: BoxMesh = BoxMesh.new()
		wm.size = Vector3(116.0, 0.24, 0.10)
		wm.material = wet_line_mat
		waterline.mesh = wm
		waterline.position = Vector3(0.0, -0.22, wet_z)
		root.add_child(waterline)

	# 3 Arched Timber Footbridges at X = -14, 0, +14 with continuous sloped handrails & wrought-iron lamps
	for bx: float in [-14.0, 0.0, 14.0]:
		for seg: int in range(7):
			var t0: float = float(seg) / 7.0
			var t1: float = float(seg + 1) / 7.0
			var t: float = (float(seg) + 0.5) / 7.0
			var y0: float = 0.08 + sin(t0 * PI) * 0.46
			var y1: float = 0.08 + sin(t1 * PI) * 0.46
			var plank_y: float = (y0 + y1) * 0.5
			var plank_z: float = 10.0 + t * 5.2
			var slope_rad: float = -atan2(y1 - y0, 5.2 / 7.0)

			var pl: MeshInstance3D = MeshInstance3D.new()
			var pbm: BoxMesh = BoxMesh.new()
			pbm.size = Vector3(3.6, 0.16, 0.80)
			pbm.material = _mat_wood_plank
			pl.mesh = pbm
			pl.position = Vector3(bx, plank_y, plank_z)
			pl.rotation.x = slope_rad
			root.add_child(pl)

			for sx: float in [-1.76, 1.76]:
				var curb: MeshInstance3D = MeshInstance3D.new()
				var curb_m: BoxMesh = BoxMesh.new()
				curb_m.size = Vector3(0.14, 0.18, 0.84)
				curb_m.material = _mat_wood_dark
				curb.mesh = curb_m
				curb.position = Vector3(bx + sx, plank_y + 0.14, plank_z)
				curb.rotation.x = slope_rad
				root.add_child(curb)

				if seg == 0 or seg == 2 or seg == 4 or seg == 6:
					var post: MeshInstance3D = MeshInstance3D.new()
					var post_m: BoxMesh = BoxMesh.new()
					post_m.size = Vector3(0.14, 0.80, 0.14)
					post_m.material = _mat_wood_dark
					post.mesh = post_m
					post.position = Vector3(bx + sx, plank_y + 0.43, plank_z)
					root.add_child(post)

				var rail: MeshInstance3D = MeshInstance3D.new()
				var rail_m: BoxMesh = BoxMesh.new()
				rail_m.size = Vector3(0.10, 0.10, 0.86)
				rail_m.material = _mat_wood_plank
				rail.mesh = rail_m
				rail.position = Vector3(bx + sx, plank_y + 0.80, plank_z)
				rail.rotation.x = slope_rad
				root.add_child(rail)

		if absf(bx) < 0.5:
			# Place central north quay lamp beside the fishing pier (-6.2, 9.85) so central plaza bottom frame stays completely unobstructed
			_add_warm_lamp(Vector3(-6.2, 0.0, 9.85), root, 1.28, 6.8, 1.0)
			_add_warm_lamp(Vector3(2.65, 0.0, 15.45), root, 1.28, 6.8, -1.0)
		else:
			_add_warm_lamp(Vector3(bx - 1.95, 0.0, 9.85), root, 1.28, 6.8, 1.0)
			_add_warm_lamp(Vector3(bx + 1.95, 0.0, 15.45), root, 1.28, 6.8, -1.0)

	# Fishing Pier at X = -6.8 jutting out over canal
	var pier: MeshInstance3D = MeshInstance3D.new()
	var pier_bm: BoxMesh = BoxMesh.new()
	pier_bm.size = Vector3(3.0, 0.18, 2.5)
	pier_bm.material = _mat_wood_plank
	pier.mesh = pier_bm
	pier.position = Vector3(-6.8, 0.24, 14.5)
	root.add_child(pier)
	for px: float in [-8.1, -5.5]:
		for pz: float in [13.4, 15.2]:
			var piling: MeshInstance3D = MeshInstance3D.new()
			var pil_cm: CylinderMesh = CylinderMesh.new()
			pil_cm.top_radius = 0.11
			pil_cm.bottom_radius = 0.13
			pil_cm.height = 1.30
			pil_cm.material = _mat_wood_dark
			piling.mesh = pil_cm
			piling.position = Vector3(px, 0.05, pz)
			root.add_child(piling)

	# Authentic Stone-Ring Campfires (South Promenade & Lakeside Garden)
	_add_campfire(Vector3(-1.2, 0.0, 8.8), root)
	_add_campfire(Vector3(9.8, 0.0, 18.4), root)

	# Low carved stone outer border along South Lakeside Park (zero tall trees/roofs in foreground Z > 18!)
	for seg: Array in [[-24.0, -10.0], [-10.0, 6.0], [6.0, 24.0]]:
		_add_carved_balustrade_span(float(seg[0]), float(seg[1]), 21.1, root)

	# South Lakeside Benches & Wrought-Iron Street Lamps matching Plaza Quality
	_add_street_bench(Vector3(-11.2, 0.0, 19.6), 180.0, root)
	_add_street_bench(Vector3(11.8, 0.0, 19.6), 180.0, root)
	_add_warm_lamp(Vector3(-17.8, 0.0, 16.5), root, 1.25, 6.8, 1.0)
	_add_warm_lamp(Vector3(17.8, 0.0, 16.5), root, 1.25, 6.8, -1.0)

	# Unified 16-bit muted-moss pixel-art shrubs & wildflowers along South Bank (coherent with Starberry cluster!)
	var south_pixel_foliage: Array = [
		["shrub", Vector3(-19.8, 0.02, 17.2), 0.90, 1],
		["grass", Vector3(-19.0, 0.02, 17.7), 0.82, 2],
		["shrub", Vector3(-18.6, 0.02, 20.1), 0.84, 3],
		["flower_grass", Vector3(-17.4, 0.02, 19.6), 0.86, 4],
		["flower_grass", Vector3(-15.7, 0.02, 19.8), 0.90, 5],
		["grass", Vector3(-14.6, 0.02, 17.0), 0.80, 6],
		["shrub", Vector3(-13.4, 0.02, 20.2), 0.82, 7],
		["grass", Vector3(-4.2, 0.02, 19.8), 0.84, 8],
		["shrub", Vector3(4.5, 0.02, 20.1), 0.88, 9],
		["flower_grass", Vector3(5.4, 0.02, 19.7), 0.85, 10],
		["shrub", Vector3(15.2, 0.02, 19.6), 0.92, 12],
		["flower_grass", Vector3(16.2, 0.02, 20.0), 0.86, 13],
		["grass", Vector3(19.2, 0.02, 17.4), 0.84, 14],
	]
	for pf: Array in south_pixel_foliage:
		var holder_pf: Node3D = Node3D.new()
		holder_pf.position = pf[1] as Vector3
		root.add_child(holder_pf)
		build_pixel_bush(str(pf[0]), float(pf[2]), holder_pf, int(pf[3]))

	var outer_trees: Array = [
		["nature/MapleTree_1.glb", Vector3(-28.8, 0.0, 16.5), 20.0, Vector3(1.4, 1.5, 1.4)],
		["nature/MapleTree_2.glb", Vector3(28.8, 0.0, 16.5), -30.0, Vector3(1.4, 1.5, 1.4)],
	]
	for item: Array in outer_trees:
		_add_corner_shrub(str(item[0]), item[1] as Vector3, float(item[2]), item[3] as Vector3, root)

func _build_street_lamps_and_distant_horizon() -> void:
	var root: Node3D = Node3D.new()
	root.name = "LanternsAndHorizon"
	add_child(root)

	var lamp_positions: Array = [
		[Vector3(-24.0, 0.0, -1.5), 1.0],
		[Vector3(-15.0, 0.0, -1.5), 1.0],
		[Vector3(-8.5, 0.0, -1.5), 1.0],
		[Vector3(8.5, 0.0, -1.5), -1.0],
		[Vector3(15.0, 0.0, -1.5), -1.0],
		[Vector3(24.0, 0.0, -1.5), -1.0],
		[Vector3(-9.0, 0.0, 6.2), 1.0],
		[Vector3(9.0, 0.0, 6.2), -1.0],
	]
	for lp: Array in lamp_positions:
		_add_warm_lamp(lp[0] as Vector3, root, 1.30, 7.0, float(lp[1]))

	# Distant low-saturation twilight mountain peaks framing upper horizon without blocking sunset gradient
	var horizon: Array = [
		["nature/Rock_3.glb", Vector3(-34.0, -0.4, -38.0), 25.0, Vector3(8.5, 5.2, 5.8)],
		["nature/Rock_1.glb", Vector3(-13.0, -0.2, -44.0), 65.0, Vector3(9.5, 5.6, 6.0)],
		["nature/Rock_2.glb", Vector3(13.0, -0.2, -44.0), -40.0, Vector3(9.5, 5.6, 6.0)],
		["nature/Rock_4.glb", Vector3(34.0, -0.4, -38.0), 110.0, Vector3(8.5, 5.2, 5.8)],
		["nature/PineTree_2.glb", Vector3(-24.0, 1.95, -16.5), 35.0, Vector3(1.8, 2.0, 1.8)],
		["nature/PineTree_3.glb", Vector3(-18.5, 1.95, -18.5), 75.0, Vector3(1.7, 1.9, 1.7)],
		["nature/PineTree_4.glb", Vector3(18.5, 1.95, -18.5), -25.0, Vector3(1.7, 1.9, 1.7)],
		["nature/PineTree_1.glb", Vector3(24.0, 1.95, -16.5), 55.0, Vector3(1.8, 2.0, 1.8)],
	]
	for item: Array in horizon:
		var m: Node3D = _spawn_model(str(item[0]), item[1] as Vector3, float(item[2]), item[3] as Vector3, root)
		if m != null and str(item[0]).contains("Rock_"):
			_tint_distant_peak(m)

func _tint_distant_peak(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			for i: int in range(mi.mesh.get_surface_count()):
				var mat: StandardMaterial3D = StandardMaterial3D.new()
				mat.albedo_color = Color(0.24, 0.24, 0.31, 1.0)
				mat.roughness = 0.94
				mi.set_surface_override_material(i, mat)
	for c: Node in node.get_children():
		_tint_distant_peak(c)

func _make_soft_particle_tex() -> Texture2D:
	var img: Image = Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y: int in range(32):
		for x: int in range(32):
			var d: float = Vector2((float(x) + 0.5) / 16.0 - 1.0, (float(y) + 0.5) / 16.0 - 1.0).length()
			var a: float = clampf(pow(maxf(0.0, 1.0 - d), 1.8), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)
