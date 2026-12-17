extends Node3D
class_name WildernessBattleManager

const SwordVfx := preload("res://scripts/SwordVfx.gd")
const Spells := preload("res://scripts/SpellCombat.gd")
var _pressed_at := Vector2.ZERO
var _spell_view := preload("res://scripts/SpellPreview.gd").new()
const Paths := preload("res://scripts/SwordPaths.gd")
const Focus := preload("res://scripts/CombatFocus.gd")

## Shared scheduler for roaming encounters and the two-phase Valhara trial.
const HITSTOP_SECONDS: float = 0.065
const ULT_HITSTOP_SECONDS: float = 0.095
const Art := preload("res://scripts/ExpeditionArt.gd")

enum BattleState { INACTIVE, PLAYER_COMMAND, PLAYER_MOVE, PLAYER_TARGET, ANIMATING, ENEMY_TURN, VICTORY, DEFEAT }

@export var camera_rig_path: NodePath
@export var story_manager_path: NodePath
@export var font_resource: Font

var state: BattleState = BattleState.INACTIVE
var _camera_rig: Hd2dCameraRig
var _story_mgr: StoryDialogueManager
var _sfx: SfxManager
var _vfx: Hd2dCombatVfx
var _popup: CombatPopup

var _is_dragon_boss: bool = false
var _dragon_buff_turns: int = 0
var _units: Array[Dictionary] = []
var _turn_idx: int = 0
var _prior_time_scale: float = 1.0
var _holding_impact: bool = false
var _round_num: int = 1
var _active_unit: Dictionary = {}
var _active_skill_mode: String = "attack"
var _has_moved: bool = false
var _indicator_time: float = 0.0

var _grid_root: Node3D
var _unit_root: Node3D
var _tile_meshes: Array = []
var _hover_cursor: MeshInstance3D
var _reachable_cells: Array[Vector2i] = []
var _targetable_cells: Array[Vector2i] = []
var _hovered_cell: Vector2i = Vector2i(-1, -1)

var _active_indicator: Node3D
var _active_ring: MeshInstance3D
var _active_ring_mat: StandardMaterial3D
var _active_pointer: MeshInstance3D
var _active_pointer_mat: StandardMaterial3D

var _tile_shader: Shader
var _mat_tile_base: ShaderMaterial
var _mat_tile_move: ShaderMaterial
var _mat_tile_attack: ShaderMaterial
var _mat_tile_heal: ShaderMaterial
var _mat_cursor: ShaderMaterial
var _volume_shader: Shader
var _shadow_shader: Shader

# UI Nodes
var _ui_layer: CanvasLayer
var _hud_root: Control
var _dock := preload("res://scripts/RiftBattleHud.gd").new()
const Sentinel:=preload("res://scripts/RiftSentinel.gd")
const Sanctuary:=preload("res://scripts/RiftArenaBuilder.gd")
const Breath:=preload("res://scripts/ValharaBreath.gd")
var _breath:Breath
var _trial := preload("res://scripts/RiftTrial.gd").new()
var _pact_spent := false
var _start_cell := Vector2i.ZERO
var _keyboard_cell := Vector2i(-1,-1)

var _btn_move: Button
var _btn_attack: Button
var _btn_skill: Button
var _btn_dragon: Button
var _btn_wait: Button

var _banner_panel: PanelContainer
var _banner_lbl: Label
var _banner_tween: Tween

var _ult_overlay: Control
var _ult_backdrop: ColorRect
var _ult_band: PanelContainer
var _ult_portrait: TextureRect
var _ult_title_lbl: Label
var _ult_quote_lbl: Label

var _portraits: Dictionary = {}
var _icons: Dictionary = {}

func _ready() -> void:
	_is_dragon_boss = (GameState.wilderness_encounter_mode == "dragon_boss")
	_camera_rig = get_node_or_null(camera_rig_path) as Hd2dCameraRig
	_story_mgr = get_node_or_null(story_manager_path) as StoryDialogueManager
	_sfx = SfxManager.new()
	add_child(_sfx)
	_vfx = Hd2dCombatVfx.new()
	add_child(_vfx)
	add_child(_spell_view)
	_popup = CombatPopup.new()
	add_child(_popup)

	if font_resource == null and ResourceLoader.exists("res://assets/fonts/classical_serif.tres"):
		font_resource = load("res://assets/fonts/classical_serif.tres") as Font
	_volume_shader = load("res://shaders/hd2d_sprite_volume.gdshader") as Shader
	_shadow_shader = load("res://shaders/hd2d_contact_shadow.gdshader") as Shader

	for id: String in ["ash", "lyra", "mia", "baldo", "luna", "dragon"]:
		var p: String = "res://assets/portraits/portrait_" + id + ".png"
		if ResourceLoader.exists(p):
			_portraits[id] = load(p) as Texture2D
	if ResourceLoader.exists("res://assets/sprites/enemy_raider.png"):
		_portraits["enemy"] = load("res://assets/sprites/enemy_raider.png") as Texture2D

	var icon_map: Dictionary = {
		"lyra": "res://assets/icons/skill_lyra_bolt.webp",
		"mia": "res://assets/icons/skill_lyra_heal.webp",
		"baldo": "res://assets/icons/skill_bram_knock.webp",
		"luna": "res://assets/icons/skill_kael_shot.webp",
		"attack": "res://assets/icons/warden_emberblade.webp",
		"move": "res://assets/icons/skill_silas_step.webp",
		"wait": "res://assets/icons/status_shield.webp",
		"skill": "res://assets/icons/skill_ash_slash.webp",
		"dragon": "res://assets/icons/spell_chain_lightning.webp",
	}
	for k: String in icon_map.keys():
		if ResourceLoader.exists(str(icon_map[k])):
			_icons[k] = load(str(icon_map[k])) as Texture2D

	_init_grid_materials()
	add_child(_trial)
	_grid_root = Node3D.new()
	add_child(_grid_root)
	_unit_root = Node3D.new()
	add_child(_unit_root)

	_build_3d_grid()
	_build_active_indicator()
	_build_ui()

	call_deferred("_start_wilderness_battle")

func _init_grid_materials() -> void:
	_tile_shader = load("res://shaders/hd2d_tactics_tile.gdshader") as Shader
	_mat_tile_base = _make_tile_mat(Color(0.90, 0.94, 1.0, 0.03), Color(0.76, 0.90, 1.0, 0.22), 0.035, 0.0)
	_mat_tile_move = _make_tile_mat(Color(0.24, 0.74, 0.98, 0.30), Color(0.54, 0.90, 1.0, 0.90), 0.055, 2.8)
	_mat_tile_attack = _make_tile_mat(Color(0.96, 0.28, 0.28, 0.32), Color(1.0, 0.52, 0.42, 0.92), 0.055, 3.4)
	_mat_tile_heal = _make_tile_mat(Color(0.28, 0.90, 0.54, 0.30), Color(0.56, 1.0, 0.74, 0.92), 0.055, 2.8)
	_mat_cursor = _make_tile_mat(Color(1.0, 0.86, 0.40, 0.36), Color(1.0, 0.94, 0.62, 0.98), 0.075, 4.5)

func _make_tile_mat(fill_col: Color, border_col: Color, b_width: float, p_speed: float) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = _tile_shader
	m.set_shader_parameter("fill_color", fill_col)
	m.set_shader_parameter("border_color", border_col)
	m.set_shader_parameter("border_width", b_width)
	m.set_shader_parameter("pulse_speed", p_speed)
	return m

func _build_3d_grid() -> void:
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2(RedIronMineBuilder.CELL_SIZE - 0.12, RedIronMineBuilder.CELL_SIZE - 0.12)
	for x: int in range(RedIronMineBuilder.GRID_W):
		var col_arr: Array = []
		for z: int in range(RedIronMineBuilder.GRID_H):
			var c: Vector2i = Vector2i(x, z)
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = quad
			mi.material_override = _mat_tile_base
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = RedIronMineBuilder.grid_to_world(c) + Vector3(0.0, 0.04, 0.0)
			_grid_root.add_child(mi)
			col_arr.append(mi)
		_tile_meshes.append(col_arr)

	var cursor_mesh: PlaneMesh = PlaneMesh.new()
	cursor_mesh.size = Vector2(RedIronMineBuilder.CELL_SIZE - 0.05, RedIronMineBuilder.CELL_SIZE - 0.05)
	_hover_cursor = MeshInstance3D.new()
	_hover_cursor.mesh = cursor_mesh
	_hover_cursor.material_override = _mat_cursor
	_hover_cursor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hover_cursor.visible = false
	_grid_root.add_child(_hover_cursor)

func _build_active_indicator() -> void:
	_active_indicator = Node3D.new()
	_active_indicator.visible = false
	add_child(_active_indicator)

	_active_ring = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.52
	torus.outer_radius = 0.64
	_active_ring.mesh = torus
	_active_ring.scale = Vector3(1.0, 0.25, 1.0)
	_active_ring.position = Vector3(0.0, 0.08, 0.0)
	_active_ring_mat = StandardMaterial3D.new()
	_active_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_active_ring_mat.albedo_color = Color(0.60, 0.94, 1.0, 0.96)
	_active_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_active_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_active_ring.material_override = _active_ring_mat
	_active_indicator.add_child(_active_ring)

	_active_pointer = MeshInstance3D.new()
	var cone: CylinderMesh = CylinderMesh.new()
	cone.top_radius = 0.20
	cone.bottom_radius = 0.0
	cone.height = 0.34
	cone.radial_segments = 4
	_active_pointer.mesh = cone
	_active_pointer.position = Vector3(0.0, 2.2, 0.0)
	_active_pointer_mat = StandardMaterial3D.new()
	_active_pointer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_active_pointer_mat.albedo_color = Color(0.70, 0.96, 1.0, 0.96)
	_active_pointer.material_override = _active_pointer_mat
	_active_indicator.add_child(_active_pointer)

