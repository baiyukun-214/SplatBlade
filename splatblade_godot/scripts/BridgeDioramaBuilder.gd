extends Node3D
class_name BridgeDioramaBuilder

# Upgraded HD-2D Border Bridge Diorama matching Act I Red Iron Town's visual standard:
#   - Cool weathered cobblestone shader on bridge deck (hd2d_town_cobble.gdshader)
#   - Matte weathered slate battlements, piers & towers (zero plastic gloss!)
#   - Flowing river surface tuned for wide gorge (hd2d_water.gdshader)
#   - Wrought-iron gooseneck street lamps with hexagonal lanterns & warm downward light pools
#   - Unified muted-moss 16-bit pixel-art bushes & desaturated highland pines + boundary cliff rocks

var _scene_cache: Dictionary = {}
var _mat_iron_dark: StandardMaterial3D
var _mat_lantern_glass: StandardMaterial3D
var _mat_wood_dark: StandardMaterial3D
var _mat_stone_weathered: StandardMaterial3D
var _flicker_lights: Array[OmniLight3D] = []
var _flicker_base_energies: Array[float] = []
var _time: float = 0.0

func _ready() -> void:
	_init_shared_materials()
	_hide_legacy_graybox_nodes()
	_upgrade_base_bridge_materials()
	_upgrade_ambient_stardust()
	_build_bridge_architecture()
	_build_west_highland_watchtower()
	_build_east_terraced_cliffs_and_dock()
	_build_lush_nature_layers()
	_build_bridge_lamps_and_campfires()
	_build_twilight_vista_and_mist()

func _process(delta: float) -> void:
	_time += delta
	for i: int in range(_flicker_lights.size()):
		var l: OmniLight3D = _flicker_lights[i]
		if l != null:
			var be: float = _flicker_base_energies[i]
			l.light_energy = be + sin(_time * 5.6 + float(i) * 1.7) * (be * 0.07)

