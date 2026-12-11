extends Node3D
class_name TownInteriorController

# Upgraded HD-2D Building Interior Diorama & Deep Story Exploration Controller
# Supports 5 story-linked interiors in Red Iron Town:
#   1. "tavern"     - 余烬灯笼旅店 (Bar counter, dining tables, 2F staircase, hearth rest/save, spy ledger)
#   2. "smithy"     - 红铁铁匠铺 (Brick forge hearth + sparks, anvil, quench trough, weapon racks, forge menu)
#   3. "workshop"   - 加雷斯蒸汽工坊 (Brass steam boiler & cannon prototype + steam puffs, drafting table)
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
var _closing_reward_card: bool = false
var _chest_card_can_dismiss: bool = false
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
var _prompt_panel: PanelContainer
var _prompt_lbl: Label
var _lore_panel: PanelContainer
var _lore_title_lbl: Label
var _lore_body_lbl: Label
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_tween: Tween
var _chest_card_panel: PanelContainer
var _chest_card_title: Label
var _chest_card_reward: Label
var _chest_card_lvl: Label
var _chest_card_hint: Label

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
	_build_hud(room_id)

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
			if dist > 7.2:
				lbl.visible = false
			else:
				lbl.visible = true
				var alpha: float = clampf((7.2 - dist) / 2.2, 0.0, 1.0) * 0.94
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

	if _reading or _opening_chest or _hero == null or not _hero.input_enabled:
		_prompt_panel.visible = false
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
		if d < best_d:
			best_d = d
			_nearest = item

	if not _nearest.is_empty():
		_prompt_panel.visible = true
		var nkind: String = str(_nearest["kind"])
		var ptext: String = str(_nearest["prompt"])
		match nkind:
			"chest":
				_prompt_lbl.text = "★ " + ptext
			"forge":
				_prompt_lbl.text = "⚔ " + ptext
			"lore":
				_prompt_lbl.text = "◈ " + ptext
			"exit":
				_prompt_lbl.text = "▲ " + ptext
			_:
				_prompt_lbl.text = "✦ " + ptext
	else:
		_prompt_panel.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if _opening_chest:
		if _chest_card_panel.visible and _chest_card_can_dismiss:
			if event is InputEventKey:
				var kc: InputEventKey = event as InputEventKey
				if kc.pressed and not kc.echo:
					_closing_reward_card = true
					get_viewport().set_input_as_handled()
			elif event is InputEventMouseButton:
				var mc: InputEventMouseButton = event as InputEventMouseButton
				if mc.pressed:
					_closing_reward_card = true
					get_viewport().set_input_as_handled()
			elif event is InputEventScreenTouch:
				var tc: InputEventScreenTouch = event as InputEventScreenTouch
				if tc.pressed:
					_closing_reward_card = true
					get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if _reading:
				if ke.physical_keycode == KEY_F or ke.physical_keycode == KEY_SPACE or ke.physical_keycode == KEY_ESCAPE:
					_close_lore_modal()
					get_viewport().set_input_as_handled()
				return
			if ke.physical_keycode == KEY_ESCAPE or ke.physical_keycode == KEY_F2:
				_exit_to_town()
				return
			if not _nearest.is_empty() and (ke.physical_keycode == KEY_F or ke.physical_keycode == KEY_SPACE):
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
		PartyMenuOverlay.toggle_menu()
	elif kind == "rest":
		for hero_d: Dictionary in GameState.party:
			hero_d["hp"] = int(hero_d.get("max_hp", 100))
			hero_d["sp"] = int(hero_d.get("max_sp", 30))
		GameState.save_game()
		_sfx.play_heal()
		_show_toast("★ 在温暖的壁炉旁小憩片刻，全队 HP/SP 已回满并自动存档！")
	elif kind == "chest":
		_open_indoor_chest(item)
	elif kind == "lore":
		_reading = true
		_prompt_panel.visible = false
		if _hero != null:
			_hero.input_enabled = false
		_lore_title_lbl.text = "◆  " + str(item["title"])
		_lore_body_lbl.text = str(item["body"])
		_lore_panel.visible = true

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
	if room_id != "workshop":
		_build_stone_hearth(Vector3(0.0, 0.0, -3.75), root)

	# South Exit Woven Pixel Rug with Gold Trim & Fringe + Soft Pixel Threshold Glow
	var rug: MeshInstance3D = MeshInstance3D.new()
	var rm: PlaneMesh = PlaneMesh.new()
	rm.size = Vector2(2.75, 1.42)
	rm.material = _make_woven_rug_mat()
	rug.mesh = rm
	rug.position = Vector3(0.0, 0.025, 3.55)
	rug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(rug)

	_add_ground_ring(Vector3(0.0, 0.0, 3.55), Color(1.0, 0.88, 0.52), root)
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
	_add_box(Vector3(3.32, 0.09, 0.96), Vector3(-4.2, 0.98, -2.2), _mat_wood_dark, root)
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
	_add_lore_spot("微醺的老佣兵", "向老佣兵打听边境往事", Vector3(3.2, 0.0, 1.3), "【酒馆里的老佣兵】\n\n“嗝……十年前瓦格纳还是红铁矿坑里的奴工，是巴尔多用锻造锤砸断了他的铁链。如今一个想靠炉火救乡亲，一个想直接炸了晨星圣骸——唉，希望你们这群年轻人能找到第三条路吧。”", root)
	_add_indoor_chest("chest_int_tavern", "旅店储藏箱", Vector3(5.3, 0.0, 1.8), 120, 45, root)