func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 15
	add_child(_ui_layer)

	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.visible = false
	_ui_layer.add_child(_hud_root)

	_hud_root.add_child(_dock)
	_dock.setup(_icons,[_on_cmd_move,_on_cmd_attack,_on_cmd_skill,_on_cmd_wait,_on_cmd_dragon_pact])
	_dock.retreat.pressed.connect(_confirm_retreat)
	_btn_move = _dock.commands[0]
	_btn_attack = _dock.commands[1]
	_btn_skill = _dock.commands[2]
	_btn_wait = _dock.commands[3]
	_btn_dragon = _dock.commands[4]

	# Banner
	_banner_panel = PanelContainer.new()
	_banner_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.14, 0.94), Color(0.64, 0.92, 1.0, 0.90)))
	_banner_panel.visible = false
	_hud_root.add_child(_banner_panel)
	_banner_lbl = _make_label("", 28, Color(0.84, 0.96, 1.0, 1.0))
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_panel.add_child(_banner_lbl)

	# Dragon Pact Cut-In Overlay
	_ult_overlay = Control.new()
	_ult_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ult_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_ult_overlay.visible = false
	_ui_layer.add_child(_ult_overlay)
	_ult_backdrop = ColorRect.new()
	_ult_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ult_backdrop.color = Color(0.02, 0.04, 0.10, 0.78)
	_ult_overlay.add_child(_ult_backdrop)
	_ult_band = PanelContainer.new()
	_ult_band.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	_ult_band.anchor_top = 0.5
	_ult_band.anchor_bottom = 0.5
	_ult_band.offset_top = -132
	_ult_band.offset_bottom = 132
	var bs: StyleBoxFlat = StyleBoxFlat.new()
	bs.bg_color = Color(0.05, 0.09, 0.18, 0.96)
	bs.border_color = Color(0.56, 0.94, 1.0, 0.98)
	bs.border_width_top = 3
	bs.border_width_bottom = 3
	bs.content_margin_left = 72
	bs.content_margin_right = 72
	_ult_band.add_theme_stylebox_override("panel", bs)
	_ult_overlay.add_child(_ult_band)
	var uh: HBoxContainer = HBoxContainer.new()
	uh.alignment = BoxContainer.ALIGNMENT_CENTER
	uh.add_theme_constant_override("separation", 40)
	_ult_band.add_child(uh)
	_ult_portrait = TextureRect.new()
	_ult_portrait.custom_minimum_size = Vector2(240, 240)
	_ult_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ult_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	uh.add_child(_ult_portrait)
	var uv: VBoxContainer = VBoxContainer.new()
	uv.alignment = BoxContainer.ALIGNMENT_CENTER
	uv.add_theme_constant_override("separation", 10)
	uh.add_child(uv)
	uv.add_child(_make_label("古 龙 共 鸣    ·    DRAGON PACT", 23, Color(0.68, 0.96, 1.0, 0.98)))
	_ult_title_lbl = _make_label("星穹古龙  ·  瓦尔哈拉降临", 44, Color(1.0, 0.90, 0.50, 1.0))
	_ult_quote_lbl = _make_label("苍穹龙息覆盖敌阵，龙威护佑全队", 24, Color(0.94, 0.98, 1.0, 0.96))
	uv.add_child(_ult_title_lbl)
	uv.add_child(_ult_quote_lbl)

func _make_panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

func _make_label(txt: String, sz: int, col: Color) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", sz)
	if font_resource != null:
		l.add_theme_font_override("font", font_resource)
	return l

func _start_wilderness_battle() -> void:
	if _camera_rig != null:
		_camera_rig.set_mode(Hd2dCameraRig.Mode.TACTICS)
	var bgm: Node = get_node_or_null("/root/BgmManager")
	if bgm != null and bgm.has_method("play_track"):
		bgm.call("play_track", "dragon_boss" if _is_dragon_boss else "battle")

	# Spawn recruited heroes (Ash, Lyra, Mia + Baldo/Luna if recruited)
	_spawn_unit("ash", "艾什", "碎星剑士", "player", "hero_ash", Vector2i(8, 2), GameState.get_hero_max_hp("ash"), 3, 4, 1, GameState.get_hero_atk("ash"), "碎星斩", 1, GameState.get_hero_atk("ash") + 10, true, false)
	_spawn_unit("lyra", "莱拉", "元素术师", "player", "hero_lyra", Vector2i(9, 1), GameState.get_hero_max_hp("lyra"), 3, 3, 3, GameState.get_hero_atk("lyra"), "苍雷术", 4, GameState.get_hero_atk("lyra") + 15, false, false)
	_spawn_unit("mia", "米娅", "星光咏者", "player", "hero_mia", Vector2i(9, 4), GameState.get_hero_max_hp("mia"), 3, 3, 2, GameState.get_hero_atk("mia"), "星光愈合", 3, 38, false, true)
	if bool(GameState.party.get("baldo", {}).get("recruited", false)):
		_spawn_unit("baldo", "巴尔多", "重装锻造盾卫", "player", "hero_baldo", Vector2i(7, 3), GameState.get_hero_max_hp("baldo"), 3, 3, 1, GameState.get_hero_atk("baldo"), "裂地重锤", 1, GameState.get_hero_atk("baldo") + 9, true, false)
	if bool(GameState.party.get("luna", {}).get("recruited", false)):
		_spawn_unit("luna", "露娜", "苍风游侠", "player", "hero_luna", Vector2i(9, 2), GameState.get_hero_max_hp("luna"), 3, 4, 4, GameState.get_hero_atk("luna"), "贯霜长箭", 4, GameState.get_hero_atk("luna") + 13, false, false)

	if _is_dragon_boss:
		# Colossal Elder Astral Dragon Boss (320 HP, 4.5m tall!) + 2 Dragon Sentinels
		_spawn_unit("valhara", "瓦尔哈拉", "星穹古龙", "enemy", "dragon_astral_valhara", Vector2i(1, 2), 320, 0, 0, 9, 24, "苍穹星息", 4, 30, false, false, true)
		_spawn_unit("drake_1", "晶卫·赤鬃", "近卫晶犬", "enemy", "rift_hound", Vector2i(3, 1), 62, 0, 3, 1, 15, "晶爪斩", 1, 19, false, false)
		_spawn_unit("drake_2", "晶卫·霜翎", "远袭星鸮", "enemy", "rift_owl", Vector2i(3, 4), 62, 0, 3, 2, 15, "星晶箭", 2, 19, false, false)
		_refresh_boss_bar()
		if _story_mgr != null and not GameState.flags.get("rift_intro_seen",false):
			_portrait_shot(false)
			_story_mgr.dialogue_fx_requested.connect(_intro_cut)
			_story_mgr.start_story("res://data/story/wilderness_dragon_intro.json")
			await _story_mgr.sequence_finished
			_story_mgr.dialogue_fx_requested.disconnect(_intro_cut)
			GameState.flags["rift_intro_seen"] = true
			_leave_portrait()
	else:
		# Varied Wilderness Material Farming Pack (3 distinct enemy archetypes)
		var pool: Array = [
			["mob_1", "荒原星蚀游骑", "enemy_raider", Vector2i(2, 1), 52, 14],
			["mob_2", "裂谷霜晶灵", "enemy_frost_wraith", Vector2i(3, 3), 50, 15],
			["mob_3", "荒原熔岩巨傀", "enemy_golem", Vector2i(1, 2), 72, 18],
		]
		for item: Array in pool:
			_spawn_unit(str(item[0]), str(item[1]), "野外魔物", "enemy", str(item[2]), item[3] as Vector2i, int(item[4]), 0, 3, 1, int(item[5]), "荒原猛击", 1, int(item[5]) + 4, false, false)

	_hud_root.visible = true
	_sfx.play_ui_confirm()
	_show_banner("星龙试炼  ·  瓦尔哈拉" if _is_dragon_boss else "裂谷遭遇   ·   击败巡游魔物", 1.4)
	await get_tree().create_timer(1.45).timeout
	_start_next_turn()

