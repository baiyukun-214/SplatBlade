extends Node3D
class_name WildernessBattleManager

# Free-Roam Wilderness Battle Manager supporting:
# 1) "mob" mode: Random wilderness monster pack farming for Star Iron / Frost Core / Dragon Scale materials
# 2) "dragon_boss" mode: High-Difficulty World Boss — Colossal Elder Astral Dragon Valhara (320 HP)
#    -> Defeating Valhara unlocks the Dragon Pact skill!
# 3) "🐉 龙契降临 · 苍穹龙息" (Dragon Pact Skill):
#    Summons the giant 3D Astral Dragon into the sky to blast all enemies AND grant the whole party
#    a 2-turn +35% ATK + HP/SP heal Dragon-Aegis Buff!

const HITSTOP_SECONDS: float = 0.065
const ULT_HITSTOP_SECONDS: float = 0.095
const CONTACT_FRAME: int = 3

enum BattleState { INACTIVE, PLAYER_COMMAND, PLAYER_MOVE, PLAYER_TARGET, ANIMATING, ENEMY_TURN, VICTORY }

@export var camera_rig_path: NodePath
@export var story_manager_path: NodePath
@export var font_resource: Font

var state: BattleState = BattleState.INACTIVE
var _camera_rig: Hd2dCameraRig
var _story_mgr: StoryDialogueManager
var _sfx: SfxManager
var _vfx: Hd2dCombatVfx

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
var _boss_panel: PanelContainer
var _boss_hp_bar: ProgressBar
var _boss_hp_lbl: Label
var _buff_lbl: Label
var _round_lbl: Label
var _turn_bar_box: HBoxContainer
var _left_panel: PanelContainer
var _unit_portrait: TextureRect
var _unit_name_lbl: Label
var _unit_role_lbl: Label
var _unit_hp_bar: ProgressBar
var _unit_hp_lbl: Label
var _unit_sp_bar: ProgressBar
var _unit_sp_lbl: Label
var _unit_stats_lbl: Label