func _build_smithy_interior(root: Node3D) -> void:
	# Central Sculpted Forging Anvil on Banded Oak Stump + Hollow Stone Quenching Trough
	_build_sculpted_anvil(Vector3(0.0, 0.0, -1.75), root)

	# Recessed Stone Quenching Trough with dark blue water & iron tongs
	var trough: Node3D = Node3D.new()
	trough.position = Vector3(-2.15, 0.0, -2.25)
	root.add_child(trough)
	_add_box(Vector3(1.18, 0.14, 0.78), Vector3(0.0, 0.07, 0.0), _mat_stone, trough)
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
	_add_box(Vector3(2.4, 0.86, 0.95), Vector3(-4.5, 0.43, -1.2), _mat_wood_warm, root)
	_add_box(Vector3(0.55, 0.04, 0.42), Vector3(-4.4, 0.88, -1.2), _mat_parchment, root)

	_spawn_model("medieval/barrels.glb", Vector3(5.4, 0.0, -1.8), 18.0, Vector3(1.3, 1.3, 1.3), root)
	_spawn_model("medieval/detail-crate-ropes.glb", Vector3(-5.2, 0.0, 1.8), -12.0, Vector3(1.25, 1.25, 1.25), root)

	# Indoor NPC
	_add_indoor_npc("锻造学徒 小锤", Vector3(2.4, 0.0, -2.0), "res://assets/sprites/npc_mechanic.png", root)

	# Interactables
	_add_spot("forge", "巴尔多的锻造铁砧", "使用铁砧强化武器", Vector3(0.0, 0.0, -1.1), Color(1.0, 0.62, 0.24), root)
	_add_lore_spot("褪色的旧矿图与徽章", "调查巴尔多的工作台", Vector3(-4.2, 0.0, -0.4), "【巴尔多的工作台手记】\n\n台面上摆着一枚沾满煤灰的学徒铁锤徽章，旁边压着一张泛黄的红铁矿层手绘图。\n背面用粗犷的字迹写着：『小托姆，上次矿难老头子没能把你拉上来……这一次，绝不会再让任何一个矿工留在底下。』", root)
	_add_lore_spot("锻造学徒 小锤", "和锻造学徒聊聊", Vector3(2.4, 0.0, -1.2), "【锻造学徒 小锤】\n\n“巴尔多师傅的星铁淬火手艺全边境独一份！只要把收集到的星铁矿带回来，在铁砧边就能把大家的武器锻造升级！”", root)
	_add_indoor_chest("chest_int_smithy", "铁匠铺秘藏武器箱", Vector3(5.1, 0.0, 1.6), 140, 50, root)

