extends Node3D
class_name FrostlakeNpcController

# Manages Act II Chapter 2 Frostlake Ferry Village (Mobile-first clean HUD, zero overlap with MobileTouchOverlay):
# - NPCs: Luna the Frostlake Ranger, Old Ferryman Torin, Master Smith Baldo
# - 2 Snowbound Exploration Chests
# - Interactive East Ferry Pier departure point -> launches Frostlake Ice-Field Battle (touch-friendly, no F6 required!)

@export var hero_path: NodePath
@export var camera_rig_path: NodePath
@export var story_manager_path: NodePath
@export var font_resource: Font

var _hero: Hd2dHeroController
var _camera_rig: Hd2dCameraRig
var _story_mgr: StoryDialogueManager
var _sfx: SfxManager
var _volume_shader: Shader
var _shadow_shader: Shader

var _npcs: Array[Dictionary] = []
var _chests: Array[Dictionary] = []
var _nearest_npc: Dictionary = {}
var _nearest_chest: Dictionary = {}
var _near_departure: bool = false
var _departure_pos: Vector3 = Vector3(11.5, 0.0, -7.8)
var _talking: bool = false
var _time: float = 0.0

var _ui_layer: CanvasLayer
var _prompt_panel: PanelContainer
var _prompt_lbl: Label
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_tween: Tween

func _ready() -> void:
	_hero = get_node_or_null(hero_path) as Hd2dHeroController
	_camera_rig = get_node_or_null(camera_rig_path) as Hd2dCameraRig
	_story_mgr = get_node_or_null(story_manager_path) as StoryDialogueManager
	_sfx = SfxManager.new()
	add_child(_sfx)

	if font_resource == null and ResourceLoader.exists("res://assets/fonts/classical_serif.tres"):
		font_resource = load("res://assets/fonts/classical_serif.tres") as Font
	_volume_shader = load("res://shaders/hd2d_sprite_volume.gdshader") as Shader
	_shadow_shader = load("res://shaders/hd2d_contact_shadow.gdshader") as Shader

	if _camera_rig != null:
		_camera_rig.set_mode(Hd2dCameraRig.Mode.EXPLORE)

	GameState.current_scene = "res://scenes/world/act2_frostlake_village.tscn"
	if GameState.quests.has("mq_frostlake") and str(GameState.quests["mq_frostlake"]["status"]) == "available":
		GameState.quests["mq_frostlake"]["status"] = "active"
	GameState.save_game()

	_spawn_npcs()
	_spawn_chests()
	_spawn_pier_departure_marker()
	var cp: AstralCheckpointNode = AstralCheckpointNode.new()
	cp.setup(_hero, "霜冻之湖·星辉石碑", Vector3(-6.2, 0.0, 1.8))
	add_child(cp)
	_build_hud()
	call_deferred("_play_arrival_if_needed")

func _spawn_npcs() -> void:
	_add_npc("luna", "苍风游侠 露娜", Vector3(4.5, 0.0, -1.8), "res://assets/sprites/hero_luna.png", Color(0.55, 0.92, 1.0), "res://data/story/act2_luna.json", true)
	_add_npc("torin", "老渡夫 托林", Vector3(10.8, 0.0, -4.4), "res://assets/sprites/npc_gareth.png", Color(0.75, 0.85, 1.0), "res://data/story/act2_torin.json", false)
	_add_npc("baldo_camp", "老铁匠 巴尔多", Vector3(-3.8, 0.0, 0.6), "res://assets/sprites/hero_baldo.png", Color(1.0, 0.72, 0.36), "res://data/story/act1_baldo.json", false)

func _add_npc(id: String, uname: String, pos: Vector3, sprite_path: String, rim_tint: Color, story_file: String, is_main: bool) -> void:
	var root: Node3D = Node3D.new()
	root.name = "Npc_" + id
	root.position = pos
	add_child(root)

	var sh: MeshInstance3D = MeshInstance3D.new()
	var sh_m: PlaneMesh = PlaneMesh.new()
	sh_m.size = Vector2(1.0, 0.70)
	var sh_mat: ShaderMaterial = ShaderMaterial.new()
	sh_mat.shader = _shadow_shader
	sh_m.material = sh_mat
	sh.mesh = sh_m
	sh.position = Vector3(0.0, 0.025, 0.0)
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sh)

	var sp: Sprite3D = Sprite3D.new()
	sp.position = Vector3(0.0, 0.72, 0.0)
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.shaded = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if ResourceLoader.exists(sprite_path):
		var tex: Texture2D = load(sprite_path) as Texture2D
		sp.texture = tex
		sp.pixel_size = 1.48 / float(maxi(tex.get_height(), 64))
		if _volume_shader != null:
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = _volume_shader
			mat.set_shader_parameter("sprite_tex", tex)
			mat.set_shader_parameter("frame_count", 1.0)
			mat.set_shader_parameter("rim_color", Vector3(rim_tint.r, rim_tint.g, rim_tint.b))
			mat.set_shader_parameter("rim_strength", 0.36)
			sp.material_override = mat
	root.add_child(sp)

	var tag: Label3D = Label3D.new()
	tag.text = uname
	tag.font_size = 28
	tag.outline_size = 8
	tag.outline_modulate = Color(0.04, 0.05, 0.10, 1.0)
	tag.modulate = Color(0.84, 0.96, 1.0, 0.98)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = Vector3(0.0, 1.66, 0.0)
	root.add_child(tag)

	var badge: Label3D = Label3D.new()
	badge.text = "！" if (is_main and not bool(GameState.flags.get("act2_frostlake_cleared", false))) else ""
	badge.font_size = 56
	badge.outline_size = 10
	badge.outline_modulate = Color(0.04, 0.05, 0.10, 1.0)
	badge.modulate = Color(0.54, 0.94, 1.0, 1.0)
	badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	badge.position = Vector3(0.0, 2.08, 0.0)
	root.add_child(badge)

	_npcs.append({
		"id": id,
		"name": uname,
		"node": root,
		"sprite": sp,
		"badge": badge,
		"story_file": story_file,
		"phase": randf() * 6.0,
	})