var _forecast_panel: PanelContainer
var _forecast_title_lbl: Label
var _forecast_hp_bar: ProgressBar
var _forecast_hp_lbl: Label
var _forecast_dmg_lbl: Label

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

	# Dragon World Boss Top HP Bar
	_boss_panel = PanelContainer.new()
	_boss_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_panel.offset_left = -430
	_boss_panel.offset_right = 430
	_boss_panel.offset_top = 10
	_boss_panel.offset_bottom = 68
	_boss_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.08, 0.16, 0.94), Color(0.56, 0.92, 1.0, 0.94)))
	_boss_panel.visible = _is_dragon_boss
	_hud_root.add_child(_boss_panel)
	var bv: VBoxContainer = VBoxContainer.new()
	bv.add_theme_constant_override("separation", 4)
	_boss_panel.add_child(bv)
	var bh: HBoxContainer = HBoxContainer.new()
	bv.add_child(bh)
	var btitle: Label = _make_label("🐉 世界 BOSS · 苍穹星龙 瓦尔哈拉（古龙试炼）", 23, Color(0.72, 0.96, 1.0, 1.0))
	btitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boss_hp_lbl = _make_label("320 / 320", 20, Color(0.95, 0.98, 1.0, 1.0))
	bh.add_child(btitle)
	bh.add_child(_boss_hp_lbl)
	_boss_hp_bar = _make_progress_bar(Color(0.32, 0.80, 1.0, 1.0), 14)
	_boss_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bv.add_child(_boss_hp_bar)

	# Top Turn Bar
	var top_panel: PanelContainer = PanelContainer.new()
	top_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_panel.offset_left = -540
	top_panel.offset_right = 540
	top_panel.offset_top = 74 if _is_dragon_boss else 14
	top_panel.offset_bottom = top_panel.offset_top + 64
	top_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.06, 0.11, 0.88), Color(0.76, 0.86, 1.0, 0.72)))
	_hud_root.add_child(top_panel)

	var th: HBoxContainer = HBoxContainer.new()
	th.alignment = BoxContainer.ALIGNMENT_CENTER
	th.add_theme_constant_override("separation", 10)
	top_panel.add_child(th)
	_round_lbl = _make_label("回合 1\n野外遭遇", 19, Color(0.84, 0.94, 1.0, 0.96))
	_round_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	th.add_child(_round_lbl)
	_turn_bar_box = HBoxContainer.new()
	_turn_bar_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_turn_bar_box.add_theme_constant_override("separation", 6)
	th.add_child(_turn_bar_box)

	# Dragon-Aegis Buff Strip
	_buff_lbl = _make_label("", 21, Color(1.0, 0.90, 0.46, 1.0))
	_buff_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_buff_lbl.offset_left = -360
	_buff_lbl.offset_right = 360
	_buff_lbl.offset_top = top_panel.offset_bottom + 6
	_buff_lbl.offset_bottom = _buff_lbl.offset_top + 28
	_buff_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_root.add_child(_buff_lbl)

	# Forecast Panel
	_forecast_panel = PanelContainer.new()
	_forecast_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_forecast_panel.offset_left = -350
	_forecast_panel.offset_right = -24
	_forecast_panel.offset_top = 144
	_forecast_panel.offset_bottom = 276
	_forecast_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.06, 0.12, 0.92), Color(0.68, 0.88, 1.0, 0.80)))
	_forecast_panel.visible = false
	_hud_root.add_child(_forecast_panel)
	var fv: VBoxContainer = VBoxContainer.new()
	fv.add_theme_constant_override("separation", 5)
	_forecast_panel.add_child(fv)
	_forecast_title_lbl = _make_label("", 23, Color(0.84, 0.96, 1.0, 1.0))
	_forecast_hp_bar = _make_progress_bar(Color(0.92, 0.30, 0.36, 1.0), 14)
	_forecast_hp_lbl = _make_label("", 20, Color(0.92, 0.94, 0.98, 0.95))
	_forecast_dmg_lbl = _make_label("", 21, Color(1.0, 0.84, 0.42, 1.0))
	fv.add_child(_forecast_title_lbl)
	fv.add_child(_forecast_hp_bar)
	fv.add_child(_forecast_hp_lbl)
	fv.add_child(_forecast_dmg_lbl)

	# Active Unit Card
	_left_panel = PanelContainer.new()
	_left_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_left_panel.offset_left = 28
	_left_panel.offset_right = 470
	_left_panel.offset_top = -182
	_left_panel.offset_bottom = -22
	_left_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.06, 0.11, 0.92), Color(0.64, 0.88, 1.0, 0.80)))
	_hud_root.add_child(_left_panel)
	var lh: HBoxContainer = HBoxContainer.new()
	lh.add_theme_constant_override("separation", 16)
	_left_panel.add_child(lh)
	_unit_portrait = TextureRect.new()
	_unit_portrait.custom_minimum_size = Vector2(108, 108)
	_unit_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_unit_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lh.add_child(_unit_portrait)
	var ib: VBoxContainer = VBoxContainer.new()
	ib.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ib.alignment = BoxContainer.ALIGNMENT_CENTER
	ib.add_theme_constant_override("separation", 5)
	lh.add_child(ib)
	var nr: HBoxContainer = HBoxContainer.new()
	nr.add_theme_constant_override("separation", 10)
	_unit_name_lbl = _make_label("", 26, Color(1.0, 0.90, 0.58, 1.0))
	_unit_role_lbl = _make_label("", 20, Color(0.78, 0.84, 0.92, 0.92))
	nr.add_child(_unit_name_lbl)
	nr.add_child(_unit_role_lbl)
	ib.add_child(nr)
	var hr: HBoxContainer = HBoxContainer.new()
	hr.add_theme_constant_override("separation", 8)
	_unit_hp_bar = _make_progress_bar(Color(0.28, 0.86, 0.54, 1.0), 14)
	_unit_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unit_hp_lbl = _make_label("", 20, Color(0.95, 0.96, 1.0, 1.0))
	hr.add_child(_make_label("HP", 20, Color(0.65, 0.96, 0.75, 1.0)))
	hr.add_child(_unit_hp_bar)
	hr.add_child(_unit_hp_lbl)
	ib.add_child(hr)
	var sr: HBoxContainer = HBoxContainer.new()
	sr.add_theme_constant_override("separation", 8)
	_unit_sp_bar = _make_progress_bar(Color(0.32, 0.78, 1.0, 1.0), 12)
	_unit_sp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unit_sp_lbl = _make_label("", 20, Color(0.68, 0.92, 1.0, 1.0))
	sr.add_child(_make_label("SP", 20, Color(0.60, 0.88, 1.0, 1.0)))
	sr.add_child(_unit_sp_bar)
	sr.add_child(_unit_sp_lbl)
	ib.add_child(sr)
	_unit_stats_lbl = _make_label("", 20, Color(0.86, 0.88, 0.94, 0.92))
	ib.add_child(_unit_stats_lbl)

	# Command Menu (Includes dedicated 🐉 Dragon Pact Summon Skill!)
	var cmd_panel: PanelContainer = PanelContainer.new()
	cmd_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cmd_panel.offset_left = -410
	cmd_panel.offset_right = -28
	cmd_panel.offset_top = -292
	cmd_panel.offset_bottom = -22
	cmd_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.06, 0.11, 0.92), Color(0.64, 0.88, 1.0, 0.80)))
	_hud_root.add_child(cmd_panel)
	var cb: VBoxContainer = VBoxContainer.new()
	cb.alignment = BoxContainer.ALIGNMENT_CENTER
	cb.add_theme_constant_override("separation", 5)
	cmd_panel.add_child(cb)

	_btn_move = _make_cmd_button("移 动", _icons.get("move", null) as Texture2D)
	_btn_attack = _make_cmd_button("普 通 攻 击", _icons.get("attack", null) as Texture2D)
	_btn_skill = _make_cmd_button("专 属 技 能 (2 SP)", _icons.get("skill", null) as Texture2D)
	_btn_dragon = _make_cmd_button("🐉 龙契降临 · 苍穹龙息 (2 SP)", _icons.get("dragon", null) as Texture2D)
	_btn_dragon.add_theme_color_override("font_color", Color(0.66, 0.96, 1.0, 1.0))
	_btn_wait = _make_cmd_button("待 机 结 束", _icons.get("wait", null) as Texture2D)
	_btn_move.pressed.connect(_on_cmd_move)
	_btn_attack.pressed.connect(_on_cmd_attack)
	_btn_skill.pressed.connect(_on_cmd_skill)
	_btn_dragon.pressed.connect(_on_cmd_dragon_pact)
	_btn_wait.pressed.connect(_on_cmd_wait)
	cb.add_child(_btn_move)
	cb.add_child(_btn_attack)
	cb.add_child(_btn_skill)
	cb.add_child(_btn_dragon)
	cb.add_child(_btn_wait)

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
	uv.add_child(_make_label("🐉  古 龙 共 鸣  ·  DRAGON PACT  🐉", 23, Color(0.68, 0.96, 1.0, 0.98)))
	_ult_title_lbl = _make_label("苍穹星龙 · 瓦尔哈拉降临", 44, Color(1.0, 0.90, 0.50, 1.0))
	_ult_quote_lbl = _make_label("「星穹古龙回应了契约——苍穹龙息打击全敌，并赐予全队龙威护佑！」", 24, Color(0.94, 0.98, 1.0, 0.96))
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