func _init_shared_materials() -> void:
	_mat_iron_dark = StandardMaterial3D.new()
	_mat_iron_dark.albedo_color = Color(0.11, 0.11, 0.13, 1.0)
	_mat_iron_dark.metallic = 0.58
	_mat_iron_dark.roughness = 0.52

	_mat_lantern_glass = StandardMaterial3D.new()
	_mat_lantern_glass.albedo_color = Color(1.0, 0.84, 0.50, 1.0)
	_mat_lantern_glass.emission_enabled = true
	_mat_lantern_glass.emission = Color(1.0, 0.72, 0.30, 1.0)
	_mat_lantern_glass.emission_energy_multiplier = 1.65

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
	# 1. Keep vertical bridge sides textured with triplanar weathered stone (prevents vertical stripe stretching!)
	#    and place a crisp top-surface cobblestone PlaneMesh matching Red Iron Town's street shader.
	var deck: MeshInstance3D = get_node_or_null("BridgeDeck") as MeshInstance3D
	if deck != null:
		deck.set_surface_override_material(0, _mat_stone_weathered)
		if ResourceLoader.exists("res://shaders/hd2d_town_cobble.gdshader"):
			var cmat: ShaderMaterial = ShaderMaterial.new()
			cmat.shader = load("res://shaders/hd2d_town_cobble.gdshader") as Shader
			var alb_p: String = "res://assets/models/village/T_UnevenBrick_BaseColor.png"
			var nrm_p: String = "res://assets/models/village/T_UnevenBrick_Normal.png"
			if not ResourceLoader.exists(alb_p):
				alb_p = "res://assets/textures/stone_cobble_albedo.png"
			if not ResourceLoader.exists(nrm_p):
				nrm_p = "res://assets/textures/stone_cobble_normal.png"
			if ResourceLoader.exists(alb_p):
				cmat.set_shader_parameter("cobble_albedo", load(alb_p) as Texture2D)
			if ResourceLoader.exists(nrm_p):
				cmat.set_shader_parameter("cobble_normal", load(nrm_p) as Texture2D)
			cmat.set_shader_parameter("cobble_uv_scale", 0.56)
			var deck_top: MeshInstance3D = MeshInstance3D.new()
			deck_top.name = "BridgeDeckCobbleTop"
			var pm: PlaneMesh = PlaneMesh.new()
			pm.size = Vector2(24.0, 5.56)
			pm.material = cmat
			deck_top.mesh = pm
			deck_top.position = Vector3(0.0, 0.005, 0.0)
			add_child(deck_top)

	# 2. Match weathered stone trim on curbs, posts, piers & arch braces
	for sname: String in ["CurbSouth", "PostSW1", "PostSE1", "PostNW1", "PostNE1", "PierWest", "PierEast", "ArchBraceW", "ArchBraceE"]:
		var smi: MeshInstance3D = get_node_or_null(sname) as MeshInstance3D
		if smi != null:
			smi.set_surface_override_material(0, _mat_stone_weathered)

	# 3. Dedicated smooth HD-2D gorge river shader (no Red Iron lamp grid, no Nyquist white bokeh dots, seamless dusk fog fade)
	var river: MeshInstance3D = get_node_or_null("RiverSurface") as MeshInstance3D
	if river != null:
		river.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if ResourceLoader.exists("res://shaders/hd2d_bridge_water.gdshader"):
			var rmat: ShaderMaterial = ShaderMaterial.new()
			rmat.shader = load("res://shaders/hd2d_bridge_water.gdshader") as Shader
			rmat.set_shader_parameter("wave_speed", 0.45)
			river.set_surface_override_material(0, rmat)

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

	# North parapet: real medieval stone battlements along the bridge edge
	for i: int in range(-5, 6):
		var bx: float = float(i) * 2.0
		_spawn_glb("medieval/battlement.glb", Vector3(bx, 0.0, -2.65), 0.0, Vector3(2.0, 1.35, 1.5), root)

	# Raised south stone curb edging & corner stone piers matching Red Iron Town balustrade craft
	for sx: float in [-8.0, 0.0, 8.0]:
		_spawn_glb("medieval/column.glb", Vector3(sx, 0.0, -2.55), 0.0, Vector3(1.1, 0.9, 1.1), root)

	# Bridge entrance stone columns & props
	_spawn_glb("medieval/column.glb", Vector3(-11.2, 0.0, -2.5), 0.0, Vector3(1.6, 1.8, 1.6), root)
	_spawn_glb("medieval/column.glb", Vector3(11.2, 0.0, -2.5), 0.0, Vector3(1.6, 1.8, 1.6), root)
	_spawn_glb("medieval/column-damaged.glb", Vector3(-11.2, 0.0, 2.5), 0.0, Vector3(1.4, 1.2, 1.4), root)
	_spawn_glb("medieval/column-damaged.glb", Vector3(11.2, 0.0, 2.5), 0.0, Vector3(1.4, 1.2, 1.4), root)

	# Clustered bridge storytelling props (barrels, roped crates)
	_spawn_glb("medieval/barrels.glb", Vector3(-8.8, 0.0, -1.92), 25.0, Vector3(1.42, 1.42, 1.42), root)
	_spawn_glb("medieval/detail-crate-ropes.glb", Vector3(-7.7, 0.0, -1.96), -15.0, Vector3(1.38, 1.38, 1.38), root)
	_spawn_glb("medieval/detail-barrel.glb", Vector3(8.3, 0.0, -1.92), 40.0, Vector3(1.38, 1.38, 1.38), root)
	_spawn_glb("medieval/detail-crate.glb", Vector3(9.2, 0.0, -1.88), 12.0, Vector3(1.35, 1.35, 1.35), root)