func _build_workshop_interior(root: Node3D) -> void:
	# Central Brass Steam Boiler & Cannon Prototype with rising steam!
	var boiler: MeshInstance3D = MeshInstance3D.new()
	var bcm: CylinderMesh = CylinderMesh.new()
	bcm.top_radius = 0.72
	bcm.bottom_radius = 0.78
	bcm.height = 1.95
	bcm.material = _mat_brass
	boiler.mesh = bcm
	boiler.position = Vector3(0.0, 0.98, -3.2)
	root.add_child(boiler)
	_add_box(Vector3(1.8, 0.24, 1.6), Vector3(0.0, 0.12, -3.2), _mat_iron, root)
	# Cannon barrel protruding forward
	var barrel: MeshInstance3D = MeshInstance3D.new()
	var br_cm: CylinderMesh = CylinderMesh.new()
	br_cm.top_radius = 0.22
	br_cm.bottom_radius = 0.28
	br_cm.height = 1.65
	br_cm.material = _mat_iron
	barrel.mesh = br_cm
	barrel.position = Vector3(0.0, 1.05, -2.05)
	barrel.rotation_degrees.x = 78.0
	root.add_child(barrel)

	# Glowing Steam Core Light + Rising Steam Particles
	var wl: OmniLight3D = OmniLight3D.new()
	wl.position = Vector3(0.0, 1.8, -1.8)
	wl.light_color = Color(0.68, 0.90, 1.0, 1.0)
	wl.light_energy = 3.8
	wl.omni_range = 14.0
	wl.shadow_enabled = true
	root.add_child(wl)
	_flicker_lights.append(wl)
	_flicker_base_energies.append(3.8)

	var steam: GPUParticles3D = GPUParticles3D.new()
	steam.position = Vector3(0.0, 2.05, -3.2)
	steam.amount = 16
	steam.lifetime = 2.4
	var stpm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	stpm.direction = Vector3(0.0, 1.0, 0.0)
	stpm.spread = 24.0
	stpm.initial_velocity_min = 0.55
	stpm.initial_velocity_max = 1.1
	stpm.gravity = Vector3(0.0, 0.12, 0.0)
	steam.process_material = stpm
	var stq: QuadMesh = QuadMesh.new()
	stq.size = Vector2(0.45, 0.45)
	var stmat: StandardMaterial3D = StandardMaterial3D.new()
	stmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	stmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stmat.albedo_color = Color(0.88, 0.94, 1.0, 0.26)
	stq.material = stmat
	steam.draw_pass_1 = stq
	root.add_child(steam)

	# Drafting Table & Brass Conduits
	_add_box(Vector3(2.5, 0.88, 1.05), Vector3(-4.2, 0.44, -2.0), _mat_wood_warm, root)
	_add_box(Vector3(1.4, 0.04, 0.72), Vector3(-4.2, 0.90, -2.0), _mat_parchment, root)
	_add_box(Vector3(9.6, 0.14, 0.14), Vector3(0.0, 2.45, -4.05), _mat_brass, root)

	_spawn_model("medieval/detail-crate-ropes.glb", Vector3(4.8, 0.0, -2.4), -18.0, Vector3(1.3, 1.3, 1.3), root)
	_spawn_model("village/Prop_Crate.gltf", Vector3(-5.0, 0.0, 1.6), 14.0, Vector3(1.1, 1.1, 1.1), root)

	# Indoor NPC
	_add_indoor_npc("工坊学徒 小铁", Vector3(-3.8, 0.0, 0.4), "res://assets/sprites/npc_mechanic.png", root)

	# Interactables
	_add_lore_spot("蒸汽破障炮设计蓝图", "查看加雷斯的黄铜蓝图", Vector3(0.0, 0.0, -1.1), "【加雷斯的黄铜蓝图 · 第 17 稿】\n\n图纸左半边画着轰开封锁矿岩的便携蒸汽炮，右半边却密密麻麻画满了‘地热自动抽水机’和‘矿道新风鼓风机’。\n页脚写着：『等这场破仗打完，我要把这些炮管全熔了改成矿工的抽水机！——加雷斯』", root)
	_add_lore_spot("工坊学徒 小铁", "与工坊学徒交谈", Vector3(-3.8, 0.0, 1.2), "【工坊学徒 小铁】\n\n“别看加雷斯师傅天天和巴尔多大叔吵架，昨晚大叔的鼓风机坏了，师傅嘴上骂骂咧咧，半夜还是偷偷帮他焊好了黄铜叶片呢！”", root)
	_add_indoor_chest("chest_int_workshop", "黄铜齿轮秘藏箱", Vector3(5.1, 0.0, 1.5), 160, 60, root)

