extends Node3D
class_name ElevationTacticsManager

const SwordVfx := preload("res://scripts/SwordVfx.gd")
const Spells := preload("res://scripts/SpellCombat.gd")
var _spell_view := preload("res://scripts/SpellPreview.gd").new()
const Paths := preload("res://scripts/SwordPaths.gd")
const Focus := preload("res://scripts/CombatFocus.gd")

# Shared multi-elevation combat for the mine, furnace and lake:
# - True 3-tier elevation BFS movement (max climb/drop 1 tier per step)
# - Accurate 3D tile raycasting across Y=0.0m / 0.92m / 1.84m
# - High-ground +20% damage & +1 ranged reach; Low-ground -15% damage
# - Knockback cliff fall damage (+12 per elevation tier dropped!)
# - 4-hero squad (Ash, Lyra, Mia, + Baldo the Blacksmith Shield-Tank) with Ultimate Cut-Ins

const UltimateCutin := preload("res://scripts/BridgeAshUltimate.gd")
const Rescue := preload("res://scripts/MineRescue.gd")
const Orders := preload("res://scripts/FoundryOrders.gd")
const Train := preload("res://scripts/OreRun.gd")
var _train: Train
var _rescue: Rescue
var _orders: Orders
var _barricade: FlammableBarricade
var _key_cell:=Vector2i(-1,-1)
const MineResult := preload("res://scripts/MineBattleResult.gd")
const MineVfx := preload("res://scripts/MineCombatVfx.gd")
const Dock := preload("res://scripts/BridgeBattleDock.gd")
const Header := preload("res://scripts/BridgeTurnHeader.gd")
const Barricade := preload("res://scripts/FlammableBarricade.gd")
const BARRICADE_CELL := Vector2i(5, 0)

const HITSTOP_SECONDS: float = 0.065
const ULT_HITSTOP_SECONDS: float = 0.095
const CONTACT_FRAME: int = 3

enum BattleState { INACTIVE, PLAYER_COMMAND, PLAYER_MOVE, PLAYER_TARGET, ANIMATING, ENEMY_TURN, VICTORY }

@export var camera_rig_path: NodePath
@export var story_manager_path: NodePath
@export var font_resource: Font

# Geometry and ultimate powers are encounter data.
var _board: GDScript = RedIronMineBuilder
var _ash_power := 42
var _splash_power := 28
var _baldo_power := 38
var _lyra_power := 34
var _mia_recovery := 45

var state: BattleState = BattleState.INACTIVE
var _camera_rig: Hd2dCameraRig
var _story_mgr: StoryDialogueManager
var _sfx: SfxManager
var _vfx: MineVfx
var _popup: CombatPopup

var _units: Array[Dictionary] = []
var _battle_id: String = "act1_mine_rescue"
var _queue_limit := 7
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
var _pointer_position := Vector2(-1, -1)
var _hovered_cell: Vector2i = Vector2i(-1, -1)
var _grid_touch_idx := -1
const TOUCH_SNAP_RADIUS_PX := 76.0

# 3D Active-Unit Indicator
var _active_indicator: Node3D
var _active_ring: MeshInstance3D
var _active_ring_mat: StandardMaterial3D
var _active_pointer: MeshInstance3D
var _active_pointer_mat: StandardMaterial3D
var _turn_pillar: MeshInstance3D
var _turn_pillar_mat: StandardMaterial3D
var _pillar_tween: Tween

# Materials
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
var _dock: Dock
var _turn_header: Header

var _forecast_panel: PanelContainer
var _forecast_title_lbl: Label
var _forecast_hp_bar: ProgressBar
var _forecast_hp_lbl: Label
var _forecast_dmg_lbl: Label

var _btn_move: Button
var _btn_attack: Button
var _btn_skill: Button
var _btn_ult: Button
var _btn_wait: Button

var _banner_panel: PanelContainer
var _banner_lbl: Label
var _banner_tween: Tween

var _cutin: UltimateCutin

var _portraits: Dictionary = {}
var _icons: Dictionary = {}

func _ready() -> void:
	_camera_rig = get_node_or_null(camera_rig_path) as Hd2dCameraRig
	_story_mgr = get_node_or_null(story_manager_path) as StoryDialogueManager
	_sfx = SfxManager.new()
	add_child(_sfx)
	_popup = CombatPopup.new()
	add_child(_popup)
	if _vfx == null:
		_vfx = MineVfx.new()
	add_child(_vfx)
	add_child(_spell_view)

	if font_resource == null and ResourceLoader.exists("res://assets/fonts/classical_serif.tres"):
		font_resource = load("res://assets/fonts/classical_serif.tres") as Font
	_volume_shader = load("res://shaders/hd2d_sprite_volume.gdshader") as Shader
	_shadow_shader = load("res://shaders/hd2d_contact_shadow.gdshader") as Shader

	for id: String in ["ash", "lyra", "mia", "baldo"]:
		var p: String = "res://assets/portraits/portrait_" + id + ".png"
		if ResourceLoader.exists(p):
			_portraits[id] = load(p) as Texture2D
			var portrait := "res://assets/portraits/portrait_%s_determined.png" % id
			_portraits[id + "_determined"] = load(portrait) if ResourceLoader.exists(portrait) else _portraits[id]
	for estem: String in ["enemy_mine_captain", "enemy_mine_axe", "enemy_mine_shield", "enemy_mine_bow", "enemy_mine_seer", "enemy_raider", "enemy_spy_assassin", "enemy_spy_mage", "enemy_astral_crossbow", "enemy_iron_heavy", "enemy_mine_beetle", "enemy_lava_slime", "enemy_crystal_fiend", "boss_lava_colossus"]:
		var ep: String = "res://assets/sprites/" + estem + ".png"
		if ResourceLoader.exists(ep):
			_portraits[estem] = load(ep) as Texture2D
	var enemy_portrait_map: Dictionary = {
		"boss_lava_colossus": "res://assets/portraits/portrait_lava_colossus.png",
		"enemy_crystal_fiend": "res://assets/portraits/portrait_crystal_fiend.png",
		"enemy_spy_mage": "res://assets/portraits/portrait_spy_mage.png",
		"enemy_mine_beetle": "res://assets/portraits/portrait_mine_beetle.png",
		"enemy_lava_slime": "res://assets/portraits/portrait_lava_slime.png",
	}
	for estem: String in enemy_portrait_map.keys():
		var epp: String = str(enemy_portrait_map[estem])
		if ResourceLoader.exists(epp):
			_portraits[estem] = load(epp) as Texture2D
	if _portraits.has("enemy_raider"):
		_portraits["enemy"] = _portraits["enemy_raider"]

	var icon_map: Dictionary = {
		"ash_skill": "res://assets/icons/skill_ash_slash.webp",
		"lyra_skill": "res://assets/icons/skill_lyra_bolt.webp",
		"mia_skill": "res://assets/icons/skill_lyra_heal.webp",
		"baldo_skill": "res://assets/icons/skill_bram_knock.webp",
		"ash_ult": "res://assets/icons/skill_ash_meteor.webp",
		"lyra_ult": "res://assets/icons/spell_chain_lightning.webp",
		"mia_ult": "res://assets/icons/skill_sera_sanctuary.webp",
		"baldo_ult": "res://assets/icons/skill_bram_quake.webp",
		"attack": "res://assets/icons/warden_emberblade.webp",
		"move": "res://assets/icons/skill_silas_step.webp",
		"wait": "res://assets/icons/status_shield.webp",
	}
	for k: String in icon_map.keys():
		var ipath: String = str(icon_map[k])
		if ResourceLoader.exists(ipath):
			_icons[k] = load(ipath) as Texture2D

	_init_grid_materials()
	_grid_root = Node3D.new()
	add_child(_grid_root)
	_unit_root = Node3D.new()
	add_child(_unit_root)

	_build_3d_grid()
	_build_active_indicator()
	_build_ui()

	call_deferred("_start_encounter")

func _init_grid_materials() -> void:
	_tile_shader = load("res://shaders/hd2d_tactics_tile.gdshader") as Shader
	_mat_tile_base = _make_tile_mat(Color("eedcba00"), Color("f9e6be18"), 0.015, 0.0)
	_mat_tile_move = _make_tile_mat(Color("26989e23"), Color("80e2e5ab"), 0.027, 2.0)
	_mat_tile_attack = _make_tile_mat(Color("fa533b43"), Color("ff9878bf"), 0.032, 2.8)
	_mat_tile_heal = _make_tile_mat(Color("58d47731"), Color("9df4aabe"), 0.032, 2.8)
	_mat_cursor = _make_tile_mat(Color("ffc5625a"), Color("fff7beef"), 0.052, 3.0)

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
	quad.size = Vector2(_board.CELL_SIZE - 0.12, _board.CELL_SIZE - 0.12)
	for x: int in range(_board.GRID_W):
		var col_arr: Array = []
		for z: int in range(_board.GRID_H):
			var c: Vector2i = Vector2i(x, z)
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = quad
			mi.material_override = _mat_tile_base
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = _board.grid_to_world(c) + Vector3(0.0, 0.04, 0.0)
			_grid_root.add_child(mi)
			col_arr.append(mi)
		_tile_meshes.append(col_arr)

	var cursor_mesh: PlaneMesh = PlaneMesh.new()
	cursor_mesh.size = Vector2(_board.CELL_SIZE - 0.05, _board.CELL_SIZE - 0.05)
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
	torus.rings = 28
	torus.ring_segments = 12
	_active_ring.mesh = torus
	_active_ring.scale = Vector3(1.0, 0.25, 1.0)
	_active_ring.position = Vector3(0.0, 0.08, 0.0)
	_active_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_active_ring_mat = StandardMaterial3D.new()
	_active_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_active_ring_mat.albedo_color = Color(1.0, 0.86, 0.34, 0.95)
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
	_active_pointer.position = Vector3(0.0, 2.15, 0.0)
	_active_pointer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_active_pointer_mat = StandardMaterial3D.new()
	_active_pointer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_active_pointer_mat.albedo_color = Color(1.0, 0.90, 0.42, 0.96)
	_active_pointer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_active_pointer.material_override = _active_pointer_mat
	_active_indicator.add_child(_active_pointer)

	_turn_pillar = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.56
	cyl.bottom_radius = 0.56
	cyl.height = 3.6
	cyl.radial_segments = 20
	cyl.cap_top = false
	cyl.cap_bottom = false
	_turn_pillar.mesh = cyl
	_turn_pillar.position = Vector3(0.0, 1.85, 0.0)
	_turn_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_turn_pillar_mat = StandardMaterial3D.new()
	_turn_pillar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_turn_pillar_mat.albedo_color = Color(1.0, 0.88, 0.42, 0.0)
	_turn_pillar_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_turn_pillar_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_turn_pillar_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_turn_pillar.material_override = _turn_pillar_mat
	_turn_pillar.visible = false
	_active_indicator.add_child(_turn_pillar)

