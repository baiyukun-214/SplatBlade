extends Node3D
class_name TownInteriorController

# Upgraded HD-2D Building Interior Diorama & Deep Story Exploration Controller
# Supports 5 story-linked interiors in Red Iron Town:
#   1. "tavern"     - 余烬灯笼旅店 (Bar counter, dining tables, 2F staircase, hearth rest/save, spy ledger)
#   2. "smithy"     - 红铁铁匠铺 (Brick forge hearth + sparks, anvil, quench trough, weapon racks, forge menu)
#   3. "workshop"   - 加雷斯蒸汽工坊 (Wind pipes, drafting table)
#   4. "guild_hall" - 自由同盟议事厅 (War-table relief map, crimson banners, bookshelves, Free-Alliance intel)
#   5. "miner_hall" - 红铁矿工公会 (Glowing star-iron ore crates, shift roster board, trapped miner lore)

@export var hero_path: NodePath
@export var camera_rig_path: NodePath
@export var font_resource: Font

var _hero: Hd2dHeroController
var _camera_rig: Hd2dCameraRig
var _sfx: SfxManager
var _volume_shader: Shader
var _shadow_shader: Shader
var _scene_cache: Dictionary = {}
var _interactables: Array[Dictionary] = []
var _indoor_npcs: Array[Dictionary] = []
var _labels: Array[Dictionary] = []
var _nearest: Dictionary = {}
var _reading: bool = false
var _opening_chest: bool = false
var _time: float = 0.0
var _flicker_lights: Array[OmniLight3D] = []
var _flicker_base_energies: Array[float] = []
var _spot_emblems: Array[Dictionary] = []
var _emblem_tex_cache: Dictionary = {}
var _spark_tex: Texture2D

# Shared procedural furniture materials
var _mat_wood_dark: StandardMaterial3D
var _mat_wood_warm: StandardMaterial3D
var _mat_stone: StandardMaterial3D
var _mat_iron: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_crimson: StandardMaterial3D
var _mat_parchment: StandardMaterial3D
var _mat_ember: StandardMaterial3D

# Compact Mobile-Friendly HUD & Lore Modal
var _ui_layer: CanvasLayer
const Art := preload("res://scripts/ExpeditionArt.gd")
var _field := preload("res://scripts/FieldHud.gd").new()
var _lore_panel := Control.new()
var _page := Control.new()
var _lore_title_lbl: Label
var _lore_body_lbl: Label
const Lamp := preload("res://scripts/TenthLamp.gd")
const PRINT := preload("res://assets/ui/lamplight.png")
var _details := preload("res://scripts/RedIronRooms.gd").new()
var _note := {}
var _reverse := false
var _flip: Button
var _close: Button
var _choices: Array[Button] = []

func _ready() -> void:
	_hero = get_node_or_null(hero_path) as Hd2dHeroController
	_camera_rig = get_node_or_null(camera_rig_path) as Hd2dCameraRig
	_sfx = SfxManager.new()
	add_child(_sfx)

	if font_resource == null and ResourceLoader.exists("res://assets/fonts/classical_serif.tres"):
		font_resource = load("res://assets/fonts/classical_serif.tres") as Font
	_volume_shader = load("res://shaders/hd2d_sprite_volume.gdshader") as Shader
	_shadow_shader = load("res://shaders/hd2d_contact_shadow.gdshader") as Shader

	if _camera_rig != null:
		_camera_rig.set_mode(Hd2dCameraRig.Mode.EXPLORE)
	if _hero != null:
		_hero.input_enabled = true

	_init_materials()
	var room_id: String = GameState.interior_id if GameState.interior_id != "" else "tavern"
	_build_room_shell(room_id)
	_populate_room_contents(room_id)
	add_child(_details)
	_details.dress(room_id)
	_build_hud()