func _build_guild_hall_interior(root: Node3D) -> void:
	# Grand Crimson Carpet Runner
	var runner: MeshInstance3D = MeshInstance3D.new()
	var rpm: PlaneMesh = PlaneMesh.new()
	rpm.size = Vector2(2.8, 6.2)
	rpm.material = _mat_crimson
	runner.mesh = rpm
	runner.position = Vector3(0.0, 0.022, 0.2)
	root.add_child(runner)

	# Central Tactical War Table with Miniature Red Iron Mine Relief Map
	_add_box(Vector3(3.2, 0.86, 1.75), Vector3(0.0, 0.43, -0.4), _mat_wood_dark, root)
	_add_box(Vector3(2.85, 0.05, 1.45), Vector3(0.0, 0.88, -0.4), _mat_parchment, root)
	# Miniature tactical blocks & glowing objectives on war table
	_add_box(Vector3(0.45, 0.24, 0.35), Vector3(-0.6, 1.00, -0.5), _mat_stone, root)
	_add_box(Vector3(0.32, 0.34, 0.32), Vector3(0.55, 1.05, -0.35), _mat_crimson, root)
	_add_box(Vector3(0.24, 0.22, 0.24), Vector3(0.05, 0.99, -0.42), _mat_ember, root)

	# Crimson Free-Alliance Wall Banners flanking the Hearth
	for bx: float in [-2.6, 2.6]:
		_add_box(Vector3(0.95, 2.15, 0.08), Vector3(bx, 1.95, -4.15), _mat_crimson, root)
		_add_box(Vector3(1.12, 0.10, 0.12), Vector3(bx, 3.04, -4.15), _mat_brass, root)

	# Tall Oak Bookshelves & Weapon Racks
	_add_box(Vector3(1.85, 2.35, 0.52), Vector3(-5.2, 1.18, -3.7), _mat_wood_dark, root)
	_add_box(Vector3(1.85, 2.35, 0.52), Vector3(5.2, 1.18, -3.7), _mat_wood_dark, root)
	_add_weapon_rack(Vector3(-5.6, 0.0, 0.4), 90.0, root)

	# Indoor NPC
	_add_indoor_npc("自由盟参谋 凯尔", Vector3(-2.3, 0.0, -0.4), "res://assets/sprites/npc_guard.png", root)

	# Interactables
	_add_lore_spot("自由盟作战沙盘", "查看红铁矿道突入沙盘", Vector3(0.0, 0.0, 0.85), "【红铁自由盟 · 下层矿道作战沙盘】\n\n沙盘用红漆标出了三条矿道竖井：主矿口已被王庭暗铁卫筑起铁闸封死，唯有东侧旧通风井仅由两名弩手看守。\n瓦格纳的批注写着：『若巴尔多与加雷斯修好蒸汽破障炮，便可从东侧通风井直插熔炉底层，切莫与王庭主力在正面消耗。』", root)
	_add_lore_spot("王庭密探通缉档案", "翻阅书架上的密探卷宗", Vector3(-4.6, 0.0, -2.5), "【晨星王庭密探通缉档案】\n\n“近期潜入红铁镇的深蓝斗篷密探隶属王庭‘星枢司’。他们并非为镇压矿工而来，而是奉命回收熔炉深处的一枚‘星穹碎片’。一旦被他们强行引爆熔炉，整座红铁镇都将化为焦土。”", root)
	_add_lore_spot("自由盟参谋 凯尔", "向自由盟参谋询问局势", Vector3(-2.3, 0.0, 0.5), "【自由盟参谋 凯尔】\n\n“瓦格纳统帅虽然说话硬邦邦的，但他每晚都会在沙盘前推演到深夜。如果你们能帮他拿到旅店那封密函，就能彻底摸清王庭禁卫的换防时间。”", root)
	_add_indoor_chest("chest_int_guild", "自由盟军备秘藏箱", Vector3(5.2, 0.0, 1.6), 180, 70, root)