func _make_progress_bar(fill_col: Color, h: int) -> ProgressBar:
	var pb: ProgressBar = ProgressBar.new()
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(120, h)
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.10, 0.16, 0.95)
	bg.border_color = Color(0.42, 0.56, 0.72, 0.65)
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

func _make_cmd_button(txt: String, icon_tex: Texture2D) -> Button:
	var b: Button = Button.new()
	b.text = "  " + txt
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.expand_icon = true
	b.custom_minimum_size = Vector2(0, 54)
	if icon_tex != null:
		b.icon = icon_tex
	b.add_theme_color_override("font_color", Color(0.94, 0.96, 1.0, 1.0))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.90, 0.52, 1.0))
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.46, 0.50, 0.65))
	b.add_theme_font_size_override("font_size", 23)
	if font_resource != null:
		b.add_theme_font_override("font", font_resource)
	return b

func _start_wilderness_battle() -> void:
	if _camera_rig != null:
		_camera_rig.set_mode(Hd2dCameraRig.Mode.TACTICS)
	var bgm: Node = get_node_or_null("/root/BgmManager")
	if bgm != null and bgm.has_method("play_track"):
		bgm.call("play_track", "dragon_boss" if _is_dragon_boss else "battle")

	# Spawn recruited heroes (Ash, Lyra, Mia + Baldo/Luna if recruited)
	_spawn_unit("ash", "艾什", "碎星剑士", "player", "hero_ash", Vector2i(8, 2), GameState.get_hero_max_hp("ash"), 3, 4, 1, GameState.get_hero_atk("ash"), "碎星斩(击退)", 1, GameState.get_hero_atk("ash") + 10, true, false)
	_spawn_unit("lyra", "莱拉", "元素术师", "player", "hero_lyra", Vector2i(9, 1), GameState.get_hero_max_hp("lyra"), 3, 3, 3, GameState.get_hero_atk("lyra"), "苍雷术(远程)", 4, GameState.get_hero_atk("lyra") + 15, false, false)
	_spawn_unit("mia", "米娅", "星光咏者", "player", "hero_mia", Vector2i(9, 4), GameState.get_hero_max_hp("mia"), 3, 3, 2, GameState.get_hero_atk("mia"), "星光愈合", 3, 38, false, true)
	if bool(GameState.party.get("baldo", {}).get("recruited", false)):
		_spawn_unit("baldo", "巴尔多", "重装锻造盾卫", "player", "hero_baldo", Vector2i(7, 3), GameState.get_hero_max_hp("baldo"), 3, 3, 1, GameState.get_hero_atk("baldo"), "裂地重锤(击退)", 1, GameState.get_hero_atk("baldo") + 9, true, false)
	if bool(GameState.party.get("luna", {}).get("recruited", false)):
		_spawn_unit("luna", "露娜", "苍风游侠", "player", "hero_luna", Vector2i(9, 2), GameState.get_hero_max_hp("luna"), 3, 4, 4, GameState.get_hero_atk("luna"), "贯霜长箭", 4, GameState.get_hero_atk("luna") + 13, false, false)

	if _is_dragon_boss:
		# Colossal Elder Astral Dragon Boss (320 HP, 4.5m tall!) + 2 Dragon Sentinels
		_spawn_unit("valhara", "苍穹星龙 瓦尔哈拉", "星穹古龙 [世界 BOSS]", "enemy", "dragon_astral_valhara", Vector2i(1, 2), 320, 0, 3, 3, 24, "苍穹星息", 4, 30, false, false, true)
		_spawn_unit("drake_1", "星龙晶卫·左", "古龙护卫", "enemy", "enemy_frost_wraith", Vector2i(3, 1), 62, 0, 3, 1, 15, "晶爪斩", 1, 19, false, false)
		_spawn_unit("drake_2", "星龙晶卫·右", "古龙护卫", "enemy", "enemy_frost_wraith", Vector2i(3, 4), 62, 0, 3, 2, 15, "星晶箭", 2, 19, false, false)
		_refresh_boss_bar()
		if _story_mgr != null and FileAccess.file_exists("res://data/story/wilderness_dragon_intro.json"):
			_story_mgr.start_story("res://data/story/wilderness_dragon_intro.json")
			await _story_mgr.sequence_finished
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
	_show_banner("🐉 世界 BOSS 试炼 · 苍穹星龙 瓦尔哈拉 🐉" if _is_dragon_boss else "⚔ 野外遭遇战 · 击败魔物获取锻造素材 ⚔", 1.4)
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

	var dragon_3d: AstralDragon3D = null
	var animator: TacticsSpriteAnimator = null
	if is_dragon:
		dragon_3d = AstralDragon3D.new()
		dragon_3d.name = "Dragon3D"
		dragon_3d.dragon_scale = 0.86
		dragon_3d.hover_height = 2.45
		root.add_child(dragon_3d)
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

	var hp_bar: Node3D = _attach_hp_bar(root, team == "player", is_dragon)
	_units.append({
		"id": id,
		"name": uname,
		"role": role,
		"team": team,
		"is_dragon": is_dragon,
		"dragon_3d": dragon_3d,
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
		"alive": true,
	})