func _make_pbr_tex_mat(alb_path: String, nrm_path: String, tint: Color, uv_scale: Vector3, rough_val: float, metallic_val: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough_val
	m.metallic = metallic_val
	m.metallic_specular = 0.24
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.uv1_triplanar = true
	m.uv1_scale = uv_scale
	if ResourceLoader.exists(alb_path):
		m.albedo_texture = load(alb_path) as Texture2D
	if ResourceLoader.exists(nrm_path):
		m.normal_enabled = true
		m.normal_texture = load(nrm_path) as Texture2D
		m.normal_scale = 0.72
	return m

func _init_materials() -> void:
	_mat_wood_dark = _make_pbr_tex_mat("res://assets/models/village/T_WoodTrim_BaseColor.png", "res://assets/models/village/T_WoodTrim_Normal.png", Color(0.32, 0.22, 0.16, 1.0), Vector3(0.65, 0.65, 0.65), 0.86)
	_mat_wood_warm = _make_pbr_tex_mat("res://assets/models/village/T_WoodTrim_BaseColor.png", "res://assets/models/village/T_WoodTrim_Normal.png", Color(0.52, 0.36, 0.24, 1.0), Vector3(0.65, 0.65, 0.65), 0.82)
	_mat_stone = _make_pbr_tex_mat("res://assets/models/village/T_RockTrim_BaseColor.png", "res://assets/models/village/T_RockTrim_Normal.png", Color(0.46, 0.48, 0.52, 1.0), Vector3(0.55, 0.55, 0.55), 0.88)

	_mat_iron = StandardMaterial3D.new()
	_mat_iron.albedo_color = Color(0.16, 0.17, 0.20, 1.0)
	_mat_iron.metallic = 0.68
	_mat_iron.roughness = 0.50

	_mat_brass = StandardMaterial3D.new()
	_mat_brass.albedo_color = Color(0.76, 0.60, 0.26, 1.0)
	_mat_brass.metallic = 0.76
	_mat_brass.roughness = 0.36

	_mat_crimson = StandardMaterial3D.new()
	_mat_crimson.albedo_color = Color(0.54, 0.15, 0.16, 1.0)
	_mat_crimson.roughness = 0.90

	_mat_parchment = StandardMaterial3D.new()
	_mat_parchment.albedo_color = Color(0.88, 0.82, 0.66, 1.0)
	_mat_parchment.roughness = 0.88

	_mat_ember = StandardMaterial3D.new()
	_mat_ember.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_ember.albedo_color = Color(1.0, 0.54, 0.16, 1.0)
	_mat_ember.emission_enabled = true
	_mat_ember.emission = Color(1.0, 0.46, 0.12, 1.0)
	_mat_ember.emission_energy_multiplier = 2.8

func _process(delta: float) -> void:
	_time += delta
	for i: int in range(_flicker_lights.size()):
		var l: OmniLight3D = _flicker_lights[i]
		if l != null:
			var base_e: float = _flicker_base_energies[i] if i < _flicker_base_energies.size() else 1.8
			l.light_energy = base_e + sin(_time * 5.8 + float(i) * 1.9) * (base_e * 0.08)

	for npc: Dictionary in _indoor_npcs:
		var sp: Sprite3D = npc["sprite"] as Sprite3D
		if sp != null:
			sp.position.y = 0.70 + sin(_time * 2.7 + float(npc["phase"])) * 0.016

	if _hero != null:
		for lb_d: Dictionary in _labels:
			var lbl: Label3D = lb_d["lbl"] as Label3D
			var pos: Vector3 = lb_d["pos"] as Vector3
			var col: Color = lb_d["col"] as Color
			if lbl == null:
				continue
			if bool(lb_d.get("hidden", false)):
				lbl.visible = false
				continue
			var dist: float = _hero.global_position.distance_to(pos)
			# Only name objects within reach. Distant floating text can cross a
			# character's face or run out of frame at the edge of the cutaway.
			var cam := get_viewport().get_camera_3d()
			var margin := 24.+float(lbl.text.length())*15.
			var view := get_viewport().get_visible_rect().grow_individual(-margin,-168.,-margin,-72.)
			if dist > 3.7 or not cam or not view.has_point(cam.unproject_position(lbl.global_position)):
				lbl.visible = false
			else:
				lbl.visible = true
				var alpha: float = clampf((3.7 - dist) / 1.02, 0.0, 1.0) * 0.94
				lbl.modulate = Color(col.r, col.g, col.b, alpha)
				lbl.outline_modulate = Color(0.05, 0.04, 0.08, alpha)

	for se: Dictionary in _spot_emblems:
		var sn: Node3D = se["node"] as Node3D
		if sn != null:
			var sph: float = float(se["phase"])
			sn.position.y = float(se["base_y"]) + sin(_time * 3.6 + sph) * 0.055
			sn.scale = Vector3.ONE * (1.0 + sin(_time * 3.0 + sph) * 0.045)

	for item_ch: Dictionary in _interactables:
		if str(item_ch["kind"]) == "chest" and not bool(item_ch.get("consumed", false)):
			var st_lbl: Label3D = item_ch.get("star_lbl", null) as Label3D
			if st_lbl != null and st_lbl.visible:
				var cph: float = float(item_ch.get("phase", 0.0))
				st_lbl.position.y = 0.74 + sin(_time * 4.0 + cph) * 0.05
				st_lbl.modulate.a = 0.76 + sin(_time * 5.2 + cph) * 0.22

	if _reading or _opening_chest or GameState.exploration_blocked() or _hero == null or not _hero.input_enabled:
		_field.prompt.hide()
		return

	# Auto-exit if player walks straight out the south doorway threshold
	if _hero.global_position.z > 3.65 and absf(_hero.global_position.x) < 1.65:
		_exit_to_town()
		return

	_nearest = {}
	var best_d: float = 2.35
	for item: Dictionary in _interactables:
		if bool(item.get("consumed", false)):
			continue
		var p: Vector3 = item["pos"] as Vector3
		var d: float = _hero.global_position.distance_to(p)
		if item.kind=="exit" and d>0.74: continue
		if d < best_d:
			best_d = d
			_nearest = item

	if _nearest.is_empty():
		_field.prompt.hide()
	else:
		var text := str(_nearest.prompt).replace("【","").replace("】","")
		_field.offer(text)

func _interact() -> void:
	if _field.prompt.visible and not GameState.exploration_blocked() and not _nearest.is_empty() and not _reading and not _opening_chest:
		_activate_interactable(_nearest)

func _unhandled_input(event: InputEvent) -> void:
	if GameState.exploration_blocked() and not _reading:
		return
	if _opening_chest: return
	if _reading and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
		_close_lore_modal()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if _reading:
				match ke.physical_keycode:
					KEY_F, KEY_SPACE, KEY_ESCAPE: _close_lore_modal()
					KEY_LEFT, KEY_RIGHT, KEY_ENTER: _turn_page()
					KEY_1: _place_light("lift")
					KEY_2: _place_light("hall")
				get_viewport().set_input_as_handled()
				return
			if ke.physical_keycode == KEY_ESCAPE or ke.physical_keycode == KEY_F2:
				_exit_to_town()
				return
			if not _nearest.is_empty() and (ke.physical_keycode == KEY_F or ke.physical_keycode == KEY_SPACE):
				get_viewport().set_input_as_handled()
				_activate_interactable(_nearest)

func _close_lore_modal() -> void:
	_reading = false
	_lore_panel.visible = false
	if _hero != null:
		_hero.input_enabled = true

func _activate_interactable(item: Dictionary) -> void:
	var kind: String = str(item["kind"])
	_sfx.play_ui_confirm()
	if kind == "exit":
		_exit_to_town()
	elif kind == "forge":
		PartyMenuOverlay.open_tab("equip")
	elif kind == "rest":
		GameState.restore_full_party_status("旅店壁炉")
		_sfx.play_heal()
	elif kind == "chest":
		_open_indoor_chest(item)
	elif kind == "lore":
		_reading = true
		_field.prompt.hide()
		if _hero != null:
			_hero.input_enabled = false
		_field.notice.hide()
		_note = item
		_show_note(item.has("clue"))
		_lore_panel.show()
		create_tween().tween_property(_lore_panel,"modulate:a",1.,.18).from(.15)

func _exit_to_town() -> void:
	get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_town.tscn")

func _build_room_shell(room_id: String) -> void:
	var root: Node3D = Node3D.new()
	root.name = "InteriorShell"
	add_child(root)

	# Room floor (14.5m x 9.5m) with weathered PBR stone or warm oak planking matching outdoor plaza quality
	var fl: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(14.5, 9.5)
	var is_stone_floor: bool = (room_id == "smithy" or room_id == "guild_hall")
	var fmat: StandardMaterial3D = StandardMaterial3D.new()
	fmat.metallic = 0.0
	fmat.metallic_specular = 0.24
	fmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if is_stone_floor:
		fmat.albedo_color = Color(0.46, 0.48, 0.52, 1.0)
		fmat.roughness = 0.86
		if ResourceLoader.exists("res://assets/models/village/T_UnevenBrick_BaseColor.png"):
			fmat.albedo_texture = load("res://assets/models/village/T_UnevenBrick_BaseColor.png") as Texture2D
		if ResourceLoader.exists("res://assets/models/village/T_UnevenBrick_Normal.png"):
			fmat.normal_enabled = true
			fmat.normal_texture = load("res://assets/models/village/T_UnevenBrick_Normal.png") as Texture2D
			fmat.normal_scale = 0.52
		fmat.uv1_scale = Vector3(4.5, 3.0, 1.0)
	else:
		fmat.albedo_color = Color(0.56, 0.43, 0.32, 1.0)
		fmat.roughness = 0.82
		if ResourceLoader.exists("res://assets/textures/wood_plank_albedo.png"):
			fmat.albedo_texture = load("res://assets/textures/wood_plank_albedo.png") as Texture2D
		if ResourceLoader.exists("res://assets/textures/wood_plank_normal.png"):
			fmat.normal_enabled = true
			fmat.normal_texture = load("res://assets/textures/wood_plank_normal.png") as Texture2D
			fmat.normal_scale = 0.65
		fmat.uv1_scale = Vector3(5.5, 3.8, 1.0)
	pm.material = fmat
	fl.mesh = pm
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fl)

	# Architectural Walls (Weathered Cool Stone for Smithy & Guild Hall, Cream Timber-Plaster for Tavern/Workshop/Miner Hall)
	var wall_asset: String = "village/Wall_UnevenBrick_Straight.gltf" if is_stone_floor else "village/Wall_Plaster_WoodGrid.gltf"
	for ix: int in range(-3, 4):
		_spawn_model(wall_asset, Vector3(float(ix) * 2.0, 0.0, -4.4), 0.0, Vector3(1.0, 1.32, 1.0), root)
	for iz: int in range(-2, 3):
		_spawn_model(wall_asset, Vector3(-7.0, 0.0, float(iz) * 2.0), 90.0, Vector3(1.0, 1.32, 1.0), root)
		_spawn_model(wall_asset, Vector3(7.0, 0.0, float(iz) * 2.0), -90.0, Vector3(1.0, 1.32, 1.0), root)

	# Dark oak perimeter wall top cornice trim & flanking side rafters (no center beam cutting through chimney!)
	for rx: float in [-5.35, 5.35]:
		_add_box(Vector3(0.20, 0.20, 8.8), Vector3(rx, 3.55, 0.0), _mat_wood_dark, root)
	_add_box(Vector3(14.4, 0.24, 0.28), Vector3(0.0, 3.32, -4.25), _mat_wood_dark, root)
	_add_box(Vector3(0.28, 0.24, 9.4), Vector3(-6.90, 3.32, 0.0), _mat_wood_dark, root)
	_add_box(Vector3(0.28, 0.24, 9.4), Vector3(6.90, 3.32, 0.0), _mat_wood_dark, root)

	# Flanking wrought-iron interior wall sconces (shifted back slightly to illuminate racks & back bar)
	for side_s: float in [-1.0, 1.0]:
		_add_interior_wall_sconce(Vector3(side_s * 6.45, 2.30, -1.75), -side_s, root)

	# Soft overhead warm-neutral fill lights for readable corners, weapon racks & chests without blowing shadows
	for fill_pos: Vector3 in [Vector3(-4.2, 3.25, 0.9), Vector3(4.3, 3.25, 0.9)]:
		var fl_light: OmniLight3D = OmniLight3D.new()
		fl_light.position = fill_pos
		fl_light.light_color = Color(0.95, 0.86, 0.74, 1.0)
		fl_light.light_energy = 0.88
		fl_light.omni_range = 11.0
		fl_light.omni_attenuation = 1.4
		root.add_child(fl_light)

	# Proper 3D Stone Hearth / Fireplace with iron grate & flickering embers (North Center)
	if room_id in ["tavern","smithy"]:
		_build_stone_hearth(Vector3(0.0, 0.0, -3.75), root)

	# Exit through the south end of the runner.
	_interactables.append({"kind": "exit", "pos": Vector3(0.0, 0.0, 3.5), "prompt": "离开建筑返回红铁镇"})

func _add_interior_wall_sconce(pos: Vector3, dir_in_x: float, parent: Node3D) -> void:
	var sc: Node3D = Node3D.new()
	sc.position = pos
	parent.add_child(sc)
	_add_box(Vector3(0.28, 0.05, 0.05), Vector3(dir_in_x * 0.14, 0.10, 0.0), _mat_iron, sc)
	var lantern_mat: StandardMaterial3D = StandardMaterial3D.new()
	lantern_mat.albedo_color = Color(1.0, 0.84, 0.50, 1.0)
	lantern_mat.emission_enabled = true
	lantern_mat.emission = Color(1.0, 0.72, 0.32, 1.0)
	lantern_mat.emission_energy_multiplier = 1.45
	var gl: MeshInstance3D = MeshInstance3D.new()
	var gm: CylinderMesh = CylinderMesh.new()
	gm.top_radius = 0.10
	gm.bottom_radius = 0.08
	gm.height = 0.20
	gm.radial_segments = 6
	gm.material = lantern_mat
	gl.mesh = gm
	gl.position = Vector3(dir_in_x * 0.24, -0.02, 0.0)
	sc.add_child(gl)
	var cap: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.02
	cm.bottom_radius = 0.15
	cm.height = 0.10
	cm.radial_segments = 6
	cm.material = _mat_iron
	cap.mesh = cm
	cap.position = Vector3(dir_in_x * 0.24, 0.12, 0.0)
	sc.add_child(cap)
	var sl: OmniLight3D = OmniLight3D.new()
	sl.position = Vector3(dir_in_x * 0.35, -0.06, 0.0)
	sl.light_color = Color(1.0, 0.78, 0.44, 1.0)
	sl.light_energy = 2.15
	sl.omni_range = 11.5
	sl.omni_attenuation = 1.25
	sc.add_child(sl)
	_flicker_lights.append(sl)
	_flicker_base_energies.append(2.15)