func _build_miner_hall_interior(root: Node3D) -> void:
	# Miner Supply Table + Glowing Star-Iron & Violet Star-Eclipse Ore Crates
	_add_box(Vector3(2.8, 0.84, 1.05), Vector3(-3.4, 0.42, -1.6), _mat_wood_warm, root)
	_add_box(Vector3(0.95, 0.62, 0.78), Vector3(3.6, 0.31, -2.4), _mat_wood_dark, root)
	var ore_mat: StandardMaterial3D = StandardMaterial3D.new()
	ore_mat.albedo_color = Color(0.68, 0.38, 0.96, 1.0)
	ore_mat.emission_enabled = true
	ore_mat.emission = Color(0.58, 0.28, 0.94, 1.0)
	ore_mat.emission_energy_multiplier = 1.8
	_add_box(Vector3(0.42, 0.36, 0.38), Vector3(3.6, 0.76, -2.4), ore_mat, root)

	# Wall Shift Roster Board
	_add_box(Vector3(2.2, 1.35, 0.12), Vector3(-3.6, 1.65, -4.15), _mat_wood_dark, root)
	for fi: int in range(3):
		_add_box(Vector3(0.45, 0.52, 0.04), Vector3(-4.2 + float(fi) * 0.60, 1.68, -4.06), _mat_parchment, root)

	# Dining / Rest Bench & Crates
	_add_dining_table(Vector3(3.2, 0.0, 1.2), root)
	_spawn_model("medieval/barrels.glb", Vector3(-5.6, 0.0, 1.4), 12.0, Vector3(1.25, 1.25, 1.25), root)
	_spawn_model("medieval/detail-crate-ropes.glb", Vector3(5.2, 0.0, -2.2), -20.0, Vector3(1.25, 1.25, 1.25), root)

	# Indoor NPC
	_add_indoor_npc("矿工家属 梅婶", Vector3(-2.4, 0.0, 0.8), "res://assets/sprites/npc_townswoman.png", root)

	# Interactables
	_add_lore_spot("下层矿道排班与失联名册", "查看矿工公会排班名册", Vector3(-3.4, 0.0, -0.7), "【红铁矿工公会 · 三号竖井排班名册】\n\n三日前夜班下井的 14 名矿工中，仅有阿铁等 5 人从应急绳索逃出，其余 9 名弟兄仍被困在通风井下层的避难石室里。\n名单末尾用炭笔圈着一行字：『给他们留足干粮与星莓汤，只要炉火还在烧，大家就一定能活着回来！』", root)
	_add_lore_spot("星蚀矿脉地质勘探样本", "调查发光的紫晶矿石箱", Vector3(3.6, 0.0, -1.5), "【异常星蚀矿石样本】\n\n这块刚从深矿开采出的星铁原石表面缠绕着淡淡紫雾，触手竟有微微的脉动。莱拉低声判断：『这是星蚀能量与地热炉芯产生共鸣的征兆——下层矿道里一定藏着一块正在苏醒的星骸碎片。』", root)
	_add_lore_spot("矿工家属 梅婶", "安慰焦急等待的梅婶", Vector3(-2.4, 0.0, 1.6), "【矿工家属 梅婶】\n\n“年轻的旅人们，听说巴尔多老爹请你们帮忙去救井下的弟兄们？求求你们一定平安把我家老汉带回来……这点星莓干粮你们路上带着！”", root)
	_add_indoor_chest("chest_int_miner", "矿工互助储备箱", Vector3(5.3, 0.0, 1.6), 150, 55, root)