func _spawn_unit(id: String, uname: String, role: String, team: String, asset_stem: String, cell: Vector2i, hp: int, sp: int, move_r: int, atk_r: int, atk_dmg: int, sk_name: String, sk_r: int, sk_pow: int, knock: bool, is_heal: bool, is_dragon: bool = false) -> void:
	var root: Node3D = Node3D.new()
	root.name = id
	_unit_root.add_child(root)
	root.global_position = RedIronMineBuilder.grid_to_world(cell)

	var is_golem: bool = (asset_stem == "enemy_golem")
	var sh: MeshInstance3D = MeshInstance3D.new()
	var sh_m: PlaneMesh = PlaneMesh.new()
	sh_m.size = Vector2(3.4, 2.2) if is_dragon else (Vector2(1.38, 0.92) if is_golem else Vector2(1.05, 0.72))
	var sh_mat: ShaderMaterial = ShaderMaterial.new()
	sh_mat.shader = _shadow_shader
	sh_m.material = sh_mat
	sh.mesh = sh_m
	sh.position = Vector3(0.0, 0.025, 0.0)
	root.add_child(sh)

	var sentinel: Sentinel
	var dragon_3d: AstralDragon3D = null
	var animator: TacticsSpriteAnimator = null
	if is_dragon:
		dragon_3d = AstralDragon3D.new()
		dragon_3d.name = "Dragon3D"
		dragon_3d.dragon_scale = .69
		dragon_3d.facing = 1.22
		dragon_3d.folded = true
		dragon_3d.hover_height = 2.45
		root.add_child(dragon_3d)
	elif asset_stem in ["rift_owl","rift_hound"]:
		sentinel=Sentinel.new()
		sentinel.attach(root,asset_stem=="rift_owl")
		_portraits[id]=load("res://assets/portraits/portrait_"+asset_stem+".png")
	else:
		var sp_node: Sprite3D = Sprite3D.new()
		sp_node.name = "Sprite3D"
		var unit_h: float = 1.80 if is_golem else 1.50
		sp_node.position = Vector3(0.0, unit_h * 0.50, 0.0)
		sp_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		sp_node.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp_node.shaded = true
		sp_node.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp_node.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		var tex_path: String = "res://assets/sprites/" + asset_stem + ".png"
		var tex: Texture2D = load(tex_path) as Texture2D if ResourceLoader.exists(tex_path) else null
		if tex != null:
			sp_node.texture = tex
			sp_node.pixel_size = unit_h / float(maxi(tex.get_height(), 64))
			if _volume_shader != null:
				var mat: ShaderMaterial = ShaderMaterial.new()
				mat.shader = _volume_shader
				mat.set_shader_parameter("sprite_tex", tex)
				mat.set_shader_parameter("frame_count", 1.0)
				sp_node.material_override = mat
		root.add_child(sp_node)
		var facing: Vector3 = Vector3.LEFT if team == "player" else Vector3.RIGHT
		animator = TacticsSpriteAnimator.new(sp_node, asset_stem, facing)

	var hp_tier: String = "dragon" if is_dragon else ("elite" if is_golem else "normal")
	var hp_bar: Hd2dOverheadHpBar = _attach_hp_bar(root, team == "player", hp_tier, sp)
	if is_dragon: hp_bar.hide()
	if sentinel: hp_bar.position.y=1.95 if sentinel.bird else 1.73
	var face := _portraits.get("dragon" if is_dragon else id) as Texture2D
	if not face:
		face = (root.get_node("Sprite3D") as Sprite3D).texture
	_units.append({
		"face": face,
		"id": id,
		"name": uname,
		"role": role,
		"team": team,
		"is_dragon": is_dragon,
		"dragon_3d": dragon_3d,
		"sentinel": sentinel,
		"node": root,
		"hp_bar": hp_bar,
		"animator": animator,
		"cell": cell,
		"hp": hp,
		"max_hp": hp,
		"sp": sp,
		"max_sp": 4,
		"move": move_r,
		"atk_range": atk_r,
		"atk_dmg": atk_dmg,
		"base_atk": atk_dmg,
		"skill_name": sk_name,
		"skill_range": sk_r,
		"skill_pow": sk_pow,
		"knockback": knock,
		"is_heal": is_heal,
		"alive": true,
	})
	Paths.prepare(_units.back())
	preload("res://scripts/SkillPaths.gd").prepare(_units.back())
	Focus.prepare(_units.back())

var _portrait_motion:Tween
var _folded_ui:Array[Node]=[]

func _fold_tactics() -> void:
	_camera_rig.add_to_group("battle_camera_locked")
	for u in _units:
		if u.hp_bar.visible:
			u.hp_bar.hide()
			_folded_ui.append(u.hp_bar)
	for item:Node in [_dock,_active_indicator,_grid_root,_trial]:
		if item.visible:
			item.hide()
			_folded_ui.append(item)

func _restore_tactics() -> void:
	_camera_rig.remove_from_group("battle_camera_locked")
	for item in _folded_ui:
		item.show()
	_folded_ui.clear()

func _phase_reveal() -> void:
	state=BattleState.ANIMATING
	_set_commands_enabled(false)
	_refresh_boss_bar()
	_fold_tactics()
	_sfx.play_dragon_call()
	var center:Vector3=_get_dragon_unit().node.global_position+Vector3.UP*2.24
	_camera_rig.focus_cinematic_action(center,54.,10.,.38,34.,2.4)
	await get_tree().create_timer(1.18).timeout
	_camera_rig.clear_action_focus()
	await get_tree().create_timer(.38).timeout
	_restore_tactics()

func _portrait_shot(oath:bool) -> void:
	var boss:=_get_dragon_unit()
	var p:Vector3=boss.node.global_position
	var eye:=p+(Vector3(5.82,2.63,4.49) if oath else Vector3(2.34,2.49,6.12))
	var look:=p+Vector3(.47,1.91 if oath else 2.28,0.)
	_fold_tactics()
	var start:=_camera_rig.camera.global_position
	var before:=_camera_rig._current_look
	if not oath:
		var aspect := get_viewport().get_visible_rect().size.aspect()
		var framing := clampf(2.13/aspect,1.,1.21)
		start=eye+Vector3(-.91,-.46,2.18)
		before=look-Vector3.UP*.19
		# Pull both ends of the dolly back on 16:9 so the nearer wing can
		# open across the sky rather than running under the dialogue portrait.
		start = before+(start-before)*framing
		eye = look+(eye-look)*framing
		boss.dragon_3d.play_roar(1.08)
	_camera_rig.start_cinematic_override(start,before)
	_portrait_motion=create_tween()
	_portrait_motion.tween_method(func(t:float):
		_camera_rig.set_cinematic_pose(start.lerp(eye,t),before.lerp(look,t))
	,0.,1.,.99 if oath else 3.74).set_trans(Tween.TRANS_SINE)

func _intro_cut(fx:String,_speaker:String) -> void:
	if fx not in ["bells","heart","guardians"]: return
	_portrait_motion.kill()
	var arena:=get_node("../WildArena") as Sanctuary
	if fx=="bells":
		# The two calls on the bridge are a memory. They never change the pending turn.
		var aspect:=get_viewport().get_visible_rect().size.aspect()
		var reach:=maxf(14.1,24.9/maxf(.7,aspect))
		var eye:=Vector3(-3.71,-1.03,5.04+reach)
		var target:=Vector3(-.37,-1.94,5.09)
		_camera_rig.start_cinematic_override(eye,target)
		_portrait_motion=create_tween()
		_portrait_motion.tween_method(func(t:float) -> void:
			_camera_rig.set_cinematic_pose(eye+Vector3(3.52,1.48,1.62)*t,target+Vector3(.45,0,0)*t)
		,0.,1.,3.75).set_trans(Tween.TRANS_SINE)
		arena.set_resonance(-1,1,false)
		_sfx.play_sanctuary_bell(0)
		_portrait_motion.parallel().tween_callback(func() -> void:
			arena.set_resonance(-1,2,false)
			_sfx.play_sanctuary_bell(1)
		).set_delay(.51)
	elif fx=="guardians":
		var center:=RedIronMineBuilder.grid_to_world(Vector2i(3,2))+Vector3(.0,.58,.72)
		var eye:=center+Vector3(6.44,2.71,1.18)
		_camera_rig.start_cinematic_override(eye,center)
		_portrait_motion=create_tween()
		_portrait_motion.tween_method(func(t:float) -> void:
			_camera_rig.set_cinematic_pose(eye+Vector3(.53,.67,-2.22)*t,center-Vector3.UP*.16*t)
		,0.,1.,5.3).set_trans(Tween.TRANS_SINE)
	else:
		var p:Vector3=_get_dragon_unit().node.global_position
		var eye:=p+Vector3(6.4,2.32,3.8)
		var target:=p+Vector3(.51,1.71,0.)
		_camera_rig.start_cinematic_override(eye,target)
		_portrait_motion=create_tween()
		_portrait_motion.tween_method(func(t:float) -> void:
			_camera_rig.set_cinematic_pose(eye+Vector3(1.5,1.66,1.17)*t,target+Vector3(1.2,-.44,.42)*t)
		,0.,1.,6.2).set_trans(Tween.TRANS_SINE)

func _leave_portrait() -> void:
	_portrait_motion.kill()
	_camera_rig.end_cinematic_override(true)
	_restore_tactics()

func _get_dragon_unit() -> Dictionary:
	for u: Dictionary in _units:
		if bool(u.get("is_dragon", false)):
			return u
	return {}

func _refresh_boss_bar() -> void:
	if _is_dragon_boss:
		var sanctuary := get_node("../WildArena") as Sanctuary
		sanctuary.set_resonance(_round_num,_trial.knocks,_trial.phase==2)
	for u in _units:
		if u.sentinel:
			u.sentinel.link(_trial.links.has(u.id))
			var reduced:bool=u.get("severed_round",-1)==_round_num
			u.atk_dmg=u.base_atk-(6 if reduced else 0)
	_dock.boss = _get_dragon_unit()
	_dock.phase = _trial.phase
	_dock.knocks = _trial.knocks
	_dock.chimes_ready=not _trial.chimes.is_empty()
	_dock.danger = ""
	_dock.shield = ""
	if not _trial.links.is_empty():
		_dock.shield="减伤 %d%%   ·   击中连线晶卫可断线并加一响"%(_trial.links.size()*_trial.LINK_PERCENT)
	elif _trial.sealed and _trial.responding:
		_dock.shield="双岛合印   ·   首轮晶卫护盾失效"
	if _trial.broken:
		_dock.danger = "三响齐鸣   ·   龙息中断"
		_dock.instruction = "古龙本轮无法行动"
	elif _trial.responding:
		var pattern := "十字星落" if _trial.phase==2 else "横列龙息"
		if _round_num==1:
			match GameState.flags.get("rift_skiff",""):
				"veil":pattern="龙息  ·  白羽遮风"
				"chime":pattern="龙息  ·  铜铃回响"
		_dock.danger = "%s  ·  %d 伤害"%[pattern,_trial.strike]
		_refresh_danger()
	_dock.queue_redraw()

