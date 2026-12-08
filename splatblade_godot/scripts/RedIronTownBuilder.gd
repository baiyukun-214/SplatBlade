extends Node3D
class_name RedIronTownBuilder

# Builds Act I: Dense, Multi-Tier 4-District Red Iron Town (红铁镇 — 12+ buildings across 2 elevation tiers)
# Features continuous medieval street rows, 2-story timber/brick houses with warm glowing windows,
# elevated North hillside skyline (+1.85m), South market stalls/warehouses, and the Great Forge.

var _scene_cache: Dictionary = {}
var _flicker_lights: Array[OmniLight3D] = []
var _time: float = 0.0
var _mat_window_glow: StandardMaterial3D
var _mat_window_dim: StandardMaterial3D
var _mat_door_open: StandardMaterial3D

static func is_walkable(pos: Vector3) -> bool:
	var x: float = pos.x
	var z: float = pos.z
	# 1. Main East-West Red-Brick Boulevard
	if x >= -30.5 and x <= 30.5 and z >= -3.5 and z <= 4.4:
		return true
	# 2. Central Great Forge Plaza & North Guild Steps
	if x >= -5.2 and x <= 6.2 and z >= -5.2 and z <= 4.4:
		return true
	# 3. North Enterable Building Doorway Alcoves (Smithy / Tavern / Workshop / NW Chest Alley)
	if x >= -17.2 and x <= -13.2 and z >= -4.8 and z <= -3.0:
		return true
	if x >= 13.2 and x <= 17.2 and z >= -4.8 and z <= -3.0:
		return true
	if x >= 22.6 and x <= 26.6 and z >= -5.0 and z <= -3.0:
		return true
	if x >= -30.5 and x <= -27.0 and z >= -5.2 and z <= -3.0:
		return true
	# 4. Three Crosswalks linking Main Boulevard to South Maple Promenade
	if absf(x) <= 2.8 and z >= 4.0 and z <= 10.6:
		return true
	if x >= -18.2 and x <= -13.8 and z >= 4.0 and z <= 10.6:
		return true
	if x >= 13.8 and x <= 18.2 and z >= 4.0 and z <= 10.6:
		return true
	# 5. South Maple Promenade Walkway
	if x >= -21.5 and x <= 29.8 and z >= 7.2 and z <= 10.6:
		return true
	return false

func _ready() -> void:
	_mat_window_glow = StandardMaterial3D.new()
	_mat_window_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_window_glow.albedo_color = Color(1.0, 0.86, 0.46, 1.0)
	_mat_window_glow.emission_enabled = true
	_mat_window_glow.emission = Color(1.0, 0.72, 0.26, 1.0)
	_mat_window_glow.emission_energy_multiplier = 2.8

	_mat_window_dim = StandardMaterial3D.new()
	_mat_window_dim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_window_dim.albedo_color = Color(0.36, 0.30, 0.28, 1.0)
	_mat_window_dim.emission_enabled = true
	_mat_window_dim.emission = Color(0.45, 0.32, 0.20, 1.0)
	_mat_window_dim.emission_energy_multiplier = 0.45

	_mat_door_open = StandardMaterial3D.new()
	_mat_door_open.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_door_open.albedo_color = Color(1.0, 0.90, 0.58, 1.0)
	_mat_door_open.emission_enabled = true
	_mat_door_open.emission = Color(1.0, 0.76, 0.32, 1.0)
	_mat_door_open.emission_energy_multiplier = 3.2

	_build_sprawling_ground_and_roads()
	_build_central_great_forge()
	_build_north_hillside_skyline()
	_build_west_smithy_and_ore_market()
	_build_east_tavern_and_steam_quarter()
	_build_south_warehouses_and_maple_promenade()
	_build_street_lanterns_and_perimeter_cliffs()