func _add_dining_table(pos: Vector3, parent: Node3D) -> void:
	var t: Node3D = Node3D.new()
	t.position = pos
	parent.add_child(t)
	_add_box(Vector3(1.85, 0.10, 1.05), Vector3(0.0, 0.76, 0.0), _mat_wood_warm, t)
	for lx: float in [-0.78, 0.78]:
		for lz: float in [-0.40, 0.40]:
			_add_box(Vector3(0.10, 0.74, 0.10), Vector3(lx, 0.37, lz), _mat_wood_dark, t)
	# Two stools
	for sx: float in [-0.48, 0.48]:
		_add_box(Vector3(0.38, 0.44, 0.38), Vector3(sx, 0.22, 0.78), _mat_wood_dark, t)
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

func _make_woven_rug_mat() -> StandardMaterial3D:
	var w: int = 48
	var h: int = 24
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for py: int in range(h):
		for px: int in range(w):
			var c: Color = Color(0.44, 0.14, 0.15, 1.0)
			if ((px + py) % 2) == 0:
				c = Color(0.40, 0.12, 0.13, 1.0)
			# Fringe ends left/right
			if px == 0 or px == w - 1:
				c = Color(0.68, 0.62, 0.48, 1.0) if (py % 2 == 0) else Color(0.20, 0.14, 0.12, 0.0)
			# Dark woven outer border & gold inner trim
			elif px <= 2 or px >= w - 3 or py <= 1 or py >= h - 2:
				c = Color(0.24, 0.08, 0.09, 1.0)
			elif px == 4 or px == w - 5 or py == 3 or py == h - 4:
				c = Color(0.72, 0.56, 0.24, 1.0) if ((px + py) % 2 == 0) else Color(0.56, 0.42, 0.18, 1.0)
			elif abs(px - 24) + abs(py - 12) * 2 <= 10:
				c = Color(0.32, 0.09, 0.11, 1.0)
			img.set_pixel(px, py, c)
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.roughness = 0.94
	m.metallic = 0.0
	return m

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
	star_lbl.outline_size = 7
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
	l.font_size = 24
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

func _get_room_display_name(room_id: String) -> String:
	match room_id:
		"tavern":
			return "余烬灯笼旅店 · 室内"
		"smithy":
			return "红铁铁匠铺 · 室内"
		"workshop":
			return "加雷斯蒸汽工坊 · 室内"
		"guild_hall":
			return "自由同盟议事厅 · 室内"
		"miner_hall":
			return "红铁矿工公会 · 室内"
		_:
			return "红铁镇 · 室内"