func _spawn_chests() -> void:
	_add_chest("chest_frost_pier", "冰湖渡口补给箱", Vector3(11.6, 0.0, -6.4), 180, 70)
	_add_chest("chest_frost_pine", "雪松林遗迹箱", Vector3(-13.8, 0.0, 2.4), 220, 90)

func _add_chest(cid: String, cname: String, pos: Vector3, reward_g: int, reward_e: int) -> void:
	var root: Node3D = Node3D.new()
	root.name = "Chest_" + cid
	root.position = pos
	add_child(root)

	var box: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.76, 0.56, 0.54)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.72, 0.92, 1.0)
	mat.metallic = 0.5
	mat.roughness = 0.35
	mat.emission_enabled = true
	mat.emission = Color(0.45, 0.88, 1.0, 1.0)
	mat.emission_energy_multiplier = 0.65
	bm.material = mat
	box.mesh = bm
	box.position = Vector3(0.0, 0.28, 0.0)
	root.add_child(box)

	var lbl: Label3D = Label3D.new()
	lbl.text = "★ " + cname
	lbl.font_size = 24
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.04, 0.05, 0.10, 1.0)
	lbl.modulate = Color(0.68, 0.96, 1.0, 0.95)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, 1.05, 0.0)
	root.add_child(lbl)

	var opened: bool = bool(GameState.flags.get(cid, false))
	if opened:
		root.visible = false
	_chests.append({"id": cid, "name": cname, "node": root, "gold": reward_g, "exp": reward_e, "opened": opened})

func _spawn_pier_departure_marker() -> void:
	var root: Node3D = Node3D.new()
	root.name = "FrostlakeDepartureMarker"
	root.position = _departure_pos
	add_child(root)

	var ring: MeshInstance3D = MeshInstance3D.new()
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = 0.56
	tm.outer_radius = 0.70
	ring.mesh = tm
	ring.scale = Vector3(1.0, 0.22, 1.0)
	ring.position = Vector3(0.0, 0.08, 0.0)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.48, 0.94, 1.0, 0.86)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ring.material_override = mat
	root.add_child(ring)

	var lbl: Label3D = Label3D.new()
	lbl.text = "⚔ 踏上冰封湖面 · 前往寒渊古塔"
	lbl.font_size = 26
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.04, 0.05, 0.10, 1.0)
	lbl.modulate = Color(0.64, 0.96, 1.0, 0.98)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, 1.45, 0.0)
	root.add_child(lbl)

func _build_hud() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 12
	add_child(_ui_layer)

	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.07, 0.13, 0.90)
	style.border_color = Color(0.52, 0.86, 1.0, 0.88)
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 8
	style.content_margin_bottom = 8

	# Clean Mobile Bottom-Center Prompt (top corners belong exclusively to MobileTouchOverlay)
	_prompt_panel = PanelContainer.new()
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.offset_left = -290
	_prompt_panel.offset_right = 290
	_prompt_panel.offset_top = -92
	_prompt_panel.offset_bottom = -36
	_prompt_panel.add_theme_stylebox_override("panel", style)
	_prompt_panel.visible = false
	_ui_layer.add_child(_prompt_panel)

	_prompt_lbl = _make_label("", 22, Color(0.84, 0.98, 1.0, 1.0))
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_panel.add_child(_prompt_lbl)

	# Clean Mobile Top-Center Toast Banner
	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_left = -350
	_toast_panel.offset_right = 350
	_toast_panel.offset_top = 24
	_toast_panel.offset_bottom = 80
	_toast_panel.add_theme_stylebox_override("panel", style)
	_toast_panel.visible = false
	_ui_layer.add_child(_toast_panel)
	_toast_lbl = _make_label("", 23, Color(0.76, 0.96, 1.0, 1.0))
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_toast_lbl)

func _make_label(txt: String, sz: int, col: Color) -> Label:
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
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.20)
	_toast_tween.tween_interval(2.4)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.30)
	_toast_tween.tween_callback(_toast_panel.hide)