func _process(delta: float) -> void:
	_time += delta
	for i: int in range(_flicker_lights.size()):
		var l: OmniLight3D = _flicker_lights[i]
		if l != null:
			var base_e: float = 5.4 if i == 0 else 2.6
			l.light_energy = base_e + sin(_time * 6.8 + float(i) * 1.7) * 0.42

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

	# Enterable buildings glow bright golden-amber with open doorway light; scenic houses stay softly dimmed
	_add_window_glow(Vector3(-2.0, 1.25, 1.26), h, enterable)
	_add_window_glow(Vector3(2.0, 1.25, 1.26), h, enterable)
	if enterable:
		var door_glow: MeshInstance3D = MeshInstance3D.new()
		var dq: QuadMesh = QuadMesh.new()
		dq.size = Vector2(0.95, 1.65)
		dq.material = _mat_door_open
		door_glow.mesh = dq
		door_glow.position = Vector3(0.0, 0.88, 1.24)
		door_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		h.add_child(door_glow)
		var dl: OmniLight3D = OmniLight3D.new()
		dl.position = Vector3(0.0, 1.4, 2.2)
		dl.light_color = Color(1.0, 0.76, 0.34, 1.0)
		dl.light_energy = 3.2
		dl.omni_range = 8.5
		h.add_child(dl)

	var roof_y: float = 2.7
	if two_story:
		_spawn_model("village/Wall_Plaster_WoodGrid.gltf", Vector3(-2.0, 2.55, 1.3), 0.0, Vector3(1.0, 1.0, 1.0), h)
		_spawn_model("village/Wall_Plaster_Window_Wide_Round.gltf", Vector3(0.0, 2.55, 1.3), 0.0, Vector3(1.0, 1.0, 1.0), h)
		_spawn_model("village/Wall_Plaster_WoodGrid.gltf", Vector3(2.0, 2.55, 1.3), 0.0, Vector3(1.0, 1.0, 1.0), h)
		_spawn_model("village/Balcony_Simple_Straight.gltf", Vector3(0.0, 2.55, 1.95), 0.0, Vector3(1.0, 1.0, 1.0), h)
		_add_window_glow(Vector3(0.0, 3.75, 1.36), h, enterable)
		roof_y = 5.15

	_spawn_model("village/Roof_RoundTiles_6x8.gltf", Vector3(0.0, roof_y, -0.4), 90.0, Vector3(1.0, 1.0, 1.0), h)
	_spawn_model("village/Prop_Chimney.gltf", Vector3(-1.5, roof_y + 0.55, -0.4), 0.0, Vector3(1.1, 1.2, 1.1), h)

func _add_window_glow(pos: Vector3, parent: Node3D, bright: bool) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.82, 0.88)
	q.material = _mat_window_glow if bright else _mat_window_dim
	mi.mesh = q
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

func _add_warm_lamp(pos: Vector3, parent: Node3D, energy: float = 2.6, rng: float = 11.5) -> void:
	var pole: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = 0.08
	cm.height = 2.3
	var iron: StandardMaterial3D = StandardMaterial3D.new()
	iron.albedo_color = Color(0.16, 0.15, 0.19, 1.0)
	iron.metallic = 0.72
	iron.roughness = 0.42
	cm.material = iron
	pole.mesh = cm
	pole.position = pos + Vector3(0.0, 1.15, 0.0)
	parent.add_child(pole)

	var glass: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.28, 0.36, 0.28)
	bm.material = _mat_window_glow
	glass.mesh = bm
	glass.position = pos + Vector3(0.0, 2.38, 0.0)
	parent.add_child(glass)

	var ol: OmniLight3D = OmniLight3D.new()
	ol.position = pos + Vector3(0.0, 2.35, 0.2)
	ol.light_color = Color(1.0, 0.68, 0.30, 1.0)
	ol.light_energy = energy
	ol.omni_range = rng
	parent.add_child(ol)
	_flicker_lights.append(ol)