func _refresh_danger() -> void:
	if not _trial.responding:return
	var at_risk := 0
	for unit in _units:
		if unit.team=="player" and unit.alive and unit.cell in _trial.cells:at_risk+=1
	if at_risk==0:
		_dock.instruction = "全队已避开   ·   保持在红格外"
	else:
		_dock.instruction = "%d 人在红格   ·   再 %d 响破息"%[at_risk,3-_trial.knocks]
	_dock.queue_redraw()

func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	for unit: Dictionary in _units:
		var animator: TacticsSpriteAnimator = unit["animator"]
		if animator != null and bool(unit["alive"]):
			animator.update(delta, camera)

	_indicator_time += delta
	if _active_indicator.visible and not _active_unit.is_empty():
		var active_node: Node3D = _active_unit.get("node", null) as Node3D
		if active_node != null and is_instance_valid(active_node) and bool(_active_unit.get("alive", false)):
			_active_indicator.global_position = active_node.global_position
			_active_ring.rotation.y = _indicator_time * 2.2
			_active_pointer.position.y = (4.6 if bool(_active_unit.get("is_dragon", false)) else 2.15) + sin(_indicator_time * 5.5) * 0.14

	if state == BattleState.PLAYER_COMMAND or state == BattleState.PLAYER_MOVE or state == BattleState.PLAYER_TARGET:
		if not _is_in_bounds(_keyboard_cell): _update_mouse_hover_3d(_pressed_at if _touch_idx>=0 else Vector2.INF)

func _unhandled_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.physical_keycode == KEY_F7:
			get_tree().change_scene_to_file("res://scenes/world/act_wilderness_frontier.tscn")
			return
	if state not in [BattleState.PLAYER_COMMAND,BattleState.PLAYER_MOVE,BattleState.PLAYER_TARGET]:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode if event.physical_keycode!=0 else event.keycode
		if key in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
			var dirs := {KEY_UP:Vector2i.UP,KEY_DOWN:Vector2i.DOWN,KEY_LEFT:Vector2i.LEFT,KEY_RIGHT:Vector2i.RIGHT}
			if not _is_in_bounds(_keyboard_cell): _keyboard_cell=_active_unit.cell
			var dest: Vector2i = _keyboard_cell+dirs[key]
			if _is_in_bounds(dest): _keyboard_cell=dest
			_hover_cursor.visible=true
			_hover_cursor.position=RedIronMineBuilder.grid_to_world(_keyboard_cell)+Vector3.UP*.10
			_update_forecast_card(_keyboard_cell)
			get_viewport().set_input_as_handled()
		elif key in [KEY_ENTER,KEY_KP_ENTER] and _is_in_bounds(_keyboard_cell):
			_on_cell_clicked(_keyboard_cell)
			get_viewport().set_input_as_handled()
		elif key>=KEY_1 and key<=KEY_5:
			var b := _dock.commands[key-KEY_1]
			if b.visible and not b.disabled: b.pressed.emit()
			get_viewport().set_input_as_handled()
		elif key==KEY_ESCAPE:
			_cancel_command()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		_keyboard_cell=Vector2i(-1,-1)
	elif event is InputEventMouseButton and event.pressed:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if event.button_index==MOUSE_BUTTON_LEFT:
			_pick_cell(event.position)
		elif event.button_index==MOUSE_BUTTON_RIGHT:
			_cancel_command()
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_pressed_at = st.position
			_touch_idx = st.index
			_update_mouse_hover_3d(st.position)
		elif st.index == _touch_idx:
			_touch_idx = -1
			if MobileTouchOverlay.is_grid_tap(st):
				_pick_cell(st.position)

func _pick_cell(point: Vector2) -> void:
	_keyboard_cell=Vector2i(-1,-1)
	_update_mouse_hover_3d(point)
	if _is_in_bounds(_hovered_cell): _on_cell_clicked(_hovered_cell)

func _cancel_command() -> void:
	if state==BattleState.PLAYER_TARGET or state==BattleState.PLAYER_MOVE:
		state=BattleState.PLAYER_COMMAND
		_clear_tile_highlights()
		_set_commands_enabled(true)
	elif _has_moved:
		_on_cmd_move()

var _touch_idx := -1

func _body_at(cam: Camera3D, point: Vector2) -> Vector2i:
	var best := Vector2i(-1,-1)
	var score := 1.
	var touch_boost: float = 1.45 if MobileTouchOverlay.mobile_active else 1.0
	var min_r: float = 52.0 if MobileTouchOverlay.mobile_active else 17.0
	for u in _units:
		if not u.alive: continue
		if state==BattleState.PLAYER_TARGET:
			if u.cell not in _targetable_cells: continue
			if (u.team=="player")!=(_active_skill_mode=="skill" and _active_unit.is_heal): continue
		var p: Vector3 = u.node.global_position
		if cam.is_position_behind(p): continue
		var lift := 1.7 if u.is_dragon else (.96 if u.id=="drake_2" else .71)
		var mid := cam.unproject_position(p+Vector3.UP*lift)
		var radius := maxf(min_r,mid.distance_to(cam.unproject_position(p))*1.2*touch_boost)
		var d := ((point-mid)/Vector2(radius*(1.22 if u.is_dragon else .85),radius)).length()
		if d<score:
			score=d
			best=u.cell
	return best

func _snap_mobile_cell(cam: Camera3D, point: Vector2, best_cell: Vector2i) -> Vector2i:
	if not MobileTouchOverlay.mobile_active:
		return best_cell
	var candidates: Array[Vector2i] = []
	var limit := 76.
	if state == BattleState.PLAYER_MOVE:
		# A tall foreground tile may intercept the ray through the exact
		# projected centre of a lower tile. Let deliberate centre taps win.
		if best_cell in _reachable_cells:limit=23.
		candidates = _reachable_cells
	elif state == BattleState.PLAYER_TARGET:
		var want_ally: bool = (_active_skill_mode == "skill" and bool(_active_unit.get("is_heal", false)))
		if best_cell in _targetable_cells and not _get_unit_at(best_cell).is_empty() and ((_get_unit_at(best_cell).team == "player") == want_ally):
			return best_cell
		for u in _units:
			if u.alive and u.cell in _targetable_cells and ((u.team == "player") == want_ally):
				candidates.append(u.cell)
		if candidates.is_empty():
			candidates = _targetable_cells
	else:
		return best_cell
	var best := best_cell
	var best_d := limit
	for c: Vector2i in candidates:
		var wp := RedIronMineBuilder.grid_to_world(c) + Vector3.UP * 0.14
		if cam.is_position_behind(wp):
			continue
		var d := point.distance_to(cam.unproject_position(wp))
		if d < best_d:
			best_d = d
			best = c
	return best

func _is_in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.x < RedIronMineBuilder.GRID_W and c.y >= 0 and c.y < RedIronMineBuilder.GRID_H

func _update_mouse_hover_3d(mpos := Vector2.INF) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	if mpos==Vector2.INF:
		mpos = get_viewport().get_mouse_position()
		if get_viewport().gui_get_hovered_control()!=null:
			_clear_hp_bar_previews()
			_hover_cursor.hide()
			_dock.preview("")
			return
	var ray_orig: Vector3 = cam.project_ray_origin(mpos)
	var ray_dir: Vector3 = cam.project_ray_normal(mpos)
	if absf(ray_dir.y) < 0.001:
		return
	var best_cell: Vector2i = Vector2i(-1, -1)
	var best_t: float = 99999.0
	var half: float = RedIronMineBuilder.CELL_SIZE * 0.5
	for elev: int in [2, 1, 0]:
		var plane_y: float = RedIronMineBuilder.elevation_to_y(elev) + 0.04
		var t: float = (plane_y - ray_orig.y) / ray_dir.y
		if t <= 0.0 or t >= best_t:
			continue
		var hit: Vector3 = ray_orig + ray_dir * t
		var gx: int = int(round((hit.x - RedIronMineBuilder.ORIGIN_X) / RedIronMineBuilder.CELL_SIZE))
		var gz: int = int(round((hit.z - RedIronMineBuilder.ORIGIN_Z) / RedIronMineBuilder.CELL_SIZE))
		var c: Vector2i = Vector2i(gx, gz)
		if _is_in_bounds(c) and RedIronMineBuilder.get_cell_elevation(c) == elev:
			var center: Vector3 = RedIronMineBuilder.grid_to_world(c)
			if absf(hit.x - center.x) <= half and absf(hit.z - center.z) <= half:
				best_t = t
				best_cell = c
	if state==BattleState.PLAYER_TARGET or best_cell not in _reachable_cells:
		var body := _body_at(cam,mpos)
		if _is_in_bounds(body): best_cell=body
	best_cell = _snap_mobile_cell(cam, mpos, best_cell)
	if _is_in_bounds(best_cell):
		_hovered_cell = best_cell
		_hover_cursor.visible = true
		_hover_cursor.position = RedIronMineBuilder.grid_to_world(best_cell) + Vector3(0.0, 0.06, 0.0)
		_update_forecast_card(best_cell)
	else:
		_hovered_cell = Vector2i(-1, -1)
		_hover_cursor.visible = false
		_dock.preview("")
		_clear_hp_bar_previews()

func _compute_damage(attacker: Dictionary, base_pow: int, target: Dictionary={}) -> int:
	var dmg: float = float(base_pow)
	if str(attacker["team"]) == "player" and _dragon_buff_turns > 0:
		dmg *= 1.35
	if _is_dragon_boss and _trial.voice=="flare" and attacker.team=="player":
		dmg+=4
	var amount := Focus.direct(attacker, target, roundi(dmg))
	return _trial.absorb(amount) if target.get("is_dragon",false) else amount