func _play_arrival_if_needed() -> void:
	if _hero != null:
		_hero.input_enabled = false
	if not bool(GameState.flags.get("luna_met", false)) and _story_mgr != null and FileAccess.file_exists("res://data/story/act2_arrival.json"):
		_talking = true
		_story_mgr.start_story("res://data/story/act2_arrival.json")
		await _story_mgr.sequence_finished
		_talking = false
	if _hero != null:
		_hero.input_enabled = true
	_show_toast("❖  第二幕 · 霜冻之湖渡口（极光雪原）")

func _process(delta: float) -> void:
	_time += delta
	for npc: Dictionary in _npcs:
		var sp: Sprite3D = npc["sprite"] as Sprite3D
		if sp != null:
			sp.position.y = 0.72 + sin(_time * 2.6 + float(npc["phase"])) * 0.018
		var badge: Label3D = npc["badge"] as Label3D
		if badge != null and badge.text != "":
			badge.position.y = 2.08 + sin(_time * 4.5 + float(npc["phase"])) * 0.09

	if _talking or _hero == null or not _hero.input_enabled:
		_prompt_panel.visible = false
		return

	_nearest_chest = {}
	for ch: Dictionary in _chests:
		if bool(ch["opened"]):
			continue
		if _hero.global_position.distance_to((ch["node"] as Node3D).global_position) < 2.2:
			_nearest_chest = ch
			break
	if not _nearest_chest.is_empty():
		_nearest_npc = {}
		_near_departure = false
		_prompt_panel.visible = true
		_prompt_lbl.text = "互动开启【" + str(_nearest_chest["name"]) + "】"
		return

	_near_departure = _hero.global_position.distance_to(_departure_pos) < 2.4
	if _near_departure:
		_nearest_npc = {}
		_prompt_panel.visible = true
		_prompt_lbl.text = "互动出发：踏上冰封湖面迎战星蚀冰灵"
		return

	_nearest_npc = {}
	var best_d: float = 2.6
	for npc: Dictionary in _npcs:
		var d: float = _hero.global_position.distance_to((npc["node"] as Node3D).global_position)
		if d < best_d:
			best_d = d
			_nearest_npc = npc
	if not _nearest_npc.is_empty():
		_prompt_panel.visible = true
		_prompt_lbl.text = "与 " + str(_nearest_npc["name"]) + " 对话"
	else:
		_prompt_panel.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if _talking:
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_F1:
				get_tree().change_scene_to_file("res://scenes/world/m0_border_bridge.tscn")
				return
			elif ke.physical_keycode == KEY_F2:
				get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_town.tscn")
				return
			elif ke.physical_keycode == KEY_F3:
				get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_mine.tscn")
				return
			elif ke.physical_keycode == KEY_F4:
				get_tree().change_scene_to_file("res://scenes/world/act1_furnace_boss.tscn")
				return
			elif ke.physical_keycode == KEY_F6:
				get_tree().change_scene_to_file("res://scenes/world/act2_frostlake_battle.tscn")
				return
			elif ke.physical_keycode == KEY_F7:
				get_tree().change_scene_to_file("res://scenes/world/act_wilderness_frontier.tscn")
				return
			if ke.physical_keycode == KEY_F or ke.physical_keycode == KEY_SPACE:
				if not _nearest_chest.is_empty():
					_open_chest(_nearest_chest)
				elif _near_departure:
					_sfx.play_ui_confirm()
					get_tree().change_scene_to_file("res://scenes/world/act2_frostlake_battle.tscn")
				elif not _nearest_npc.is_empty():
					_talk_to_npc(_nearest_npc)

func _open_chest(ch: Dictionary) -> void:
	ch["opened"] = true
	(ch["node"] as Node3D).visible = false
	GameState.flags[str(ch["id"])] = true
	var lvs: Array[String] = GameState.grant_battle_rewards(int(ch["exp"]), int(ch["gold"]), false, false)
	var lv_s: String = (" · 升级：" + ", ".join(lvs)) if not lvs.is_empty() else ""
	_sfx.play_victory()
	_show_toast("★ 开启【" + str(ch["name"]) + "】！+" + str(ch["gold"]) + " 星币 · +" + str(ch["exp"]) + " EXP" + lv_s)

func _talk_to_npc(npc: Dictionary) -> void:
	_talking = true
	_prompt_panel.visible = false
	_sfx.play_ui_confirm()
	if _hero != null:
		_hero.input_enabled = false

	var sf: String = str(npc["story_file"])
	if _story_mgr != null and sf != "" and FileAccess.file_exists(sf):
		_story_mgr.start_story(sf)
		await _story_mgr.sequence_finished

	if str(npc["id"]) == "luna":
		GameState.flags["luna_met"] = true
		GameState.save_game()
		_show_toast("★ 主线推进：前往东侧木栈道尽头，随露娜踏上冰封湖面！")

	_talking = false
	if _hero != null:
		_hero.input_enabled = true