func _trigger_turn_indicator(is_hero: bool) -> void:
	var col: Color = Color(1.0, 0.88, 0.36, 0.96) if is_hero else Color(1.0, 0.32, 0.30, 0.96)
	_active_ring_mat.albedo_color = col
	_active_pointer_mat.albedo_color = col
	_active_indicator.visible = true
	if _pillar_tween != null:
		_pillar_tween.kill()
	_turn_pillar.visible = true
	_turn_pillar.scale = Vector3(1.15, 1.0, 1.15)
	_turn_pillar_mat.albedo_color = Color(col.r, col.g, col.b, 0.52)
	_pillar_tween = create_tween().set_parallel(true)
	_pillar_tween.tween_property(_turn_pillar, "scale", Vector3(0.55, 1.2, 0.55), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pillar_tween.tween_property(_turn_pillar_mat, "albedo_color:a", 0.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_pillar_tween.chain().tween_callback(_turn_pillar.hide)

func _tactical_hint() -> String:
	if GameState.pending_act1_battle==Train.ID:
		return "四轮护车 · 沿金色箭头走三段\n每轮末派一人紧贴车身，前格必须空出。\n贴敌或嘲讽拦截。首段占红叉可封住虫巢。\n车甲完好，多得一块星陨铁。"
	var controls := "点按指令后选择高亮格子" if MobileTouchOverlay.mobile_active else "数字 1–5 选择指令   ·   方向键选格   ·   回车确认"
	return controls + "\n高处攻击  +20%   ·   低处攻击  −15%\n二层远程射程  +1   ·   每跌落一层  −12 HP"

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

	_turn_header = Header.new()
	_turn_header.intel.effective_range = _get_effective_range
	_turn_header.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.add_child(_turn_header)
	_turn_header.objective_text = "击败所有敌军"
	var hints := PanelContainer.new()
	hints.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hints.position = Vector2(32, 170)
	hints.add_theme_stylebox_override("panel", _make_panel_style(Color("14202df5"), Color("ba9f70")))
	hints.add_child(_make_label(_tactical_hint(), 23, Color("f8e8c5")))
	hints.hide()
	_hud_root.add_child(hints)
	_turn_header.hint_requested.connect(func() -> void: hints.visible = not hints.visible)

	_forecast_panel = PanelContainer.new()
	_forecast_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_forecast_panel.offset_left = -372-MobileTouchOverlay._pad_right
	_forecast_panel.offset_right = -MobileTouchOverlay._pad_right
	_forecast_panel.offset_top = 94
	_forecast_panel.offset_bottom = 244
	_forecast_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.05, 0.10, 0.94), Color(0.96, 0.56, 0.44, 0.88)))
	_forecast_panel.visible = false
	_hud_root.add_child(_forecast_panel)

	var f_vbox: VBoxContainer = VBoxContainer.new()
	f_vbox.add_theme_constant_override("separation", 6)
	_forecast_panel.add_child(f_vbox)
	_forecast_title_lbl = _make_label("", 25, Color(1.0, 0.91, 0.62, 1.0))
	_forecast_hp_bar = _make_progress_bar(Color(0.92, 0.28, 0.26, 1.0), 14)
	_forecast_hp_lbl = _make_label("", 22, Color(0.96, 0.94, 0.90, 0.98))
	_forecast_dmg_lbl = _make_label("", 23, Color(1.0, 0.84, 0.48, 1.0))
	f_vbox.add_child(_forecast_title_lbl)
	f_vbox.add_child(_forecast_hp_bar)
	f_vbox.add_child(_forecast_hp_lbl)
	f_vbox.add_child(_forecast_dmg_lbl)

	_dock = Dock.new()
	_dock.explicit_commands = true
	_dock.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.add_child(_dock)
	_dock.hide()
	_btn_move = _dock.buttons.move
	_btn_attack = _dock.buttons.attack
	_btn_skill = _dock.buttons.skill
	_btn_wait = _dock.buttons.wait
	_btn_ult = _dock.buttons.ultimate
	_btn_move.pressed.connect(_on_cmd_move)
	_btn_attack.pressed.connect(_on_cmd_attack)
	_btn_skill.pressed.connect(_on_cmd_skill)
	_btn_ult.pressed.connect(_on_cmd_ultimate)
	_btn_wait.pressed.connect(_on_cmd_wait)

	_banner_panel = PanelContainer.new()
	_banner_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.05, 0.10, 0.94), Color(1.0, 0.84, 0.46, 0.88)))
	_banner_panel.visible = false
	_hud_root.add_child(_banner_panel)
	_banner_lbl = _make_label("", 28, Color(1.0, 0.90, 0.56, 1.0))
	_banner_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_panel.add_child(_banner_lbl)

	_cutin = UltimateCutin.new()
	_ui_layer.add_child(_cutin)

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

func _make_progress_bar(fill_col: Color, h: int) -> ProgressBar:
	var pb: ProgressBar = ProgressBar.new()
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(120, h)
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(0.10, 0.10, 0.14, 0.95)
	bg.border_color = Color(0.45, 0.40, 0.34, 0.65)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(3)
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.set_corner_radius_all(2)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fill)
	return pb

func _make_label(txt: String, sz: int, col: Color) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", sz)
	if font_resource != null:
		l.add_theme_font_override("font", font_resource)
	return l

func _start_encounter() -> void:
	_battle_id = GameState.pending_act1_battle if GameState.pending_act1_battle != "" else "act1_mine_rescue"
	GameState.pending_act1_battle = "act1_mine_rescue"
	if _camera_rig != null:
		_camera_rig.set_mode(Hd2dCameraRig.Mode.TACTICS)

	if _barricade != null and is_instance_valid(_barricade):
		_barricade.queue_free()
	_barricade = Barricade.new()
	_barricade.cell = BARRICADE_CELL
	_barricade.position = _board.grid_to_world(BARRICADE_CELL)
	add_child(_barricade)

	# The first turn adds one SP: rescue starts with a skill or a choice to save for round two.
	var ash_cell := Vector2i(7, 3)
	var baldo_cell := Vector2i(6, 4)
	if _battle_id==Train.ID:
		ash_cell = Vector2i(7,2)
		baldo_cell = Vector2i(7,4)
	if _battle_id == "act1_mine_rescue":
		match GameState.rescue_entry():
			"north": ash_cell = Vector2i(6, 1)
			"south": ash_cell = Vector2i(6, 5)
		if GameState.depths_state.fitter_safe:
			if ash_cell == Vector2i(6,5):
				ash_cell = Vector2i(5,5)
			else:
				baldo_cell = Vector2i(5,5)
	var starting_sp := 1 if _battle_id == "act1_mine_rescue" else 3
	_spawn_unit("ash", "艾什", "碎星剑士", "player", "hero_ash", ash_cell, GameState.get_hero_max_hp("ash"), starting_sp, 4, 1, GameState.get_hero_atk("ash"), "碎星斩(击退)", 1, GameState.get_hero_atk("ash") + 8, true, false, "星陨断空斩", "以碎星之名——斩断前路！")
	_spawn_unit("baldo", "巴尔多", "重装锻造盾卫", "player", "hero_baldo", baldo_cell, GameState.get_hero_max_hp("baldo"), starting_sp, 3, 1, GameState.get_hero_atk("baldo"), "裂地重锤(击退)", 1, GameState.get_hero_atk("baldo") + 7, true, false, "熔岩锻魂破", "红铁的炉火，绝不向王庭低头！")
	_spawn_unit("lyra", "莱拉", "元素术师", "player", "hero_lyra", Vector2i(8, 2), GameState.get_hero_max_hp("lyra"), starting_sp, 3, 3, GameState.get_hero_atk("lyra"), "苍雷术(远程)", 4, GameState.get_hero_atk("lyra") + 14, false, false, "天穹极雷葬", "星海听吾号令，天雷降临！")
	_spawn_unit("mia", "米娅", "星光咏者", "player", "hero_mia", Vector2i(8, 4), GameState.get_hero_max_hp("mia"), starting_sp, 3, 2, GameState.get_hero_atk("mia"), "星光愈合", 3, 32 + GameState.get_hero_atk("mia") - 10, false, true, "星穹圣光降临", "愿星光庇护我们的归途！")

	var banner_title: String = "◆  红铁下层矿道 · 高地营救战  ◆"
	if _battle_id==Train.ID:
		_train = Train.new()
		add_child(_train)
		_train.install(_hud_root)
		_turn_header.objective_text = "护车到站"
		_forecast_panel.offset_top = 162
		_forecast_panel.offset_bottom = 306
		banner_title = "四轮内护车向西 · 贴车站，别挡道"
		_spawn_unit("gnaw_1","噬轮矿虫","扑向矿车","enemy","enemy_mine_beetle",Vector2i(4,3),36,0,2,1,13,"啃咬",1,13,false,false)
		_spawn_unit("gnaw_2","噬轮矿虫","扑向矿车","enemy","enemy_mine_beetle",Vector2i(3,2),32,0,2,1,13,"啃咬",1,13,false,false)
		_spawn_unit("gnaw_3","噬轮矿虫","扑向矿车","enemy","enemy_mine_beetle",Vector2i(3,4),32,0,2,1,13,"啃咬",1,13,false,false)
		_spawn_unit("breaker","碎轨石灵","扑向矿车","enemy","enemy_crystal_fiend",Vector2i(1,3),62,0,2,1,18,"撞击",1,18,false,false,"","",true)
		_train.refresh(_units,_round_num)
	elif _battle_id == "act1_spy_ambush":
		banner_title = "◆  东区暗巷 · 星枢密探截击战  ◆"
		_spawn_unit("spy_1", "星枢密探刺客", "暗巷影刃", "enemy", "enemy_spy_assassin", Vector2i(4, 2), 40, 0, 4, 1, 14, "影袭双匕", 1, 18, false, false)
		_spawn_unit("spy_2", "星枢密探刺客", "暗巷影刃", "enemy", "enemy_spy_assassin", Vector2i(4, 4), 40, 0, 4, 1, 14, "影袭双匕", 1, 18, false, false)
		_spawn_unit("spy_3", "星枢秘术士", "星蚀法术", "enemy", "enemy_spy_mage", Vector2i(2, 1), 38, 0, 3, 3, 13, "紫星射线", 3, 17, false, false)
		_spawn_unit("spy_4", "星枢秘术士", "星蚀法术", "enemy", "enemy_spy_mage", Vector2i(2, 4), 38, 0, 3, 3, 13, "紫星射线", 3, 17, false, false)
		_spawn_unit("spy_5", "暗铁重盾卫", "伏击前卫", "enemy", "enemy_iron_heavy", Vector2i(3, 3), 56, 0, 2, 1, 13, "铁盾撞击", 1, 16, true, false)
		_spawn_unit("spy_6", "高台星弩手", "高台伏击", "enemy", "enemy_astral_crossbow", Vector2i(1, 2), 36, 0, 3, 3, 12, "暗箭狙击", 3, 16, false, false)
	elif _battle_id == "act1_vent_swarm":
		banner_title = "◆  通风井口 · 星蚀魔物清剿战（可重复刷级）  ◆"
		_spawn_unit("mob_1", "星蚀矿虫", "矿脉甲虫", "enemy", "enemy_mine_beetle", Vector2i(4, 2), 36, 0, 4, 1, 11, "毒螯撕咬", 1, 14, false, false)
		_spawn_unit("mob_2", "星蚀矿虫", "矿脉甲虫", "enemy", "enemy_mine_beetle", Vector2i(4, 4), 36, 0, 4, 1, 11, "毒螯撕咬", 1, 14, false, false)
		_spawn_unit("mob_3", "星蚀矿虫", "矿脉甲虫", "enemy", "enemy_mine_beetle", Vector2i(3, 3), 38, 0, 4, 1, 11, "甲壳冲撞", 1, 15, false, false)
		_spawn_unit("mob_4", "赤铁熔岩史莱姆", "熔岩魔物", "enemy", "enemy_lava_slime", Vector2i(3, 1), 44, 0, 3, 2, 12, "炽热飞溅", 2, 16, false, false)
		_spawn_unit("mob_5", "赤铁熔岩史莱姆", "熔岩魔物", "enemy", "enemy_lava_slime", Vector2i(3, 4), 44, 0, 3, 2, 12, "炽热飞溅", 2, 16, false, false)
		_spawn_unit("mob_6", "星晶岩魔", "结晶石灵", "enemy", "enemy_crystal_fiend", Vector2i(1, 2), 58, 0, 2, 2, 15, "星晶震荡", 2, 19, true, false)
		_spawn_unit("mob_7", "星晶岩魔", "结晶石灵", "enemy", "enemy_crystal_fiend", Vector2i(1, 3), 58, 0, 2, 2, 15, "星晶震荡", 2, 19, true, false)
	elif _battle_id == "act1_colossus_bounty":
		banner_title = "★  布告栏精英悬赏 · 星蚀熔岩巨像  ★"
		_spawn_unit("colossus", "精英 · 星蚀熔岩巨像", "火山矿脉霸主 [精英]", "enemy", "boss_lava_colossus", Vector2i(1, 2), 155, 0, 2, 2, 20, "熔岩崩裂重拳", 2, 26, true, false, "", "", true)
		_spawn_unit("col_b1", "星蚀矿虫", "巨像伴生虫", "enemy", "enemy_mine_beetle", Vector2i(3, 1), 38, 0, 4, 1, 12, "毒螯撕咬", 1, 15, false, false)
		_spawn_unit("col_b2", "星蚀矿虫", "巨像伴生虫", "enemy", "enemy_mine_beetle", Vector2i(3, 4), 38, 0, 4, 1, 12, "毒螯撕咬", 1, 15, false, false)
		_spawn_unit("col_s1", "赤铁熔岩史莱姆", "熔岩幼体", "enemy", "enemy_lava_slime", Vector2i(2, 3), 46, 0, 3, 2, 13, "岩浆喷吐", 2, 17, false, false)
		_spawn_unit("col_f1", "星晶岩魔", "护卫石魔", "enemy", "enemy_crystal_fiend", Vector2i(2, 1), 62, 0, 2, 2, 15, "晶刺冲击", 2, 19, true, false)
	else:
		# The mine garrison has its own art. Other encounters keep their existing casts.
		_spawn_unit("guard_1", "暗铁斧兵", "矿道先锋", "enemy", "enemy_mine_axe", Vector2i(4, 3), 46, 0, 3, 1, 13, "破岩劈斩", 1, 16, false, false)
		_spawn_unit("guard_2", "暗铁重盾卫", "隘口盾墙", "enemy", "enemy_mine_shield", Vector2i(3, 2), 58, 0, 2, 1, 14, "塔盾撞击", 1, 18, true, false)
		_spawn_unit("guard_3", "暗铁重盾卫", "高台盾卫", "enemy", "enemy_mine_shield", Vector2i(3, 4), 56, 0, 2, 1, 14, "塔盾撞击", 1, 18, true, false)
		_spawn_unit("guard_4", "高台星弩手", "王庭狙击手", "enemy", "enemy_mine_bow", Vector2i(1, 1), 38, 0, 3, 3, 12, "破甲星弩", 3, 16, false, false)
		_spawn_unit("guard_5", "高台星弩手", "王庭狙击手", "enemy", "enemy_mine_bow", Vector2i(1, 4), 38, 0, 3, 3, 12, "破甲星弩", 3, 16, false, false)
		_spawn_unit("guard_6", "星枢秘术士", "矿道督战", "enemy", "enemy_mine_seer", Vector2i(2, 3), 42, 0, 3, 3, 13, "星蚀雷箭", 3, 18, false, false)
		_spawn_unit("captain", "王庭监矿官", "精英队长", "enemy", "enemy_mine_captain", Vector2i(1, 2), 72, 0, 3, 2, 16, "星蚀裁决", 2, 20, false, false, "", "", true)

	if _battle_id=="act1_mine_rescue":
		_rescue=Rescue.new()
		add_child(_rescue)
		_orders=Orders.new()
		_hud_root.add_child(_orders)
		_orders.install(false)
		_orders.refresh(0)
		_turn_header.objective_text="升笼并退敌"
		_forecast_panel.offset_top=162
		_forecast_panel.offset_bottom=306
		banner_title="停上两块金盘，击退监矿官   ·   或清除守军"
	if SceneTransition.is_battle_retry():
		_hud_root.show()
		_start_next_turn()
		return
	if _rescue and _story_mgr != null and FileAccess.file_exists("res://data/story/act1_mine_intro.json"):
		var bars := _hide_overhead_bars()
		var first_cage := 1 if GameState.rescue_entry() == "south" else 0
		_camera_rig.focus_dialogue(Rescue.POSITIONS[first_cage]+Vector3(.73,1.18,0),8.,14.,9.8,35.)
		_story_mgr.start_story("res://data/story/act1_mine_intro.json")
		await _story_mgr.sequence_finished
		_camera_rig.clear_action_focus()
		for bar in bars:
			bar.show()

	_hud_root.visible = true
	_sfx.play_ui_confirm()
	_show_banner(banner_title, 1.4)
	await get_tree().create_timer(1.45).timeout
	_start_next_turn()