func _get_dragon_unit() -> Dictionary:
	for u: Dictionary in _units:
		if bool(u.get("is_dragon", false)):
			return u
	return {}

func _refresh_boss_bar() -> void:
	var d: Dictionary = _get_dragon_unit()
	if d.is_empty():
		_boss_panel.visible = false
		return
	_boss_panel.visible = true
	_boss_hp_bar.max_value = int(d["max_hp"])
	_boss_hp_bar.value = int(d["hp"])
	_boss_hp_lbl.text = str(d["hp"]) + " / " + str(d["max_hp"])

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
		_update_mouse_hover_3d()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.physical_keycode == KEY_F7:
			get_tree().change_scene_to_file("res://scenes/world/act_wilderness_frontier.tscn")
			return
	if state == BattleState.PLAYER_MOVE or state == BattleState.PLAYER_TARGET:
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				_update_mouse_hover_3d()
				if _is_in_bounds(_hovered_cell):
					_on_cell_clicked(_hovered_cell)
			elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
				state = BattleState.PLAYER_COMMAND
				_clear_tile_highlights()

func _is_in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.x < RedIronMineBuilder.GRID_W and c.y >= 0 and c.y < RedIronMineBuilder.GRID_H

func _update_mouse_hover_3d() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var mpos: Vector2 = get_viewport().get_mouse_position()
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
	if _is_in_bounds(best_cell):
		_hovered_cell = best_cell
		_hover_cursor.visible = true
		_hover_cursor.position = RedIronMineBuilder.grid_to_world(best_cell) + Vector3(0.0, 0.06, 0.0)
		_update_forecast_card(best_cell)
	else:
		_hovered_cell = Vector2i(-1, -1)
		_hover_cursor.visible = false
		_forecast_panel.visible = false

func _compute_damage(attacker: Dictionary, base_pow: int) -> int:
	var dmg: float = float(base_pow)
	if str(attacker["team"]) == "player" and _dragon_buff_turns > 0:
		dmg *= 1.35
	return int(round(dmg))

func _compute_reachable_bfs(start: Vector2i, move_range: int) -> Array[Vector2i]:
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
			visited[nxt] = dist + 1
			queue.append(nxt)
			result.append(nxt)
	return result

func _get_unit_at(cell: Vector2i) -> Dictionary:
	for u: Dictionary in _units:
		if bool(u["alive"]) and u["cell"] == cell:
			return u
	return {}

func _start_next_turn() -> void:
	if _check_battle_end():
		return
	var prev_idx: int = _turn_idx
	var safety: int = 0
	while safety < _units.size():
		_turn_idx = _turn_idx % _units.size()
		if bool(_units[_turn_idx]["alive"]):
			break
		_turn_idx += 1
		safety += 1
	if _turn_idx < prev_idx:
		_round_num += 1
		if _dragon_buff_turns > 0:
			_dragon_buff_turns -= 1

	_active_unit = _units[_turn_idx]
	_turn_idx = (_turn_idx + 1) % _units.size()
	_has_moved = false
	_active_unit["sp"] = mini(int(_active_unit["max_sp"]), int(_active_unit["sp"]) + 1)

	var is_hero: bool = (str(_active_unit["team"]) == "player")
	_refresh_turn_bar()
	_refresh_unit_card()
	_refresh_boss_bar()
	_buff_lbl.text = ("🐉 龙威护佑生效中：全队攻击 +35%（剩余 " + str(_dragon_buff_turns) + " 回合）") if _dragon_buff_turns > 0 else ""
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
		for c: Vector2i in _reachable_cells:
			_set_tile_mat(c, _mat_tile_move)
	else:
		state = BattleState.ENEMY_TURN
		_set_commands_enabled(false)
		_run_enemy_ai()