func _compute_reachable_bfs(start: Vector2i, move_range: int, parents: Dictionary={}) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var visited: Dictionary = {start: 0}
	var queue: Array[Vector2i] = [start]
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		var dist: int = int(visited[cur])
		if dist >= move_range:
			continue
		var cur_h: int = RedIronMineBuilder.get_cell_elevation(cur)
		for d: Vector2i in dirs:
			var nxt: Vector2i = cur + d
			if not _is_in_bounds(nxt) or visited.has(nxt):
				continue
			if absi(RedIronMineBuilder.get_cell_elevation(nxt) - cur_h) > 1:
				continue
			if not _get_unit_at(nxt).is_empty():
				continue
			parents[nxt]=cur
			visited[nxt] = dist + 1
			queue.append(nxt)
			result.append(nxt)
	return result

func _get_unit_at(cell: Vector2i) -> Dictionary:
	for u: Dictionary in _units:
		if bool(u["alive"]) and u["cell"] == cell:
			return u
	return {}

# The folio is optional. Show it only on the first party action, and base
# the advice on legal destinations after movement or undo.
func _refresh_folio() -> void:
	_dock.folio = ""
	if not _is_dragon_boss or _round_num!=1 or _turn_idx!=1 or not _trial.responding:
		return
	if not GameState.flags.get("rift_bell_note_found",false) and not GameState.depths_state.get("rift_secret_note_found",false):
		return
	var reachable := _dock.can_chime
	if not _has_moved:
		for c in _trial.chimes:
			if c in _reachable_cells: reachable = true
	if reachable:
		var step := "点鸣星" if _dock.can_chime else "去金星格"
		_dock.folio = "残页 · %s，还差%d响" % [step,3-_trial.knocks]
	else:
		_dock.folio = "残页 · 击龙加响，避开红格"
	_dock.queue_redraw()

func _start_next_turn() -> void:
	if _check_battle_end():
		return
	var new_round := _active_unit.is_empty()
	while true:
		if _turn_idx>=_units.size():
			_turn_idx=0
			_round_num+=1
			new_round=true
			_dragon_buff_turns=maxi(0,_dragon_buff_turns-1)
		if _units[_turn_idx].alive: break
		_turn_idx+=1
	if new_round and _is_dragon_boss:
		var old_phase:=_trial.phase
		_trial.plan(_get_dragon_unit(),_units,_round_num)
		if old_phase==1 and _trial.phase==2:
			await _phase_reveal()
		_sfx.play_rail_signal()
	_active_unit = _units[_turn_idx]
	_turn_idx+=1
	_start_cell=_active_unit.cell
	_has_moved = false
	_active_unit["sp"] = mini(int(_active_unit["max_sp"]), int(_active_unit["sp"]) + 1)

	var is_hero: bool = (str(_active_unit["team"]) == "player")
	_refresh_turn_bar()
	_refresh_unit_card()
	_refresh_boss_bar()
	_dock.bonus = ""
	if _dragon_buff_turns>0:
		_dock.bonus="龙威   ·   攻击 +35%%   ·   剩余 %d 轮"%_dragon_buff_turns
	elif _is_dragon_boss:
		_dock.bonus="守灯   ·   每轮预先回应一响" if _trial.voice=="lantern" else ("举火   ·   攻击伤害 +4" if _trial.voice=="flare" else "")
	_clear_tile_highlights()

	var active_node: Node3D = _active_unit.get("node", null) as Node3D
	if active_node != null:
		_active_indicator.visible = true
		_active_indicator.global_position = active_node.global_position
		if _camera_rig != null:
			_camera_rig.set_tactics_focus(active_node.global_position)

	_sfx.play_turn_chime()
	if is_hero:
		state = BattleState.PLAYER_MOVE
		_set_commands_enabled(true)
		_reachable_cells = _compute_reachable_bfs(_active_unit["cell"], int(_active_unit["move"]))
		_refresh_folio()
		for c: Vector2i in _reachable_cells:
			_set_tile_mat(c, _mat_tile_move)
	else:
		state = BattleState.ENEMY_TURN
		_set_commands_enabled(false)
		_run_enemy_ai()

func _refresh_turn_bar() -> void:
	_dock.order.clear()
	_dock.order.append(_active_unit)
	for i in _units.size():
		var u := _units[(_turn_idx+i)%_units.size()]
		if u.alive and u.id!=_active_unit.id: _dock.order.append(u)
	_dock.round_number=_round_num
	_dock.refresh_order()

func _refresh_unit_card() -> void:
	_sync_overhead_bars_state()
	_dock.actor=_active_unit
	_dock.power=_compute_damage(_active_unit,_active_unit.atk_dmg)
	_dock.queue_redraw()

func _set_commands_enabled(enabled: bool) -> void:
	var sp_val: int = int(_active_unit.get("sp", 0))
	var is_hero: bool = (str(_active_unit.get("team", "")) == "player")
	var pact_unlocked: bool = bool(GameState.flags.get("dragon_pact_unlocked", false))
	if enabled:_refresh_danger()
	_dock.moved=_has_moved
	_dock.can_chime=enabled and is_hero and _active_unit.cell in _trial.chimes
	_dock.folio = ""
	if enabled and is_hero and state == BattleState.PLAYER_COMMAND: _refresh_folio()
	_btn_move.disabled = not enabled
	_btn_dragon.visible = pact_unlocked and not _pact_spent
	_btn_attack.disabled = not enabled
	_btn_skill.disabled = (not enabled) or sp_val < 2
	_btn_dragon.disabled = (not enabled) or (not is_hero) or (not pact_unlocked) or sp_val < 2
	_btn_wait.disabled = not enabled
	_dock.update_commands(enabled,_active_skill_mode if state==BattleState.PLAYER_TARGET else ("move" if state==BattleState.PLAYER_MOVE else ""))

func _on_cmd_move() -> void:
	if state!=BattleState.PLAYER_COMMAND and state!=BattleState.PLAYER_TARGET: return
	if _has_moved:
		_active_unit.cell=_start_cell
		_active_unit.node.global_position=RedIronMineBuilder.grid_to_world(_start_cell)
		_has_moved=false
	_sfx.play_ui_move()
	state = BattleState.PLAYER_MOVE
	_set_commands_enabled(true)
	_reachable_cells = _compute_reachable_bfs(_active_unit["cell"], int(_active_unit["move"]))
	_refresh_folio()
	_clear_tile_highlights()
	for c: Vector2i in _reachable_cells:
		_set_tile_mat(c, _mat_tile_move)

func _on_cmd_attack() -> void:
	_sfx.play_ui_move()
	_enter_target_mode("attack", int(_active_unit["atk_range"]), false)

func _on_cmd_skill() -> void:
	if int(_active_unit["sp"]) < 2:
		return
	_sfx.play_ui_move()
	_enter_target_mode("skill", int(_active_unit["skill_range"]), bool(_active_unit["is_heal"]))

func _on_cmd_dragon_pact() -> void:
	if _pact_spent or int(_active_unit["sp"]) < 2 or not bool(GameState.flags.get("dragon_pact_unlocked", false)):
		return
	state = BattleState.ANIMATING
	_clear_tile_highlights()
	_dock.preview("")
	_set_commands_enabled(false)
	_pact_spent = true
	await _execute_dragon_pact(_active_unit)
	_start_next_turn()

func _on_cmd_wait() -> void:
	if state not in [BattleState.PLAYER_COMMAND,BattleState.PLAYER_MOVE,BattleState.PLAYER_TARGET]:return
	_clear_tile_highlights()
	_dock.preview("")
	if _is_dragon_boss and _trial.resonate(_active_unit.cell,_get_dragon_unit()):
		state=BattleState.ANIMATING
		_set_commands_enabled(false)
		_refresh_boss_bar()
		var p:Vector3=_active_unit.node.global_position
		_spawn_floating_text(p+Vector3.UP*1.9,"鸣星  +1 响",Color("ffe494"))
		_sound_answer(true)
		await get_tree().create_timer(.48).timeout
	else:_sfx.play_ui_move()
	_start_next_turn()

func _sound_answer(chime := false) -> void:
	if chime or _trial.broken:
		var response := preload("res://scripts/RiftResponse.gd").new()
		add_child(response)
		response.play(_active_unit.node.global_position,_get_dragon_unit().node.global_position+Vector3.UP*1.84,chime,_trial.broken)
	_sfx.play_sanctuary_bell(clampi(_trial.knocks-1,0,2))
	if _trial.broken:
		_sfx.play_crystal_shatter()
		var at: Vector3 = _get_dragon_unit().node.global_position + Vector3.UP*2.04
		if chime:
			# Let the trail reach the boss before drawing the second caption.
			# The knock itself stays immediate, as does the danger overlay.
			var callout := create_tween()
			callout.tween_interval(.32)
			callout.tween_callback(_spawn_floating_text.bind(at,"三响  ·  破息",Color("8cfff3")))
		else:
			_spawn_floating_text(at,"三响  ·  破息",Color("8cfff3"))