func _build_hud(room_id: String) -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 14
	add_child(_ui_layer)

	var pill_style: StyleBoxFlat = StyleBoxFlat.new()
	pill_style.bg_color = Color(0.06, 0.055, 0.09, 0.88)
	pill_style.border_color = Color(0.90, 0.72, 0.38, 0.86)
	pill_style.set_border_width_all(1)
	pill_style.set_corner_radius_all(14)
	pill_style.content_margin_left = 16
	pill_style.content_margin_right = 16
	pill_style.content_margin_top = 5
	pill_style.content_margin_bottom = 5

	# Compact Top-Center Room Title Pill (Zero overlap with top-left portraits & top-right buttons!)
	var top_p: PanelContainer = PanelContainer.new()
	top_p.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_p.offset_left = -165
	top_p.offset_right = 165
	top_p.offset_top = 14
	top_p.offset_bottom = 48
	top_p.add_theme_stylebox_override("panel", pill_style)
	_ui_layer.add_child(top_p)
	var title_lbl: Label = _make_lbl("◆  " + _get_room_display_name(room_id), 15, Color(1.0, 0.90, 0.54, 1.0))
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_p.add_child(title_lbl)

	# Compact Bottom-Center Touchable Interaction Prompt
	_prompt_panel = PanelContainer.new()
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.offset_left = -275
	_prompt_panel.offset_right = 275
	_prompt_panel.offset_top = -84
	_prompt_panel.offset_bottom = -34
	_prompt_panel.add_theme_stylebox_override("panel", pill_style)
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_prompt_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_prompt_panel.gui_input.connect(_on_prompt_panel_gui_input)
	_prompt_panel.visible = false
	_ui_layer.add_child(_prompt_panel)
	_prompt_lbl = _make_lbl("", 22, Color(1.0, 0.94, 0.64, 1.0))
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.add_child(_prompt_lbl)

	# Obsidian-Gold Chest Settlement Card (Upper-Center)
	var card_st: StyleBoxFlat = StyleBoxFlat.new()
	card_st.bg_color = Color(0.055, 0.05, 0.085, 0.95)
	card_st.border_color = Color(0.96, 0.80, 0.36, 0.96)
	card_st.set_border_width_all(3)
	card_st.set_corner_radius_all(14)
	card_st.content_margin_left = 26
	card_st.content_margin_right = 26
	card_st.content_margin_top = 16
	card_st.content_margin_bottom = 14

	_chest_card_panel = PanelContainer.new()
	_chest_card_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_chest_card_panel.offset_left = -275
	_chest_card_panel.offset_right = 275
	_chest_card_panel.offset_top = 152
	_chest_card_panel.offset_bottom = 308
	_chest_card_panel.add_theme_stylebox_override("panel", card_st)
	_chest_card_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_chest_card_panel.gui_input.connect(_on_chest_card_gui_input)
	_chest_card_panel.visible = false
	_ui_layer.add_child(_chest_card_panel)

	var cv: VBoxContainer = VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chest_card_panel.add_child(cv)
	_chest_card_title = _make_lbl("★ 发现秘藏宝物", 24, Color(1.0, 0.90, 0.46, 1.0))
	_chest_card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chest_card_reward = _make_lbl("", 21, Color(0.98, 0.95, 0.86, 1.0))
	_chest_card_reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chest_card_lvl = _make_lbl("", 18, Color(0.56, 0.96, 0.68, 1.0))
	_chest_card_lvl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chest_card_lvl.visible = false
	_chest_card_hint = _make_lbl("轻触或按交互键继续", 15, Color(0.76, 0.72, 0.64, 0.88))
	_chest_card_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(_chest_card_title)
	cv.add_child(_chest_card_reward)
	cv.add_child(_chest_card_lvl)
	cv.add_child(_chest_card_hint)

	# Lore Inspection Modal with Touchable Close Button (iPhone friendly!)
	var modal_style: StyleBoxFlat = StyleBoxFlat.new()
	modal_style.bg_color = Color(0.07, 0.06, 0.10, 0.94)
	modal_style.border_color = Color(0.92, 0.74, 0.40, 0.92)
	modal_style.set_border_width_all(2)
	modal_style.set_corner_radius_all(12)
	modal_style.content_margin_left = 24
	modal_style.content_margin_right = 24
	modal_style.content_margin_top = 18
	modal_style.content_margin_bottom = 16

	_lore_panel = PanelContainer.new()
	_lore_panel.set_anchors_preset(Control.PRESET_CENTER)
	_lore_panel.offset_left = -320
	_lore_panel.offset_right = 320
	_lore_panel.offset_top = -155
	_lore_panel.offset_bottom = 155
	_lore_panel.add_theme_stylebox_override("panel", modal_style)
	_lore_panel.visible = false
	_ui_layer.add_child(_lore_panel)

	var lv: VBoxContainer = VBoxContainer.new()
	lv.add_theme_constant_override("separation", 12)
	_lore_panel.add_child(lv)
	_lore_title_lbl = _make_lbl("", 21, Color(1.0, 0.88, 0.50, 1.0))
	_lore_body_lbl = _make_lbl("", 17, Color(0.96, 0.94, 0.88, 0.98))
	_lore_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lore_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var close_btn: Button = Button.new()
	close_btn.text = "合上"
	close_btn.custom_minimum_size = Vector2(110, 36)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	close_btn.add_theme_font_size_override("font_size", 20)
	close_btn.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62, 1.0))
	if font_resource != null:
		close_btn.add_theme_font_override("font", font_resource)
	close_btn.add_theme_stylebox_override("normal", pill_style)
	close_btn.pressed.connect(_close_lore_modal)

	lv.add_child(_lore_title_lbl)
	lv.add_child(_lore_body_lbl)
	lv.add_child(close_btn)

	# Compact Toast Banner
	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_left = -280
	_toast_panel.offset_right = 280
	_toast_panel.offset_top = 52
	_toast_panel.offset_bottom = 82
	_toast_panel.add_theme_stylebox_override("panel", pill_style)
	_toast_panel.visible = false
	_ui_layer.add_child(_toast_panel)
	_toast_lbl = _make_lbl("", 16, Color(1.0, 0.90, 0.46, 1.0))
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_toast_lbl)