func _spawn_unit(id: String, uname: String, role: String, team: String, asset_stem: String, cell: Vector2i, hp: int, sp: int, move_r: int, atk_r: int, atk_dmg: int, sk_name: String, sk_r: int, sk_pow: int, knock: bool, is_heal: bool, ult_name: String = "", ult_quote: String = "", is_elite: bool = false) -> void:
	var root: Node3D = Node3D.new()
	root.name = id
	_unit_root.add_child(root)
	root.global_position = _board.grid_to_world(cell)

	var is_boss_unit: bool = asset_stem in ["boss_lava_colossus", "boss_kain"]
	var target_h: float = 1.52
	var shadow_sz: Vector2 = Vector2(1.05, 0.72)
	var hp_y: float = 1.56
	if is_boss_unit:
		target_h = 2.18
		shadow_sz = Vector2(1.65, 1.12)
		hp_y = 2.30
	elif is_elite:
		target_h = 1.86
		shadow_sz = Vector2(1.32, 0.90)
		hp_y = 1.96
	elif asset_stem == "enemy_crystal_fiend":
		target_h = 1.76
		shadow_sz = Vector2(1.24, 0.84)
		hp_y = 1.88
	elif asset_stem in ["enemy_spy_mage", "enemy_mine_seer"]:
		target_h = 1.56
		shadow_sz = Vector2(1.05, 0.72)
		hp_y = 1.68
	elif asset_stem == "enemy_mine_beetle":
		target_h = 1.22
		shadow_sz = Vector2(1.12, 0.76)
		hp_y = 1.34
	elif asset_stem == "enemy_lava_slime":
		target_h = 1.15
		shadow_sz = Vector2(0.98, 0.66)
		hp_y = 1.27

	# Contact shadow
	var sh: MeshInstance3D = MeshInstance3D.new()
	var sh_m: PlaneMesh = PlaneMesh.new()
	sh_m.size = shadow_sz
	var sh_mat: ShaderMaterial = ShaderMaterial.new()
	sh_mat.shader = _shadow_shader
	sh_m.material = sh_mat
	sh.mesh = sh_m
	sh.position = Vector3(0.0, 0.025, 0.0)
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sh)

	# Sprite3D
	var sp_node: Sprite3D = Sprite3D.new()
	sp_node.name = "Sprite3D"
	sp_node.position = Vector3(0.0, target_h * 0.5, 0.0)
	sp_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sp_node.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp_node.shaded = true
	sp_node.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp_node.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var tex_path: String = "res://assets/sprites/" + asset_stem + ".png"
	var tex: Texture2D = load(tex_path) as Texture2D if ResourceLoader.exists(tex_path) else null
	if tex != null:
		sp_node.texture = tex
		sp_node.pixel_size = target_h / float(maxi(tex.get_height(), 64))
		if _volume_shader != null:
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = _volume_shader
			mat.set_shader_parameter("sprite_tex", tex)
			mat.set_shader_parameter("frame_count", 1.0)
			mat.set_shader_parameter("mine_light", 0.31)
			mat.set_shader_parameter("ledge_clearance", 1.12)
			if id == "baldo":
				mat.set_shader_parameter("rim_color", Vector3(1.0, 0.68, 0.28))
				mat.set_shader_parameter("rim_strength", 0.75)
			elif is_elite or is_boss_unit:
				mat.set_shader_parameter("rim_color", Vector3(1.0, 0.45, 0.18))
				mat.set_shader_parameter("rim_strength", 0.92)
			elif team == "enemy":
				mat.set_shader_parameter("rim_color", Vector3(0.95, 0.28, 0.42))
				mat.set_shader_parameter("rim_strength", 0.55)
			sp_node.material_override = mat
	root.add_child(sp_node)

	var facing: Vector3 = Vector3.LEFT if team == "player" else Vector3.RIGHT
	var animator: TacticsSpriteAnimator = TacticsSpriteAnimator.new(sp_node, asset_stem, facing)
	var hp_tier: String = "boss" if is_boss_unit else ("elite" if is_elite else "normal")
	var hp_bar: Hd2dOverheadHpBar = _attach_hp_bar(root, team == "player", hp_tier, hp_y, sp)
	_units.append({
		"id": id,
		"asset_stem": asset_stem,
		"sprite_stem": asset_stem,
		"name": uname,
		"role": role,
		"team": team,
		"is_boss": is_boss_unit,
		"is_elite": is_elite,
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
		"skill_name": sk_name,
		"skill_range": sk_r,
		"skill_pow": sk_pow,
		"knockback": knock,
		"is_heal": is_heal,
		"ult_name": ult_name,
		"ult_quote": ult_quote,
		"alive": true,
	})
	Paths.prepare(_units.back())
	preload("res://scripts/SkillPaths.gd").prepare(_units.back())
	Focus.prepare(_units.back())

func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	for unit: Dictionary in _units:
		var animator: TacticsSpriteAnimator = unit["animator"]
		if animator != null and bool(unit["alive"]):
			animator.update(delta, camera)

	if _active_indicator.visible and not _active_unit.is_empty():
		var active_node: Node3D = _active_unit.get("node", null) as Node3D
		if active_node != null and is_instance_valid(active_node) and bool(_active_unit.get("alive", false)):
			_indicator_time += delta
			_active_indicator.global_position = active_node.global_position
			_active_ring.rotation.y = _indicator_time * 2.2
			var pulse: float = 1.0 + sin(_indicator_time * 5.2) * 0.08
			_active_ring.scale = Vector3(pulse, 0.25, pulse)
			var ptr_y: float = 2.62 if bool(_active_unit.get("is_boss", false)) else (2.28 if bool(_active_unit.get("is_elite", false)) else 2.12)
			_active_pointer.position.y = ptr_y + sin(_indicator_time * 6.0) * 0.14
			_active_pointer.rotation.y = _indicator_time * 2.8

	if state == BattleState.PLAYER_COMMAND or state == BattleState.PLAYER_MOVE or state == BattleState.PLAYER_TARGET:
		if _is_in_bounds(_key_cell): _highlight_cursor(_key_cell)
		else: _update_mouse_hover_3d()

func _input(event: InputEvent) -> void:
	# A click carries its own viewport coordinates. A second OS cursor query
	# can point at a different cell for touch-emulated mouse events.
	# Leave the forecast attached to the finger until release. A release
	# swallowed by the UI still clears the global contact tracker.
	if event is InputEventMouse and not MobileTouchOverlay.is_finger_down(_grid_touch_idx):
		_pointer_position = event.position
		_key_cell=Vector2i(-1,-1)

func _unhandled_input(event: InputEvent) -> void:
	if state in [BattleState.PLAYER_COMMAND,BattleState.PLAYER_MOVE,BattleState.PLAYER_TARGET]:
		if event is InputEventKey and event.pressed and not event.echo:
			var key:int=event.physical_keycode if event.physical_keycode!=0 else event.keycode
			if _key_action(key):
				get_viewport().set_input_as_handled()
				return
		if event is InputEventScreenTouch:
			var st := event as InputEventScreenTouch
			_key_cell = Vector2i(-1, -1)
			_pointer_position = st.position
			if state == BattleState.PLAYER_MOVE or state == BattleState.PLAYER_TARGET:
				if st.pressed:
					_grid_touch_idx = st.index
					_update_mouse_hover_3d()
				elif st.index == _grid_touch_idx:
					_grid_touch_idx = -1
					if MobileTouchOverlay.is_grid_tap(st):
						_pointer_position = st.position
						_update_mouse_hover_3d()
						if _is_in_bounds(_hovered_cell):
							_on_cell_clicked(_hovered_cell)
	if OS.is_debug_build() and event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_F2:
				get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_town.tscn")
				return
			elif ke.physical_keycode == KEY_F1:
				get_tree().change_scene_to_file("res://scenes/world/m0_border_bridge.tscn")
				return
			elif ke.physical_keycode == KEY_F3 and _board != RedIronMineBuilder:
				get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_mine.tscn")
				return
			elif ke.physical_keycode == KEY_F4 and _board != RedIronFurnaceBossBuilder:
				get_tree().change_scene_to_file("res://scenes/world/act1_furnace_boss.tscn")
				return
			elif ke.physical_keycode == KEY_F5:
				get_tree().change_scene_to_file("res://scenes/world/act2_frostlake_village.tscn")
				return
	if state == BattleState.PLAYER_MOVE or state == BattleState.PLAYER_TARGET:
		if event is InputEventMouseButton:
			if event.device == InputEvent.DEVICE_ID_EMULATION or MobileTouchOverlay.is_finger_down(_grid_touch_idx):
				return
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				_pointer_position = mb.position
				_update_mouse_hover_3d()
				if _is_in_bounds(_hovered_cell):
					_on_cell_clicked(_hovered_cell)
			elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
				state = BattleState.PLAYER_COMMAND
				_clear_tile_highlights()

func _key_action(key:int) -> bool:
	if key>=KEY_1 and key<=KEY_5:
		var button:Button=[_btn_move,_btn_attack,_btn_skill,_btn_wait,_btn_ult][key-KEY_1]
		if button.is_visible_in_tree() and not button.disabled: button.pressed.emit()
		return true
	if key==KEY_ESCAPE:
		if state==BattleState.PLAYER_TARGET or state==BattleState.PLAYER_MOVE:
			state=BattleState.PLAYER_COMMAND
			_clear_tile_highlights()
		return true
	if key in [KEY_ENTER,KEY_KP_ENTER] and _is_in_bounds(_key_cell):
		_on_cell_clicked(_key_cell)
		return true
	var dirs:={KEY_LEFT:Vector2i.LEFT,KEY_RIGHT:Vector2i.RIGHT,KEY_UP:Vector2i.UP,KEY_DOWN:Vector2i.DOWN}
	if not dirs.has(key):return false
	if not _is_in_bounds(_key_cell): _key_cell=_active_unit.cell
	var p:Vector2i=_key_cell+dirs[key]
	if _is_in_bounds(p):_key_cell=p
	_highlight_cursor(_key_cell)
	return true

func _is_in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.x < _board.GRID_W and c.y >= 0 and c.y < _board.GRID_H