func _build_sprawling_ground_and_roads() -> void:
	var root: Node3D = Node3D.new()
	root.name = "TownGround"
	add_child(root)

	var floor_mi: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(86.0, 42.0)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.74, 0.64, 0.56, 1.0)
	mat.roughness = 0.88
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/textures/stone_cobble_albedo.png"):
		mat.albedo_texture = load("res://assets/textures/stone_cobble_albedo.png") as Texture2D
		mat.uv1_scale = Vector3(36.0, 18.0, 1.0)
	if ResourceLoader.exists("res://assets/textures/stone_cobble_normal.png"):
		mat.normal_enabled = true
		mat.normal_texture = load("res://assets/textures/stone_cobble_normal.png") as Texture2D
	pm.material = mat
	floor_mi.mesh = pm
	floor_mi.position = Vector3(0.0, 0.0, 2.0)
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(floor_mi)

	var garden_mi: MeshInstance3D = MeshInstance3D.new()
	var gm: PlaneMesh = PlaneMesh.new()
	gm.size = Vector2(78.0, 10.5)
	var gmat: StandardMaterial3D = StandardMaterial3D.new()
	gmat.albedo_color = Color(0.68, 0.72, 0.54, 1.0)
	gmat.roughness = 0.92
	gmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/textures/grass_moss_albedo.png"):
		gmat.albedo_texture = load("res://assets/textures/grass_moss_albedo.png") as Texture2D
		gmat.uv1_scale = Vector3(28.0, 4.5, 1.0)
	gm.material = gmat
	garden_mi.mesh = gm
	garden_mi.position = Vector3(0.0, 0.015, 11.4)
	garden_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(garden_mi)

	# Continuous Red-Brick Boulevard East-West & 3 North-South Crosswalks + South Promenade
	for ix: int in range(-15, 16):
		_spawn_model("village/Floor_RedBrick.gltf", Vector3(float(ix) * 2.0, 0.025, 0.6), 0.0, Vector3(1.0, 1.0, 1.0), root)
	for cx: float in [-16.0, 0.0, 16.0]:
		for iz: int in range(1, 5):
			_spawn_model("village/Floor_RedBrick.gltf", Vector3(cx, 0.025, 0.6 + float(iz) * 2.0), 0.0, Vector3(1.0, 1.0, 1.0), root)
	for ix: int in range(-10, 15):
		_spawn_model("village/Floor_RedBrick.gltf", Vector3(float(ix) * 2.0, 0.028, 8.8), 0.0, Vector3(1.0, 1.0, 1.0), root)

	# Low Carved Stone Curbs framing the South Promenade border so walkways read crisply
	var curb_mat: StandardMaterial3D = StandardMaterial3D.new()
	curb_mat.albedo_color = Color(0.46, 0.40, 0.38, 1.0)
	curb_mat.roughness = 0.85
	for seg: Array in [
		[Vector3(10.2, 0.34, 0.42), Vector3(-9.5, 0.17, 4.75)],
		[Vector3(10.2, 0.34, 0.42), Vector3(9.5, 0.17, 4.75)],
		[Vector3(11.6, 0.34, 0.42), Vector3(-24.4, 0.17, 4.75)],
		[Vector3(11.6, 0.34, 0.42), Vector3(24.4, 0.17, 4.75)],
		[Vector3(52.0, 0.38, 0.45), Vector3(4.0, 0.19, 10.95)],
	]:
		var cmi: MeshInstance3D = MeshInstance3D.new()
		var cbm: BoxMesh = BoxMesh.new()
		cbm.size = seg[0] as Vector3
		cbm.material = curb_mat
		cmi.mesh = cbm
		cmi.position = seg[1] as Vector3
		root.add_child(cmi)

	for ix: int in range(-13, 14):
		var px: float = float(ix) * 2.2
		if absf(px) > 3.2 and absf(px - 16.0) > 3.0 and absf(px + 16.0) > 3.0:
			_spawn_model("village/Prop_MetalFence_Ornament.gltf", Vector3(px, 0.0, 5.6), 0.0, Vector3(1.0, 1.0, 1.0), root)