func _build_stone_hearth(pos: Vector3, parent: Node3D) -> void:
	var h: Node3D = Node3D.new()
	h.position = pos
	parent.add_child(h)

	# Stone hearth surround & mantle + chimney breast
	_add_box(Vector3(2.35, 0.18, 1.15), Vector3(0.0, 0.09, 0.12), _mat_stone, h)
	_add_box(Vector3(0.36, 1.45, 0.92), Vector3(-0.95, 0.82, 0.0), _mat_stone, h)
	_add_box(Vector3(0.36, 1.45, 0.92), Vector3(0.95, 0.82, 0.0), _mat_stone, h)
	_add_box(Vector3(2.45, 0.24, 1.05), Vector3(0.0, 1.58, 0.05), _mat_wood_dark, h)
	_add_box(Vector3(1.85, 1.95, 0.78), Vector3(0.0, 2.65, -0.05), _mat_stone, h)

	# Charcoal fire chamber backplate, coal lumps & recessed glowing ember bed + 4 vertical iron grate bars
	var soot_mat: StandardMaterial3D = StandardMaterial3D.new()
	soot_mat.albedo_color = Color(0.06, 0.05, 0.05, 1.0)
	soot_mat.roughness = 0.96
	_add_box(Vector3(1.56, 0.88, 0.28), Vector3(0.0, 0.58, -0.18), soot_mat, h)
	_add_box(Vector3(1.42, 0.66, 0.30), Vector3(0.0, 0.50, -0.02), _mat_ember, h)
	for ci: int in range(3):
		_add_box(Vector3(0.24, 0.14, 0.18), Vector3(-0.34 + float(ci) * 0.34, 0.22, 0.12), soot_mat, h)
	for bi: int in range(4):
		var bx: float = -0.48 + float(bi) * 0.32
		_add_box(Vector3(0.05, 0.78, 0.05), Vector3(bx, 0.56, 0.28), _mat_iron, h)

	# Rising hearth sparks
	var sparks: GPUParticles3D = GPUParticles3D.new()
	sparks.position = Vector3(0.0, 0.72, 0.08)
	sparks.amount = 18
	sparks.lifetime = 1.8
	var spm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	spm.direction = Vector3(0.0, 1.0, 0.0)
	spm.spread = 28.0
	spm.initial_velocity_min = 0.5
	spm.initial_velocity_max = 1.2
	spm.gravity = Vector3(0.0, 0.4, 0.0)
	sparks.process_material = spm
	var sq: QuadMesh = QuadMesh.new()
	sq.size = Vector2(0.06, 0.06)
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.albedo_color = Color(1.0, 0.78, 0.32, 1.0)
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sq.material = smat
	sparks.draw_pass_1 = sq
	h.add_child(sparks)

	var hl: OmniLight3D = OmniLight3D.new()
	hl.position = Vector3(0.0, 1.45, 1.25)
	hl.light_color = Color(1.0, 0.66, 0.30, 1.0)
	hl.light_energy = 3.65
	hl.omni_range = 16.0
	hl.omni_attenuation = 1.20
	hl.shadow_enabled = true
	h.add_child(hl)
	_flicker_lights.append(hl)
	_flicker_base_energies.append(3.65)

func _populate_room_contents(room_id: String) -> void:
	var root: Node3D = Node3D.new()
	root.name = "RoomProps"
	add_child(root)

	if room_id == "tavern":
		_build_tavern_interior(root)
	elif room_id == "smithy":
		_build_smithy_interior(root)
	elif room_id == "workshop":
		_build_workshop_interior(root)
	elif room_id == "guild_hall":
		_build_guild_hall_interior(root)
	else:
		_build_miner_hall_interior(root)

func _build_tavern_interior(root: Node3D) -> void:
	# Long Oak Bar Counter (West side) + multi-shelf Back Liquor Cabinet
	_add_box(Vector3(3.2, 0.96, 0.85), Vector3(-4.2, 0.48, -2.2), _mat_wood_warm, root)
	_solid_box(Vector3(3.32, 0.09, 0.96), Vector3(-4.2, 0.98, -2.2), _mat_wood_dark, root)
	_add_box(Vector3(2.8, 2.05, 0.34), Vector3(-4.35, 1.02, -3.95), _mat_wood_dark, root)
	for sy: float in [0.92, 1.48]:
		_add_box(Vector3(2.65, 0.06, 0.42), Vector3(-4.35, sy, -3.86), _mat_wood_warm, root)
	# Back shelf bottles & small spice cask
	var shelf_cols: Array[Color] = [
		Color(0.24, 0.36, 0.22, 0.94),
		Color(0.46, 0.22, 0.16, 0.94),
		Color(0.52, 0.38, 0.18, 0.94),
		Color(0.26, 0.30, 0.42, 0.94),
		Color(0.38, 0.26, 0.16, 0.94),
	]
	for si: int in range(5):
		_add_tavern_bottle(Vector3(-5.25 + float(si) * 0.42, 0.95, -3.84), shelf_cols[si], 0.88 + float(si % 2) * 0.14, root)
	for si2: int in range(4):
		_add_tavern_bottle(Vector3(-5.05 + float(si2) * 0.48, 1.51, -3.84), shelf_cols[(si2 + 2) % shelf_cols.size()], 0.92 + float(si2 % 2) * 0.12, root)
	var bar_candle: OmniLight3D = OmniLight3D.new()
	bar_candle.position = Vector3(-4.35, 1.95, -3.20)
	bar_candle.light_color = Color(1.0, 0.78, 0.44, 1.0)
	bar_candle.light_energy = 1.05
	bar_candle.omni_range = 4.6
	bar_candle.omni_attenuation = 1.4
	root.add_child(bar_candle)

	# Bar counter shaped glass bottles + oak tankards with brass bands (zero plain box primitives!)
	_add_tavern_bottle(Vector3(-5.25, 1.025, -2.28), Color(0.22, 0.34, 0.20, 0.95), 1.05, root)
	_add_tavern_bottle(Vector3(-4.85, 1.025, -2.35), Color(0.48, 0.24, 0.16, 0.95), 0.92, root)
	_add_tavern_bottle(Vector3(-4.42, 1.025, -2.22), Color(0.50, 0.36, 0.16, 0.95), 1.12, root)
	_add_oak_tankard(Vector3(-3.75, 1.025, -2.14), root)
	_add_oak_tankard(Vector3(-3.28, 1.025, -2.26), root)

	# 2F Guest Room Staircase (East back corner — connects to spy ledger lore!)
	_spawn_model("village/Stair_Interior_Rails.gltf", Vector3(4.8, 0.0, -2.8), -90.0, Vector3(0.95, 0.95, 0.95), root)

	# Two Cozy Dining Tables with Stools & Warm Flickering Table Candles
	_add_dining_table(Vector3(-3.4, 0.0, 1.2), root)
	_add_dining_table(Vector3(3.1, 0.0, 1.2), root)

	# Barrels & Wine Casks
	_spawn_model("medieval/barrels.glb", Vector3(-6.0, 0.0, -3.2), 20.0, Vector3(1.25, 1.25, 1.25), root)
	_spawn_model("medieval/barrels.glb", Vector3(-5.8, 0.0, 2.2), -15.0, Vector3(1.15, 1.15, 1.15), root)

	# Indoor Pixel NPCs (mercenary uses distinct coat variant npc_mercenary.png instead of town guard!)
	var merc_sp: String = "res://assets/sprites/npc_mercenary.png" if ResourceLoader.exists("res://assets/sprites/npc_mercenary.png") else "res://assets/sprites/npc_merchant.png"
	_add_indoor_npc("旅店侍者 莉娜", Vector3(-2.1, 0.0, -2.0), "res://assets/sprites/npc_townswoman.png", root)
	_add_indoor_npc("微醺的老佣兵", Vector3(1.8, 0.0, 1.0), merc_sp, root)

	# Interactables
	_add_spot("rest", "温暖的余烬壁炉", "在壁炉旁休息回满并存档", Vector3(0.0, 0.0, -2.2), Color(1.0, 0.72, 0.34), root)
	_add_lore_spot("旅店柜台旧账本", "查阅旅店宿客登记簿", Vector3(-4.2, 0.0, -1.3), "【余烬灯笼旅店 · 宿客登记簿】\n\n“三日前，三名身穿深蓝斗篷的王都来客包下了二楼东厢房。他们整夜未曾熄灯，次日黎明便带走了通往下层矿道通风井的旧地图……老板娘玛莎在页边批注：‘千万别让矿工们单独撞见这帮人’。”", root)
	_interactables.back()["clue"]="tavern"
	_add_lore_spot("微醺的老佣兵", "向老佣兵打听边境往事", Vector3(3.2, 0.0, 1.3), "【酒馆里的老佣兵】\n\n“嗝……十年前瓦格纳还是红铁矿坑里的奴工，是巴尔多用锻造锤砸断了他的铁链。如今一个想靠炉火救乡亲，一个想直接炸了晨星圣骸——唉，希望你们这群年轻人能找到第三条路吧。”", root)
	_add_indoor_chest("chest_int_tavern", "旅店储藏箱", Vector3(5.3, 0.0, 1.8), 120, 45, root)