func _update_mouse_hover_3d() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var mpos := _pointer_position
	var ray_orig: Vector3 = cam.project_ray_origin(mpos)
	var ray_dir: Vector3 = cam.project_ray_normal(mpos)
	if absf(ray_dir.y) < 0.001:
		return

	# Check exact 3D top-face intersection across all 3 elevation tiers (closest hit wins)
	var best_cell: Vector2i = Vector2i(-1, -1)
	var best_t: float = 99999.0
	var preferred := Vector2i(-1,-1)
	var radius: float = _board.CELL_SIZE * .30
	var half: float = _board.CELL_SIZE * 0.5
	for elev: int in [2, 1, 0]:
		var plane_y: float = _board.elevation_to_y(elev) + 0.04
		var t: float = (plane_y - ray_orig.y) / ray_dir.y
		if t <= 0.0:
			continue
		var hit: Vector3 = ray_orig + ray_dir * t
		var gx: int = int(round((hit.x - _board.ORIGIN_X) / _board.CELL_SIZE))
		var gz: int = int(round((hit.z - _board.ORIGIN_Z) / _board.CELL_SIZE))
		var c: Vector2i = Vector2i(gx, gz)
		if _is_in_bounds(c) and _board.get_cell_elevation(c) == elev:
			var center: Vector3 = _board.grid_to_world(c)
			# Where the top of a ledge overlaps the middle of a walkable
			# tile, prefer the nearer tile centre to the lip in front of it.
			if state == BattleState.PLAYER_MOVE and c in _reachable_cells:
				var d := Vector2(hit.x - center.x, hit.z - center.z).length()
				if d < radius:
					preferred = c
					radius = d
			if t < best_t and absf(hit.x - center.x) <= half and absf(hit.z - center.z) <= half:
				best_t = t
				best_cell = c

	if preferred.x >= 0:
		best_cell = preferred
	if state == BattleState.PLAYER_TARGET:
		best_cell = _pick_target(cam, mpos, best_cell)
	best_cell = _snap_mobile_cell(cam, mpos, best_cell)
	_highlight_cursor(best_cell)

func _snap_mobile_cell(camera: Camera3D, pointer: Vector2, floor_cell: Vector2i) -> Vector2i:
	if not MobileTouchOverlay.mobile_active:
		return floor_cell
	var candidates: Array[Vector2i] = []
	if state == BattleState.PLAYER_MOVE:
		if floor_cell in _reachable_cells:
			return floor_cell
		candidates = _reachable_cells
	elif state == BattleState.PLAYER_TARGET:
		var team := "player" if _active_skill_mode == "skill" and bool(_active_unit.get("is_heal", false)) else "enemy"
		if floor_cell in _targetable_cells and _get_unit_at(floor_cell).get("team") == team:
			return floor_cell
		for u in _units:
			if bool(u.get("alive", false)) and u.team == team and u.cell in _targetable_cells:
				candidates.append(u.cell)
		if team == "enemy" and _active_skill_mode != "ultimate" and _is_barricade_intact() and BARRICADE_CELL in _targetable_cells:
			candidates.append(BARRICADE_CELL)
		if candidates.is_empty():
			candidates = _targetable_cells
	else:
		return floor_cell
	var best := floor_cell
	var best_d := TOUCH_SNAP_RADIUS_PX
	for c: Vector2i in candidates:
		var wpos: Vector3 = _board.grid_to_world(c) + Vector3.UP * 0.14
		if camera.is_position_behind(wpos):
			continue
		var d: float = pointer.distance_to(camera.unproject_position(wpos))
		if d < best_d:
			best_d = d
			best = c
	return best

func _highlight_cursor(best_cell: Vector2i) -> void:
	if _is_in_bounds(best_cell):
		_hovered_cell = best_cell
		_hover_cursor.visible = true
		_hover_cursor.position = _board.grid_to_world(best_cell) + Vector3(0.0, 0.06, 0.0)
		_update_forecast_card(best_cell)
	else:
		_hovered_cell = Vector2i(-1, -1)
		_hover_cursor.visible = false
		_forecast_panel.visible = false
		_clear_hp_bar_previews()

func _pick_target(camera: Camera3D, pointer: Vector2, floor_cell: Vector2i) -> Vector2i:
	# A raised tile can cover a unit's feet. Let the player also aim at
	# its visible sprite while keeping an explicit tile pick unambiguous.
	var team := "player" if _active_skill_mode == "skill" and _active_unit.is_heal else "enemy"
	if floor_cell in _targetable_cells and _get_unit_at(floor_cell).get("team") == team:
		if MobileTouchOverlay.mobile_active:
			# A foreground ally's chest can project onto the tile behind it.
			# Keep deliberate taps near the tile centre. Otherwise a close
			# torso hit may take precedence over the background floor.
			var feet := camera.unproject_position(_board.grid_to_world(floor_cell)+Vector3.UP*0.14)
			var nearest := floor_cell
			var distance := minf(32.,pointer.distance_to(feet))
			for unit: Dictionary in _units:
				if not unit.alive or unit.team!=team or unit.cell not in _targetable_cells: continue
				var body: Vector3 = unit.node.global_position+Vector3.UP*0.72
				if camera.is_position_behind(body): continue
				var offset := pointer.distance_to(camera.unproject_position(body))
				if offset<distance:
					nearest = unit.cell
					distance = offset
			return nearest
		return floor_cell
	if team == "enemy" and _active_skill_mode != "ultimate" and _is_barricade_intact() and floor_cell == BARRICADE_CELL and BARRICADE_CELL in _targetable_cells:
		return BARRICADE_CELL
	var touch_boost: float = 1.45 if MobileTouchOverlay.mobile_active else 1.0
	var min_r: float = 52.0 if MobileTouchOverlay.mobile_active else 26.0
	var best := floor_cell
	var score := 1.0
	for u in _units:
		if not u.alive or u.team != team or u.cell not in _targetable_cells: continue
		var node := u.node as Node3D
		if node == null or camera.is_position_behind(node.global_position):
			continue
		var sprite := node.get_node_or_null("Sprite3D") as Sprite3D
		var center_world := sprite.global_position if sprite != null else (node.global_position + Vector3.UP * 0.95)
		var center := camera.unproject_position(center_world)
		var radius := maxf(min_r, center.distance_to(camera.unproject_position(node.global_position)) * touch_boost)
		var d := ((pointer-center)*Vector2(1.15 if MobileTouchOverlay.mobile_active else 1.3, 0.84)).length()/maxf(1.,radius)
		if d < score:
			best = u.cell
			score = d
	if team == "enemy" and _active_skill_mode != "ultimate" and _is_barricade_intact() and BARRICADE_CELL in _targetable_cells and best == floor_cell:
		var b_center_world := _barricade.global_position + Vector3.UP * 0.52
		if not camera.is_position_behind(b_center_world):
			var b_center := camera.unproject_position(b_center_world)
			if pointer.distance_to(b_center) <= min_r * touch_boost:
				return BARRICADE_CELL
	return best

func _get_effective_range(unit: Dictionary, base_range: int) -> int:
	# Ranged units gain +1 range when standing on High Ground (Level 2)
	var elev: int = _board.get_cell_elevation(unit["cell"])
	if base_range >= 2 and elev >= 2:
		return base_range + 1
	return base_range

func _compute_elevation_damage(attacker: Dictionary, target: Dictionary, base_pow: int) -> int:
	var a_elev: int = _board.get_cell_elevation(attacker["cell"])
	var t_elev: int = _board.get_cell_elevation(target["cell"])
	var diff: int = a_elev - t_elev
	if diff > 0:
		return int(round(float(base_pow) * 1.20))
	elif diff < 0:
		return int(round(float(base_pow) * 0.85))
	return base_pow

func _compute_reachable_bfs(start: Vector2i, move_range: int, parents: Dictionary = {}) -> Array[Vector2i]:
	# Elevation-aware BFS: max 1 tier climb or drop per step!
	var result: Array[Vector2i] = []
	var visited: Dictionary = {start: 0}
	var queue: Array[Vector2i] = [start]
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		var dist: int = int(visited[cur])
		if dist >= move_range:
			continue
		var cur_h: int = _board.get_cell_elevation(cur)
		for d: Vector2i in dirs:
			var nxt: Vector2i = cur + d
			if not _is_in_bounds(nxt):
				continue
			if visited.has(nxt):
				continue
			var nxt_h: int = _board.get_cell_elevation(nxt)
			if absi(nxt_h - cur_h) > 1:
				continue
			if (_train and nxt==_train.cell) or _is_barricade_cell(nxt) or not _get_unit_at(nxt).is_empty():
				continue
			parents[nxt] = cur
			visited[nxt] = dist + 1
			queue.append(nxt)
			result.append(nxt)
	return result

func _is_barricade_intact() -> bool:
	return _barricade != null and is_instance_valid(_barricade) and _barricade.intact

func _is_barricade_cell(cell: Vector2i) -> bool:
	return _is_barricade_intact() and cell == BARRICADE_CELL

func _get_unit_at(cell: Vector2i) -> Dictionary:
	for u: Dictionary in _units:
		if bool(u["alive"]) and u["cell"] == cell:
			return u
	return {}

func _turn_start_effects(_unit: Dictionary) -> void:
	pass

func _hazard_damage(_cell: Vector2i) -> int:
	return 0

func _start_next_turn() -> void:
	if _check_battle_end():
		return
	var safety: int = 0
	while safety < _units.size():
		if _turn_idx == _units.size():
			if _train:
				state = BattleState.ANIMATING
				_set_commands_enabled(false)
				_active_indicator.hide()
				_clear_tile_highlights()
				_clear_hp_bar_previews()
				_camera_rig.set_tactics_focus(_train.wagon.global_position)
				await _train.advance(_units,_round_num)
				if _check_battle_end():return
				if _round_num>=Train.LIMIT:
					_offer_retry(_battle_id,"错过末班升降机。每轮留一人贴车，清空西边箭头。")
					return
				if _train.steps==1 and not _train.vent_resolved:
					_open_ore_vent()
			_turn_idx = 0
			_round_num += 1
		if bool(_units[_turn_idx]["alive"]):
			break
		_turn_idx += 1
		safety += 1
	_key_cell=Vector2i(-1,-1)
	_active_unit = _units[_turn_idx]
	_turn_idx += 1
	_has_moved = false
	_active_unit["sp"] = mini(int(_active_unit["max_sp"]), int(_active_unit["sp"]) + 1)
	if int(_active_unit["sp"]) >= 3:
		_cutin.prepare(str(_active_unit["id"]))

	_turn_start_effects(_active_unit)
	if _train:_train.refresh(_units,_round_num)
	if not _active_unit["alive"]:
		_start_next_turn()
		return
	var is_hero: bool = (str(_active_unit["team"]) == "player")
	_refresh_turn_bar()
	_refresh_unit_card()
	_clear_tile_highlights()
	_clear_hp_bar_previews()

	var active_node: Node3D = _active_unit.get("node", null) as Node3D
	if active_node != null:
		_active_indicator.global_position = active_node.global_position
		_trigger_turn_indicator(is_hero)
		if _camera_rig != null:
			_camera_rig.set_tactics_focus(active_node.global_position)

	_sfx.play_turn_chime()
	_turn_header.announce(str(_active_unit["name"]), "" if is_hero else "敌方")

	if is_hero:
		state = BattleState.PLAYER_MOVE
		_set_commands_enabled(true)
		_reachable_cells = _compute_reachable_bfs(_active_unit["cell"], int(_active_unit["move"]))
		for c: Vector2i in _reachable_cells:
			_set_tile_mat(c, _mat_tile_move)
		_dock.select_action("move")
	else:
		state = BattleState.ENEMY_TURN
		_set_commands_enabled(false)
		_run_enemy_ai()

func _refresh_turn_bar() -> void:
	var ordered: Array[Dictionary] = [_active_unit]
	var cur_pos: int = _turn_idx
	for _i: int in range(_units.size()):
		var u: Dictionary = _units[cur_pos % _units.size()]
		cur_pos += 1
		if bool(u["alive"]) and str(u["id"]) != str(_active_unit["id"]):
			ordered.append(u)
	ordered.resize(mini(ordered.size(), _queue_limit))
	_turn_header.set_order(ordered, _portraits, _round_num, false)

func _refresh_unit_card() -> void:
	_sync_overhead_bars_state()
	var unit := _active_unit.duplicate()
	var elev: int = _board.get_cell_elevation(unit["cell"])
	unit["role"] = "高度 %d  ·  攻击 %d" % [elev, unit["atk_dmg"]]
	unit["atk_range"] = _get_effective_range(unit, int(unit["atk_range"]))
	unit["skill_range"] = _get_effective_range(unit, int(unit["skill_range"]))
	_dock.show_unit(unit, _portraits, _icons, str(unit["skill_name"]).get_slice("(", 0), str(unit["ult_name"]))
	_dock.show_mode(unit["team"] == "player", false)

func _set_commands_enabled(enabled: bool) -> void:
	var sp_val: int = int(_active_unit.get("sp", 0))
	var is_hero: bool = (str(_active_unit.get("team", "")) == "player")
	_btn_move.disabled = (not enabled) or _has_moved
	_btn_attack.disabled = not enabled
	_btn_skill.disabled = (not enabled) or sp_val < 2
	_btn_ult.disabled = (not enabled) or (not is_hero) or sp_val < 3
	_btn_wait.disabled = not enabled
	for btn: Button in [_btn_move, _btn_attack, _btn_skill, _btn_wait, _btn_ult]:
		btn.modulate = Color("a3aec4ec") if btn.disabled else Color.WHITE

func _on_cmd_move() -> void:
	if state==BattleState.PLAYER_MOVE:
		_key_action(KEY_ESCAPE)
		return
	if (state != BattleState.PLAYER_COMMAND and state != BattleState.PLAYER_TARGET) or _has_moved:
		return
	_sfx.play_ui_move()
	state = BattleState.PLAYER_MOVE
	_reachable_cells = _compute_reachable_bfs(_active_unit["cell"], int(_active_unit["move"]))
	_clear_tile_highlights()
	_dock.select_action("move")
	for c: Vector2i in _reachable_cells:
		_set_tile_mat(c, _mat_tile_move)