func _execute_dragon_pact(caster: Dictionary) -> void:
	caster["sp"] = maxi(0, int(caster["sp"]) - 2)
	_refresh_unit_card()

	var beacon: String=GameState.flags.get("rift_beacon","")
	if beacon in ["flare","lantern"]:
		var flare:=beacon=="flare"
		_ult_title_lbl.text="龙契  ·  余烬航标" if flare else "龙契  ·  归航灯芯"
		_ult_title_lbl.add_theme_color_override("font_color",Color("ffbd73") if flare else Color("89f4dc"))
		_ult_quote_lbl.text=GameState.pact_description()
	_camera_rig.add_to_group("battle_camera_locked")
	_dock.hide()
	# 1. Play Astral Dragon Cut-In
	_ult_portrait.texture = _portraits.get("dragon", null) as Texture2D
	_ult_overlay.visible = true
	_ult_backdrop.color.a = 0.0
	_ult_band.modulate.a = 0.0
	_sfx.play_ultimate_cutin()
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(_ult_backdrop, "color:a", 0.78, 0.20)
	tw.tween_property(_ult_band, "modulate:a", 1.0, 0.20)
	await tw.finished
	await get_tree().create_timer(0.70).timeout
	var tw2: Tween = create_tween().set_parallel(true)
	tw2.tween_property(_ult_backdrop, "color:a", 0.0, 0.20)
	tw2.tween_property(_ult_band, "modulate:a", 0.0, 0.20)
	await tw2.finished
	_ult_overlay.visible = false

	# 2. Giant Dragon Physically Descends in 3D, blasts all enemies & buffs all allies!
	var enemy_pos: Array[Vector3] = []
	var ally_pos: Array[Vector3] = []
	var foes: Array[Dictionary] = []
	for u: Dictionary in _units:
		if bool(u["alive"]):
			var p: Vector3 = (u["node"] as Node3D).global_position
			if str(u["team"]) == "enemy":
				enemy_pos.append(p)
				foes.append(u)
			else:
				ally_pos.append(p)
	var center: Vector3 = RedIronMineBuilder.grid_to_world(Vector2i(4, 2))
	var breath_dmg := GameState.pact_damage()
	var heal := GameState.pact_heal()
	_vfx.play_dragon_summon(center,enemy_pos,ally_pos,func(index:int) -> void:
		if index==0:
			_sfx.play_thunder()
			if _camera_rig and not GameState.low_flash: _camera_rig.shake(.18,.21)
		_apply_damage(foes[index],_trial.absorb(breath_dmg) if foes[index].is_dragon else breath_dmg,true)
	,beacon)
	await get_tree().create_timer(.46).timeout
	# Grant 2-Turn Dragon-Aegis Buff (+35% ATK) + Heal + 1 SP to all living allies!
	_dragon_buff_turns = 2
	for u: Dictionary in _units:
		if bool(u["alive"]) and str(u["team"]) == "player":
			var gained:=mini(int(u.max_hp)-int(u.hp),heal)
			u.hp+=gained
			u["sp"] = mini(int(u["max_sp"]), int(u["sp"]) + 1)
			_update_hp_bar(u)
			if gained>0:
				_popup.spawn_semantic(u.node.global_position+Vector3.UP*1.35,"+%d"%gained,CombatPopup.Kind.HEAL)
	_show_banner("全队龙威   ·   攻击 +35%   ·   持续两轮",.58,true)

	await get_tree().create_timer(.1*foes.size()).timeout
	await _do_hitstop(ULT_HITSTOP_SECONDS)
	await get_tree().create_timer(0.75).timeout
	_camera_rig.remove_from_group("battle_camera_locked")
	_dock.show()

func _enter_target_mode(mode_name: String, rng: int, is_heal: bool) -> void:
	if state==BattleState.PLAYER_TARGET and _active_skill_mode==mode_name:
		_cancel_command()
		return
	state = BattleState.PLAYER_TARGET
	_active_skill_mode = mode_name
	_set_commands_enabled(true)
	_targetable_cells.clear()
	_clear_tile_highlights()
	var origin: Vector2i = _active_unit["cell"]
	for x: int in range(RedIronMineBuilder.GRID_W):
		for z: int in range(RedIronMineBuilder.GRID_H):
			var c: Vector2i = Vector2i(x, z)
			var dist: int = absi(x - origin.x) + absi(z - origin.y)
			if (dist>0 or is_heal) and dist <= rng:
				_targetable_cells.append(c)
				_set_tile_mat(c, _mat_tile_heal if is_heal else _mat_tile_attack)

func _set_tile_mat(c: Vector2i, mat: Material) -> void:
	if _is_in_bounds(c):
		var mi: MeshInstance3D = _tile_meshes[c.x][c.y] as MeshInstance3D
		mi.material_override = mat

func _clear_tile_highlights() -> void:
	_spell_view.clear()
	_touch_idx = -1
	_keyboard_cell=Vector2i(-1,-1)
	for x: int in range(RedIronMineBuilder.GRID_W):
		for z: int in range(RedIronMineBuilder.GRID_H):
			_set_tile_mat(Vector2i(x, z), _mat_tile_base)
	_hover_cursor.visible = false
	_dock.preview("")
	_clear_hp_bar_previews()

func _update_forecast_card(cell: Vector2i) -> void:
	_clear_hp_bar_previews()
	var target := _get_unit_at(cell)
	if target.is_empty():
		if cell in _trial.chimes:
			_dock.preview("金星格   ·   在此鸣星，加一响并结束行动")
			return
		_dock.preview("龙息落点   ·   预计受伤 %d"%_trial.strike if cell in _trial.cells else "")
		return
	var detail := "生命 %d / %d"%[target.hp,target.max_hp]
	if state==BattleState.PLAYER_TARGET and cell in _targetable_cells:
		var skill := _active_skill_mode=="skill"
		if skill and _active_unit.is_heal and target.team=="player":
			detail="恢复 +%d"%mini(target.max_hp-target.hp,Spells.power(_active_unit,target))
		elif target.team=="enemy" and not (skill and _active_unit.is_heal):
			var dmg := _compute_damage(_active_unit,Spells.power(_active_unit,target) if skill else _active_unit.atk_dmg,target)
			var after := maxi(0,target.hp-dmg)
			detail="%d → %d   %s−%d"%[target.hp,after,"暴击 " if Focus.ready(_active_unit) else "",dmg]
			if after == 0: detail+="   可击杀"
			elif skill and bool(_active_unit.get("knockback", false)) and not target.get("is_dragon", false): detail+="   击退"
			if skill and not Paths.forecast(_active_unit).is_empty(): detail += "  "+Paths.forecast(_active_unit)
			if _trial.links.has(target.id): detail+="   断线·攻−6"
			target.hp_bar.set_preview_hp(after,target.max_hp)
		var plan: Array[Dictionary] = []
		if skill and _active_unit.has("spell"):
			plan = Spells.plan(_active_unit,target,_units,_trial)
			_spell_view.aim(_active_unit,plan)
			detail += "   "+Spells.summary(_active_unit,plan)
		if target.team=="enemy" and _trial.responding:
			var echo: bool = skill and _active_unit.get("spell","") in Spells.ECHO
			var hits: Array[Dictionary] = []
			if echo: hits = plan
			var gain := _trial.forecast_knocks(target,hits)
			if gain>0:
				detail += "   三响破息" if _trial.knocks+gain==3 else "   回响 +%d"%gain
	_dock.preview("%s   ·   %s"%[target.name,detail])

func _on_cell_clicked(cell: Vector2i) -> void:
	if state in [BattleState.PLAYER_MOVE,BattleState.PLAYER_COMMAND]:
		var foe := _get_unit_at(cell)
		if not foe.is_empty() and foe.team=="enemy":
			var d:Vector2i=cell-_active_unit.cell
			if absi(d.x)+absi(d.y)<=_active_unit.atk_range:
				_on_cmd_attack()
				_update_forecast_card(cell)
			return
	if state == BattleState.PLAYER_MOVE and cell in _reachable_cells:
		state = BattleState.ANIMATING
		_set_commands_enabled(false)
		_sfx.play_ui_confirm()
		_clear_tile_highlights()
		await _move_unit_smooth(_active_unit, cell)
		_has_moved = true
		state = BattleState.PLAYER_COMMAND
		_set_commands_enabled(true)
	elif state == BattleState.PLAYER_TARGET and cell in _targetable_cells:
		var target: Dictionary = _get_unit_at(cell)
		if target.is_empty():
			return
		var is_heal: bool = (_active_skill_mode == "skill" and bool(_active_unit["is_heal"]))
		if is_heal and str(target["team"]) != "player":
			return
		if not is_heal and str(target["team"]) == "player":
			return
		state = BattleState.ANIMATING
		_clear_tile_highlights()
		_dock.preview("")
		_set_commands_enabled(false)
		await _execute_action(_active_unit, target, _active_skill_mode == "skill")
		_start_next_turn()

func _path_to(u: Dictionary, dest: Vector2i) -> Array[Vector2i]:
	var parents := {}
	var path: Array[Vector2i]=[]
	_compute_reachable_bfs(u.cell,u.move,parents)
	if not parents.has(dest): return path
	while dest!=u.cell:
		path.push_front(dest)
		dest=parents[dest]
	return path

func _move_unit_smooth(u: Dictionary, dest: Vector2i) -> void:
	var path := _path_to(u,dest)
	if path.is_empty(): return
	var node: Node3D = u.node
	var animator: TacticsSpriteAnimator = u.animator
	var tw := create_tween()
	var prev := node.global_position
	for cell in path:
		var point := RedIronMineBuilder.grid_to_world(cell)
		if animator: tw.tween_callback(animator.play_walk.bind(point-prev))
		if u.sentinel: tw.tween_callback(u.sentinel.face.bind(point-prev))
		tw.tween_property(node,"global_position",point,.12 if path.size()>1 else .21)
		prev=point
	u.cell=dest
	await tw.finished
	if animator: animator.play_idle()
	if u.sentinel: u.sentinel.rest()