func _build_smithy_interior(root: Node3D) -> void:
	# Central Sculpted Forging Anvil on Banded Oak Stump + Hollow Stone Quenching Trough
	_build_sculpted_anvil(Vector3(0.0, 0.0, -1.75), root)

	# Recessed Stone Quenching Trough with dark blue water & iron tongs
	var trough: Node3D = Node3D.new()
	trough.position = Vector3(-2.15, 0.0, -2.25)
	root.add_child(trough)
	_solid_box(Vector3(1.18, 0.14, 0.78), Vector3(0.0, 0.07, 0.0), _mat_stone, trough)
	_add_box(Vector3(1.18, 0.44, 0.12), Vector3(0.0, 0.36, -0.33), _mat_stone, trough)
	_add_box(Vector3(1.18, 0.44, 0.12), Vector3(0.0, 0.36, 0.33), _mat_stone, trough)
	_add_box(Vector3(0.12, 0.44, 0.54), Vector3(-0.53, 0.36, 0.0), _mat_stone, trough)
	_add_box(Vector3(0.12, 0.44, 0.54), Vector3(0.53, 0.36, 0.0), _mat_stone, trough)
	for z in [-0.37, 0.37]:
		_add_box(Vector3(1.22, 0.04, 0.06), Vector3(0.0, 0.50, z), _mat_iron, trough)
	for x in [-0.58, 0.58]:
		_add_box(Vector3(0.06, 0.04, 0.68), Vector3(x, 0.50, 0.0), _mat_iron, trough)
	var water_surface := PlaneMesh.new()
	water_surface.size = Vector2(0.94, 0.54)
	water_surface.material = preload("res://assets/materials/quench_water.tres")
	var water := MeshInstance3D.new()
	water.mesh = water_surface
	water.position.y = 0.47
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trough.add_child(water)

	# 2 Steel Weapon Racks along walls + Heavy Oak Forging Workbench
	_add_weapon_rack(Vector3(-4.8, 0.0, -3.5), 0.0, root)
	_add_weapon_rack(Vector3(4.6, 0.0, -3.5), 0.0, root)
	_solid_box(Vector3(2.4, 0.86, 0.95), Vector3(-4.5, 0.43, -1.2), _mat_wood_warm, root)
	_add_box(Vector3(0.55, 0.04, 0.42), Vector3(-4.4, 0.88, -1.2), _mat_parchment, root)

	_spawn_model("medieval/barrels.glb", Vector3(5.4, 0.0, -1.8), 18.0, Vector3(1.3, 1.3, 1.3), root)
	_spawn_model("medieval/detail-crate-ropes.glb", Vector3(-5.2, 0.0, 1.8), -12.0, Vector3(1.25, 1.25, 1.25), root)

	# Indoor NPC
	_add_indoor_npc("锻造学徒 小锤", Vector3(2.4, 0.0, -2.0), "res://assets/sprites/npc_mechanic.png", root)

	# Interactables
	_add_spot("forge", "巴尔多的锻造铁砧", "在铁砧旁整备队伍", Vector3(0.0, 0.0, -1.1), Color(1.0, 0.62, 0.24), root)
	_add_lore_spot("褪色的旧矿图与徽章", "调查巴尔多的工作台", Vector3(-4.2, 0.0, -0.4), "【巴尔多的工作台手记】\n\n台面上摆着一枚沾满煤灰的铁锤徽章，旁边压着一张泛黄的红铁矿层手绘图。\n背面用沉稳凌厉的字迹写着：『托姆，五年前那场塌方我撑住了横梁，却还是慢了半步……这一次，绝不会再让任何一个兄弟留在底下。』", root)
	_interactables.back()["clue"]="smithy"
	_add_lore_spot("锻造学徒 小锤", "和锻造学徒聊聊", Vector3(2.4, 0.0, -1.2), "【锻造学徒 小锤】\n\n“巴尔多师傅的星铁淬火手艺全边境独一份！只要把收集到的星铁矿带回来，在铁砧边就能把大家的武器锻造升级！”", root)
	_add_indoor_chest("chest_int_smithy", "铁匠铺秘藏武器箱", Vector3(5.1, 0.0, 1.6), 140, 50, root)

func _build_workshop_interior(root: Node3D) -> void:
	# Central boiler for the ventilation pipes.
	var boiler: MeshInstance3D = MeshInstance3D.new()
	var bcm: CylinderMesh = CylinderMesh.new()
	bcm.top_radius = 0.72
	bcm.bottom_radius = 0.78
	bcm.height = 1.95
	bcm.material = _mat_brass
	boiler.mesh = bcm
	boiler.position = Vector3(0.0, 0.98, -3.2)
	root.add_child(boiler)
	_solid_box(Vector3(1.8, 0.24, 1.6), Vector3(0.0, 0.12, -3.2), _mat_iron, root)
	# The copper return pipes and steam are batched by RedIronRooms.
	# Drafting Table & Brass Conduits
	_solid_box(Vector3(2.5, 0.88, 1.05), Vector3(-4.2, 0.44, -2.0), _mat_wood_warm, root)
	_add_box(Vector3(1.4, 0.04, 0.72), Vector3(-4.2, 0.90, -2.0), _mat_parchment, root)
	_add_box(Vector3(9.6, 0.14, 0.14), Vector3(0.0, 2.45, -4.05), _mat_brass, root)

	_spawn_model("medieval/detail-crate-ropes.glb", Vector3(4.8, 0.0, -2.4), -18.0, Vector3(1.3, 1.3, 1.3), root)
	_spawn_model("village/Prop_Crate.gltf", Vector3(-5.0, 0.0, 1.6), 14.0, Vector3(1.1, 1.1, 1.1), root)

	# Indoor NPC
	_add_indoor_npc("工坊学徒 小铁", Vector3(-3.8, 0.0, 0.4), "res://assets/sprites/npc_mechanic.png", root)

	# Interactables
	_add_lore_spot("工坊图纸", "查看黄铜风管图纸", Vector3(0.0, 0.0, -1.1), "图纸上密密麻麻画满了地热抽水机和矿道新风鼓风机。页脚的字压得很重。\n「再试一次。哪怕只能把风送到最底下一层。」——加雷斯", root)
	_interactables.back()["clue"]="workshop"
	_add_lore_spot("工坊学徒 小铁", "与工坊学徒交谈", Vector3(-3.8, 0.0, 1.2), "【工坊学徒 小铁】\n\n“别看加雷斯师傅天天和巴尔多哥吵架，昨晚鼓风机坏了，师傅嘴上骂骂咧咧，半夜还是偷偷帮他焊好了黄铜叶片呢！”", root)
	_add_indoor_chest("chest_int_workshop", "黄铜齿轮秘藏箱", Vector3(5.1, 0.0, 1.5), 160, 60, root)

func _build_guild_hall_interior(root: Node3D) -> void:
	# Central Tactical War Table with Miniature Red Iron Mine Relief Map
	_solid_box(Vector3(3.2, 0.86, 1.75), Vector3(0.0, 0.43, -0.4), _mat_wood_dark, root)
	_add_box(Vector3(2.85, 0.05, 1.45), Vector3(0.0, 0.88, -0.4), _mat_parchment, root)
	# Tall Oak Bookshelves & Weapon Racks
	_add_box(Vector3(1.85, 2.35, 0.52), Vector3(-5.2, 1.18, -3.7), _mat_wood_dark, root)
	_add_box(Vector3(1.85, 2.35, 0.52), Vector3(5.2, 1.18, -3.7), _mat_wood_dark, root)
	_add_weapon_rack(Vector3(-5.6, 0.0, 0.4), 90.0, root)

	# Indoor NPC
	_add_indoor_npc("自由盟参谋 凯尔", Vector3(-2.3, 0.0, -0.4), "res://assets/sprites/npc_guard.png", root)

	# Interactables
	_add_lore_spot("自由盟作战沙盘", "细看矿道沙盘", Vector3(0.0, 0.0, 0.85), "巴尔多在图上刻出两道金色的圆环。走上去就能让那边的吊笼升起来。北边刻了一道槽，南边两道。", root)
	_interactables.back()["clue"]="guild_hall"
	_add_lore_spot("王庭密探通缉档案", "翻阅书架上的密探卷宗", Vector3(-4.6, 0.0, -2.5), "【晨星王庭密探通缉档案】\n\n“近期潜入红铁镇的深蓝斗篷密探隶属王庭‘星枢司’。他们并非为镇压矿工而来，而是奉命回收熔炉深处的一枚‘星穹碎片’。一旦被他们强行引爆熔炉，整座红铁镇都将化为焦土。”", root)
	_add_lore_spot("自由盟参谋 凯尔", "向自由盟参谋询问局势", Vector3(-2.3, 0.0, 0.5), "【自由盟参谋 凯尔】\n\n“瓦格纳统帅虽然说话硬邦邦的，但他每晚都会在沙盘前推演到深夜。如果你们能帮他拿到旅店那封密函，就能彻底摸清王庭禁卫的换防时间。”", root)
	_add_indoor_chest("chest_int_guild", "自由盟军备秘藏箱", Vector3(5.2, 0.0, 1.6), 180, 70, root)