func _build_central_great_forge() -> void:
	var root: Node3D = Node3D.new()
	root.name = "GreatForge"
	root.position = Vector3(-1.8, 0.0, -4.6)
	add_child(root)

	_spawn_model("medieval/tower-base.glb", Vector3(0.0, 0.0, 0.0), 0.0, Vector3(2.8, 1.9, 2.4), root)
	_spawn_model("village/Prop_Chimney.gltf", Vector3(-0.6, 2.4, -0.2), 0.0, Vector3(1.8, 2.1, 1.8), root)
	_spawn_model("village/Prop_Chimney2.gltf", Vector3(1.1, 2.2, -0.3), 0.0, Vector3(1.3, 1.6, 1.3), root)

	var molten: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(1.8, 0.65, 0.85)
	var mmat: StandardMaterial3D = StandardMaterial3D.new()
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.albedo_color = Color(1.0, 0.42, 0.10, 1.0)
	mmat.emission_enabled = true
	mmat.emission = Color(1.0, 0.46, 0.12, 1.0)
	mmat.emission_energy_multiplier = 3.2
	box.material = mmat
	molten.mesh = box
	molten.position = Vector3(0.0, 0.68, 1.1)
	root.add_child(molten)

	var forge_light: OmniLight3D = OmniLight3D.new()
	forge_light.position = Vector3(0.0, 1.8, 2.1)
	forge_light.light_color = Color(1.0, 0.54, 0.22, 1.0)
	forge_light.light_energy = 5.4
	forge_light.omni_range = 16.0
	forge_light.shadow_enabled = true
	root.add_child(forge_light)
	_flicker_lights.append(forge_light)

	var sparks: GPUParticles3D = GPUParticles3D.new()
	sparks.position = Vector3(0.0, 1.25, 1.0)
	sparks.amount = 44
	sparks.lifetime = 2.6
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 36.0
	pm.initial_velocity_min = 1.3
	pm.initial_velocity_max = 3.0
	pm.gravity = Vector3(0.2, 0.65, 0.0)
	pm.scale_min = 0.6
	pm.scale_max = 1.35
	sparks.process_material = pm
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.09, 0.09)
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.albedo_color = Color(1.0, 0.74, 0.28, 1.0)
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = smat
	sparks.draw_pass_1 = q
	root.add_child(sparks)

	# Flanking Central Plaza Buildings: Miner's Supply Shop (-8.8) & Town Notice Pavilion (+8.2)
	_build_detailed_house(Vector3(-8.8, 0.0, -5.8), 6.0, false, false, self)
	_spawn_model("medieval/column.glb", Vector3(8.2, 0.0, -3.4), 0.0, Vector3(1.4, 1.6, 1.4), self)
	_spawn_model("medieval/barrels.glb", Vector3(7.2, 0.0, -3.2), 18.0, Vector3(1.35, 1.35, 1.35), self)

func _build_north_hillside_skyline() -> void:
	# Continuous elevated North Terrace (+1.85m) with Guild Hall + 4 stacked hillside residences!
	var root: Node3D = Node3D.new()
	root.name = "NorthHillsideSkyline"
	add_child(root)

	for ix: int in range(-12, 13):
		var px: float = float(ix) * 2.0
		_spawn_model("medieval/wall-fortified.glb", Vector3(px, 0.0, -8.4), 0.0, Vector3(2.0, 1.9, 1.8), root)
		_spawn_model("village/Floor_Brick.gltf", Vector3(px, 1.85, -10.2), 0.0, Vector3(1.1, 1.0, 1.8), root)

	_spawn_model("village/Stairs_Exterior_Straight.gltf", Vector3(4.2, 0.0, -7.2), 180.0, Vector3(1.0, 1.0, 1.0), root)

	# Centerpiece 2-Story Red Iron Free-League Guild Hall (+1.85m)
	_build_detailed_house(Vector3(1.8, 1.85, -11.4), 0.0, false, true, root)
	# 4 Stacked Hillside Houses forming a rich mountain-town silhouette!
	_build_detailed_house(Vector3(-19.5, 1.85, -11.6), 8.0, true, true, root)
	_build_detailed_house(Vector3(-10.5, 1.85, -11.4), 4.0, false, false, root)
	_build_detailed_house(Vector3(12.2, 1.85, -11.4), -4.0, true, false, root)
	_build_detailed_house(Vector3(21.2, 1.85, -11.6), -8.0, false, true, root)