func _on_cmd_attack() -> void:
	_sfx.play_ui_move()
	_enter_target_mode("attack", _get_effective_range(_active_unit, int(_active_unit["atk_range"])), false)

func _on_cmd_skill() -> void:
	if int(_active_unit["sp"]) < 2:
		return
	_sfx.play_ui_move()
	_enter_target_mode("skill", _get_effective_range(_active_unit, int(_active_unit["skill_range"])), bool(_active_unit["is_heal"]))

func _on_cmd_ultimate() -> void:
	if int(_active_unit["sp"]) < 3:
		return
	_sfx.play_ui_confirm()
	var uid: String = str(_active_unit["id"])
	if uid == "ash":
		_show_banner("请选择 3 格内敌军释放【星陨断空斩】", 0.9, true)
		_enter_target_mode("ultimate", 3, false)
	else:
		state = BattleState.ANIMATING
		_clear_tile_highlights()
		_forecast_panel.visible = false
		_set_commands_enabled(false)
		await _execute_ultimate(_active_unit, {})
		_start_next_turn()

func _on_cmd_wait() -> void:
	if state == BattleState.ANIMATING or state == BattleState.ENEMY_TURN:
		return
	_sfx.play_ui_move()
	_clear_tile_highlights()
	_forecast_panel.visible = false
	_start_next_turn()

func _enter_target_mode(mode_name: String, rng: int, is_heal: bool) -> void:
	if state==BattleState.PLAYER_TARGET and _active_skill_mode==mode_name:
		_key_action(KEY_ESCAPE)
		return
	_turn_header.dismiss_announcement()
	_turn_header.intel.close()
	state = BattleState.PLAYER_TARGET
	_active_skill_mode = mode_name
	_targetable_cells.clear()
	_clear_tile_highlights()
	_dock.select_action(mode_name)
	var origin: Vector2i = _active_unit["cell"]
	for x: int in range(_board.GRID_W):
		for z: int in range(_board.GRID_H):
			var c: Vector2i = Vector2i(x, z)
			var dist: int = absi(x - origin.x) + absi(z - origin.y)
			if dist > 0 and dist <= rng:
				if is_heal and _is_barricade_cell(c):
					continue
				_targetable_cells.append(c)
				_set_tile_mat(c, _mat_tile_heal if is_heal else _mat_tile_attack)

func _set_tile_mat(c: Vector2i, mat: Material) -> void:
	if _is_in_bounds(c):
		var mi: MeshInstance3D = _tile_meshes[c.x][c.y] as MeshInstance3D
		mi.material_override = mat

func _clear_tile_highlights() -> void:
	_spell_view.clear()
	_grid_touch_idx = -1
	_dock.select_action("")
	_forecast_panel.hide()
	for x: int in range(_board.GRID_W):
		for z: int in range(_board.GRID_H):
			_set_tile_mat(Vector2i(x, z), _mat_tile_base)
	_hover_cursor.visible = false
	_clear_hp_bar_previews()

func _update_forecast_card(cell: Vector2i) -> void:
	_clear_hp_bar_previews()
	if _rescue:
		var index:=_rescue.available(cell)
		_forecast_hp_bar.visible=true
		if index>=0 and _get_unit_at(cell).is_empty():
			_forecast_panel.show()
			_forecast_hp_bar.hide()
			_forecast_title_lbl.text="北笼  ·  一号盘" if index==0 else "南笼  ·  二号盘"
			_forecast_hp_lbl.text="在此停步，升起吊笼" if cell in _reachable_cells and state==BattleState.PLAYER_MOVE else "移动到此处启动"
			_forecast_dmg_lbl.text="熔炉回流阀支援 +1"
			_forecast_dmg_lbl.add_theme_color_override("font_color",Color("91efc9"))
			return
	var target: Dictionary = _get_unit_at(cell)
	if target.is_empty():
		if _is_barricade_cell(cell):
			_forecast_panel.show()
			_forecast_hp_bar.hide()
			_forecast_title_lbl.text = "可燃旧木障  [海拔 %d层]" % _board.get_cell_elevation(cell)
			_forecast_hp_lbl.text = "阻挡北侧高地捷径"
			var is_heal_mode: bool = (_active_skill_mode == "skill" and bool(_active_unit.get("is_heal", false)))
			var can_ignite: bool = (state == BattleState.PLAYER_TARGET and cell in _targetable_cells and _active_skill_mode != "ultimate" and not is_heal_mode)
			_forecast_dmg_lbl.text = "▶ 点击点燃烧穿 · 开放高地通路" if can_ignite else "攻击或战技可点燃烧穿开路"
			_forecast_dmg_lbl.add_theme_color_override("font_color", Color("ffb55c") if can_ignite else Color("e0c288"))
			return
		_forecast_panel.visible = false
		return
	_forecast_panel.visible = true
	var t_elev: int = _board.get_cell_elevation(cell)
	_forecast_title_lbl.text = str(target["name"]) + "  [海拔 " + str(t_elev) + "层]"
	_forecast_hp_bar.max_value = int(target["max_hp"])
	_forecast_hp_bar.value = int(target["hp"])
	_forecast_hp_lbl.text = "HP  " + str(target["hp"]) + " / " + str(target["max_hp"])

	if state == BattleState.PLAYER_TARGET and cell in _targetable_cells:
		var a_elev: int = _board.get_cell_elevation(_active_unit["cell"])
		var diff: int = a_elev - t_elev
		var elev_note: String = "【高地+20%】" if diff > 0 else ("【仰攻-15%】" if diff < 0 else "")
		if _active_skill_mode == "ultimate" and str(target["team"]) == "enemy":
			var u_dmg: int = _compute_elevation_damage(_active_unit, target, _ash_power)
			var thb_u: Hd2dOverheadHpBar = target.get("hp_bar", null) as Hd2dOverheadHpBar
			if thb_u != null:
				thb_u.set_preview_hp(maxi(0, int(target["hp"]) - u_dmg), int(target["max_hp"]))
			_forecast_dmg_lbl.text = "★ 奥义：-" + str(u_dmg) + " " + elev_note + " + 周围溅射"
			_forecast_dmg_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36, 1.0))
			return
		var use_sk: bool = (_active_skill_mode == "skill")
		var spell_note := ""
		if use_sk and _active_unit.has("spell"):
			var plan := Spells.plan(_active_unit,target,_units,null,_get_effective_range(_active_unit,_active_unit.skill_range))
			_spell_view.aim(_active_unit,plan)
			spell_note = Spells.summary(_active_unit,plan)
		var is_heal: bool = use_sk and bool(_active_unit["is_heal"])
		var base_pow: int = Spells.power(_active_unit,target) if use_sk else int(_active_unit["atk_dmg"])
		if is_heal and str(target["team"]) == "player":
			var gain := mini(base_pow, int(target["max_hp"]) - int(target["hp"]))
			_forecast_dmg_lbl.text = "预计恢复 +%d   %s" % [gain,spell_note]
			_forecast_dmg_lbl.add_theme_color_override("font_color", Color(0.42, 1.0, 0.64, 1.0))
		elif not is_heal and str(target["team"]) == "enemy":
			var dmg := Focus.direct(_active_unit, target, _compute_elevation_damage(_active_unit, target, base_pow))
			var fall_note := Paths.forecast(_active_unit) if use_sk else ""
			if not spell_note.is_empty(): fall_note = "  "+spell_note
			var extra := 0
			if use_sk and _active_unit.knockback and target.hp > dmg:
				var plan := _knockback_plan(_active_unit.cell, cell)
				if not plan.is_empty() and plan.damage > 0:
					extra = plan.damage
					fall_note = " [%s-%d]" % [plan.tag, extra]
			target.hp_bar.set_preview_hp(maxi(0, target.hp - dmg - extra), target.max_hp)
			_forecast_dmg_lbl.text = ("暴击 −" if Focus.ready(_active_unit) else "预计伤害 −") + str(dmg) + " " + elev_note + fall_note
			_forecast_dmg_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.36, 1.0))
		else:
			_forecast_dmg_lbl.text = "不可选为当前目标"
			_forecast_dmg_lbl.add_theme_color_override("font_color", Color(0.68, 0.66, 0.64, 0.85))
	else:
		_forecast_dmg_lbl.text = "移动 " + str(target["move"]) + " · 攻击 " + str(target["atk_dmg"])
		_forecast_dmg_lbl.add_theme_color_override("font_color", Color(0.84, 0.82, 0.76, 0.92))

func _on_cell_clicked(cell: Vector2i) -> void:
	if state == BattleState.PLAYER_MOVE and cell in _reachable_cells:
		state = BattleState.ANIMATING
		_set_commands_enabled(false)
		_sfx.play_ui_confirm()
		_clear_tile_highlights()
		await _move_unit_smooth(_active_unit, cell)
		if _train:_train.refresh(_units,_round_num)
		if _rescue and _rescue.available(_active_unit.cell)>=0:
			await _raise_lift(_rescue.available(_active_unit.cell))
			if _check_battle_end():return
		_has_moved = true
		_refresh_unit_card()
		state = BattleState.PLAYER_COMMAND
		_set_commands_enabled(true)
	elif state == BattleState.PLAYER_TARGET and cell in _targetable_cells:
		var target: Dictionary = _get_unit_at(cell)
		var is_heal_target: bool = (_active_skill_mode == "skill" and bool(_active_unit.get("is_heal", false)))
		if target.is_empty():
			if _is_barricade_cell(cell) and _active_skill_mode != "ultimate" and not is_heal_target:
				state = BattleState.ANIMATING
				_clear_tile_highlights()
				_forecast_panel.visible = false
				_set_commands_enabled(false)
				await _execute_barricade_burn(_active_unit, _active_skill_mode == "skill")
				_start_next_turn()
			return
		if _active_skill_mode == "ultimate":
			if str(target["team"]) != "enemy":
				return
			state = BattleState.ANIMATING
			_clear_tile_highlights()
			_forecast_panel.visible = false
			_set_commands_enabled(false)
			await _execute_ultimate(_active_unit, target)
			_start_next_turn()
			return
		var is_heal: bool = (_active_skill_mode == "skill" and bool(_active_unit["is_heal"]))
		if is_heal and str(target["team"]) != "player":
			return
		if not is_heal and str(target["team"]) == "player":
			return
		state = BattleState.ANIMATING
		_clear_tile_highlights()
		_forecast_panel.visible = false
		_set_commands_enabled(false)
		await _execute_action(_active_unit, target, _active_skill_mode == "skill")
		_start_next_turn()

func _move_unit_smooth(u: Dictionary, dest: Vector2i) -> void:
	# Animate the same legal cells the movement preview used. A direct tween could
	# pass through occupied squares or underneath the raised ore platform.
	var start: Vector2i = u["cell"]
	var parents := {}
	_compute_reachable_bfs(start, int(u["move"]), parents)
	if not parents.has(dest):
		return
	var route: Array[Vector2i] = [dest]
	while parents[route.front()] != start:
		route.push_front(parents[route.front()])
	var node: Node3D = u["node"]
	var animator: TacticsSpriteAnimator = u["animator"]
	if _camera_rig != null:
		_camera_rig.set_tactics_focus(_board.grid_to_world(dest))
	var heading := Vector2i.ZERO
	for cell in route:
		var step: Vector2i = cell - u["cell"]
		var origin := node.global_position
		var end: Vector3 = _board.grid_to_world(cell)
		if heading != step:
			animator.play_walk(end - origin)
			heading = step
		var climb := end.y - origin.y
		var travel := create_tween()
		travel.tween_method(func(t: float) -> void:
			var pos := origin.lerp(end, t)
			if not is_zero_approx(climb):
				# Clear the edge before stepping up and stay level until stepping off.
				var rise := smoothstep(0.06, 0.56, t) if climb > 0 else smoothstep(0.44, 0.94, t)
				pos.y = origin.y + climb * rise + sin(t * PI) * 0.10
			node.global_position = pos
		, 0.0, 1.0, 0.19 if is_zero_approx(climb) else 0.26)
		await travel.finished
		u["cell"] = cell
	animator.play_idle()

func _hide_overhead_bars() -> Array[Hd2dOverheadHpBar]:
	var shown: Array[Hd2dOverheadHpBar] = []
	for unit in _units:
		var bar := unit["hp_bar"] as Hd2dOverheadHpBar
		if bar != null and bar.is_visible_in_tree():
			shown.append(bar)
			bar.hide()
	return shown

func _play_ultimate_cutin(caster: Dictionary) -> void:
	var uid := str(caster["id"])
	var origin := (caster["node"] as Node3D).global_position
	var tones := {"luna": Color("8ef5e9"), "ash": Color("ffd399"), "baldo": Color("ff8b48"), "lyra": Color("86d7ff"), "mia": Color("72ddba")}
	_hud_root.hide()
	_active_indicator.hide()
	if GameState.cutin_mode == GameState.CutinMode.OFF:
		return
	if _camera_rig != null:
		_camera_rig.focus_cinematic_action(origin + Vector3.UP * 1.44, 8.0, 23.0, 0.43, 30.0, 1.65)
	_sfx.play_ultimate_cutin()
	_vfx.play_ult_charge_aura(origin, tones.get(uid, Color.WHITE), Color("ffe5ac"), 0.95, true)
	await _cutin.play_cutin(caster, _portraits.get(uid + "_determined", _portraits.get(uid)))