func _build_west_highland_watchtower() -> void:
	var root: Node3D = Node3D.new()
	root.name = "WestHighland"
	add_child(root)

	# Stone staircase climbing from bridge level (y=0) up to West Terrace (y=1.6)
	_spawn_glb("medieval/stairs-stone.glb", Vector3(-12.6, 0.0, -1.5), -90.0, Vector3(2.4, 1.8, 2.4), root)
	_spawn_glb("medieval/stairs-stone.glb", Vector3(-12.6, 0.0, 0.9), -90.0, Vector3(2.4, 1.8, 2.4), root)

	# Raised stone terrace retaining walls (y = 0 to +1.8m)
	for gz: int in range(-4, 5):
		var zpos: float = float(gz) * 2.2
		_spawn_glb("medieval/wall-fortified.glb", Vector3(-14.2, 0.0, zpos), 90.0, Vector3(2.2, 1.9, 2.2), root)
		_spawn_glb("medieval/floor-flat.glb", Vector3(-16.2, 1.85, zpos), 0.0, Vector3(4.2, 1.0, 2.4), root)

	# Frontier Watchtower rising high above West Terrace
	var tower_pos: Vector3 = Vector3(-16.4, 1.85, -3.2)
	_spawn_glb("medieval/tower-base.glb", tower_pos, 0.0, Vector3(2.8, 2.5, 2.8), root)
	_spawn_glb("medieval/tower.glb", tower_pos + Vector3(0.0, 2.4, 0.0), 0.0, Vector3(2.8, 2.5, 2.8), root)
	_spawn_glb("medieval/tower-top.glb", tower_pos + Vector3(0.0, 4.8, 0.0), 0.0, Vector3(2.8, 2.4, 2.8), root)

	# Guardhouse cabin beside watchtower
	_spawn_glb("medieval/wall-pane-wood-door.glb", Vector3(-16.0, 1.85, 1.4), 90.0, Vector3(2.6, 2.2, 2.6), root)
	_spawn_glb("medieval/wall-pane-wood-window.glb", Vector3(-16.0, 1.85, 3.8), 90.0, Vector3(2.6, 2.2, 2.6), root)
	_spawn_glb("medieval/roof-high-side.glb", Vector3(-16.5, 4.0, 2.6), 90.0, Vector3(3.2, 2.4, 3.6), root)

	# Grounded wooden railing along south terrace edge (removed floating north walls over open water)
	_spawn_glb("medieval/fence-wood.glb", Vector3(-14.6, 1.85, 6.2), 18.0, Vector3(1.4, 1.2, 1.4), root)

	# Soft warm beacon lantern on watchtower parapet
	var tower_light: OmniLight3D = OmniLight3D.new()
	tower_light.position = tower_pos + Vector3(1.2, 5.4, 1.2)
	tower_light.light_color = Color(1.0, 0.72, 0.34, 1.0)
	tower_light.light_energy = 2.4
	tower_light.omni_range = 13.0
	root.add_child(tower_light)

func _build_east_terraced_cliffs_and_dock() -> void:
	var root: Node3D = Node3D.new()
	root.name = "EastHighlandAndDock"
	add_child(root)

	# Lower River Ferry Dock
	_spawn_glb("medieval/dock-side.glb", Vector3(10.8, -1.85, 4.6), 0.0, Vector3(2.2, 1.8, 2.2), root)
	_spawn_glb("medieval/dock-corner.glb", Vector3(8.6, -1.85, 4.6), 0.0, Vector3(2.2, 1.8, 2.2), root)
	_spawn_glb("medieval/barrels.glb", Vector3(10.2, -1.55, 4.5), 15.0, Vector3(1.35, 1.35, 1.35), root)

	# Muted weathered cliff rocks anchoring immediate west & east bridge abutments
	# (Distant low-poly scaled horizon rock blobs & mid-river fin boulder removed in favor of HD-2D twilight vista)
	var cliff_rocks: Array = [
		["nature/Rock_1.glb", Vector3(-13.2, -1.5, 4.4), 15.0, Vector3(3.2, 2.2, 3.0)],
		["nature/Rock_2.glb", Vector3(-12.8, -1.8, -4.8), 75.0, Vector3(3.0, 2.0, 2.8)],
		["nature/Rock_3.glb", Vector3(-16.2, -1.0, -6.2), 140.0, Vector3(3.6, 2.4, 3.4)],
		["nature/Rock_2.glb", Vector3(-17.5, -0.8, 4.8), -25.0, Vector3(4.2, 2.6, 4.4)],
		["nature/Rock_1.glb", Vector3(14.2, -1.4, 5.2), 110.0, Vector3(3.2, 2.2, 3.0)],
		["nature/Rock_2.glb", Vector3(19.2, -0.6, 3.6), -20.0, Vector3(3.8, 2.4, 3.8)],
	]
	for item: Array in cliff_rocks:
		_spawn_glb(str(item[0]), item[1] as Vector3, float(item[2]), item[3] as Vector3, root)

	# East Highland ruined stone arch/post overlooking the bridge
	_spawn_glb("medieval/stairs-stone.glb", Vector3(12.6, 0.0, -0.8), 90.0, Vector3(2.2, 1.7, 2.2), root)
	_spawn_glb("medieval/wall-fortified-gate.glb", Vector3(14.8, 1.2, -1.2), 90.0, Vector3(2.4, 2.2, 2.4), root)