func _build_west_smithy_and_ore_market() -> void:
	var root: Node3D = Node3D.new()
	root.name = "WestOreMarket"
	add_child(root)

	# Enterable Red Iron Smithy (-15.5, 2-story brick with bright open doorway!)
	_build_detailed_house(Vector3(-15.5, 0.0, -5.8), 8.0, true, true, root, true)
	# Ore Assay Office (-24.2, scenic non-enterable)
	_build_detailed_house(Vector3(-24.2, 0.0, -6.0), 14.0, false, true, root, false)
	# West Guard Barracks (-30.6, scenic non-enterable)
	_build_detailed_house(Vector3(-30.6, 0.0, -5.6), 24.0, true, false, root, false)

	# West Frontier Watchtower & Fortified Gate
	_spawn_model("medieval/wall-fortified-gate.glb", Vector3(-34.2, 0.0, 0.6), -90.0, Vector3(2.5, 2.4, 2.5), root)
	_spawn_model("medieval/tower-base.glb", Vector3(-34.2, 0.0, -4.4), 0.0, Vector3(2.4, 2.2, 2.4), root)
	_spawn_model("medieval/tower.glb", Vector3(-34.2, 2.2, -4.4), 0.0, Vector3(2.4, 2.2, 2.4), root)
	_spawn_model("medieval/tower-top.glb", Vector3(-34.2, 4.4, -4.4), 0.0, Vector3(2.4, 2.2, 2.4), root)

	# Ore Market Cargo Wagons & Props
	_spawn_model("village/Prop_Wagon.gltf", Vector3(-19.2, 0.0, -2.5), 22.0, Vector3(1.15, 1.15, 1.15), root)
	_spawn_model("medieval/barrels.glb", Vector3(-13.8, 0.0, -2.6), 30.0, Vector3(1.45, 1.45, 1.45), root)
	_spawn_model("medieval/detail-crate-ropes.glb", Vector3(-14.8, 0.0, -1.8), -12.0, Vector3(1.45, 1.45, 1.45), root)
	_spawn_model("village/Prop_Crate.gltf", Vector3(-25.8, 0.0, 2.6), 16.0, Vector3(1.1, 1.1, 1.1), root)
	_spawn_model("medieval/barrels.glb", Vector3(-27.2, 0.0, 3.2), -20.0, Vector3(1.4, 1.4, 1.4), root)

func _build_east_tavern_and_steam_quarter() -> void:
	var root: Node3D = Node3D.new()
	root.name = "EastSteamQuarter"
	add_child(root)

	# Enterable Ember-Lantern Tavern (+15.4, bright golden open doorway!)
	_build_detailed_house(Vector3(15.4, 0.0, -5.8), -8.0, false, true, root, true)
	# Enterable Gareth's Steam Workshop (+24.6, bright golden open doorway!)
	_build_detailed_house(Vector3(24.6, 0.0, -6.0), -14.0, true, true, root, true)
	# East Caravan Guardhouse (+30.8)
	_build_detailed_house(Vector3(30.8, 0.0, -5.6), -24.0, false, false, root)

	# East Town Gate Arch & Watchtower
	_spawn_model("medieval/wall-fortified-gate.glb", Vector3(34.2, 0.0, 0.6), 90.0, Vector3(2.5, 2.4, 2.5), root)
	_spawn_model("medieval/tower-base.glb", Vector3(34.2, 0.0, -4.4), 0.0, Vector3(2.4, 2.2, 2.4), root)
	_spawn_model("medieval/tower.glb", Vector3(34.2, 2.2, -4.4), 0.0, Vector3(2.4, 2.2, 2.4), root)
	_spawn_model("medieval/tower-top.glb", Vector3(34.2, 4.4, -4.4), 0.0, Vector3(2.4, 2.2, 2.4), root)

	_spawn_model("village/Prop_Wagon.gltf", Vector3(11.4, 0.0, -2.5), -22.0, Vector3(1.15, 1.15, 1.15), root)
	_spawn_model("village/Prop_Wagon.gltf", Vector3(26.5, 0.0, 6.2), 145.0, Vector3(1.15, 1.15, 1.15), root)
	_spawn_model("medieval/barrels.glb", Vector3(28.6, 0.0, -2.8), 18.0, Vector3(1.45, 1.45, 1.45), root)
	_spawn_model("medieval/detail-crate-ropes.glb", Vector3(27.4, 0.0, -2.0), -15.0, Vector3(1.45, 1.45, 1.45), root)