func _build_miner_hall_interior(root: Node3D) -> void:
	# Miner Supply Table + Glowing Star-Iron & Violet Star-Eclipse Ore Crates
	_solid_box(Vector3(2.8, 0.84, 1.05), Vector3(-3.4, 0.42, -1.6), _mat_wood_warm, root)
	_solid_box(Vector3(0.95, 0.62, 0.78), Vector3(3.6, 0.31, -2.4), _mat_wood_dark, root)
	# Dining / Rest Bench & Crates
	_add_dining_table(Vector3(3.2, 0.0, 1.2), root)
	_spawn_model("medieval/barrels.glb", Vector3(-5.6, 0.0, 1.4), 12.0, Vector3(1.25, 1.25, 1.25), root)
	_spawn_model("medieval/detail-crate-ropes.glb", Vector3(5.2, 0.0, -2.2), -20.0, Vector3(1.25, 1.25, 1.25), root)

	# Indoor NPC
	_add_indoor_npc("矿工家属 梅婶", Vector3(-2.4, 0.0, 0.8), "res://assets/sprites/npc_townswoman.png", root)

	# Interactables
	_add_lore_spot("三号井排班簿", "查看矿工公会排班名册", Vector3(-3.4, 0.0, -0.7), "【红铁矿工公会 · 三号竖井排班名册】\n\n三日前夜班下井的 14 名矿工中，仅有阿铁等 5 人从应急绳索逃出，其余 9 名弟兄仍被困在通风井下层的避难石室里。\n名单末尾用炭笔圈着一行字：『给他们留足干粮与星莓汤，只要炉火还在烧，大家就一定能活着回来！』", root)
	if GameState.flags.get("mine_cleared",false): _interactables.back()["body"] = Lamp.after_mine()
	_add_lore_spot("星蚀矿脉地质勘探样本", "调查发光的紫晶矿石箱", Vector3(3.6, 0.0, -1.5), "【异常星蚀矿石样本】\n\n这块刚从深矿开采出的星铁原石表面缠绕着淡淡紫雾，触手竟有微微的脉动。莱拉低声判断：『这是星蚀能量与地热炉芯产生共鸣的征兆——下层矿道里一定藏着一块正在苏醒的星骸碎片。』", root)
	_add_lore_spot("梅婶", "和梅婶说话", Vector3(-2.4, 0.0, 1.6), Lamp.mei(), root)
	_interactables.back()["mei"]=true
	_add_indoor_chest("chest_int_miner", "矿工互助储备箱", Vector3(5.3, 0.0, 1.6), 150, 55, root)

func _add_dining_table(pos: Vector3, parent: Node3D) -> void:
	var t: Node3D = Node3D.new()
	t.position = pos
	parent.add_child(t)
	_solid_box(Vector3(1.85, 0.10, 1.05), Vector3(0.0, 0.76, 0.0), _mat_wood_warm, t)
	for lx: float in [-0.78, 0.78]:
		for lz: float in [-0.40, 0.40]:
			_add_box(Vector3(0.10, 0.74, 0.10), Vector3(lx, 0.37, lz), _mat_wood_dark, t)
	# Two stools
	for sx: float in [-0.48, 0.48]:
		_solid_box(Vector3(0.38, 0.44, 0.38), Vector3(sx, 0.22, 0.78), _mat_wood_dark, t)
	# Warm table candle
	_add_box(Vector3(0.10, 0.22, 0.10), Vector3(0.0, 0.90, 0.0), _mat_parchment, t)
	_add_box(Vector3(0.08, 0.10, 0.08), Vector3(0.0, 1.04, 0.0), _mat_ember, t)
	var cl: OmniLight3D = OmniLight3D.new()
	cl.position = Vector3(0.0, 1.25, 0.0)
	cl.light_color = Color(1.0, 0.74, 0.34, 1.0)
	cl.light_energy = 1.6
	cl.omni_range = 5.5
	t.add_child(cl)
	_flicker_lights.append(cl)
	_flicker_base_energies.append(1.6)

func _add_weapon_rack(pos: Vector3, rot_y: float, parent: Node3D) -> void:
	_block_prop(pos, Vector2(0.50, 1.95) if absf(rot_y) == 90.0 else Vector2(1.95, 0.50))
	var r: Node3D = Node3D.new()
	r.position = pos
	r.rotation_degrees.y = rot_y
	parent.add_child(r)
	var steel_mat: StandardMaterial3D = StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.74, 0.78, 0.84, 1.0)
	steel_mat.metallic = 0.82
	steel_mat.roughness = 0.28
	for px: float in [-0.55, 0.55]:
		_add_box(Vector3(0.08, 1.15, 0.38), Vector3(px, 0.58, 0.0), _mat_wood_dark, r)
	_add_box(Vector3(1.22, 0.08, 0.08), Vector3(0.0, 0.85, 0.04), _mat_wood_warm, r)
	for i: int in range(3):
		_add_box(Vector3(0.06, 1.25, 0.025), Vector3(-0.32 + float(i) * 0.32, 0.72, 0.08), steel_mat, r)

func _add_indoor_npc(uname: String, pos: Vector3, sprite_path: String, parent: Node3D) -> void:
	_block_prop(pos, Vector2(0.38, 0.34))
	var root: Node3D = Node3D.new()
	root.position = pos
	parent.add_child(root)

	var sh: MeshInstance3D = MeshInstance3D.new()
	var shm: PlaneMesh = PlaneMesh.new()
	shm.size = Vector2(0.95, 0.65)
	if _shadow_shader != null:
		var smat: ShaderMaterial = ShaderMaterial.new()
		smat.shader = _shadow_shader
		shm.material = smat
	sh.mesh = shm
	sh.position = Vector3(0.0, 0.026, 0.0)
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sh)

	var sp: Sprite3D = Sprite3D.new()
	sp.position = Vector3(0.0, 0.70, 0.0)
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.shaded = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if ResourceLoader.exists(sprite_path):
		var tex: Texture2D = load(sprite_path) as Texture2D
		sp.texture = tex
		sp.pixel_size = 1.52 / float(maxi(tex.get_height(), 32))
		if _volume_shader != null:
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = _volume_shader
			mat.set_shader_parameter("sprite_tex", tex)
			mat.set_shader_parameter("frame_count", 1.0)
			mat.set_shader_parameter("current_frame", 0.0)
			mat.set_shader_parameter("rim_strength", 0.20)
			sp.material_override = mat
	root.add_child(sp)
	_indoor_npcs.append({"name": uname, "sprite": sp, "phase": randf() * 6.0})

func _block_prop(center: Vector3, size: Vector2) -> void:
	if _hero != null:
		_hero.block_floor(center, size)

func _solid_box(sz: Vector3, pos: Vector3, mat: Material, parent: Node3D) -> void:
	var part := _add_box(sz, pos, mat, parent)
	_block_prop(part.global_position, Vector2(sz.x, sz.z))

func _add_box(sz: Vector3, pos: Vector3, mat: Material, parent: Node3D) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
	return mi

func _add_spot(kind: String, title: String, prompt: String, pos: Vector3, col: Color, parent: Node3D) -> void:
	_add_ground_ring(pos, col, parent)
	var glyph: String = "⚔" if kind == "forge" else "✦"
	var emb_kind: String = "bounty" if kind == "forge" else "main_quest"
	var emb: Node3D = _build_spot_emblem(emb_kind, glyph, col, parent)
	emb.position = pos + Vector3(0.0, 1.94, 0.0)
	_spot_emblems.append({"node": emb, "base_y": 1.94, "phase": randf() * 6.0})
	_add_indoor_stardust(parent, col, 8, pos + Vector3(0.0, 0.35, 0.0))
	_add_label_marker(glyph + " " + title, pos + Vector3(0.0, 1.54, 0.0), col, parent)
	_interactables.append({"kind": kind, "title": title, "prompt": prompt, "pos": pos})

