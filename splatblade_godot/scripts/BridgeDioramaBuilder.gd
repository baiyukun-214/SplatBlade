extends Node3D
class_name BridgeDioramaBuilder

# Builds a true multi-elevation, terraced HD-2D diorama (Elliot / Triangle Strategy style)
# using the downloaded Kenney Retro Medieval & Quaternius Ultimate Stylized Nature .glb assets.

var _scene_cache: Dictionary = {}

func _ready() -> void:
	_hide_legacy_graybox_nodes()
	_build_bridge_architecture()
	_build_west_highland_watchtower()
	_build_east_terraced_cliffs_and_dock()
	_build_lush_nature_layers()
	_build_distant_morningstar_citadel()

func _hide_legacy_graybox_nodes() -> void:
	var hide_names: Array[String] = [
		"ParapetNorth", "WestCheckpoint", "BridgeProps", "Foliage", "DistantCapital"
	]
	for n: String in hide_names:
		var node := get_node_or_null(n) as Node3D
		if node != null:
			# Keep AstralRelicArc visible if inside DistantCapital
			if n == "DistantCapital":
				for child in node.get_children():
					if child.name != "AstralRelicArc" and child is Node3D:
						(child as Node3D).visible = false
			else:
				node.visible = false

func _spawn_glb(rel_path: String, pos: Vector3, rot_deg_y: float = 0.0, sc: Vector3 = Vector3.ONE, parent: Node3D = null) -> Node3D:
	var full_path: String = "res://assets/models/" + rel_path
	var packed: PackedScene = _scene_cache.get(full_path, null) as PackedScene
	if packed == null:
		if not ResourceLoader.exists(full_path):
			return null
		packed = load(full_path) as PackedScene
		if packed == null:
			return null
		_scene_cache[full_path] = packed

	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, rot_deg_y, 0.0)
	inst.scale = sc
	_apply_hd2d_nearest_filter(inst)
	if parent != null:
		parent.add_child(inst)
	else:
		add_child(inst)
	return inst