func _refresh_turn_bar() -> void:
	_round_lbl.text = "回合 " + str(_round_num) + ("\n古龙试炼" if _is_dragon_boss else "\n野外刷材")
	for c: Node in _turn_bar_box.get_children():
		c.queue_free()
	var ordered: Array[Dictionary] = [_active_unit]
	var cur_pos: int = _turn_idx
	for _i: int in range(_units.size()):
		var u: Dictionary = _units[cur_pos % _units.size()]
		cur_pos += 1
		if bool(u["alive"]) and str(u["id"]) != str(_active_unit["id"]):
			ordered.append(u)
	for idx: int in range(mini(ordered.size(), 7)):
		var u: Dictionary = ordered[idx]
		var is_cur: bool = (idx == 0)
		var slot: PanelContainer = PanelContainer.new()
		slot.add_theme_stylebox_override("panel", _make_panel_style(Color(0.14, 0.16, 0.26, 0.94) if is_cur else Color(0.06, 0.08, 0.14, 0.86), Color(0.68, 0.96, 1.0, 1.0) if is_cur else Color(0.45, 0.56, 0.72, 0.72)))
		var lbl: Label = _make_label(("▶ " if is_cur else "") + str(u["name"]), 14 if is_cur else 12, Color(1.0, 0.92, 0.58, 1.0) if is_cur else Color(0.88, 0.92, 0.98, 0.90))
		slot.add_child(lbl)
		_turn_bar_box.add_child(slot)

func _refresh_unit_card() -> void:
	var uid: String = str(_active_unit["id"])
	var is_hero: bool = (str(_active_unit["team"]) == "player")
	_unit_name_lbl.text = str(_active_unit["name"])
	_unit_role_lbl.text = "· " + str(_active_unit["role"])
	_unit_hp_bar.max_value = int(_active_unit["max_hp"])
	_unit_hp_bar.value = int(_active_unit["hp"])
	_unit_hp_lbl.text = str(_active_unit["hp"]) + "/" + str(_active_unit["max_hp"])
	_unit_sp_bar.max_value = int(_active_unit["max_sp"])
	_unit_sp_bar.value = int(_active_unit["sp"])
	_unit_sp_lbl.text = str(_active_unit["sp"]) + "/" + str(_active_unit["max_sp"])
	_unit_stats_lbl.text = "移动 " + str(_active_unit["move"]) + " · 射程 " + str(_active_unit["atk_range"]) + " · 攻击 " + str(_compute_damage(_active_unit, int(_active_unit["atk_dmg"])))
	_unit_portrait.texture = _portraits.get("dragon" if bool(_active_unit.get("is_dragon", false)) else (uid if is_hero else "enemy"), _portraits.get("enemy", null)) as Texture2D
	_btn_skill.text = "  " + str(_active_unit["skill_name"]) + " (2 SP)"
	var pact_unlocked: bool = bool(GameState.flags.get("dragon_pact_unlocked", false))
	_btn_dragon.text = ("  🐉 龙契降临 · 苍穹龙息 Lv." + str(maxi(1, GameState.dragon_pact_level)) + " (2 SP)") if pact_unlocked else "  🔒 龙契未觉醒（击败苍穹星龙解锁）"

func _set_commands_enabled(enabled: bool) -> void:
	var sp_val: int = int(_active_unit.get("sp", 0))
	var is_hero: bool = (str(_active_unit.get("team", "")) == "player")
	var pact_unlocked: bool = bool(GameState.flags.get("dragon_pact_unlocked", false))
	_btn_move.disabled = (not enabled) or _has_moved
	_btn_attack.disabled = not enabled
	_btn_skill.disabled = (not enabled) or sp_val < 2
	_btn_dragon.disabled = (not enabled) or (not is_hero) or (not pact_unlocked) or sp_val < 2
	_btn_wait.disabled = not enabled

func _on_cmd_move() -> void:
	if (state != BattleState.PLAYER_COMMAND and state != BattleState.PLAYER_TARGET) or _has_moved:
		return
	_sfx.play_ui_move()
	state = BattleState.PLAYER_MOVE
	_reachable_cells = _compute_reachable_bfs(_active_unit["cell"], int(_active_unit["move"]))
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
	if int(_active_unit["sp"]) < 2 or not bool(GameState.flags.get("dragon_pact_unlocked", false)):
		return
	state = BattleState.ANIMATING
	_clear_tile_highlights()
	_forecast_panel.visible = false
	_set_commands_enabled(false)
	await _execute_dragon_pact(_active_unit)
	_start_next_turn()