func _add_ground_ring(pos: Vector3, col: Color, parent: Node3D) -> void:
	# Very soft low-alpha floor shimmer glow (no sharp yellow torus ring)
	var disc: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(0.72, 0.72)
	var tex: Texture2D = _make_soft_glow_tex(col)
	var rmat: StandardMaterial3D = StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_texture = tex
	rmat.albedo_color = Color(1.0, 1.0, 1.0, 0.14)
	rmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.material = rmat
	disc.mesh = pm
	disc.position = pos + Vector3(0.0, 0.028, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(disc)

func _make_soft_glow_tex(col: Color) -> Texture2D:
	var img: Image = Image.create(24, 24, false, Image.FORMAT_RGBA8)
	for py: int in range(24):
		for px: int in range(24):
			var d: float = Vector2((float(px) + 0.5) / 12.0 - 1.0, (float(py) + 0.5) / 12.0 - 1.0).length()
			var falloff: float = clampf(1.0 - d, 0.0, 1.0)
			var ring_hint: float = exp(-pow((d - 0.62) / 0.16, 2.0)) * 0.45
			var a: float = clampf(pow(falloff, 2.1) * 0.45 + ring_hint, 0.0, 0.65)
			img.set_pixel(px, py, Color(col.r, col.g, col.b, a))
	return ImageTexture.create_from_image(img)


func _add_tavern_bottle(pos: Vector3, glass_col: Color, sc: float, parent: Node3D) -> void:
	var b: Node3D = Node3D.new()
	b.position = pos
	b.scale = Vector3.ONE * sc
	parent.add_child(b)
	var gm: StandardMaterial3D = StandardMaterial3D.new()
	gm.albedo_color = glass_col
	gm.roughness = 0.26
	gm.metallic = 0.06
	gm.metallic_specular = 0.48
	# Lower bottle body
	var body_mi: MeshInstance3D = MeshInstance3D.new()
	var body_cm: CylinderMesh = CylinderMesh.new()
	body_cm.top_radius = 0.056
	body_cm.bottom_radius = 0.058
	body_cm.height = 0.17
	body_cm.radial_segments = 10
	body_cm.material = gm
	body_mi.mesh = body_cm
	body_mi.position = Vector3(0.0, 0.085, 0.0)
	b.add_child(body_mi)
	# Tapered shoulder
	var sh_mi: MeshInstance3D = MeshInstance3D.new()
	var sh_cm: CylinderMesh = CylinderMesh.new()
	sh_cm.top_radius = 0.022
	sh_cm.bottom_radius = 0.056
	sh_cm.height = 0.065
	sh_cm.radial_segments = 10
	sh_cm.material = gm
	sh_mi.mesh = sh_cm
	sh_mi.position = Vector3(0.0, 0.20, 0.0)
	b.add_child(sh_mi)
	# Slender neck
	var nk_mi: MeshInstance3D = MeshInstance3D.new()
	var nk_cm: CylinderMesh = CylinderMesh.new()
	nk_cm.top_radius = 0.021
	nk_cm.bottom_radius = 0.022
	nk_cm.height = 0.075
	nk_cm.radial_segments = 8
	nk_cm.material = gm
	nk_mi.mesh = nk_cm
	nk_mi.position = Vector3(0.0, 0.27, 0.0)
	b.add_child(nk_mi)
	# Cork stopper
	var ck_mi: MeshInstance3D = MeshInstance3D.new()
	var ck_cm: CylinderMesh = CylinderMesh.new()
	ck_cm.top_radius = 0.017
	ck_cm.bottom_radius = 0.015
	ck_cm.height = 0.028
	ck_cm.radial_segments = 8
	ck_cm.material = _mat_parchment
	ck_mi.mesh = ck_cm
	ck_mi.position = Vector3(0.0, 0.315, 0.0)
	b.add_child(ck_mi)

func _add_oak_tankard(pos: Vector3, parent: Node3D) -> void:
	var mug: Node3D = Node3D.new()
	mug.position = pos
	parent.add_child(mug)
	var body: MeshInstance3D = MeshInstance3D.new()
	var bcm: CylinderMesh = CylinderMesh.new()
	bcm.top_radius = 0.062
	bcm.bottom_radius = 0.068
	bcm.height = 0.16
	bcm.radial_segments = 10
	bcm.material = _mat_wood_warm
	body.mesh = bcm
	body.position = Vector3(0.0, 0.08, 0.0)
	mug.add_child(body)
	var band: MeshInstance3D = MeshInstance3D.new()
	var bndm: CylinderMesh = CylinderMesh.new()
	bndm.top_radius = 0.066
	bndm.bottom_radius = 0.067
	bndm.height = 0.025
	bndm.radial_segments = 10
	bndm.material = _mat_brass
	band.mesh = bndm
	band.position = Vector3(0.0, 0.055, 0.0)
	mug.add_child(band)
	var foam: MeshInstance3D = MeshInstance3D.new()
	var fm: CylinderMesh = CylinderMesh.new()
	fm.top_radius = 0.055
	fm.bottom_radius = 0.055
	fm.height = 0.022
	fm.radial_segments = 10
	fm.material = _mat_parchment
	foam.mesh = fm
	foam.position = Vector3(0.0, 0.16, 0.0)
	mug.add_child(foam)

func _build_sculpted_anvil(pos: Vector3, parent: Node3D) -> void:
	_block_prop(pos, Vector2(1.05, 0.60))
	var root: Node3D = Node3D.new()
	root.position = pos
	parent.add_child(root)
	# Iron-banded oak stump base
	var stump: MeshInstance3D = MeshInstance3D.new()
	var scm: CylinderMesh = CylinderMesh.new()
	scm.top_radius = 0.36
	scm.bottom_radius = 0.40
	scm.height = 0.46
	scm.radial_segments = 12
	scm.material = _mat_wood_warm
	stump.mesh = scm
	stump.position = Vector3(0.0, 0.23, 0.0)
	root.add_child(stump)
	var stump_band: MeshInstance3D = MeshInstance3D.new()
	var sbcm: CylinderMesh = CylinderMesh.new()
	sbcm.top_radius = 0.375
	sbcm.bottom_radius = 0.382
	sbcm.height = 0.06
	sbcm.radial_segments = 12
	sbcm.material = _mat_iron
	stump_band.mesh = sbcm
	stump_band.position = Vector3(0.0, 0.37, 0.0)
	root.add_child(stump_band)

	# Forged steel anvil body with readable warm-lit silhouette (not pure black)
	var anvil_mat: StandardMaterial3D = StandardMaterial3D.new()
	anvil_mat.albedo_color = Color(0.32, 0.33, 0.38, 1.0)
	anvil_mat.metallic = 0.64
	anvil_mat.roughness = 0.38
	anvil_mat.metallic_specular = 0.55
	anvil_mat.rim_enabled = true
	anvil_mat.rim = 0.28
	anvil_mat.rim_tint = 0.65

	# Flared foot + narrow waist + broad working face
	_add_box(Vector3(0.56, 0.08, 0.36), Vector3(0.0, 0.50, 0.0), anvil_mat, root)
	_add_box(Vector3(0.34, 0.14, 0.24), Vector3(0.0, 0.60, 0.0), anvil_mat, root)
	_add_box(Vector3(0.58, 0.13, 0.30), Vector3(0.04, 0.72, 0.0), anvil_mat, root)
	# Conical horn pointing left (-X)
	var horn: MeshInstance3D = MeshInstance3D.new()
	var hcm: CylinderMesh = CylinderMesh.new()
	hcm.top_radius = 0.025
	hcm.bottom_radius = 0.105
	hcm.height = 0.38
	hcm.radial_segments = 10
	hcm.material = anvil_mat
	horn.mesh = hcm
	horn.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	horn.position = Vector3(-0.42, 0.71, 0.0)
	root.add_child(horn)
	# Square heel tail (+X)
	_add_box(Vector3(0.22, 0.09, 0.24), Vector3(0.41, 0.73, 0.0), anvil_mat, root)
	# Glowing hot iron ingot + small smithing hammer resting on top face
	_add_box(Vector3(0.22, 0.035, 0.09), Vector3(-0.04, 0.80, 0.02), _mat_ember, root)
	_add_box(Vector3(0.26, 0.035, 0.04), Vector3(0.18, 0.805, -0.05), _mat_wood_warm, root)
	_add_box(Vector3(0.08, 0.075, 0.12), Vector3(0.26, 0.825, -0.05), anvil_mat, root)

func _add_lore_spot(title: String, prompt: String, pos: Vector3, body: String, parent: Node3D) -> void:
	_add_ground_ring(pos, Color(0.96, 0.84, 0.48), parent)
	var emb: Node3D = _build_spot_emblem("lore", "◈", Color(1.0, 0.90, 0.56), parent)
	emb.position = pos + Vector3(0.0, 1.94, 0.0)
	_spot_emblems.append({"node": emb, "base_y": 1.94, "phase": randf() * 6.0})
	_add_indoor_stardust(parent, Color(0.98, 0.86, 0.48), 7, pos + Vector3(0.0, 0.35, 0.0))
	_add_label_marker("◈ " + title, pos + Vector3(0.0, 1.54, 0.0), Color(0.98, 0.90, 0.68), parent)
	_interactables.append({"kind": "lore", "title": title, "prompt": prompt, "pos": pos, "body": body})

func _add_indoor_chest(cid: String, title: String, pos: Vector3, reward_g: int, reward_e: int, parent: Node3D) -> void:
	_block_prop(pos, Vector2(0.62, 0.42))
	var opened: bool = bool(GameState.flags.get(cid, false))
	var root: Node3D = Node3D.new()
	root.position = pos
	parent.add_child(root)

	var wood_mat: StandardMaterial3D = _make_pbr_tex_mat("res://assets/models/village/T_WoodTrim_BaseColor.png", "res://assets/models/village/T_WoodTrim_Normal.png", Color(0.42, 0.27, 0.16, 1.0), Vector3(1.2, 1.2, 1.2), 0.78)
	var base_mi: MeshInstance3D = MeshInstance3D.new()
	var base_bm: BoxMesh = BoxMesh.new()
	base_bm.size = Vector3(0.58, 0.27, 0.38)
	base_bm.material = wood_mat
	base_mi.mesh = base_bm
	base_mi.position = Vector3(0.0, 0.135, 0.0)
	root.add_child(base_mi)

	for sx: float in [-0.26, 0.0, 0.26]:
		_add_box(Vector3(0.048, 0.28, 0.41), Vector3(sx, 0.145, 0.0), _mat_iron, root)

	# Hinged rear LidPivot (0, 0.27, -0.19)
	var lid_pivot: Node3D = Node3D.new()
	lid_pivot.name = "LidPivot"
	lid_pivot.position = Vector3(0.0, 0.27, -0.19)
	root.add_child(lid_pivot)

	var lid_mi: MeshInstance3D = MeshInstance3D.new()
	var lid_cm: CylinderMesh = CylinderMesh.new()
	lid_cm.top_radius = 0.185
	lid_cm.bottom_radius = 0.185
	lid_cm.height = 0.58
	lid_cm.material = wood_mat
	lid_mi.mesh = lid_cm
	lid_mi.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	lid_mi.position = Vector3(0.0, 0.0, 0.19)
	lid_pivot.add_child(lid_mi)

	for sx2: float in [-0.26, 0.0, 0.26]:
		var lstrap: MeshInstance3D = MeshInstance3D.new()
		var lscm: CylinderMesh = CylinderMesh.new()
		lscm.top_radius = 0.194
		lscm.bottom_radius = 0.194
		lscm.height = 0.048
		lscm.material = _mat_iron
		lstrap.mesh = lscm
		lstrap.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		lstrap.position = Vector3(sx2, 0.0, 0.19)
		lid_pivot.add_child(lstrap)

	_add_box(Vector3(0.11, 0.13, 0.045), Vector3(0.0, -0.02, 0.385), _mat_brass, lid_pivot)

	var chest_gl: OmniLight3D = OmniLight3D.new()
	chest_gl.position = Vector3(0.0, 0.48, 0.12)
	chest_gl.light_color = Color(1.0, 0.80, 0.38, 1.0)
	chest_gl.light_energy = 0.55
	chest_gl.omni_range = 2.6
	root.add_child(chest_gl)

	var spark_pt: GPUParticles3D = _add_indoor_stardust(root, Color(1.0, 0.86, 0.38), 7, Vector3(0.0, 0.42, 0.0))
	var star_lbl: Label3D = Label3D.new()
	star_lbl.text = "★"
	star_lbl.font_size = 32
	star_lbl.outline_size = 9
	star_lbl.outline_modulate = Color(0.08, 0.05, 0.02, 1.0)
	star_lbl.modulate = Color(1.0, 0.90, 0.44, 0.94)
	star_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	star_lbl.position = Vector3(0.0, 0.74, 0.0)
	root.add_child(star_lbl)

	var lb_entry: Dictionary = _add_label_marker("★ " + title, Vector3(0.0, 1.02, 0.0), Color(0.98, 0.88, 0.54), root)

	if opened:
		lid_pivot.rotation_degrees.x = -105.0
		chest_gl.light_energy = 0.0
		spark_pt.emitting = false
		spark_pt.visible = false
		star_lbl.visible = false
		lb_entry["hidden"] = true

	_interactables.append({
		"kind": "chest",
		"id": cid,
		"title": title,
		"prompt": "开启宝箱 · 【" + title + "】",
		"pos": pos,
		"gold": reward_g,
		"exp": reward_e,
		"node": root,
		"lid_pivot": lid_pivot,
		"chest_gl": chest_gl,
		"spark": spark_pt,
		"star_lbl": star_lbl,
		"lb_entry": lb_entry,
		"consumed": opened,
		"phase": randf() * 6.0,
	})

func _add_label_marker(txt: String, pos: Vector3, col: Color, parent: Node3D) -> Dictionary:
	var l: Label3D = Label3D.new()
	l.text = txt
	l.font_size = 30
	l.outline_size = 7
	l.outline_modulate = Color(0.05, 0.04, 0.08, 0.0)
	l.modulate = Color(col.r, col.g, col.b, 0.0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = pos
	l.visible = false
	parent.add_child(l)
	var world_p: Vector3 = parent.global_position + pos if parent.is_inside_tree() else pos
	var entry: Dictionary = {"lbl": l, "pos": Vector3(world_p.x, 0.0, world_p.z), "col": col, "hidden": false}
	_labels.append(entry)
	return entry

func _build_hud() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 14
	add_child(_ui_layer)
	_ui_layer.add_child(_field)
	_field.prompt.pressed.connect(_interact)
	_lore_panel.name = "FieldNotes"
	_lore_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lore_panel.hide()
	_ui_layer.add_child(_lore_panel)
	GameState.register_exploration_modal(_lore_panel)
	_lore_panel.draw.connect(_draw_shade)
	_lore_panel.resized.connect(_layout_page)
	_page.size = Vector2(1350,734)
	_page.draw.connect(_draw_page)
	_lore_panel.add_child(_page)
	_layout_page()
	_lore_title_lbl = Art.label(_page,Rect2(589,100,696,77),43,Art.GOLD)
	_lore_body_lbl = Art.label(_page, Rect2(589, 208, 693, 303), 32, Art.IVORY)
	_lore_body_lbl.add_theme_font_override("font", Art.STORY_FACE)
	_lore_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lore_body_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_lore_body_lbl.add_theme_constant_override("line_spacing", 12)
	_close = Art.button(_page,Rect2(1116,606,165,76),"合上",29)
	_close.pressed.connect(_close_lore_modal)
	_flip = Art.button(_page,Rect2(589,606,258,76),"翻到背面",28)
	_flip.pressed.connect(_turn_page)
	for i in 2:
		var button := Art.button(_page,Rect2(589+262*i,606,243,76),["1   挂在井口","2   挂在公会"][i],28)
		button.pressed.connect(_place_light.bind(["lift","hall"][i]))
		_choices.append(button)
	for b: Button in [_flip,_close,_choices[0],_choices[1]]:
		b.focus_mode = Control.FOCUS_NONE

func _layout_page() -> void:
	var area := _lore_panel.size
	if MobileTouchOverlay.mobile_active:
		var left := MobileTouchOverlay._pad_left
		var right := MobileTouchOverlay._pad_right
		var bot := MobileTouchOverlay._pad_bottom
		var usable := Vector2(maxf(200.0, area.x - left - right - 24.0), maxf(180.0, area.y - bot - 20.0))
		var sc := maxf(0.1, minf(1.06, minf(usable.x / _page.size.x, usable.y / _page.size.y)))
		_page.scale = Vector2.ONE * sc
		_page.position = Vector2(left + (area.x - left - right - _page.size.x * sc) * 0.5, (area.y - bot - _page.size.y * sc) * 0.5).round()
		return
	_page.scale = Vector2.ONE * maxf(0.1, minf(1.0, minf((area.x - 128.0) / _page.size.x, (area.y - 78.0) / _page.size.y)))
	_page.position = (area - _page.size * _page.scale) * 0.5

func _turn_page() -> void:
	if not _reading or not _flip.visible: return
	_sfx.play_menu_open()
	_show_note(not _reverse)

func _place_light(where: String) -> void:
	if not _reading or not _choices[0].visible or not Lamp.choose(where): return
	_sfx.play_sanctuary_bell(2)
	_details.reveal_lamp()
	_show_note(false)

func _show_note(reverse: bool) -> void:
	_reverse = reverse
	var clue := str(_note.get("clue",""))
	var mei: bool = _note.get("mei",false) == true
	var choosing: bool = mei and Lamp.ready()
	_flip.visible = not clue.is_empty()
	_flip.text = "原页   ›" if reverse else "第十盏灯   ›"
	_close.text = "再想想" if choosing else "合上"
	for b: Button in _choices: b.visible = choosing
	_lore_title_lbl.text = _note.title
	var pages := str(_note.body).split("\n\n",true,1)
	_lore_body_lbl.text = pages[1] if pages.size()==2 and pages[0].begins_with("【") else _note.body
	if mei:
		_lore_title_lbl.text = "第十盏灯" if choosing or Lamp.placed() else "梅婶的汤"
		_lore_body_lbl.text = Lamp.mei()
	elif reverse and Lamp.CLUES.has(clue):
		if Lamp.mark(clue): _sfx.play_turn_chime()
		_lore_title_lbl.text = Lamp.CLUES[clue][1]
		_lore_body_lbl.text = Lamp.CLUES[clue][2]
	_page.queue_redraw()

func _draw_shade() -> void:
	_lore_panel.draw_rect(Rect2(Vector2.ZERO,_lore_panel.size),Color("050c18c4"))

func _draw_page() -> void:
	Art.plate(_page,Rect2(Vector2.ZERO,_page.size),Color("102331"),Art.BRASS,24.)
	_page.draw_texture_rect(PRINT,Rect2(22,22,514,690),false)
	Art.wash(_page,Rect2(40,454,478,232),Color("08202a00"),Color("08151ffb"),true)
	Art.caption(_page,"红 铁 镇    /    见 闻",Rect2(62,497,432,50),22,Art.GOLD)
	Art.caption(_page,Lamp.ROOMS.get(GameState.interior_id,"余烬灯笼旅店"),Rect2(52,549,454,70),40,Art.IVORY)
	Art.caption(_page,"第 十 盏 灯     ·     %d  /  4"%Lamp.count(),Rect2(589,38,398,55),23,Art.MINT,HORIZONTAL_ALIGNMENT_LEFT)
	var i := 0
	for id in Lamp.CLUES:
		var p := Vector2(1138+42*i,64)
		var lit: bool = GameState.flags.get("lamp_note_"+id,false) == true
		_page.draw_arc(p,15,0,TAU,32,Art.GOLD if lit else Art.MUTED,1.6,true)
		if lit: Art.star(_page,p,12.)
		i+=1
	Art.wash(_page,Rect2(589,184,693,2),Art.BRASS,Color(Art.BRASS,.08))
	Art.wash(_page,Rect2(589,522,693,2),Color(Art.BRASS,.1),Art.BRASS)
	var hint := Lamp.hint()
	if _choices[0].visible:
		hint="挂好后位置固定  ·  获得饰品「学徒的灯扣」"
	elif _note.get("mei",false) and Lamp.placed():
		hint="学徒的灯扣已收入装备  ·  速度 +3   暴击 +5"
	elif _flip.visible and not _reverse:
		hint="这页背面还夹着一张便条。"
	Art.star(_page,Vector2(600,561),11.,Art.MINT)
	Art.caption(_page,hint,Rect2(626,535,656,53),25,Art.MINT,HORIZONTAL_ALIGNMENT_LEFT)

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
		PipelineGuard.drain()
	var inst: Node3D = packed.instantiate() as Node3D
	if inst == null:
		return
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, rot_deg_y, 0.0)
	inst.scale = sc
	_apply_hd2d_nearest(inst)
	parent.add_child(inst)
	# Only floor props block walking. Ignore hanging decorations and distant trim.
	if pos.y < 0.1:
		var bounds := AABB()
		for part: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
			var box := part.global_transform * part.get_aabb()
			if box.position.y < 1.0 and box.end.y > 0.12:
				bounds = bounds.merge(box) if bounds.has_volume() else box
		if bounds.has_volume():
			_block_prop(bounds.get_center(), Vector2(bounds.size.x, bounds.size.z))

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
					dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					dup.metallic = 0.0
					dup.metallic_specular = 0.24
					var m_name: String = dup.resource_name.to_lower()
					if m_name.contains("plaster"):
						dup.albedo_color = Color(0.86, 0.84, 0.80, 1.0)
						dup.roughness = 0.88
					elif m_name.contains("uneven") or m_name.contains("brick") or m_name.contains("rock"):
						dup.albedo_color = Color(0.48, 0.50, 0.54, 1.0)
						dup.roughness = 0.88
					else:
						dup.albedo_color = dup.albedo_color * Color(0.76, 0.72, 0.68, 1.0)
						dup.roughness = maxf(dup.roughness, 0.82)
					mi.set_surface_override_material(i, dup)
	for child: Node in node.get_children():
		_apply_hd2d_nearest(child)

func _open_indoor_chest(item: Dictionary) -> void:
	if _opening_chest or bool(item.get("consumed", false)):
		return
	item["consumed"] = true
	_opening_chest = true
	_field.prompt.hide()
	if _hero != null:
		_hero.input_enabled = false

	var cnode: Node3D = item.get("node", null) as Node3D
	var lid_pivot: Node3D = item.get("lid_pivot", null) as Node3D
	var chest_gl: OmniLight3D = item.get("chest_gl", null) as OmniLight3D
	var spark_pt: GPUParticles3D = item.get("spark", null) as GPUParticles3D
	var star_lbl: Label3D = item.get("star_lbl", null) as Label3D
	var lb_entry: Variant = item.get("lb_entry", null)

	if spark_pt != null:
		spark_pt.emitting = false
	if star_lbl != null:
		star_lbl.visible = false
	if lb_entry is Dictionary:
		var lbd: Dictionary = lb_entry as Dictionary
		lbd["hidden"] = true
		var l3: Label3D = lbd.get("lbl", null) as Label3D
		if l3 != null:
			l3.visible = false

	_sfx.play_ui_confirm()

	if cnode != null:
		var wind_tw: Tween = create_tween()
		wind_tw.tween_property(cnode, "scale", Vector3(1.10, 0.84, 1.10), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		wind_tw.tween_property(cnode, "scale", Vector3.ONE, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await wind_tw.finished

	if lid_pivot != null:
		var lid_tw: Tween = create_tween()
		lid_tw.tween_property(lid_pivot, "rotation_degrees:x", -108.0, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if cnode != null:
		_spawn_indoor_chest_burst(cnode)

	if chest_gl != null:
		var gl_tw: Tween = create_tween()
		gl_tw.tween_property(chest_gl, "light_energy", 4.5, 0.12)
		gl_tw.tween_property(chest_gl, "light_energy", 0.12, 0.55)

	await get_tree().create_timer(0.38).timeout

	var cid: String = str(item["id"])
	GameState.flags[cid] = true
	var g: int = int(item["gold"])
	var e: int = int(item["exp"])
	var lvs: Array[String] = GameState.grant_battle_rewards(e, g, false)
	_sfx.play_victory()

	_field.reward(item.title,g,e,lvs)
	_opening_chest = false
	if _hero != null and not _reading:
		_hero.input_enabled = true

func _spawn_indoor_chest_burst(parent: Node3D) -> void:
	var burst: GPUParticles3D = GPUParticles3D.new()
	burst.position = Vector3(0.0, 0.34, 0.04)
	burst.amount = 28
	burst.lifetime = 0.95
	burst.one_shot = true
	burst.explosiveness = 0.92
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.15)
	pm.spread = 48.0
	pm.initial_velocity_min = 1.5
	pm.initial_velocity_max = 3.0
	pm.gravity = Vector3(0.0, -2.4, 0.0)
	burst.process_material = pm
	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(0.11, 0.11)
	var bmat: StandardMaterial3D = StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bmat.albedo_texture = _get_spark_tex()
	bmat.albedo_color = Color(1.0, 0.90, 0.44, 1.0)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	qm.material = bmat
	burst.draw_pass_1 = qm
	parent.add_child(burst)
	burst.emitting = true

	var orb: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	var omat: StandardMaterial3D = StandardMaterial3D.new()
	omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	omat.albedo_color = Color(1.0, 0.92, 0.46, 0.95)
	omat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	omat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.material = omat
	orb.mesh = sm
	orb.position = Vector3(0.0, 0.28, 0.05)
	parent.add_child(orb)

	var orb_tw: Tween = create_tween()
	orb_tw.set_parallel(true)
	orb_tw.tween_property(orb, "position:y", 1.28, 0.72).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	orb_tw.tween_property(orb, "scale", Vector3.ONE * 1.35, 0.36)
	orb_tw.tween_property(omat, "albedo_color:a", 0.0, 0.78)
	orb_tw.set_parallel(false)
	orb_tw.tween_callback(orb.queue_free)

	get_tree().create_timer(1.3).timeout.connect(func() -> void:
		if is_instance_valid(burst):
			burst.queue_free()
	)

func _get_spark_tex() -> Texture2D:
	if _spark_tex != null:
		return _spark_tex
	var img: Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for py: int in range(16):
		for px: int in range(16):
			var d: float = absf(float(px) - 7.5) + absf(float(py) - 7.5)
			var a: float = clampf(pow(maxf(0.0, 1.0 - d / 7.5), 1.6), 0.0, 1.0)
			img.set_pixel(px, py, Color(1.0, 1.0, 1.0, a))
	_spark_tex = ImageTexture.create_from_image(img)
	return _spark_tex

func _get_emblem_tex(kind: String) -> Texture2D:
	if _emblem_tex_cache.has(kind):
		return _emblem_tex_cache[kind] as Texture2D
	var fill_c: Color = Color(0.24, 0.18, 0.08, 1.0)
	var border_c: Color = Color(1.0, 0.88, 0.42, 1.0)
	var glow_c: Color = Color(1.0, 0.82, 0.36, 1.0)
	if kind == "bounty":
		fill_c = Color(0.36, 0.08, 0.10, 1.0)
		border_c = Color(1.0, 0.80, 0.36, 1.0)
		glow_c = Color(1.0, 0.38, 0.28, 1.0)
	var sz: int = 48
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = 23.5
	for py: int in range(sz):
		for px: int in range(sz):
			var md: float = absf(float(px) - half) + absf(float(py) - half)
			var col: Color = Color(0.0, 0.0, 0.0, 0.0)
			if md <= 13.5:
				var grad: float = clampf(1.0 - (md / 13.5) * 0.42, 0.52, 1.05)
				col = Color(minf(fill_c.r * grad, 1.0), minf(fill_c.g * grad, 1.0), minf(fill_c.b * grad, 1.0), 0.94)
			elif md <= 15.2:
				col = Color(0.06, 0.05, 0.08, 1.0)
			elif md <= 18.2:
				col = border_c
			elif md <= 19.8:
				col = Color(0.05, 0.04, 0.07, 0.92)
			elif md <= 24.5:
				var ga: float = clampf((24.5 - md) / 4.7, 0.0, 1.0)
				col = Color(glow_c.r, glow_c.g, glow_c.b, pow(ga, 1.8) * 0.40)
			img.set_pixel(px, py, col)
	var tex: Texture2D = ImageTexture.create_from_image(img)
	_emblem_tex_cache[kind] = tex
	return tex

func _build_spot_emblem(kind: String, glyph: String, col: Color, parent: Node3D) -> Node3D:
	var holder: Node3D = Node3D.new()
	var bg: Sprite3D = Sprite3D.new()
	bg.texture = _get_emblem_tex(kind)
	bg.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bg.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bg.shaded = false
	bg.pixel_size = 0.0086
	bg.modulate = Color(1.0, 1.0, 1.0, 0.90)
	bg.render_priority = 1
	holder.add_child(bg)

	var lbl: Label3D = Label3D.new()
	lbl.text = glyph
	lbl.font_size = 29
	lbl.outline_size = 7
	lbl.outline_modulate = Color(0.05, 0.04, 0.08, 1.0)
	lbl.modulate = col
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.render_priority = 3
	lbl.position = Vector3(0.0, 0.01, 0.02)
	holder.add_child(lbl)
	parent.add_child(holder)
	return holder

func _add_indoor_stardust(parent: Node3D, col: Color, amount: int, origin: Vector3) -> GPUParticles3D:
	var pt: GPUParticles3D = GPUParticles3D.new()
	pt.position = origin
	pt.amount = amount
	pt.lifetime = 1.6
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.34
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 18.0
	pm.initial_velocity_min = 0.32
	pm.initial_velocity_max = 0.68
	pm.gravity = Vector3(0.0, 0.12, 0.0)
	pt.process_material = pm
	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(0.085, 0.085)
	var pmat: StandardMaterial3D = StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pmat.albedo_texture = _get_spark_tex()
	pmat.albedo_color = Color(col.r, col.g, col.b, 0.88)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	qm.material = pmat
	pt.draw_pass_1 = qm
	parent.add_child(pt)
	return pt