func _build_lush_nature_layers() -> void:
	var root: Node3D = Node3D.new()
	root.name = "StylizedNature"
	add_child(root)

	# Desaturated muted highland conifers & autumn trees framing outer banks (never blocking bridge sightline)
	var trees: Array = [
		["nature/PineTree_1.glb", Vector3(-14.8, 0.2, -6.5), 10.0, Vector3(1.45, 1.55, 1.45)],
		["nature/PineTree_2.glb", Vector3(-18.6, 1.6, -5.8), 45.0, Vector3(1.5, 1.7, 1.5)],
		["nature/PineTree_3.glb", Vector3(-19.5, 1.6, 0.4), 110.0, Vector3(1.6, 1.8, 1.6)],
		["nature/MapleTree_1.glb", Vector3(-15.4, 0.3, 5.8), -30.0, Vector3(1.3, 1.4, 1.3)],
		["nature/PineTree_2.glb", Vector3(19.8, 0.4, -5.2), 80.0, Vector3(1.55, 1.75, 1.55)],
		["nature/MapleTree_4.glb", Vector3(17.8, 0.6, 4.8), -45.0, Vector3(1.3, 1.35, 1.3)],
		["nature/PineTree_3.glb", Vector3(14.5, 0.1, 6.4), 65.0, Vector3(1.35, 1.45, 1.35)],
	]
	for item: Array in trees:
		_spawn_glb(str(item[0]), item[1] as Vector3, float(item[2]), item[3] as Vector3, root)

	# Unified 16-bit muted-moss pixel-art bushes & wildflowers matching Red Iron Town South Bank
	var pixel_foliage: Array = [
		["shrub", Vector3(-12.2, 0.02, -3.5), 0.96, 1],
		["grass", Vector3(-11.8, 0.02, 3.0), 0.88, 2],
		["flower_grass", Vector3(-12.6, 0.02, 3.6), 0.94, 3],
		["shrub", Vector3(-13.4, 0.02, -4.1), 1.02, 4],
		["shrub", Vector3(12.2, 0.02, -3.4), 0.98, 5],
		["grass", Vector3(11.9, 0.02, 3.1), 0.90, 6],
		["flower_grass", Vector3(12.8, 0.02, 3.7), 0.96, 7],
		["shrub", Vector3(13.5, 0.02, -3.9), 1.05, 8],
	]
	for pf: Array in pixel_foliage:
		var holder: Node3D = Node3D.new()
		holder.position = pf[1] as Vector3
		root.add_child(holder)
		RedIronTownBuilder.build_pixel_bush(str(pf[0]), float(pf[2]), holder, int(pf[3]))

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