func _on_cmd_wait() -> void:
	if state == BattleState.ANIMATING or state == BattleState.ENEMY_TURN:
		return
	_sfx.play_ui_move()
	_clear_tile_highlights()
	_forecast_panel.visible = false
	_start_next_turn()

func _execute_dragon_pact(caster: Dictionary) -> void:
	caster["sp"] = maxi(0, int(caster["sp"]) - 2)
	_refresh_unit_card()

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
	for u: Dictionary in _units:
		if bool(u["alive"]):
			var p: Vector3 = (u["node"] as Node3D).global_position
			if str(u["team"]) == "enemy":
				enemy_pos.append(p)
			else:
				ally_pos.append(p)
	var center: Vector3 = RedIronMineBuilder.grid_to_world(Vector2i(4, 2))
	_vfx.play_dragon_summon(center, enemy_pos, ally_pos)
	await get_tree().create_timer(0.40).timeout
	_sfx.play_thunder()
	if _camera_rig != null:
		_camera_rig.shake(0.65, 0.48)

	var breath_dmg: int = 38 + maxi(1, GameState.dragon_pact_level) * 8
	for u: Dictionary in _units:
		if bool(u["alive"]) and str(u["team"]) == "enemy":
			_apply_damage(u, breath_dmg, true)

	# Grant 2-Turn Dragon-Aegis Buff (+35% ATK) + Heal 25 HP + 1 SP to all living allies!
	_dragon_buff_turns = 2
	for u: Dictionary in _units:
		if bool(u["alive"]) and str(u["team"]) == "player":
			u["hp"] = mini(int(u["max_hp"]), int(u["hp"]) + 25)
			u["sp"] = mini(int(u["max_sp"]), int(u["sp"]) + 1)
			_update_hp_bar(u)
			_spawn_floating_text((u["node"] as Node3D).global_position + Vector3.UP * 1.85, "🐉 龙威 ATK+35%  +25HP", Color(0.70, 0.96, 1.0))

	await _do_hitstop(ULT_HITSTOP_SECONDS)
	await get_tree().create_timer(0.75).timeout

func _enter_target_mode(mode_name: String, rng: int, is_heal: bool) -> void:
	state = BattleState.PLAYER_TARGET
	_active_skill_mode = mode_name
	_targetable_cells.clear()
	_clear_tile_highlights()
	var origin: Vector2i = _active_unit["cell"]
	for x: int in range(RedIronMineBuilder.GRID_W):
		for z: int in range(RedIronMineBuilder.GRID_H):
			var c: Vector2i = Vector2i(x, z)
			var dist: int = absi(x - origin.x) + absi(z - origin.y)
			if dist > 0 and dist <= rng:
				_targetable_cells.append(c)
				_set_tile_mat(c, _mat_tile_heal if is_heal else _mat_tile_attack)

func _set_tile_mat(c: Vector2i, mat: Material) -> void:
	if _is_in_bounds(c):
		var mi: MeshInstance3D = _tile_meshes[c.x][c.y] as MeshInstance3D
		mi.material_override = mat

func _clear_tile_highlights() -> void:
	for x: int in range(RedIronMineBuilder.GRID_W):
		for z: int in range(RedIronMineBuilder.GRID_H):
			_set_tile_mat(Vector2i(x, z), _mat_tile_base)
	_hover_cursor.visible = false

func _update_forecast_card(cell: Vector2i) -> void:
	var target: Dictionary = _get_unit_at(cell)
	if target.is_empty():
		_forecast_panel.visible = false
		return
	_forecast_panel.visible = true
	_forecast_title_lbl.text = str(target["name"])
	_forecast_hp_bar.max_value = int(target["max_hp"])
	_forecast_hp_bar.value = int(target["hp"])
	_forecast_hp_lbl.text = "HP  " + str(target["hp"]) + " / " + str(target["max_hp"])
	if state == BattleState.PLAYER_TARGET and cell in _targetable_cells:
		var use_sk: bool = (_active_skill_mode == "skill")
		var base_pow: int = int(_active_unit["skill_pow"]) if use_sk else int(_active_unit["atk_dmg"])
		if use_sk and bool(_active_unit["is_heal"]):
			_forecast_dmg_lbl.text = "预计恢复：+" + str(base_pow) + " HP"
		else:
			_forecast_dmg_lbl.text = "预计伤害：-" + str(_compute_damage(_active_unit, base_pow))
	else:
		_forecast_dmg_lbl.text = "攻击 " + str(target["atk_dmg"])

func _on_cell_clicked(cell: Vector2i) -> void:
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
		_forecast_panel.visible = false
		_set_commands_enabled(false)
		await _execute_action(_active_unit, target, _active_skill_mode == "skill")
		_start_next_turn()

func _move_unit_smooth(u: Dictionary, dest: Vector2i) -> void:
	var node: Node3D = u["node"]
	var animator: TacticsSpriteAnimator = u["animator"]
	var start_pos: Vector3 = node.global_position
	var end_pos: Vector3 = RedIronMineBuilder.grid_to_world(dest)
	if animator != null:
		animator.play_walk(end_pos - start_pos)
	u["cell"] = dest
	var tw: Tween = create_tween()
	tw.tween_property(node, "global_position", end_pos, 0.36).set_trans(Tween.TRANS_SINE)
	await tw.finished
	if animator != null:
		animator.play_idle()