func _build_south_warehouses_and_maple_promenade() -> void:
	var root: Node3D = Node3D.new()
	root.name = "SouthMaplePromenade"
	add_child(root)

	# South-West Ore Warehouse & South-East Caravan Post (facing North into the promenade!)
	_build_detailed_house(Vector3(-25.5, 0.0, 12.6), 172.0, true, false, root)
	_build_detailed_house(Vector3(24.5, 0.0, 12.6), -172.0, false, false, root)

	# Bard's Warm Campfire at South Central Promenade
	var fire_core: MeshInstance3D = MeshInstance3D.new()
	var fm: BoxMesh = BoxMesh.new()
	fm.size = Vector3(0.45, 0.45, 0.45)
	fm.material = _mat_window_glow
	fire_core.mesh = fm
	fire_core.position = Vector3(-1.2, 0.25, 9.4)
	root.add_child(fire_core)

	var camp_light: OmniLight3D = OmniLight3D.new()
	camp_light.position = Vector3(-1.2, 0.9, 9.4)
	camp_light.light_color = Color(1.0, 0.60, 0.24, 1.0)
	camp_light.light_energy = 3.2
	camp_light.omni_range = 11.0
	root.add_child(camp_light)
	_flicker_lights.append(camp_light)

	var foliage: Array = [
		["nature/MapleTree_1.glb", Vector3(-18.5, 0.0, 12.4), 20.0, Vector3(1.55, 1.65, 1.55)],
		["nature/MapleTree_2.glb", Vector3(-9.8, 0.0, 12.6), -35.0, Vector3(1.45, 1.55, 1.45)],
		["nature/BirchTree_2.glb", Vector3(9.5, 0.0, 12.4), 45.0, Vector3(1.45, 1.6, 1.45)],
		["nature/MapleTree_4.glb", Vector3(17.8, 0.0, 12.6), -15.0, Vector3(1.6, 1.7, 1.6)],
		["nature/Bush_Large_Flowers.glb", Vector3(-20.2, 0.05, 9.8), 15.0, Vector3(1.35, 1.35, 1.35)],
		["nature/Bush_Flowers.glb", Vector3(-18.4, 0.05, 10.4), 70.0, Vector3(1.25, 1.25, 1.25)],
		["nature/Flower_1_Clump.glb", Vector3(-19.2, 0.05, 9.0), 0.0, Vector3(1.6, 1.6, 1.6)],
		["nature/Bush_Large.glb", Vector3(16.8, 0.05, 10.4), 40.0, Vector3(1.35, 1.35, 1.35)],
		["nature/Bush_Large_Flowers.glb", Vector3(4.5, 0.05, 10.8), -20.0, Vector3(1.25, 1.25, 1.25)],
	]
	for item: Array in foliage:
		_spawn_model(str(item[0]), item[1] as Vector3, float(item[2]), item[3] as Vector3, root)

func _build_street_lanterns_and_perimeter_cliffs() -> void:
	var root: Node3D = Node3D.new()
	root.name = "LanternsAndPerimeter"
	add_child(root)

	var lamp_positions: Array[Vector3] = [
		Vector3(-26.0, 0.0, -1.6),
		Vector3(-18.0, 0.0, -1.6),
		Vector3(-10.5, 0.0, -1.6),
		Vector3(10.5, 0.0, -1.6),
		Vector3(18.5, 0.0, -1.6),
		Vector3(26.5, 0.0, -1.6),
		Vector3(-14.0, 0.0, 6.2),
		Vector3(14.0, 0.0, 6.2),
	]
	for p: Vector3 in lamp_positions:
		_add_warm_lamp(p, root, 2.5, 11.5)

	var horizon: Array = [
		["nature/Rock_3.glb", Vector3(-34.0, 0.4, -13.5), 25.0, Vector3(6.4, 6.0, 5.2)],
		["nature/Rock_1.glb", Vector3(-16.0, 0.8, -16.5), 65.0, Vector3(6.8, 6.4, 5.6)],
		["nature/Rock_2.glb", Vector3(16.0, 0.8, -16.5), -40.0, Vector3(6.8, 6.4, 5.6)],
		["nature/Rock_4.glb", Vector3(34.0, 0.4, -13.5), 110.0, Vector3(6.4, 6.0, 5.2)],
		["nature/PineTree_2.glb", Vector3(-28.0, 1.2, -13.5), 35.0, Vector3(2.1, 2.3, 2.1)],
		["nature/PineTree_3.glb", Vector3(-6.0, 1.8, -15.5), 80.0, Vector3(2.2, 2.4, 2.2)],
		["nature/PineTree_4.glb", Vector3(8.5, 1.8, -15.5), -25.0, Vector3(2.2, 2.4, 2.2)],
		["nature/PineTree_1.glb", Vector3(28.5, 1.2, -13.5), 55.0, Vector3(2.1, 2.3, 2.1)],
	]
	for item: Array in horizon:
		_spawn_model(str(item[0]), item[1] as Vector3, float(item[2]), item[3] as Vector3, root)