func _encounter_ultimate(_caster: Dictionary) -> void:
	pass

func _execute_ultimate(caster: Dictionary, primary_target: Dictionary) -> void:
	caster["sp"] = maxi(0, int(caster["sp"]) - 3)
	_refresh_unit_card()
	var had_hud := _hud_root.visible
	var had_indicator := _active_indicator.visible
	add_to_group("battle_camera_locked")
	var bars := _hide_overhead_bars()
	await _play_ultimate_cutin(caster)

	var uid: String = str(caster["id"])
	var actor: Node3D = caster["node"]
	var origin: Vector3 = actor.global_position
	var animator: TacticsSpriteAnimator = caster["animator"]

	if uid == "ash" and not primary_target.is_empty():
		var victim: Node3D = primary_target["node"]
		var hit_pos: Vector3 = victim.global_position
		var direction: Vector3 = origin.direction_to(hit_pos)
		if _camera_rig != null:
			_camera_rig.focus_cinematic_action(origin.lerp(hit_pos, 0.69) + Vector3.UP * 0.84, 13.0, 39.0, 0.43, 31.0)
		var frames := animator.play_action(direction, false, true)
		var contact := hit_pos - Vector3(direction.x, 0.0, direction.z).normalized() * 0.86
		var approach := create_tween().set_parallel()
		approach.tween_method(animator.set_action_frame, 0, mini(3, frames - 1), 0.23)
		approach.tween_method(func(t: float) -> void:
			actor.global_position = origin.lerp(contact, t) + Vector3.UP * (0.23 * sin(PI * t))
		, 0.0, 1.0, 0.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await approach.finished
		_sfx.play_slash()
		_cutin.play_impact(self, hit_pos)
		if _camera_rig != null:
			_camera_rig.shake(0.17, 0.22)
			_camera_rig.punch_fov(-2.1, 0.24)
		var center_cell: Vector2i = primary_target["cell"]
		for u: Dictionary in _units:
			if bool(u["alive"]) and str(u["team"]) == "enemy":
				var d: int = absi(u["cell"].x - center_cell.x) + absi(u["cell"].y - center_cell.y)
				if d == 0:
					_apply_damage_and_knockback(caster, u, direction, _compute_elevation_damage(caster, u, _ash_power), true, true)
				elif d == 1:
					_apply_damage_and_knockback(caster, u, direction, _compute_elevation_damage(caster, u, _splash_power), false, true)
		await _do_hitstop(ULT_HITSTOP_SECONDS)
		await get_tree().create_timer(0.085).timeout
		var retreat := create_tween().set_parallel()
		retreat.tween_method(animator.set_action_frame, mini(3, frames - 1), frames - 1, 0.27)
		retreat.tween_property(actor, "global_position", origin, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await retreat.finished
	elif uid == "baldo":
		# Auto-lock onto nearest living enemy so Baldo's molten shockwave ALWAYS connects!
		var impact_cell: Vector2i = caster["cell"]
		var impact_pos: Vector3 = origin
		var best_d: int = 999
		for u: Dictionary in _units:
			if bool(u["alive"]) and str(u["team"]) == "enemy":
				var d: int = absi(u["cell"].x - caster["cell"].x) + absi(u["cell"].y - caster["cell"].y)
				if d < best_d:
					best_d = d
					impact_cell = u["cell"]
					impact_pos = (u["node"] as Node3D).global_position
		if _camera_rig != null:
			# Keep the hammer and the shockwave in frame during the wind-up.
			var midpoint := origin.lerp(impact_pos, 0.48)
			var distance := clampf(0.44 + origin.distance_to(impact_pos) * 0.028, 0.50, 0.88)
			_camera_rig.focus_cinematic_action(midpoint + Vector3.UP * 0.85, 6.0, 34.0, distance, 34.0)
		if animator != null:
			animator.wind_up_ultimate(origin.direction_to(impact_pos), false, 0.28)
		await get_tree().create_timer(0.28).timeout
		if animator != null:
			animator.release_ultimate(0.09)
		_sfx.play_slash()
		_vfx.play_ultimate_baldo(impact_pos)
		if _camera_rig != null:
			_camera_rig.shake(0.22, 0.27)
			_camera_rig.punch_fov(-2.8, 0.32)
		for u: Dictionary in _units:
			if bool(u["alive"]) and str(u["team"]) == "enemy":
				var d: int = absi(u["cell"].x - impact_cell.x) + absi(u["cell"].y - impact_cell.y)
				if d <= 2:
					var unode: Node3D = u["node"]
					_apply_damage_and_knockback(caster, u, origin.direction_to(unode.global_position), _compute_elevation_damage(caster, u, _baldo_power), true, true)
		await _do_hitstop(ULT_HITSTOP_SECONDS)
		await get_tree().create_timer(0.40).timeout
	elif uid == "lyra":
		var enemies: Array[Dictionary] = []
		var positions: Array[Vector3] = []
		for u: Dictionary in _units:
			if bool(u["alive"]) and str(u["team"]) == "enemy":
				enemies.append(u)
				positions.append((u["node"] as Node3D).global_position)
		if animator != null:
			animator.wind_up_ultimate(Vector3.LEFT, true, 0.45)
		await get_tree().create_timer(0.45).timeout
		if animator != null:
			animator.release_ultimate(0.12, 0.10)
		_sfx.play_thunder()
		if _camera_rig != null:
			_camera_rig.clear_action_focus()
			_camera_rig.shake(0.10, 0.18)
		_vfx.play_bridge_lyra_release(origin)
		await get_tree().create_timer(0.20).timeout
		for i in enemies.size():
			var u := enemies[i]
			var pos := positions[i]
			_vfx.play_mine_thunder_strike(pos)
			_apply_damage_and_knockback(caster, u, origin.direction_to(pos), _compute_elevation_damage(caster, u, _lyra_power), false, true)
			if i + 1 < enemies.size():
				await get_tree().create_timer(0.082).timeout
		await _do_hitstop(ULT_HITSTOP_SECONDS)
		await get_tree().create_timer(0.45).timeout
	elif uid == "mia":
		if animator != null:
			animator.wind_up_ultimate(Vector3.LEFT, true, 0.48)
		await get_tree().create_timer(0.48).timeout
		if animator != null:
			animator.release_ultimate(0.12, 0.10)
		_sfx.play_heal()
		if _camera_rig != null:
			_camera_rig.clear_action_focus()
		await get_tree().create_timer(0.18).timeout
		for u: Dictionary in _units:
			if bool(u["alive"]) and str(u["team"]) == "player":
				var anode: Node3D = u["node"]
				_vfx.play_bridge_mia_blessing(anode.global_position)
				var hp_gain := mini(_mia_recovery, int(u["max_hp"]) - int(u["hp"]))
				var sp_gain := mini(1, int(u["max_sp"]) - int(u["sp"]))
				u["hp"] += hp_gain
				u["sp"] += sp_gain
				_update_hp_bar(u)
				var gains := PackedStringArray()
				if hp_gain > 0:
					gains.append("+%d HP" % hp_gain)
				if sp_gain > 0:
					gains.append("+1 SP")
				if not gains.is_empty():
					_spawn_floating_text(anode.global_position + Vector3.UP * 1.72, "  ".join(gains), Color(0.50, 1.0, 0.72))
				await get_tree().create_timer(0.075).timeout
		_refresh_unit_card()
		await get_tree().create_timer(0.65).timeout
	else:
		await _encounter_ultimate(caster)

	if animator != null:
		animator.play_idle()
	if _camera_rig != null:
		_camera_rig.clear_action_focus()
	for bar in bars:
		if bar.get_parent().visible:
			bar.show()
	_hud_root.visible = had_hud
	_active_indicator.visible = had_indicator
	remove_from_group("battle_camera_locked")

func _execute_barricade_burn(attacker: Dictionary, use_skill: bool) -> void:
	_dock.fold(true)
	_turn_header.fold(true)
	var actor: Node3D = attacker["node"]
	var origin: Vector3 = actor.global_position
	var goal: Vector3 = _barricade.global_position
	var direction: Vector3 = origin.direction_to(goal)
	var flat: Vector3 = Vector3(direction.x, 0.0, direction.z).normalized()
	var kind := MineVfx.strike_for(str(attacker["asset_stem"]), use_skill)
	var flight := MineVfx.has_flight(kind)
	var caster := kind == MineVfx.Strike.THUNDER or (flight and not MineVfx.is_arrow(kind))
	var heavy := kind in [MineVfx.Strike.HAMMER, MineVfx.Strike.SHIELD]
	var animator: TacticsSpriteAnimator = attacker["animator"]
	var frames := animator.play_strike(direction, caster, use_skill)
	var contact := mini(CONTACT_FRAME, frames - 1)
	var windup_time := 0.30 if caster else (0.26 if heavy or use_skill else 0.20)
	var hidden_bars := _hide_overhead_bars()
	_active_indicator.hide()
	if use_skill:
		attacker["sp"] = maxi(0, int(attacker["sp"]) - 2)
		_refresh_unit_card()
		_show_banner("◆  引燃木障 · " + str(attacker["skill_name"]).get_slice("(", 0) + "  ◆", 0.55, true)
	if _camera_rig != null:
		_camera_rig.focus_cinematic_action(origin.lerp(goal, 0.58) + Vector3.UP * 0.65, 0.0, 34.0, 0.58, 33.5, 1.38)
	_vfx.windup(origin, kind, windup_time)
	var lunge := 0.07 if caster else (0.42 if heavy else 0.32)
	var ready := origin - flat * (0.06 if flight else 0.10)
	var advance := origin + flat * lunge
	var windup := create_tween().set_parallel()
	windup.tween_property(actor, "global_position", ready, windup_time * 0.58).set_trans(Tween.TRANS_SINE)
	windup.tween_property(actor, "global_position", advance, windup_time * 0.42).from(ready).set_delay(windup_time * 0.58).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	windup.tween_method(animator.set_action_frame, 0, contact, windup_time * 0.85)
	await windup.finished
	animator.set_action_frame(contact)
	if flight:
		_sfx.play_mine_release(MineVfx.is_arrow(kind), false)
		var source := advance + Vector3.UP * 0.96 + flat * 0.40
		await _vfx.fire(source, goal, kind)
	if kind == MineVfx.Strike.THUNDER:
		_sfx.play_thunder()
	elif heavy:
		_sfx.play_anvil_forge()
	else:
		_sfx.play_mine_hit(false)
	_vfx.contact(advance, goal, MineVfx.Strike.FIRE, true)
	if _camera_rig != null:
		_camera_rig.shake(0.11, 0.22)
	_spawn_floating_text(goal + Vector3.UP * 1.45, "木障引燃 · 烧穿开路！", Color("ffb754"))
	var intense_fire: bool = use_skill or str(attacker["id"]) in ["baldo", "lyra"] or str(attacker.get("sword_path", "")) == "ember"
	var return_tw := create_tween().set_parallel()
	return_tw.tween_property(actor, "global_position", origin, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var final_frame := frames - 1 if contact < frames - 1 else 0
	return_tw.tween_method(animator.set_action_frame, contact, final_frame, 0.22)
	await _barricade.ignite_and_collapse(goal + Vector3.UP * 0.35, intense_fire, GameState.low_flash)
	animator.play_idle()
	if _camera_rig != null:
		_camera_rig.clear_action_focus()
	_active_indicator.visible = true
	_turn_header.fold(false)
	_dock.fold(false)
	for bar in hidden_bars:
		if bar.get_parent().visible:
			bar.show()

func _execute_action(attacker: Dictionary, target: Dictionary, use_skill: bool) -> void:
	var spell_targets: Array[Dictionary] = []
	if use_skill and attacker.has("spell"):
		spell_targets = Spells.plan(attacker,target,_units,null,_get_effective_range(attacker,attacker.skill_range))
	_dock.fold(true)
	_turn_header.fold(true)
	var actor: Node3D = attacker["node"]
	var victim: Node3D = target["node"]
	var origin := actor.global_position
	var goal := victim.global_position
	var direction := origin.direction_to(goal)
	var flat := Vector3(direction.x, 0.0, direction.z).normalized()
	var kind := MineVfx.strike_for(str(attacker["asset_stem"]), use_skill)
	var flight := MineVfx.has_flight(kind)
	var heal := kind == MineVfx.Strike.HEAL
	var caster := heal or kind == MineVfx.Strike.THUNDER or (flight and not MineVfx.is_arrow(kind))
	var heavy := kind in [MineVfx.Strike.HAMMER, MineVfx.Strike.SHIELD, MineVfx.Strike.CAPTAIN]
	var animator: TacticsSpriteAnimator = attacker["animator"]
	var frames := animator.play_strike(direction, caster, use_skill)
	var contact := mini(CONTACT_FRAME, frames - 1)
	var windup_time := 0.34 if caster else (0.28 if heavy or use_skill else 0.22)
	var aim := MineVfx.is_arrow(kind)
	var hidden_bars := _hide_overhead_bars()
	var guarding: bool = not spell_targets.is_empty() and attacker.get("spell")=="bastion"
	var covered: Array = []
	if guarding:
		for link: Dictionary in spell_targets:
			if link.unit.team==attacker.team: covered.append(link.unit.id)
	var background: Array[ShaderMaterial] = []
	for u in _units:
		if not u.alive or u.id == attacker.id or u.id == target.id or u.id in covered:
			continue
		var mat := u.node.get_node("Sprite3D").material_override as ShaderMaterial
		background.append(mat)
	var dim := create_tween()
	dim.tween_method(_set_background_dim.bind(background), 0.0, 0.84, 0.16)
	var was_marked := _active_indicator.visible
	_active_indicator.hide()
	_clear_hp_bar_previews()
	if use_skill:
		attacker["sp"] = maxi(0, int(attacker["sp"]) - 2)
		_refresh_unit_card()
		_show_banner("◆  " + str(attacker["skill_name"]).get_slice("(", 0) + "  ◆", 0.45, true)
	if _camera_rig != null:
		# Preserve the player's orbit. Frame both ends of a shot, leaving room
		# below the pair for the command dock and above it for the hit number.
		var reach := origin.distance_to(goal)
		var distance := (0.52 if use_skill else 0.59) + clampf((reach - 2.0) * 0.041, 0.0, 0.20)
		var center := origin.lerp(goal, 0.54) + Vector3.UP * 0.68
		var pitch := 36.0 if flight else 33.5
		var offset := 0.0
		if guarding and covered.size()>1:
			# The guard and the ally directly behind him can project onto
			# the same pixel. Offset this shot only, preserving the orbit.
			center = origin.lerp(goal,.24)+Vector3.UP*.75
			pitch = 46.
			var cam := get_viewport().get_camera_3d()
			if cam:
				for i in range(2,spell_targets.size()):
					var span: Vector3 = spell_targets[i].unit.node.global_position-origin
					var lateral := span.dot(cam.global_basis.x)
					if absf(lateral)<.56:
						# Swing the rear ally away from the enemy's silhouette.
						var side := (goal-origin).dot(cam.global_basis.x)
						offset = 32. if side * span.dot(cam.global_basis.z)>0. else -32.
						break
		elif not spell_targets.is_empty() and attacker.get("spell")=="hearth":
			pitch = 44.
		_camera_rig.focus_cinematic_action(center,offset,pitch,distance,33.5,1.41)

	if not spell_targets.is_empty():
		Spells.Vfx.prime(_vfx,attacker.spell,origin,spell_targets,windup_time)
	_vfx.windup(origin, kind, windup_time)
	var lunge := 0.07 if caster else (0.0 if aim else (0.49 if heavy else 0.38))
	var ready := origin - flat * (0.065 if flight else 0.115)
	var advance := origin + flat * lunge
	if not flight and not caster:
		advance.y += maxf(0.0, goal.y - origin.y) * 0.22
	var windup := create_tween().set_parallel()
	windup.tween_property(actor, "global_position", ready, windup_time * 0.60).set_trans(Tween.TRANS_SINE)
	windup.tween_property(actor, "global_position", advance, windup_time * 0.40).from(ready).set_delay(windup_time * 0.60).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# Hold the drawn bow through the last windup tick. Release and spawn
	# the projectile together, including when the frame rate dips.
	var early_aim := aim and not (use_skill and animator.has_job_action())
	windup.tween_method(animator.set_action_frame, 0, contact if early_aim else maxi(contact - 1, 0), windup_time * 0.85)
	await windup.finished
	animator.set_action_frame(contact)
	if flight:
		_sfx.play_mine_release(aim, kind == MineVfx.Strike.HEX)
		var source := advance + Vector3.UP * (0.78 if aim else 1.10) + flat * 0.43
		if not spell_targets.is_empty() and attacker.spell=="pierce":
			await Spells.Vfx.Sun.fire(_vfx,advance,goal)
		else:
			await _vfx.fire(source, goal, kind)

	var power: int = Spells.power(attacker,target) if use_skill else int(attacker["atk_dmg"])
	if use_skill and attacker.has("sword_path"):
		await SwordVfx.cast(_vfx,attacker.get("spell",attacker.sword_path),advance,goal)
	elif not spell_targets.is_empty():
		Spells.Vfx.cast(_vfx,attacker.spell,advance,goal)
	else:
		_vfx.contact(advance, goal, kind, use_skill)
	if heal:
		_sfx.play_heal()
		var recovered := mini(power, int(target["max_hp"]) - int(target["hp"]))
		target["hp"] += recovered
		_update_hp_bar(target)
		_spawn_floating_text(goal + Vector3.UP * 1.58, "+" + str(recovered), Color("8cffbd"))
		if not spell_targets.is_empty():
			await Spells.apply(self,attacker,spell_targets)
	else:
		if kind == MineVfx.Strike.THUNDER:
			_sfx.play_thunder()
		elif heavy:
			_sfx.play_anvil_forge()
		elif flight:
			_sfx.play_mine_hit(aim)
		else:
			_sfx.play_slash()
		var raw := _compute_elevation_damage(attacker, target, power)
		var damage := Focus.direct(attacker, target, raw)
		Focus.consume_direct(target)
		var is_crit := Focus.connect_hit(attacker)
		if is_crit:
			_sfx.play_crystal_crack()
			_vfx.critical_burst(goal)
			_spawn_floating_text(goal + Vector3.UP * 2.26, "暴击", Color("fff092"))
		elif damage < raw:
			_spawn_floating_text(goal + Vector3.UP * 2.26, "格挡 %d" % (raw - damage), Color("90dcff"))
		_apply_damage_and_knockback(attacker, target, direction, damage, use_skill and bool(attacker["knockback"]), use_skill, false)
		if not spell_targets.is_empty():
			await Spells.apply(self,attacker,spell_targets)
		if use_skill and attacker.has("restore"):
			Paths.on_hit(self,attacker)
			_refresh_unit_card()
		if _camera_rig != null:
			var shake_amp := 0.16 if is_crit else (0.125 if use_skill or heavy else 0.05)
			_camera_rig.shake(shake_amp, 0.19 if is_crit else 0.16)
			if is_crit or use_skill:
				_camera_rig.punch_fov(-1.65 if is_crit else -1.25, 0.18 if is_crit else 0.17)
		# Allow the first spark and stagger to appear before holding contact.
		await get_tree().create_timer(0.032).timeout
		await _do_hitstop(HITSTOP_SECONDS if (heavy or use_skill or is_crit) else 0.036)

	var recovery_time := 0.32 if use_skill or heavy else 0.24
	var recovery := create_tween().set_parallel()
	recovery.tween_property(actor, "global_position", origin, recovery_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	recovery.tween_method(_set_background_dim.bind(background), 0.84, 0.0, 0.17).set_delay(recovery_time - 0.17)
	var final_frame := frames - 1 if contact < frames - 1 else 0
	recovery.tween_method(animator.set_action_frame, contact, final_frame, recovery_time * 0.74).set_delay(recovery_time * 0.26)
	await recovery.finished
	animator.play_idle()
	if _camera_rig != null:
		_camera_rig.clear_action_focus()
	_active_indicator.visible = was_marked
	_turn_header.fold(false)
	_dock.fold(false)
	for bar in hidden_bars:
		if bar.get_parent().visible:
			bar.show()

func _set_background_dim(value: float, materials: Array[ShaderMaterial]) -> void:
	for mat in materials:
		mat.set_shader_parameter("spent_dim", value)

# Keep landing, occupancy, preview and extra damage on the same path.
func _can_push_to(cell: Vector2i, dest: Vector2i) -> bool:
	return (not _train or dest!=_train.cell) and not _is_barricade_cell(dest) and _is_in_bounds(dest) and _get_unit_at(dest).is_empty() and _board.get_cell_elevation(dest) <= _board.get_cell_elevation(cell)

func _knockback_plan(from: Vector2i, cell: Vector2i) -> Dictionary:
	var dest := cell + (cell - from).sign()
	if not _can_push_to(cell, dest):
		return {}
	var drop: int = _board.get_cell_elevation(cell) - _board.get_cell_elevation(dest)
	var burn := _hazard_damage(dest)
	var tag := "坠落" if burn == 0 else ("坠落灼烧" if drop > 0 else "灼烧")
	return {"first":dest, "end":dest, "damage":drop*12+burn, "tag":tag}

# A bounce is secondary damage. It cannot spend focus or trigger a second
# ice fracture. Use the non-heavy splash path to preserve death handling.
func _spell_echo(actor: Dictionary, foe: Dictionary, damage: int) -> void:
	var origin: Vector3 = actor.node.global_position
	_apply_damage_and_knockback(actor,foe,origin.direction_to(foe.node.global_position),damage,false,false,true)

func _show_damage(pos: Vector3, dmg: int, is_heavy: bool, _attacker: Dictionary, _target: Dictionary, _ultimate := false) -> void:
	if is_heavy and not _ultimate and _attacker.get("spell") in ["hearth","bastion"] and _popup:
		var cam := get_viewport().get_camera_3d()
		if cam:
			var caster: Vector3 = _attacker.node.global_position
			var left := cam.unproject_position(pos).x<cam.unproject_position(caster).x
			_popup.spawn_semantic(pos,"-%d!"%dmg,CombatPopup.Kind.CRIT_DAMAGE,Color.TRANSPARENT,"",left)
			return
	_spawn_floating_text(pos, "-" + str(dmg) + ("!" if is_heavy else ""), Color(1.0, 0.88, 0.36) if is_heavy else Color(1.0, 0.44, 0.34))

func _apply_damage_and_knockback(attacker: Dictionary, target: Dictionary, direction: Vector3, dmg: int, knockback: bool, is_heavy: bool, ultimate: bool = true) -> void:
	var victim: Node3D = target["node"]
	var hit_pos: Vector3 = victim.global_position
	if ultimate:
		_vfx.play_hit_impact(hit_pos)
	var anim: TacticsSpriteAnimator = target["animator"]
	if anim != null:
		anim.play_hurt(0.28)
	_flash_hit(victim, direction)

	target["hp"] = maxi(0, int(target["hp"]) - dmg)
	_update_hp_bar(target)
	_show_damage(hit_pos + Vector3.UP * 1.65, dmg, is_heavy, attacker, target, ultimate)

	if int(target["hp"]) == 0:
		_kill_unit(target)
		return

	if not knockback:
		return
	var plan := _knockback_plan(attacker.cell, target.cell)
	if plan.is_empty():
		return
	target.cell = plan.end
	var first: Vector3 = _board.grid_to_world(plan.first)
	var dest_world: Vector3 = _board.grid_to_world(plan.end)
	var slide: bool = plan.first != plan.end
	var push := create_tween()
	push.tween_method(func(t: float) -> void:
		var pos := hit_pos.lerp(first, 1.0 - pow(1.0 - t, 2.0))
		pos.y = lerpf(hit_pos.y, first.y, t * t) + 0.19 * sin(t * PI)
		victim.global_position = pos
	, 0.0, 1.0, 0.15 if slide else (0.26 if hit_pos.y > first.y else 0.17))
	if slide:
		push.tween_callback(_vfx.landing.bind(first))
		push.tween_property(victim, "global_position", dest_world, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if plan.damage > 0:
		push.tween_callback(func() -> void:
			_vfx.landing(dest_world)
			_sfx.play_mine_hit(true)
			if _camera_rig != null:
				_camera_rig.shake(0.14, 0.20)
			target.hp = maxi(0, target.hp - plan.damage)
			_update_hp_bar(target)
			_spawn_floating_text(dest_world + Vector3.UP * 1.9, "%s -%d!" % [plan.tag, plan.damage], Color("9efaff") if slide else Color("ff8f38"))
			if target.hp == 0:
				_kill_unit(target)
		)

func _kill_unit(target: Dictionary) -> void:
	target["alive"] = false
	var victim: Node3D = target["node"]
	var sprite := victim.get_node("Sprite3D") as Sprite3D
	var mat := sprite.material_override as ShaderMaterial
	target["hp_bar"].hide()
	_vfx.defeat(victim.global_position)
	var defeat := victim.create_tween()
	defeat.tween_method(func(amount: float) -> void:
		mat.set_shader_parameter("cinder_fade", amount)
	, 0.0, 1.0, 0.22)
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

func _run_enemy_ai() -> void:
	await get_tree().create_timer(0.48).timeout
	var nearest: Dictionary = {}
	var best_dist: int = 999
	for u: Dictionary in _units:
		if bool(u["alive"]) and str(u["team"]) == "player":
			var d: int = absi(u["cell"].x - _active_unit["cell"].x) + absi(u["cell"].y - _active_unit["cell"].y)
			if d < best_dist:
				best_dist = d
				nearest = u
	var control := Spells.take_control(_active_unit,_units)
	if not control.target.is_empty():
		nearest = control.target
		var offset: Vector2i = (_active_unit.cell-nearest.cell).abs()
		best_dist = offset.x+offset.y
	if _train and control.target.is_empty() and not nearest.is_empty() and best_dist>1:
		await _rush_wagon(control.rooted)
		_start_next_turn()
		return
	if nearest.is_empty():
		_start_next_turn()
		return
	var eff_rng: int = _get_effective_range(_active_unit, int(_active_unit["atk_range"]))
	if not control.rooted and best_dist > eff_rng:
		var reachable: Array[Vector2i] = _compute_reachable_bfs(_active_unit["cell"], int(_active_unit["move"]))
		var best_cell: Vector2i = _active_unit["cell"]
		var best_score: float = -9999.0
		for c: Vector2i in reachable:
			var d: int = absi(c.x - nearest["cell"].x) + absi(c.y - nearest["cell"].y)
			var elev_bonus: float = float(_board.get_cell_elevation(c)) * 0.8
			var score: float = -float(d) + elev_bonus - _hazard_damage(c) * 0.8
			if score > best_score:
				best_score = score
				best_cell = c
		if best_cell != _active_unit["cell"]:
			await _move_unit_smooth(_active_unit, best_cell)

	eff_rng = _get_effective_range(_active_unit, int(_active_unit["atk_range"]))
	var final_dist: int = absi(_active_unit["cell"].x - nearest["cell"].x) + absi(_active_unit["cell"].y - nearest["cell"].y)
	if final_dist <= eff_rng:
		await _execute_action(_active_unit, nearest, false)
	_start_next_turn()

func _open_ore_vent() -> void:
	_train.vent_resolved = true
	_train.grate.hide()
	var point: Vector3 = _board.grid_to_world(Train.VENT)
	if _get_unit_at(Train.VENT).is_empty():
		_spawn_unit("south_swarm","侧翼矿虫","扑向矿车","enemy","enemy_mine_beetle",Train.VENT,32,0,2,1,13,"啃咬",1,13,false,false)
		_vfx._spawn_debris(point,Color("b4663d"),Color("ffcf89"),10)
		_spawn_floating_text(point+Vector3.UP*1.5,"南侧来袭",Train.DANGER)
	else:
		_spawn_floating_text(point+Vector3.UP*1.5,"封住虫巢",Train.AQUA)

func _rush_wagon(rooted: bool) -> void:
	# A guard in contact intercepts a charge, including after the enemy moves.
	var foe := _active_unit
	var offset: Vector2i = (foe.cell-_train.cell).abs()
	var best := offset.x+offset.y
	var dest: Vector2i = foe.cell
	if not rooted and best>1:
		for c in _compute_reachable_bfs(foe.cell,foe.move):
			var delta: Vector2i = (c-_train.cell).abs()
			if delta.x+delta.y<best:
				best = delta.x+delta.y
				dest = c
		if dest!=foe.cell: await _move_unit_smooth(foe,dest)
	_train.refresh(_units,_round_num)
	for u: Dictionary in _units:
		if u.alive and u.team=="player" and Train.adjacent(u.cell,foe.cell):
			await _execute_action(foe,u,false)
			return
	if not Train.adjacent(foe.cell,_train.cell):return
	var point := _train.wagon.global_position
	var from: Vector3 = foe.node.global_position
	var lunge := create_tween()
	lunge.tween_property(foe.node,"global_position",from.lerp(point,0.27),0.13)
	lunge.tween_property(foe.node,"global_position",from,0.19)
	await get_tree().create_timer(0.13).timeout
	_vfx._spawn_debris(point+Vector3.UP*0.46,Color("a46445"),Color("ffc36e"),8)
	_spawn_floating_text(point+Vector3.UP*1.46,"车甲 −1",Train.DANGER)
	_camera_rig.shake(0.10,0.18)
	await _train.damage()

func _raise_lift(index:int) -> void:
	var bars:=_hide_overhead_bars()
	_hud_root.hide()
	_active_indicator.hide()
	_forecast_panel.hide()
	_turn_header.dismiss_announcement()
	_camera_rig.focus_dialogue(Rescue.POSITIONS[index]+Vector3(.11,1.62,0),-12.,16.,9.32,34.)
	_sfx.play_rail_signal()
	await get_tree().create_timer(.37).timeout
	_rescue.launch(index)
	_orders.refresh(_rescue.count())
	if _rescue.count()==2:
		_turn_header.objective_text="击败监矿官"
		_refresh_turn_bar()
	await get_tree().create_timer(1.44).timeout
	_camera_rig.clear_action_focus()
	for bar in bars:
		if bar.get_parent().visible:bar.show()
	_hud_root.show()
	_active_indicator.show()
	_sfx.play_turn_chime()
	_show_banner(("北笼" if index==0 else "南笼")+"抵达上层   ·   回流阀支援 +1",1.36)

func _check_battle_end() -> bool:
	if state==BattleState.VICTORY:return true
	var enemies_alive: int = 0
	var heroes_alive: int = 0
	for u: Dictionary in _units:
		if bool(u["alive"]):
			if str(u["team"]) == "enemy":
				enemies_alive += 1
			else:
				heroes_alive += 1
	var evacuation:=_rescue!=null and _rescue.count()==2
	if evacuation:
		for guard in _units:
			if guard.id=="captain" and guard.alive:evacuation=false
	if _train and (_train.hull<=0 or heroes_alive==0):
		_offer_retry(_battle_id,"车甲已破。贴住敌人拦截，或用嘲讽引开它。" if _train.hull<=0 else "护送队倒下了。留一人贴车，其余人向西拦截。")
		return true
	var won := enemies_alive==0 or (evacuation and heroes_alive>0)
	if _train:won = _train.steps==Train.LENGTH
	if won:
		state = BattleState.VICTORY
		_active_indicator.visible = false
		_clear_tile_highlights()
		_forecast_panel.visible = false
		_set_commands_enabled(false)
		_sfx.play_victory()
		_finish_mine_victory()
		return true
	if heroes_alive == 0:
		_offer_retry(_battle_id,"先升起两座吊笼，再集中攻击监矿官。" if _rescue else "利用高台增加射程，把重甲敌人击落至下层。")
		return true
	return false

func _finish_mine_victory() -> void:
	_hud_root.hide()
	_hide_overhead_bars()
	var levels := {}
	for id: String in GameState.party:
		levels[id] = GameState.party[id].level
	var title := "矿道夺还"
	var note := "巴尔多加入旅团"
	var experience := 280
	var coins := 380
	var materials := {"star_iron": 2}
	match _battle_id:
		"act1_spy_ambush":
			GameState.flags["spy_ambush_cleared"] = true
			GameState.set_quest_status("sq_spy", "ready")
			title = "密探击溃"
			note = "截获蜡封密函"
			experience = 180
			coins = 220
			materials = {"star_iron": 1}
		Train.ID:
			var run := GameState.ensure_depths_state()
			if run.active_run_tag!=Train.ID:
				GameState.clear_battle_return()
				SceneTransition.change_scene("res://scenes/world/act1_red_iron_town.tscn","委托已结束")
				return
			run.active_run_tag = "explore"
			GameState.flags[Train.BILL.flag] = true
			var intact := _train.hull==_train.capacity
			title = "星铁号抵达西站"
			note = "整车无损 · 追加一块星陨铁" if intact else "保住货物 · 剩余车甲 %d"%_train.hull
			experience = Train.BILL.exp
			coins = Train.BILL.gold
			materials = Train.BILL.materials.duplicate()
			if intact: materials.star_iron+=1
		"act1_vent_swarm", "act1_colossus_bounty":
			var bill: Dictionary = preload("res://scripts/GuildBoard.gd").BILLS[_battle_id]
			GameState.flags[bill.flag] = true
			var run := GameState.ensure_depths_state()
			if run.active_run_tag==_battle_id:run.active_run_tag = "explore"
			title = "井口肃清" if _battle_id=="act1_vent_swarm" else "悬赏达成"
			note = bill.title
			experience = bill.exp
			coins = bill.gold
			materials = bill.materials
		_:
			GameState.clear_battle_return()
			GameState.current_scene = "res://scenes/world/act1_red_iron_town.tscn"
			GameState.flags["mine_cleared"] = true
			if _rescue:
				var saved:=_rescue.count()
				GameState.flags["mine_early_crews"]=saved
				GameState.flags["mine_first_lift"] = _rescue.first_lift
				note="巴尔多加入   ·   熔炉支援 %d 次"%saved if saved else "清场后解救两笼   ·   巴尔多加入"
				for i in 2: _rescue.launch(i)
	var loot := GameState.add_materials(materials)
	GameState.grant_battle_rewards(experience, coins, _battle_id == "act1_mine_rescue")
	var result := MineResult.new()
	_ui_layer.add_child(result)
	result.present(title, "第 %d 回合  ·  %s" % [_round_num, note], "+%d EXP     ·     +%d 星币     ·     %s" % [experience, coins, loot], levels, _portraits)
	await result.finished
	if _battle_id == "act1_mine_rescue" and _story_mgr != null and FileAccess.file_exists("res://data/story/act1_mine_victory.json"):
		_hide_overhead_bars()
		_story_mgr.start_story("res://data/story/act1_mine_victory.json")
		await _story_mgr.sequence_finished
	if _battle_id in ["act1_vent_swarm", "act1_colossus_bounty",Train.ID] and GameState.battle_return_scene == "res://scenes/world/act1_red_iron_depths.tscn":
		if not GameState.battle_return_entry.is_empty():
			GameState.depths_entry_point = GameState.battle_return_entry
		GameState.clear_battle_return()
		SceneTransition.change_scene("res://scenes/world/act1_red_iron_depths.tscn", "返回三号井前室")
		return
	GameState.clear_battle_return()
	SceneTransition.change_scene("res://scenes/world/act1_red_iron_town.tscn","返回红铁镇")

func _offer_retry(job:String,hint:String) -> void:
	if _ui_layer.has_node("WorksRetry"):return
	_clear_hp_bar_previews()
	_spell_view.hide()
	_popup.hide()
	_hide_overhead_bars()
	_turn_header.dismiss_announcement()
	state=BattleState.INACTIVE
	_active_indicator.hide()
	_hud_root.hide()
	_clear_tile_highlights()
	_release_hitstop()
	var retry:=preload("res://scripts/WorksRetry.gd").new()
	_ui_layer.add_child(retry)
	retry.present(job,_round_num,hint,_battle_id=="act2_frostlake")

func _attach_hp_bar(node: Node3D, is_player: bool, tier: String = "normal", bar_y: float = 1.56, sp: int = 0) -> Hd2dOverheadHpBar:
	return Hd2dOverheadHpBar.attach(node, is_player, tier, bar_y, sp, 4)

func _update_hp_bar(u: Dictionary) -> void:
	_turn_header.update_health(u)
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

func _flash_hit(node: Node3D, hit_dir: Vector3 = Vector3.RIGHT) -> void:
	var sprite: Sprite3D = node.get_node_or_null("Sprite3D") as Sprite3D
	if sprite == null:
		return
	var mat: ShaderMaterial = sprite.material_override as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(&"hit_flash", 1.0)
		var recoil: Tween = create_tween()
		recoil.tween_method(func(value: float) -> void: mat.set_shader_parameter(&"hit_flash", value), 1.0, 0.0, 0.15)
	var rest: Vector3 = sprite.position
	var local_dir := Vector3(hit_dir.x, 0.0, hit_dir.z).normalized()
	var stagger: Tween = create_tween()
	stagger.tween_property(sprite, "position", rest + local_dir * 0.21, 0.05)
	stagger.tween_property(sprite, "position", rest, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _spawn_floating_text(world_pos: Vector3, txt: String, col: Color) -> void:
	if _popup != null:
		_popup.spawn(world_pos, txt, col)

func _show_banner(txt: String, duration: float, skill: bool = false) -> void:
	_turn_header.dismiss_announcement()
	if _banner_tween != null:
		_banner_tween.kill()
	if skill:
		_banner_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
		var span := clampf(0.5 * _banner_lbl.get_theme_font("font").get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, _banner_lbl.get_theme_font_size("font_size")).x + 42., 155., 280.)
		_banner_panel.offset_left = -span
		_banner_panel.offset_right = span
		_banner_panel.offset_top = 42.0
		_banner_panel.offset_bottom = 100.0
	else:
		_banner_panel.set_anchors_preset(Control.PRESET_CENTER)
		_banner_panel.offset_left = -330
		_banner_panel.offset_right = 330
		_banner_panel.offset_top = -46
		_banner_panel.offset_bottom = 46
	_banner_lbl.text = txt
	_banner_panel.visible = true
	_banner_panel.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner_panel, "modulate:a", 1.0, 0.18)
	_banner_tween.tween_interval(duration)
	_banner_tween.tween_property(_banner_panel, "modulate:a", 0.0, 0.24)
	_banner_tween.tween_callback(_banner_panel.hide)