func _execute_action(attacker: Dictionary, target: Dictionary, use_skill: bool) -> void:
	var actor: Node3D = attacker["node"]
	var victim: Node3D = target["node"]
	var origin: Vector3 = actor.global_position
	var direction: Vector3 = origin.direction_to(victim.global_position)
	var animator: TacticsSpriteAnimator = attacker["animator"]
	if use_skill and str(attacker["team"]) == "player":
		attacker["sp"] = maxi(0, int(attacker["sp"]) - 2)
		_refresh_unit_card()
	if animator != null:
		animator.play_action_auto(direction, str(attacker["id"]) in ["lyra", "mia"], TacticsSpriteAnimator.ACTION_FPS)
	elif bool(attacker.get("is_dragon", false)):
		var d3d: AstralDragon3D = attacker.get("dragon_3d", null) as AstralDragon3D
		if d3d != null:
			d3d.play_roar(1.1)
	await get_tree().create_timer(0.24).timeout

	var base_pow: int = int(attacker["skill_pow"]) if use_skill else int(attacker["atk_dmg"])
	if use_skill and bool(attacker["is_heal"]):
		_sfx.play_heal()
		_vfx.play_starlight_heal(victim.global_position)
		target["hp"] = mini(int(target["max_hp"]), int(target["hp"]) + base_pow)
		_update_hp_bar(target)
		_spawn_floating_text(victim.global_position + Vector3.UP * 1.65, "+" + str(base_pow), Color(0.45, 1.0, 0.66))
	else:
		var dmg: int = _compute_damage(attacker, base_pow)
		if bool(attacker.get("is_dragon", false)):
			_sfx.play_thunder()
			_vfx.play_azure_thunder(origin, victim.global_position)
		else:
			_sfx.play_slash()
			_vfx.play_shatter_slash(victim.global_position) if use_skill else _vfx.play_basic_slash(victim.global_position)
		if _camera_rig != null:
			_camera_rig.shake(0.32 if use_skill else 0.16, 0.24)
		_apply_damage(target, dmg, use_skill)
		await _do_hitstop(HITSTOP_SECONDS)

	await get_tree().create_timer(0.24).timeout
	if animator != null:
		animator.play_idle()

func _apply_damage(target: Dictionary, dmg: int, is_heavy: bool) -> void:
	var victim: Node3D = target["node"]
	var anim: TacticsSpriteAnimator = target["animator"]
	if anim != null:
		anim.play_hurt(0.28)
	elif bool(target.get("is_dragon", false)):
		var d3d: AstralDragon3D = target.get("dragon_3d", null) as AstralDragon3D
		if d3d != null:
			d3d.play_roar(0.55)
	_vfx.play_hit_impact(victim.global_position)
	target["hp"] = maxi(0, int(target["hp"]) - dmg)
	_update_hp_bar(target)
	_refresh_boss_bar()
	_spawn_floating_text(victim.global_position + Vector3.UP * (3.2 if bool(target.get("is_dragon", false)) else 1.65), "-" + str(dmg) + ("!" if is_heavy else ""), Color(1.0, 0.88, 0.36) if is_heavy else Color(1.0, 0.44, 0.34))
	if int(target["hp"]) == 0:
		target["alive"] = false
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

func _run_enemy_ai() -> void:
	await get_tree().create_timer(0.45).timeout
	var nearest: Dictionary = {}
	var best_dist: int = 999
	for u: Dictionary in _units:
		if bool(u["alive"]) and str(u["team"]) == "player":
			var d: int = absi(u["cell"].x - _active_unit["cell"].x) + absi(u["cell"].y - _active_unit["cell"].y)
			if d < best_dist:
				best_dist = d
				nearest = u
	if nearest.is_empty():
		_start_next_turn()
		return
	var rng: int = int(_active_unit["atk_range"])
	if best_dist > rng:
		var reachable: Array[Vector2i] = _compute_reachable_bfs(_active_unit["cell"], int(_active_unit["move"]))
		var best_cell: Vector2i = _active_unit["cell"]
		var best_d: int = best_dist
		for c: Vector2i in reachable:
			var d: int = absi(c.x - nearest["cell"].x) + absi(c.y - nearest["cell"].y)
			if d < best_d:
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
		_active_indicator.visible = false
		_clear_tile_highlights()
		_set_commands_enabled(false)
		_sfx.play_victory()
		if _is_dragon_boss:
			GameState.flags["wild_dragon_defeated"] = true
			var mat_str: String = GameState.add_materials({"dragon_scale": 3, "star_iron": 3})
			GameState.grant_battle_rewards(650, 800, false, false)
			GameState.unlock_dragon_pact()
			_show_banner("🐉 古龙试炼达成 · 解锁【龙契降临】 · 获得 " + mat_str + " 🐉", 2.5)
		else:
			var mat_str: String = GameState.add_materials({"star_iron": randi_range(1, 2), "frost_core": randi_range(0, 1), "dragon_scale": 1})
			GameState.grant_battle_rewards(180, 220, false, false)
			_show_banner("⚔ 野外讨伐胜利 · +180 EXP · +220G · 素材：" + mat_str, 2.2)
		_finish_wilderness_victory()
		return true

	if heroes_alive == 0:
		_active_indicator.visible = false
		_show_banner("旅团撤回苍穹裂谷检查点休整", 1.8)
		_return_to_frontier_deferred()
		return true
	return false