func _execute_action(attacker: Dictionary, target: Dictionary, use_skill: bool) -> void:
	var spell_targets: Array[Dictionary] = []
	if use_skill and attacker.has("spell"):
		spell_targets = Spells.plan(attacker,target,_units,_trial)
	var actor: Node3D = attacker["node"]
	var victim: Node3D = target["node"]
	var origin: Vector3 = actor.global_position
	var direction: Vector3 = origin.direction_to(victim.global_position)
	var flat_dir: Vector3 = Vector3(direction.x, 0.0, direction.z).normalized()
	var uid: String = str(attacker["id"])
	var is_caster: bool = uid in ["lyra", "mia"]
	var is_ranged: bool = is_caster or uid == "luna" or (attacker.sentinel != null and attacker.sentinel.bird)
	var animator: TacticsSpriteAnimator = attacker["animator"]
	if use_skill and str(attacker["team"]) == "player":
		attacker["sp"] = maxi(0, int(attacker["sp"]) - 2)
		_refresh_unit_card()
	if attacker.sentinel: attacker.sentinel.strike(direction)
	if animator != null:
		animator.play_action_auto(direction, is_caster, TacticsSpriteAnimator.ACTION_FPS, use_skill)
	# Keep exact 0.24s windup budget (preserves sentinel_verify 50fps windows) while adding tactile lunge/charge motion
	if not spell_targets.is_empty():
		Spells.Vfx.prime(_vfx,attacker.spell,origin,spell_targets,0.24)
	if is_caster:
		var aura_col := Color(0.48, 1.0, 0.74) if (use_skill and bool(attacker["is_heal"])) else (Color(0.46, 0.88, 1.0) if uid == "lyra" else Color(1.0, 0.88, 0.50))
		_vfx._spawn_3d_rune_circle(origin, aura_col, 1.35, 0.34, 65.0)
	var can_lunge: bool = (not is_ranged) and (not flat_dir.is_zero_approx()) and (not bool(attacker.get("is_dragon", false))) and (attacker.sentinel == null)
	if can_lunge:
		var ready_pos := origin - flat_dir * 0.12
		var lunge_pos := origin + flat_dir * (0.42 if uid == "baldo" or use_skill else 0.30)
		var wind_tw := create_tween()
		wind_tw.tween_property(actor, "global_position", ready_pos, 0.10).set_trans(Tween.TRANS_SINE)
		wind_tw.tween_property(actor, "global_position", lunge_pos, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(0.24).timeout

	var base_pow: int = Spells.power(attacker,target) if use_skill else int(attacker["atk_dmg"])
	if use_skill and bool(attacker["is_heal"]):
		_sfx.play_heal()
		if spell_targets.is_empty():
			_vfx.play_starlight_heal(victim.global_position)
		else:
			Spells.Vfx.cast(_vfx,attacker.spell,origin,victim.global_position)
			await Spells.apply(self,attacker,spell_targets)
		var recovered: int = mini(int(target["max_hp"]) - int(target["hp"]), base_pow)
		target["hp"] = int(target["hp"]) + recovered
		_update_hp_bar(target)
		_spawn_floating_text(victim.global_position + Vector3.UP * 1.65, "+" + str(recovered), Color(0.45, 1.0, 0.66))
	else:
		var dmg: int = _compute_damage(attacker, base_pow,target)
		if attacker.sentinel and attacker.sentinel.bird:
			_sfx.play_crystal_crack()
			_vfx.play_star_breath(origin+Vector3.UP*1.09,victim.global_position)
		elif uid=="lyra" and use_skill:
			_sfx.play_thunder()
			if not spell_targets.is_empty(): Spells.Vfx.cast(_vfx,attacker.spell,origin,victim.global_position)
			else: _vfx.play_bridge_lyra_strike(victim.global_position)
		elif uid=="lyra":
			_sfx.play_mine_release(false, false)
			_vfx.play_star_bolt(origin, victim.global_position)
		elif uid=="luna":
			_sfx.play_mine_release(true,false)
			if not spell_targets.is_empty() and attacker.spell=="pierce":
				await Spells.Vfx.Sun.fire(_vfx,origin,victim.global_position)
			else:
				_vfx.play_frost_arrow(origin,victim.global_position)
			if not spell_targets.is_empty(): Spells.Vfx.cast(_vfx,attacker.spell,origin,victim.global_position)
		elif uid=="baldo":
			_sfx.play_anvil_forge()
			if not spell_targets.is_empty(): Spells.Vfx.cast(_vfx,attacker.spell,origin,victim.global_position)
			else: _vfx.play_hammer_smash(victim.global_position, use_skill)
		elif uid=="mia":
			_sfx.play_turn_chime()
			_vfx.play_holy_arc(victim.global_position)
		else:
			_sfx.play_slash()
			if use_skill and attacker.has("sword_path"):
				await SwordVfx.cast(_vfx,attacker.get("spell",attacker.sword_path),actor.global_position,victim.global_position)
			elif use_skill:
				_vfx.play_shatter_slash(victim.global_position)
			else:
				_vfx.play_basic_slash(victim.global_position)
		Focus.consume_direct(target)
		var critical := Focus.connect_hit(attacker)
		if critical:
			_sfx.play_crystal_crack()
			_vfx.play_crit_burst(victim.global_position)
		if _camera_rig != null:
			_camera_rig.shake(0.36 if critical else (0.32 if use_skill or uid == "baldo" else 0.16), 0.24)
			if critical or use_skill:
				_camera_rig.punch_fov(-1.6 if critical else -1.1, 0.18)
		_apply_damage(target, dmg, use_skill, critical, mini(int(target.get("armor",0)), maxi(0, base_pow-1)))
		if not spell_targets.is_empty():
			await Spells.apply(self,attacker,spell_targets)
		if use_skill and attacker.has("restore"):
			Paths.on_hit(self,attacker)
			_refresh_unit_card()
		if use_skill and attacker.knockback: _knock_back(attacker,target)
		await _do_hitstop(HITSTOP_SECONDS)

	if can_lunge:
		var rec_tw := create_tween()
		rec_tw.tween_property(actor, "global_position", origin, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.24).timeout
	if animator != null:
		animator.play_idle()

func _spell_echo(_actor: Dictionary, foe: Dictionary, damage: int) -> void:
	_apply_damage(foe,damage,false)

func _apply_damage(target: Dictionary, dmg: int, is_heavy: bool, critical := false, blocked := 0) -> void:
	var victim: Node3D = target["node"]
	var anim: TacticsSpriteAnimator = target["animator"]
	if anim != null:
		anim.play_hurt(0.28)
	elif target.sentinel:
		target.sentinel.hit()
	elif bool(target.get("is_dragon", false)):
		var d3d: AstralDragon3D = target.get("dragon_3d", null) as AstralDragon3D
		if d3d != null: d3d.hit_reaction()
	if _trial.responding and (target.is_dragon or _trial.links.has(target.id)):
		if not target.is_dragon:
			target.severed_round=_round_num
			_trial.sever(target.id,true)
			_popup.spawn_semantic(victim.global_position + Vector3.UP * 1.45, "断线", CombatPopup.Kind.TRIGGER)
		_trial.answer(_get_dragon_unit())
		_sound_answer()
		if not target.is_dragon and not _trial.broken:_sfx.play_crystal_crack()
	_vfx.play_hit_impact(victim.global_position)
	target["hp"] = maxi(0, int(target["hp"]) - dmg)
	_update_hp_bar(target)
	_refresh_boss_bar()
	var anchor := victim.global_position + Vector3.UP * (2.6 if target.is_dragon else 1.45)
	if critical:
		_popup.spawn_semantic(anchor, "暴击", CombatPopup.Kind.TRIGGER)
	if blocked > 0:
		_popup.spawn_semantic(anchor, "格挡 %d" % blocked, CombatPopup.Kind.NOTICE)
	var dmg_txt := "-%d" % dmg + ("!" if is_heavy and not critical else "")
	_popup.spawn_semantic(anchor, dmg_txt, CombatPopup.Kind.CRIT_DAMAGE if (critical or is_heavy) else CombatPopup.Kind.DAMAGE)
	if int(target["hp"]) == 0:
		target["alive"] = false
		if target.is_dragon:
			target.dragon_3d.take_oath()
			return
		if target.sentinel:
			target.hp_bar.hide()
			target.sentinel.fall()
			return
		var defeat: Tween = create_tween()
		defeat.tween_property(victim, "scale", Vector3.ONE * 0.01, 0.25)
		defeat.tween_callback(victim.hide)

func _do_hitstop(sec: float) -> void:
	_prior_time_scale = Engine.time_scale
	_holding_impact = true
	Engine.time_scale = 0.0
	await get_tree().create_timer(sec, true, false, true).timeout
	_release_hitstop()

func _release_hitstop() -> void:
	if _holding_impact:
		Engine.time_scale = _prior_time_scale
		_holding_impact = false

func _exit_tree() -> void:
	_release_hitstop()

func _resolve_breath() -> void:
	var dragon:AstralDragon3D=_active_unit.dragon_3d
	dragon.set_charging(false)
	if _trial.broken:
		_spawn_floating_text(dragon.global_position+Vector3.UP*2.6,"龙息中断",Color("a0f5db"))
		await get_tree().create_timer(.43).timeout
		return
	var aim:=RedIronMineBuilder.grid_to_world(_trial.anchor)
	var dir:=aim-dragon.global_position
	dragon.facing=atan2(dir.x,dir.z)
	dragon.exhale()
	_sfx.play_dragon_call()
	_breath=Breath.new()
	add_child(_breath)
	# The hero who triggered a forecast may have left by the time the jet arrives.
	# Snapshot occupied cells *now* and resolve each cell exactly once at contact.
	var targets:={}
	for unit in _units:
		if unit.alive and unit.team=="player" and unit.cell in _trial.cells:targets[unit.cell]=unit
	_dock.instruction = "已避开全部落点" if targets.is_empty() else "龙息落下   ·   %d 人受到冲击"%targets.size()
	_dock.queue_redraw()
	var contact:=func(c:Vector2i):
		if c==_trial.anchor:
			_sfx.play_thunder()
			_camera_rig.shake(.19 if not targets.is_empty() else .074,.24)
			if targets.is_empty():_spawn_floating_text(aim+Vector3.UP,"避开龙息",Color("9ffad9"))
		if targets.has(c):_apply_damage(targets[c],_trial.strike,true)
	await _breath.fire(dragon,_trial.anchor,_trial.cells,_trial.phase==2,contact)
	_trial.clear()
	_refresh_boss_bar()
	dragon.facing=1.22

func _knock_back(attacker: Dictionary, target: Dictionary) -> void:
	if not target.alive or target.is_dragon: return
	var next: Vector2i = target.cell+(target.cell-attacker.cell)
	if not _is_in_bounds(next) or not _get_unit_at(next).is_empty(): return
	if absi(RedIronMineBuilder.get_cell_elevation(next)-RedIronMineBuilder.get_cell_elevation(target.cell))>1: return
	target.cell=next
	var tw := create_tween()
	tw.tween_property(target.node,"global_position",RedIronMineBuilder.grid_to_world(next),.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _run_enemy_ai() -> void:
	await get_tree().create_timer(0.45).timeout
	if _active_unit.is_dragon:
		await _resolve_breath()
		_start_next_turn()
		return
	var nearest: Dictionary = {}
	var best_dist: int = 999
	for u: Dictionary in _units:
		if bool(u["alive"]) and str(u["team"]) == "player":
			var d: int = absi(u["cell"].x - _active_unit["cell"].x) + absi(u["cell"].y - _active_unit["cell"].y)
			if d<best_dist or (d==best_dist and u.hp<nearest.hp):
				best_dist = d
				nearest = u
	var control := Spells.take_control(_active_unit,_units)
	if not control.target.is_empty():
		nearest = control.target
		var offset: Vector2i = (_active_unit.cell-nearest.cell).abs()
		best_dist = offset.x+offset.y
	if nearest.is_empty():
		_start_next_turn()
		return
	var rng: int = int(_active_unit["atk_range"])
	if not control.rooted and best_dist > rng:
		var reachable: Array[Vector2i] = _compute_reachable_bfs(_active_unit["cell"], int(_active_unit["move"]))
		var best_cell: Vector2i = _active_unit["cell"]
		var best_d: int = best_dist
		for c: Vector2i in reachable:
			var d: int = absi(c.x - nearest["cell"].x) + absi(c.y - nearest["cell"].y)
			# During the first phase the sentinels hold a perimeter unless
			# they can close for a strike. Enraged sentinels chase without it.
			if _is_dragon_boss and _trial.phase==1 and d>rng:
				var offset: Vector2i=c-_get_dragon_unit().cell
				if absi(offset.x)+absi(offset.y)>4: continue
			# The owl keeps two tiles of space when a clear perch exists.
			var holds_range:bool=_active_unit.id=="drake_2" and best_d<=rng
			if holds_range and d<best_d: continue
			if d < best_d or (holds_range and d>best_d and d<=rng) or (d==best_d and d<=rng and c.x<best_cell.x):
				best_d = d
				best_cell = c
		if best_cell != _active_unit["cell"]:
			await _move_unit_smooth(_active_unit, best_cell)
	var final_d: int = absi(_active_unit["cell"].x - nearest["cell"].x) + absi(_active_unit["cell"].y - nearest["cell"].y)
	if final_d <= rng:
		await _execute_action(_active_unit, nearest, bool(_active_unit.get("is_dragon", false)))
	_start_next_turn()

func _check_battle_end() -> bool:
	var enemies_alive: int = 0
	var heroes_alive: int = 0
	var dragon: Dictionary = _get_dragon_unit()
	var dragon_dead: bool = _is_dragon_boss and (not dragon.is_empty()) and (not bool(dragon["alive"]))
	for u: Dictionary in _units:
		if bool(u["alive"]):
			if str(u["team"]) == "enemy":
				enemies_alive += 1
			else:
				heroes_alive += 1

	if dragon_dead or enemies_alive == 0:
		state = BattleState.VICTORY
		_trial.clear()
		for west in [true,false]:
			if GameState.rift_powered(west): GameState.flags["rift_power_iron" if west else "rift_power_scale"]=true
		GameState.flags["rift_vein_scale"]=false
		GameState.flags["rift_vein_iron"]=false
		_active_indicator.visible = false
		_clear_tile_highlights()
		_set_commands_enabled(false)
		_sfx.play_victory()
		if _is_dragon_boss:
			_portrait_shot(true)
			var first := not bool(GameState.flags.get("wild_dragon_defeated",false))
			GameState.flags["wild_dragon_defeated"] = true
			var mat_str: String = GameState.add_materials({"dragon_scale": 3, "star_iron": 3})
			GameState.grant_battle_rewards(650, 800, false, false)
			GameState.unlock_dragon_pact()
			_show_banner(("缔结龙契" if first else "试炼达成")+"   ·   "+mat_str,1.96,true)
		else:
			var mat_str: String = GameState.add_materials({"star_iron": randi_range(1, 2), "frost_core": randi_range(0, 1), "dragon_scale": 1})
			GameState.grant_battle_rewards(180, 220, false, false)
			_show_banner("讨伐胜利   ·   经验 +180    星币 +220\n" + mat_str, 2.2)
		_finish_wilderness_victory()
		return true

	if heroes_alive == 0:
		state=BattleState.DEFEAT
		_trial.clear()
		_active_indicator.hide()
		_hud_root.hide()
		_show_retry()
		return true
	return false

func _finish_wilderness_victory() -> void:
	await get_tree().create_timer(2.4).timeout
	_hud_root.visible = false
	if _is_dragon_boss and _story_mgr and not GameState.flags.get("rift_ending_seen",false):
		var ending := "victory_fire" if _trial.voice=="flare" else "victory"
		_story_mgr.start_story("res://data/story/wilderness_dragon_%s.json"%ending)
		await _story_mgr.sequence_finished
		GameState.flags["rift_ending_seen"]=true
	GameState.returning_to_rift=true
	SceneTransition.change_scene("res://scenes/world/act_wilderness_frontier.tscn","返回苍穹裂谷")

func _confirm_retreat() -> void:
	if state not in [BattleState.PLAYER_COMMAND,BattleState.PLAYER_MOVE,BattleState.PLAYER_TARGET]:return
	var prior := state
	state = BattleState.INACTIVE
	_touch_idx = -1
	_hud_root.hide()
	var panel := preload("res://scripts/WorksRetry.gd").new()
	_ui_layer.add_child(panel)
	panel.stayed.connect(func():
		state = prior
		_hud_root.show()
	)
	var hint := "保留战技和探索收获。再次应战从第一回合开始。"
	panel.present("rift",_round_num,hint,false,true)

func _show_retry() -> void:
	var panel := preload("res://scripts/WorksRetry.gd").new()
	_ui_layer.add_child(panel)
	var hint := "高台能拦住追兵，米娅也可以治疗自己。"
	if _is_dragon_boss:
		hint = "先离开红格。金星格鸣星、断线和击中古龙都能加一响。"
		if _trial.phase==2:
			hint = "十字星落同时扫过一行一列。移出两道红线，或凑齐三响。"
	panel.present("rift",_round_num,hint)

func _attach_hp_bar(node: Node3D, is_player: bool, tier: String = "normal", sp: int = 0) -> Hd2dOverheadHpBar:
	var bar_y: float = 3.83 if tier == "dragon" else (1.90 if tier == "elite" else 1.56)
	return Hd2dOverheadHpBar.attach(node, is_player, tier, bar_y, sp, 4)

func _update_hp_bar(u: Dictionary) -> void:
	_dock.intel.update_health(u)
	_dock.queue_redraw()
	var hb: Hd2dOverheadHpBar = u.get("hp_bar", null) as Hd2dOverheadHpBar
	if hb == null:
		return
	hb.set_hp(int(u["hp"]), int(u["max_hp"]))
	if str(u.get("team", "")) == "player":
		hb.set_sp(int(u.get("sp", 0)), int(u.get("max_sp", 4)))

func _sync_overhead_bars_state() -> void:
	for u: Dictionary in _units:
		var hb: Hd2dOverheadHpBar = u.get("hp_bar", null) as Hd2dOverheadHpBar
		if hb == null:
			continue
		hb.set_active(u == _active_unit and bool(u.get("alive", false)))
		if str(u.get("team", "")) == "player":
			hb.set_sp(int(u.get("sp", 0)), int(u.get("max_sp", 4)))

func _clear_hp_bar_previews() -> void:
	_spell_view.clear()
	for u: Dictionary in _units:
		var hb: Hd2dOverheadHpBar = u.get("hp_bar", null) as Hd2dOverheadHpBar
		if hb != null:
			hb.clear_preview()

func _spawn_floating_text(world_pos: Vector3, txt: String, col: Color) -> void:
	if _popup != null:
		_popup.spawn(world_pos, txt, col)

func _show_banner(txt: String, duration: float, below: bool = false) -> void:
	if _banner_tween != null:
		_banner_tween.kill()
	var gap := maxf(76., MobileTouchOverlay._pad_bottom + 22.)
	_banner_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM if below else Control.PRESET_CENTER)
	_banner_panel.offset_left = -390
	_banner_panel.offset_right = 390
	_banner_panel.offset_top = -gap-96. if below else -48.
	_banner_panel.offset_bottom = -gap if below else 48.
	_banner_lbl.text = txt
	_banner_panel.visible = true
	_banner_panel.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner_panel, "modulate:a", 1.0, 0.18)
	_banner_tween.tween_interval(duration)
	_banner_tween.tween_property(_banner_panel, "modulate:a", 0.0, 0.24)
	_banner_tween.tween_callback(_banner_panel.hide)