func _add_bridge_lamp(pos: Vector3, arm_dir: float, parent: Node3D) -> void:
	var lamp: Node3D = Node3D.new()
	lamp.position = pos
	parent.add_child(lamp)

	# Stepped cast-iron plinth + slender fluted pole
	var plinth: MeshInstance3D = MeshInstance3D.new()
	var pl_cm: CylinderMesh = CylinderMesh.new()
	pl_cm.top_radius = 0.09
	pl_cm.bottom_radius = 0.14
	pl_cm.height = 0.24
	pl_cm.radial_segments = 8
	pl_cm.material = _mat_iron_dark
	plinth.mesh = pl_cm
	plinth.position = Vector3(0.0, 0.12, 0.0)
	lamp.add_child(plinth)

	var pole: MeshInstance3D = MeshInstance3D.new()
	var p_cm: CylinderMesh = CylinderMesh.new()
	p_cm.top_radius = 0.036
	p_cm.bottom_radius = 0.056
	p_cm.height = 2.65
	p_cm.radial_segments = 8
	p_cm.material = _mat_iron_dark
	pole.mesh = p_cm
	pole.position = Vector3(0.0, 1.38, 0.0)
	lamp.add_child(pole)

	var neck: MeshInstance3D = MeshInstance3D.new()
	var n_bm: BoxMesh = BoxMesh.new()
	n_bm.size = Vector3(0.38, 0.048, 0.048)
	n_bm.material = _mat_iron_dark
	neck.mesh = n_bm
	neck.position = Vector3(arm_dir * 0.19, 2.70, 0.14)
	neck.rotation_degrees = Vector3(0.0, -arm_dir * 18.0, arm_dir * 12.0)
	lamp.add_child(neck)

	var head_pos: Vector3 = Vector3(arm_dir * 0.35, 2.48, 0.22)
	var cap: MeshInstance3D = MeshInstance3D.new()
	var c_cm: CylinderMesh = CylinderMesh.new()
	c_cm.top_radius = 0.02
	c_cm.bottom_radius = 0.16
	c_cm.height = 0.11
	c_cm.radial_segments = 6
	c_cm.material = _mat_iron_dark
	cap.mesh = c_cm
	cap.position = head_pos + Vector3(0.0, 0.17, 0.0)
	lamp.add_child(cap)

	var glass: MeshInstance3D = MeshInstance3D.new()
	var g_cm: CylinderMesh = CylinderMesh.new()
	g_cm.top_radius = 0.11
	g_cm.bottom_radius = 0.085
	g_cm.height = 0.22
	g_cm.radial_segments = 6
	g_cm.material = _mat_lantern_glass
	glass.mesh = g_cm
	glass.position = head_pos
	lamp.add_child(glass)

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

func _upgrade_ambient_stardust() -> void:
	# Replace raw untextured yellow squares on StardustParticles with soft radial glowing motes
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var stardust: GPUParticles3D = parent_node.get_node_or_null("StardustParticles") as GPUParticles3D
	if stardust == null:
		return
	var img: Image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y: int in range(64):
		for x: int in range(64):
			var dx: float = (float(x) + 0.5 - 32.0) / 32.0
			var dy: float = (float(y) + 0.5 - 32.0) / 32.0
			var r2: float = dx * dx + dy * dy
			var core: float = exp(-r2 * 14.0)
			var halo: float = exp(-r2 * 4.2) * 0.55
			var star: float = (exp(-absf(dx) * 18.0) * exp(-absf(dy) * 3.8) + exp(-absf(dy) * 18.0) * exp(-absf(dx) * 3.8)) * 0.35
			var alpha: float = clampf(core + halo + star, 0.0, 1.0) * smoothstep(1.0, 0.72, sqrt(r2))
			img.set_pixel(x, y, Color(1.0, 0.94, 0.72, alpha))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(0.18, 0.18)
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	smat.albedo_texture = tex
	smat.albedo_color = Color(1.0, 0.88, 0.58, 0.62)
	smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	qm.material = smat
	stardust.draw_pass_1 = qm
	stardust.amount = 48

func _build_twilight_vista_and_mist() -> void:
	var root: Node3D = Node3D.new()
	root.name = "TwilightVistaBackdrop"
	add_child(root)

	# 1. Curved HD-2D panoramic cyclorama behind the gorge river (replaces scaled low-poly rocks & blocky towers)
	if ResourceLoader.exists("res://shaders/hd2d_bridge_backdrop.gdshader"):
		var bmat: ShaderMaterial = ShaderMaterial.new()
		bmat.shader = load("res://shaders/hd2d_bridge_backdrop.gdshader") as Shader
		var vista_path: String = "res://assets/textures/bg_bridge_twilight_vista.png"
		if ResourceLoader.exists(vista_path):
			bmat.set_shader_parameter("use_vista_tex", true)
			bmat.set_shader_parameter("vista_tex", load(vista_path) as Texture2D)
		else:
			bmat.set_shader_parameter("use_vista_tex", false)

		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs: int = 40
		var radius: float = 60.0
		var arc_rad: float = deg_to_rad(132.0)
		var y_bottom: float = -3.4
		var y_top: float = 28.5
		var center_z: float = 6.0
		for i: int in range(segs):
			var u0: float = float(i) / float(segs)
			var u1: float = float(i + 1) / float(segs)
			var a0: float = -arc_rad * 0.5 + u0 * arc_rad
			var a1: float = -arc_rad * 0.5 + u1 * arc_rad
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