func _apply_hd2d_nearest_filter(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.mesh != null:
			var surf_count: int = mi.mesh.get_surface_count()
			for i: int in range(surf_count):
				var mat: Material = mi.get_active_material(i)
				if mat is StandardMaterial3D:
					var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					mi.set_surface_override_material(i, dup)
	for child in node.get_children():
		_apply_hd2d_nearest_filter(child)

func _build_bridge_architecture() -> void:
	var root := Node3D.new()
	root.name = "ModularBridge"
	add_child(root)

	# North parapet: real medieval stone battlements along the bridge edge
	for i: int in range(-5, 6):
		var bx: float = float(i) * 2.0
		_spawn_glb("medieval/battlement.glb", Vector3(bx, 0.0, -2.65), 0.0, Vector3(2.0, 1.35, 1.5), root)

	# Bridge entrance stone columns & props
	_spawn_glb("medieval/column.glb", Vector3(-11.2, 0.0, -2.5), 0.0, Vector3(1.6, 1.8, 1.6), root)
	_spawn_glb("medieval/column.glb", Vector3(11.2, 0.0, -2.5), 0.0, Vector3(1.6, 1.8, 1.6), root)
	_spawn_glb("medieval/column-damaged.glb", Vector3(-11.2, 0.0, 2.5), 0.0, Vector3(1.4, 1.2, 1.4), root)
	_spawn_glb("medieval/column-damaged.glb", Vector3(11.2, 0.0, 2.5), 0.0, Vector3(1.4, 1.2, 1.4), root)

	# Rich clustered bridge storytelling props (barrels, roped crates, wood fences)
	_spawn_glb("medieval/barrels.glb", Vector3(-8.6, 0.0, -1.85), 25.0, Vector3(1.5, 1.5, 1.5), root)
	_spawn_glb("medieval/detail-crate-ropes.glb", Vector3(-7.6, 0.0, -1.95), -15.0, Vector3(1.5, 1.5, 1.5), root)
	_spawn_glb("medieval/detail-barrel.glb", Vector3(8.2, 0.0, -1.9), 40.0, Vector3(1.5, 1.5, 1.5), root)
	_spawn_glb("medieval/detail-crate.glb", Vector3(9.1, 0.0, -1.85), 12.0, Vector3(1.45, 1.45, 1.45), root)

func _build_west_highland_watchtower() -> void:
	# Multi-elevation West Highland (Level +1.6m terrace reached via stone stairs + Watchtower!)
	var root := Node3D.new()
	root.name = "WestHighland"
	add_child(root)

	# Stone staircase climbing from bridge level (y=0) up to the West Terrace (y=1.6)
	_spawn_glb("medieval/stairs-stone.glb", Vector3(-12.6, 0.0, -1.5), -90.0, Vector3(2.4, 1.8, 2.4), root)
	_spawn_glb("medieval/stairs-stone.glb", Vector3(-12.6, 0.0, 0.9), -90.0, Vector3(2.4, 1.8, 2.4), root)

	# Raised stone terrace retaining walls (y = 0 to +1.8m)
	for gz: int in range(-3, 4):
		var zpos: float = float(gz) * 2.2
		_spawn_glb("medieval/wall-fortified.glb", Vector3(-14.2, 0.0, zpos), 90.0, Vector3(2.2, 1.9, 2.2), root)
		_spawn_glb("medieval/floor-flat.glb", Vector3(-16.2, 1.85, zpos), 0.0, Vector3(4.2, 1.0, 2.4), root)

	# Frontier Watchtower rising high above the West Terrace (y = 1.85 -> 8.5m!)
	var tower_pos := Vector3(-16.4, 1.85, -3.2)
	_spawn_glb("medieval/tower-base.glb", tower_pos, 0.0, Vector3(2.8, 2.5, 2.8), root)
	_spawn_glb("medieval/tower.glb", tower_pos + Vector3(0.0, 2.4, 0.0), 0.0, Vector3(2.8, 2.5, 2.8), root)
	_spawn_glb("medieval/tower-top.glb", tower_pos + Vector3(0.0, 4.8, 0.0), 0.0, Vector3(2.8, 2.4, 2.8), root)

	# Guardhouse cabin beside the watchtower
	_spawn_glb("medieval/wall-pane-wood-door.glb", Vector3(-16.0, 1.85, 1.4), 90.0, Vector3(2.6, 2.2, 2.6), root)
	_spawn_glb("medieval/wall-pane-wood-window.glb", Vector3(-16.0, 1.85, 3.8), 90.0, Vector3(2.6, 2.2, 2.6), root)
	_spawn_glb("medieval/roof-high-side.glb", Vector3(-16.5, 4.0, 2.6), 90.0, Vector3(3.2, 2.4, 3.6), root)

	# Warm lantern glowing on top of the watchtower
	var tower_light := OmniLight3D.new()
	tower_light.position = tower_pos + Vector3(1.2, 5.4, 1.2)
	tower_light.light_color = Color(1.0, 0.68, 0.30, 1.0)
	tower_light.light_energy = 3.2
	tower_light.omni_range = 14.0
	root.add_child(tower_light)

func _build_east_terraced_cliffs_and_dock() -> void:
	# Multi-elevation East Cliffs (+1.4m & +3.2m terraced rock ridges) + Lower River Ferry Dock (-1.8m!)
	var root := Node3D.new()
	root.name = "EastHighlandAndDock"
	add_child(root)

	# Lower River Ferry Dock (y = -1.85m, right above the sparkling water — Torin's Ferry!)
	_spawn_glb("medieval/dock-side.glb", Vector3(10.8, -1.85, 4.6), 0.0, Vector3(2.2, 1.8, 2.2), root)
	_spawn_glb("medieval/dock-corner.glb", Vector3(8.6, -1.85, 4.6), 0.0, Vector3(2.2, 1.8, 2.2), root)
	_spawn_glb("medieval/barrels.glb", Vector3(10.2, -1.55, 4.5), 15.0, Vector3(1.35, 1.35, 1.35), root)

	# Sculpted rocky cliffs lining BOTH riverbanks to break all flat box edges!
	var cliff_rocks: Array = [
		["nature/Rock_1.glb", Vector3(-13.2, -1.6, 4.6), 15.0, Vector3(3.2, 2.6, 3.0)],
		["nature/Rock_2.glb", Vector3(-11.4, -1.8, -4.8), 75.0, Vector3(3.4, 2.8, 3.2)],
		["nature/Rock_3.glb", Vector3(-15.5, -0.4, -6.2), 140.0, Vector3(4.2, 3.8, 4.0)],
		["nature/Rock_4.glb", Vector3(12.2, -1.5, -4.6), -35.0, Vector3(3.5, 2.9, 3.2)],
		["nature/Rock_5.glb", Vector3(14.5, -0.2, -6.5), 25.0, Vector3(4.5, 4.0, 4.2)],
		["nature/Rock_1.glb", Vector3(13.8, -1.2, 5.2), 110.0, Vector3(3.6, 2.8, 3.4)],
		["nature/Rock_3.glb", Vector3(16.8, 0.8, -3.2), 45.0, Vector3(4.8, 4.4, 4.6)],
		["nature/Rock_2.glb", Vector3(18.2, 1.6, 1.8), -20.0, Vector3(4.6, 4.2, 4.5)],
		# Mid-river emerging boulders for water depth
		["nature/Rock_4.glb", Vector3(-1.5, -2.35, -7.2), 50.0, Vector3(2.2, 1.5, 2.0)],
		["nature/Rock_5.glb", Vector3(3.2, -2.4, 6.4), -60.0, Vector3(1.9, 1.3, 1.8)],
	]
	for item: Array in cliff_rocks:
		_spawn_glb(str(item[0]), item[1] as Vector3, float(item[2]), item[3] as Vector3, root)

	# East Highland ruined stone arch/post overlooking the bridge (+1.5m elevation)
	_spawn_glb("medieval/stairs-stone.glb", Vector3(12.6, 0.0, -0.8), 90.0, Vector3(2.2, 1.7, 2.2), root)
	_spawn_glb("medieval/wall-fortified-gate.glb", Vector3(14.8, 1.2, -1.2), 90.0, Vector3(2.4, 2.2, 2.4), root)

func _build_lush_nature_layers() -> void:
	# Multi-height stylized pine, golden autumn maple, birch, flowering bushes & grass tufts
	var root := Node3D.new()
	root.name = "StylizedNature"
	add_child(root)

	var trees: Array = [
		# West Highland forest framing watchtower
		["nature/PineTree_1.glb", Vector3(-13.8, 0.2, -6.5), 10.0, Vector3(1.5, 1.6, 1.5)],
		["nature/MapleTree_1.glb", Vector3(-18.2, 1.8, -5.8), 45.0, Vector3(1.45, 1.55, 1.45)],
		["nature/PineTree_3.glb", Vector3(-19.5, 1.8, 0.4), 110.0, Vector3(1.65, 1.85, 1.65)],
		["nature/BirchTree_2.glb", Vector3(-14.6, 0.4, 5.8), -30.0, Vector3(1.4, 1.5, 1.4)],
		# East Terraced Cliffs forest (stepped heights!)
		["nature/MapleTree_2.glb", Vector3(13.6, 0.3, -5.4), 20.0, Vector3(1.45, 1.5, 1.45)],
		["nature/PineTree_2.glb", Vector3(16.2, 1.5, -6.8), 80.0, Vector3(1.75, 1.95, 1.75)],
		["nature/PineTree_4.glb", Vector3(19.0, 2.4, -2.5), 150.0, Vector3(1.9, 2.1, 1.9)],
		["nature/MapleTree_4.glb", Vector3(16.8, 1.4, 4.4), -45.0, Vector3(1.4, 1.45, 1.4)],
		["nature/NormalTree_2.glb", Vector3(13.2, 0.2, 6.2), 65.0, Vector3(1.3, 1.35, 1.3)],
	]
	for item: Array in trees:
		_spawn_glb(str(item[0]), item[1] as Vector3, float(item[2]), item[3] as Vector3, root)

	var undergrowth: Array = [
		["nature/Bush_Large_Flowers.glb", Vector3(-12.2, 0.1, 3.6), 12.0, Vector3(1.3, 1.3, 1.3)],
		["nature/Bush_Flowers.glb", Vector3(-13.4, 0.1, -3.9), 85.0, Vector3(1.2, 1.2, 1.2)],
		["nature/Bush_Large.glb", Vector3(12.8, 0.1, -3.6), 40.0, Vector3(1.35, 1.35, 1.35)],
		["nature/Bush_Large_Flowers.glb", Vector3(13.4, 0.1, 3.8), -20.0, Vector3(1.3, 1.3, 1.3)],
		["nature/Flower_1_Clump.glb", Vector3(-11.8, 0.05, 3.0), 0.0, Vector3(1.5, 1.5, 1.5)],
		["nature/Flower_2_Clump.glb", Vector3(12.0, 0.05, 3.1), 35.0, Vector3(1.5, 1.5, 1.5)],
		["nature/Grass_Large_Extruded.glb", Vector3(-12.5, 0.05, 4.3), 15.0, Vector3(1.6, 1.8, 1.6)],
		["nature/Grass_Large_Extruded.glb", Vector3(12.2, 0.05, -4.1), 55.0, Vector3(1.6, 1.8, 1.6)],
	]
	for item: Array in undergrowth:
		_spawn_glb(str(item[0]), item[1] as Vector3, float(item[2]), item[3] as Vector3, root)

func _build_distant_morningstar_citadel() -> void:
	# Grand distant Morning Star Capital multi-tower citadel built from real modular towers & fortified walls!
	var root := Node3D.new()
	root.name = "ModularDistantCapital"
	root.position = Vector3(14.0, -1.5, -48.0)
	add_child(root)

	# Central citadel keep & soaring spire
	_spawn_glb("medieval/tower-base.glb", Vector3(0.0, 0.0, 0.0), 0.0, Vector3(6.0, 5.5, 6.0), root)
	_spawn_glb("medieval/tower.glb", Vector3(0.0, 5.2, 0.0), 0.0, Vector3(5.6, 5.5, 5.6), root)
	_spawn_glb("medieval/tower-top.glb", Vector3(0.0, 10.4, 0.0), 0.0, Vector3(5.6, 5.2, 5.6), root)

	# Flanking towers & curtain walls
	_spawn_glb("medieval/tower.glb", Vector3(-7.2, 0.0, 1.5), 0.0, Vector3(4.2, 6.5, 4.2), root)
	_spawn_glb("medieval/tower-top.glb", Vector3(-7.2, 6.2, 1.5), 0.0, Vector3(4.2, 4.2, 4.2), root)
	_spawn_glb("medieval/tower.glb", Vector3(7.4, 0.0, -1.0), 0.0, Vector3(4.4, 7.2, 4.4), root)
	_spawn_glb("medieval/tower-top.glb", Vector3(7.4, 6.8, -1.0), 0.0, Vector3(4.4, 4.4, 4.4), root)
	_spawn_glb("medieval/wall-fortified.glb", Vector3(-3.6, 0.0, 1.2), 0.0, Vector3(5.0, 4.8, 3.0), root)
	_spawn_glb("medieval/wall-fortified.glb", Vector3(3.6, 0.0, 0.5), 0.0, Vector3(5.0, 4.8, 3.0), root)