func _finish_wilderness_victory() -> void:
	await get_tree().create_timer(2.2).timeout
	_hud_root.visible = false
	if _is_dragon_boss and _story_mgr != null and FileAccess.file_exists("res://data/story/wilderness_dragon_victory.json"):
		_story_mgr.start_story("res://data/story/wilderness_dragon_victory.json")
		await _story_mgr.sequence_finished
	get_tree().change_scene_to_file("res://scenes/world/act_wilderness_frontier.tscn")

func _return_to_frontier_deferred() -> void:
	await get_tree().create_timer(1.8).timeout
	get_tree().change_scene_to_file("res://scenes/world/act_wilderness_frontier.tscn")

func _attach_hp_bar(node: Node3D, is_player: bool, is_dragon: bool = false) -> Node3D:
	var bar_root: Node3D = Node3D.new()
	bar_root.position = Vector3(0.0, 4.5 if is_dragon else 1.56, 0.0)
	node.add_child(bar_root)
	var bg: MeshInstance3D = MeshInstance3D.new()
	var bg_m: QuadMesh = QuadMesh.new()
	bg_m.size = Vector2(2.2, 0.18) if is_dragon else Vector2(0.84, 0.11)
	var bg_mat: StandardMaterial3D = StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bg_mat.albedo_color = Color(0.05, 0.07, 0.12, 0.88)
	bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bg_m.material = bg_mat
	bg.mesh = bg_m
	bar_root.add_child(bg)
	var fill: MeshInstance3D = MeshInstance3D.new()
	fill.name = "Fill"
	var f_m: QuadMesh = QuadMesh.new()
	f_m.size = Vector2(2.08, 0.11) if is_dragon else Vector2(0.78, 0.065)
	var f_mat: StandardMaterial3D = StandardMaterial3D.new()
	f_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	f_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	f_mat.albedo_color = Color(0.32, 0.90, 0.56, 1.0) if is_player else (Color(0.36, 0.84, 1.0, 1.0) if is_dragon else Color(0.95, 0.30, 0.28, 1.0))
	f_m.material = f_mat
	fill.mesh = f_m
	fill.position = Vector3(0.0, 0.0, 0.01)
	bar_root.add_child(fill)
	return bar_root

func _update_hp_bar(u: Dictionary) -> void:
	var hb: Node3D = u.get("hp_bar", null) as Node3D
	if hb == null:
		return
	var fill: MeshInstance3D = hb.get_node_or_null("Fill") as MeshInstance3D
	if fill != null:
		var ratio: float = clampf(float(u["hp"]) / float(maxi(int(u["max_hp"]), 1)), 0.0, 1.0)
		var half_w: float = 1.04 if bool(u.get("is_dragon", false)) else 0.39
		fill.scale.x = maxf(0.001, ratio)
		fill.position.x = -half_w * (1.0 - ratio)

func _spawn_floating_text(world_pos: Vector3, txt: String, col: Color) -> void:
	var lbl: Label3D = Label3D.new()
	lbl.text = txt
	lbl.font_size = 58
	lbl.outline_size = 10
	lbl.modulate = col
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.scale = Vector3(0.45, 0.45, 0.45)
	add_child(lbl)
	lbl.global_position = world_pos
	var tw: Tween = create_tween()
	tw.tween_property(lbl, "scale", Vector3(1.25, 1.25, 1.25), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "scale", Vector3(1.0, 1.0, 1.0), 0.12)
	tw.parallel().tween_property(lbl, "global_position", world_pos + Vector3(0.0, 0.95, 0.0), 0.68).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.68)
	tw.tween_callback(func(): lbl.queue_free())

func _show_banner(txt: String, duration: float) -> void:
	if _banner_tween != null:
		_banner_tween.kill()
	_banner_panel.set_anchors_preset(Control.PRESET_CENTER)
	_banner_panel.offset_left = -390
	_banner_panel.offset_right = 390
	_banner_panel.offset_top = -48
	_banner_panel.offset_bottom = 48
	_banner_lbl.text = txt
	_banner_panel.visible = true
	_banner_panel.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner_panel, "modulate:a", 1.0, 0.18)
	_banner_tween.tween_interval(duration)
	_banner_tween.tween_property(_banner_panel, "modulate:a", 0.0, 0.24)
	_banner_tween.tween_callback(_banner_panel.hide)