func _make_lbl(txt: String, sz: int, col: Color) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", sz)
	if font_resource != null:
		l.add_theme_font_override("font", font_resource)
	return l

func _show_toast(txt: String) -> void:
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_lbl.text = txt
	_toast_panel.visible = true
	_toast_panel.modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.18)
	_toast_tween.tween_interval(2.0)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.28)
	_toast_tween.tween_callback(_toast_panel.hide)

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

func _on_prompt_panel_gui_input(event: InputEvent) -> void:
	if _reading or _opening_chest or _nearest.is_empty():
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_activate_interactable(_nearest)
			_prompt_panel.accept_event()
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			_activate_interactable(_nearest)
			_prompt_panel.accept_event()

func _on_chest_card_gui_input(event: InputEvent) -> void:
	if not _chest_card_can_dismiss:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_closing_reward_card = true
		_chest_card_panel.accept_event()
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		_closing_reward_card = true
		_chest_card_panel.accept_event()

func _open_indoor_chest(item: Dictionary) -> void:
	if _opening_chest or bool(item.get("consumed", false)):
		return
	item["consumed"] = true
	_opening_chest = true
	_closing_reward_card = false
	_chest_card_can_dismiss = false
	_prompt_panel.visible = false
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

	_chest_card_title.text = "★ 开启室内秘藏 · 【" + str(item["title"]) + "】"
	_chest_card_reward.text = "+" + str(g) + " 星币   ·   +" + str(e) + " EXP"
	if not lvs.is_empty():
		_chest_card_lvl.text = "✦ 等级提升：" + ", ".join(lvs)
		_chest_card_lvl.visible = true
	else:
		_chest_card_lvl.visible = false
	_chest_card_panel.visible = true
	_chest_card_panel.modulate.a = 0.0
	var card_in: Tween = create_tween()
	card_in.tween_property(_chest_card_panel, "modulate:a", 1.0, 0.18)

	var elapsed: float = 0.0
	while elapsed < 1.50:
		if elapsed >= 0.45:
			_chest_card_can_dismiss = true
		if _closing_reward_card:
			break
		await get_tree().process_frame
		elapsed += get_process_delta_time()

	var card_out: Tween = create_tween()
	card_out.tween_property(_chest_card_panel, "modulate:a", 0.0, 0.18)
	await card_out.finished
	_chest_card_panel.visible = false
	_chest_card_can_dismiss = false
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
