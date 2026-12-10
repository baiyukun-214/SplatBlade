extends Node3D
class_name FurnaceBossManager

# Act I Finale Multi-Phase Boss Battle Manager:
# - Boss: Captain Kain (猎星队长 凯恩, 180 HP, Phase I -> Phase II at <= 50% HP)
# - Phase II Awakening: mid-battle rival Story DSL cutscene, ATK +5, cross-AoE "星蚀十字斩",
#   +1 Royal Guard reinforcement, heightened BGM intensity
# - Lava Vent Hazard cells: -10 burn damage on knockback into lava or end-of-turn standing on lava
# - True 3-tier elevation + cliff fall damage + 4-Hero Ultimate Cut-Ins (Ash, Baldo, Lyra, Mia)

const HITSTOP_SECONDS: float = 0.065
const ULT_HITSTOP_SECONDS: float = 0.095
const CONTACT_FRAME: int = 3
const LAVA_BURN_DAMAGE: int = 10

enum BattleState { INACTIVE, PLAYER_COMMAND, PLAYER_MOVE, PLAYER_TARGET, ANIMATING, ENEMY_TURN, VICTORY }

@export var camera_rig_path: NodePath
@export var story_manager_path: NodePath
@export var font_resource: Font

var state: BattleState = BattleState.INACTIVE
var _camera_rig: Hd2dCameraRig
var _story_mgr: StoryDialogueManager
var _sfx: SfxManager
var _vfx: Hd2dCombatVfx

var _units: Array[Dictionary] = []
var _turn_idx: int = 0
var _prior_time_scale: float = 1.0
var _holding_impact: bool = false
var _round_num: int = 1
var _active_unit: Dictionary = {}
var _active_skill_mode: String = "attack"
var _has_moved: bool = false
var _indicator_time: float = 0.0
var _boss_phase: int = 1
var _phase2_triggered: bool = false
var _extra_lava_cells: Array[Vector2i] = []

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
var _turn_pillar: MeshInstance3D
var _turn_pillar_mat: StandardMaterial3D
var _pillar_tween: Tween

var _tile_shader: Shader
var _mat_tile_base: ShaderMaterial
var _mat_tile_lava: ShaderMaterial
var _mat_tile_move: ShaderMaterial
var _mat_tile_attack: ShaderMaterial
var _mat_tile_heal: ShaderMaterial
var _mat_cursor: ShaderMaterial
var _volume_shader: Shader
var _shadow_shader: Shader

# UI Nodes
var _ui_layer: CanvasLayer
var _hud_root: Control
var _boss_bar_panel: PanelContainer
var _boss_name_lbl: Label
var _boss_phase_lbl: Label
var _boss_hp_bar: ProgressBar
var _boss_hp_lbl: Label

var _round_lbl: Label
var _turn_bar_box: HBoxContainer
var _tip_lbl: Label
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
var _btn_ult: Button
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

	for id: String in ["ash", "lyra", "mia", "baldo", "kain"]:
		var p: String = "res://assets/portraits/portrait_" + id + ".png"
		if ResourceLoader.exists(p):
			_portraits[id] = load(p) as Texture2D
	for estem: String in ["enemy_raider", "enemy_spy_assassin", "enemy_spy_mage", "enemy_crossbow", "enemy_shield_guard"]:
		var ep: String = "res://assets/sprites/" + estem + ".png"
		if ResourceLoader.exists(ep):
			_portraits[estem] = load(ep) as Texture2D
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

	call_deferred("_start_boss_battle")

func _play_bgm(track: String) -> void:
	var bgm: Node = get_node_or_null("/root/BgmManager")
	if bgm != null and bgm.has_method("play_track"):
		bgm.call("play_track", track)

func _init_grid_materials() -> void:
	_tile_shader = load("res://shaders/hd2d_tactics_tile.gdshader") as Shader
	_mat_tile_base = _make_tile_mat(Color(0.95, 0.88, 0.72, 0.03), Color(0.98, 0.86, 0.64, 0.22), 0.035, 0.0)
	_mat_tile_lava = _make_tile_mat(Color(1.0, 0.30, 0.06, 0.36), Color(1.0, 0.62, 0.18, 0.90), 0.06, 3.6)
	_mat_tile_move = _make_tile_mat(Color(0.24, 0.74, 0.98, 0.30), Color(0.54, 0.90, 1.0, 0.90), 0.055, 2.8)
	_mat_tile_attack = _make_tile_mat(Color(0.96, 0.28, 0.24, 0.34), Color(1.0, 0.52, 0.42, 0.94), 0.055, 3.4)
	_mat_tile_heal = _make_tile_mat(Color(0.28, 0.90, 0.54, 0.30), Color(0.56, 1.0, 0.74, 0.92), 0.055, 2.8)
	_mat_cursor = _make_tile_mat(Color(1.0, 0.86, 0.40, 0.38), Color(1.0, 0.94, 0.62, 0.98), 0.075, 4.5)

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
	quad.size = Vector2(RedIronFurnaceBossBuilder.CELL_SIZE - 0.12, RedIronFurnaceBossBuilder.CELL_SIZE - 0.12)
	for x: int in range(RedIronFurnaceBossBuilder.GRID_W):
		var col_arr: Array = []
		for z: int in range(RedIronFurnaceBossBuilder.GRID_H):
			var c: Vector2i = Vector2i(x, z)
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = quad
			mi.material_override = _mat_tile_lava if RedIronFurnaceBossBuilder.is_lava_cell(c) else _mat_tile_base
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = RedIronFurnaceBossBuilder.grid_to_world(c) + Vector3(0.0, 0.04, 0.0)
			_grid_root.add_child(mi)
			col_arr.append(mi)
		_tile_meshes.append(col_arr)

	var cursor_mesh: PlaneMesh = PlaneMesh.new()
	cursor_mesh.size = Vector2(RedIronFurnaceBossBuilder.CELL_SIZE - 0.05, RedIronFurnaceBossBuilder.CELL_SIZE - 0.05)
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
	torus.inner_radius = 0.54
	torus.outer_radius = 0.66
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
	_active_pointer.position = Vector3(0.0, 2.20, 0.0)
	_active_pointer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_active_pointer_mat = StandardMaterial3D.new()
	_active_pointer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_active_pointer_mat.albedo_color = Color(1.0, 0.90, 0.42, 0.96)
	_active_pointer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_active_pointer.material_override = _active_pointer_mat
	_active_indicator.add_child(_active_pointer)

	_turn_pillar = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.58
	cyl.bottom_radius = 0.58
	cyl.height = 3.8
	cyl.radial_segments = 20
	cyl.cap_top = false
	cyl.cap_bottom = false
	_turn_pillar.mesh = cyl
	_turn_pillar.position = Vector3(0.0, 1.9, 0.0)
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

func _trigger_turn_indicator(is_hero: bool, is_boss: bool = false) -> void:
	var col: Color = Color(1.0, 0.88, 0.36, 0.96) if is_hero else (Color(0.86, 0.30, 1.0, 0.98) if is_boss else Color(1.0, 0.32, 0.30, 0.96))
	_active_ring_mat.albedo_color = col
	_active_pointer_mat.albedo_color = col
	_active_indicator.visible = true
	if _pillar_tween != null:
		_pillar_tween.kill()
	_turn_pillar.visible = true
	_turn_pillar.scale = Vector3(1.18, 1.0, 1.18)
	_turn_pillar_mat.albedo_color = Color(col.r, col.g, col.b, 0.56)
	_pillar_tween = create_tween().set_parallel(true)
	_pillar_tween.tween_property(_turn_pillar, "scale", Vector3(0.55, 1.25, 0.55), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pillar_tween.tween_property(_turn_pillar_mat, "albedo_color:a", 0.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_pillar_tween.chain().tween_callback(_turn_pillar.hide)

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

	# 0. Dedicated Top Boss HP Gauge
	_boss_bar_panel = PanelContainer.new()
	_boss_bar_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_bar_panel.offset_left = -420
	_boss_bar_panel.offset_right = 420
	_boss_bar_panel.offset_top = 10
	_boss_bar_panel.offset_bottom = 70
	_boss_bar_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.10, 0.04, 0.08, 0.94), Color(0.95, 0.34, 0.44, 0.92)))
	_hud_root.add_child(_boss_bar_panel)

	var bv: VBoxContainer = VBoxContainer.new()
	bv.add_theme_constant_override("separation", 4)
	_boss_bar_panel.add_child(bv)
	var btop: HBoxContainer = HBoxContainer.new()
	bv.add_child(btop)
	_boss_name_lbl = _make_label("★ BOSS · 猎星队长 凯恩", 23, Color(1.0, 0.86, 0.54, 1.0))
	_boss_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boss_phase_lbl = _make_label("PHASE I · 猎星之刃", 20, Color(1.0, 0.58, 0.52, 0.98))
	_boss_hp_lbl = _make_label("180 / 180", 20, Color(0.98, 0.92, 0.88, 1.0))
	btop.add_child(_boss_name_lbl)
	btop.add_child(_boss_phase_lbl)
	btop.add_child(_make_label("   ", 20, Color.WHITE))
	btop.add_child(_boss_hp_lbl)
	_boss_hp_bar = _make_progress_bar(Color(0.88, 0.20, 0.32, 1.0), 14)
	_boss_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bv.add_child(_boss_hp_bar)

	# 1. Turn Bar (below Boss Bar)
	var top_panel: PanelContainer = PanelContainer.new()
	top_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_panel.offset_left = -560
	top_panel.offset_right = 560
	top_panel.offset_top = 76
	top_panel.offset_bottom = 138
	top_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.05, 0.09, 0.86), Color(0.92, 0.68, 0.36, 0.72)))
	_hud_root.add_child(top_panel)

	var top_hbox: HBoxContainer = HBoxContainer.new()
	top_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top_hbox.add_theme_constant_override("separation", 10)
	top_panel.add_child(top_hbox)

	_round_lbl = _make_label("回合 1\nBoss 战", 19, Color(0.98, 0.80, 0.46, 0.96))
	_round_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_hbox.add_child(_round_lbl)

	_turn_bar_box = HBoxContainer.new()
	_turn_bar_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_turn_bar_box.add_theme_constant_override("separation", 6)
	top_hbox.add_child(_turn_bar_box)

	# 2. Mechanic Hint Strip
	var tip_panel: PanelContainer = PanelContainer.new()
	tip_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tip_panel.offset_left = -520
	tip_panel.offset_right = 520
	tip_panel.offset_top = 144
	tip_panel.offset_bottom = 180
	tip_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.14, 0.06, 0.05, 0.86), Color(1.0, 0.54, 0.24, 0.80)))
	_hud_root.add_child(tip_panel)
	_tip_lbl = _make_label("◆ 熔炉机制：赤红熔岩格每回合/击退入格造成 -10 灼烧 · 凯恩半血觉醒二阶段 · F2 回红铁镇 · F5 霜冻之湖", 20, Color(1.0, 0.90, 0.72, 1.0))
	_tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tip_panel.add_child(_tip_lbl)

	# 3. Forecast Card
	_forecast_panel = PanelContainer.new()
	_forecast_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_forecast_panel.offset_left = -360
	_forecast_panel.offset_right = -24
	_forecast_panel.offset_top = 144
	_forecast_panel.offset_bottom = 282
	_forecast_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.05, 0.10, 0.92), Color(0.96, 0.48, 0.42, 0.80)))
	_forecast_panel.visible = false
	_hud_root.add_child(_forecast_panel)

	var f_vbox: VBoxContainer = VBoxContainer.new()
	f_vbox.add_theme_constant_override("separation", 5)
	_forecast_panel.add_child(f_vbox)
	_forecast_title_lbl = _make_label("", 23, Color(1.0, 0.88, 0.56, 1.0))
	_forecast_hp_bar = _make_progress_bar(Color(0.92, 0.28, 0.26, 1.0), 14)
	_forecast_hp_lbl = _make_label("", 20, Color(0.92, 0.90, 0.86, 0.95))
	_forecast_dmg_lbl = _make_label("", 21, Color(1.0, 0.78, 0.42, 1.0))
	f_vbox.add_child(_forecast_title_lbl)
	f_vbox.add_child(_forecast_hp_bar)
	f_vbox.add_child(_forecast_hp_lbl)
	f_vbox.add_child(_forecast_dmg_lbl)

	# 4. Active Unit Card
	_left_panel = PanelContainer.new()
	_left_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_left_panel.offset_left = 28
	_left_panel.offset_right = 470
	_left_panel.offset_top = -182
	_left_panel.offset_bottom = -22
	_left_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.05, 0.09, 0.90), Color(0.88, 0.74, 0.46, 0.78)))
	_hud_root.add_child(_left_panel)

	var l_hbox: HBoxContainer = HBoxContainer.new()
	l_hbox.add_theme_constant_override("separation", 16)
	_left_panel.add_child(l_hbox)
	_unit_portrait = TextureRect.new()
	_unit_portrait.custom_minimum_size = Vector2(110, 110)
	_unit_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_unit_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	l_hbox.add_child(_unit_portrait)

	var info_box: VBoxContainer = VBoxContainer.new()
	info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_box.alignment = BoxContainer.ALIGNMENT_CENTER
	info_box.add_theme_constant_override("separation", 5)
	l_hbox.add_child(info_box)

	var name_row: HBoxContainer = HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	_unit_name_lbl = _make_label("", 26, Color(1.0, 0.90, 0.58, 1.0))
	_unit_role_lbl = _make_label("", 20, Color(0.76, 0.74, 0.70, 0.92))
	name_row.add_child(_unit_name_lbl)
	name_row.add_child(_unit_role_lbl)
	info_box.add_child(name_row)

	var hp_row: HBoxContainer = HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 8)
	_unit_hp_bar = _make_progress_bar(Color(0.28, 0.86, 0.52, 1.0), 14)
	_unit_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unit_hp_lbl = _make_label("", 20, Color(0.95, 0.94, 0.90, 1.0))
	hp_row.add_child(_make_label("HP", 20, Color(0.65, 0.96, 0.75, 1.0)))
	hp_row.add_child(_unit_hp_bar)
	hp_row.add_child(_unit_hp_lbl)
	info_box.add_child(hp_row)

	var sp_row: HBoxContainer = HBoxContainer.new()
	sp_row.add_theme_constant_override("separation", 8)
	_unit_sp_bar = _make_progress_bar(Color(0.32, 0.76, 1.0, 1.0), 12)
	_unit_sp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unit_sp_lbl = _make_label("", 20, Color(0.68, 0.90, 1.0, 1.0))
	sp_row.add_child(_make_label("SP", 20, Color(0.60, 0.88, 1.0, 1.0)))
	sp_row.add_child(_unit_sp_bar)
	sp_row.add_child(_unit_sp_lbl)
	info_box.add_child(sp_row)

	_unit_stats_lbl = _make_label("", 20, Color(0.84, 0.80, 0.72, 0.92))
	info_box.add_child(_unit_stats_lbl)

	# 5. Command Menu
	var cmd_panel: PanelContainer = PanelContainer.new()
	cmd_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cmd_panel.offset_left = -390
	cmd_panel.offset_right = -28
	cmd_panel.offset_top = -292
	cmd_panel.offset_bottom = -22
	cmd_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.05, 0.09, 0.90), Color(0.88, 0.74, 0.46, 0.78)))
	_hud_root.add_child(cmd_panel)

	var cmd_box: VBoxContainer = VBoxContainer.new()
	cmd_box.alignment = BoxContainer.ALIGNMENT_CENTER
	cmd_box.add_theme_constant_override("separation", 5)
	cmd_panel.add_child(cmd_box)

	_btn_move = _make_cmd_button("移 动 (高低差限 1 阶)", _icons.get("move", null) as Texture2D)
	_btn_attack = _make_cmd_button("普 通 攻 击", _icons.get("attack", null) as Texture2D)
	_btn_skill = _make_cmd_button("专 属 技 能", _icons.get("ash_skill", null) as Texture2D)
	_btn_ult = _make_cmd_button("★ 奥义 (3 SP)", _icons.get("ash_ult", null) as Texture2D)
	_btn_ult.add_theme_color_override("font_color", Color(1.0, 0.88, 0.46, 1.0))
	_btn_wait = _make_cmd_button("待 机 结 束", _icons.get("wait", null) as Texture2D)
	_btn_move.pressed.connect(_on_cmd_move)
	_btn_attack.pressed.connect(_on_cmd_attack)
	_btn_skill.pressed.connect(_on_cmd_skill)
	_btn_ult.pressed.connect(_on_cmd_ultimate)
	_btn_wait.pressed.connect(_on_cmd_wait)
	cmd_box.add_child(_btn_move)
	cmd_box.add_child(_btn_attack)
	cmd_box.add_child(_btn_skill)
	cmd_box.add_child(_btn_ult)
	cmd_box.add_child(_btn_wait)

	# 6. Banner
	_banner_panel = PanelContainer.new()
	_banner_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.04, 0.10, 0.94), Color(1.0, 0.78, 0.42, 0.90)))
	_banner_panel.visible = false
	_hud_root.add_child(_banner_panel)
	_banner_lbl = _make_label("", 28, Color(1.0, 0.90, 0.56, 1.0))
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_panel.add_child(_banner_lbl)

	# 7. Ultimate Cut-In Overlay
	_ult_overlay = Control.new()
	_ult_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ult_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_ult_overlay.visible = false
	_ui_layer.add_child(_ult_overlay)

	_ult_backdrop = ColorRect.new()
	_ult_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ult_backdrop.color = Color(0.02, 0.02, 0.05, 0.74)
	_ult_overlay.add_child(_ult_backdrop)

	_ult_band = PanelContainer.new()
	_ult_band.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	_ult_band.anchor_top = 0.5
	_ult_band.anchor_bottom = 0.5
	_ult_band.offset_top = -126
	_ult_band.offset_bottom = 126
	var bs: StyleBoxFlat = StyleBoxFlat.new()
	bs.bg_color = Color(0.08, 0.05, 0.12, 0.96)
	bs.border_color = Color(1.0, 0.82, 0.38, 0.98)
	bs.border_width_top = 3
	bs.border_width_bottom = 3
	bs.content_margin_left = 72
	bs.content_margin_right = 72
	bs.content_margin_top = 12
	bs.content_margin_bottom = 12
	_ult_band.add_theme_stylebox_override("panel", bs)
	_ult_overlay.add_child(_ult_band)

	var uh: HBoxContainer = HBoxContainer.new()
	uh.alignment = BoxContainer.ALIGNMENT_CENTER
	uh.add_theme_constant_override("separation", 44)
	_ult_band.add_child(uh)
	_ult_portrait = TextureRect.new()
	_ult_portrait.custom_minimum_size = Vector2(228, 228)
	_ult_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ult_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	uh.add_child(_ult_portrait)
	var uv: VBoxContainer = VBoxContainer.new()
	uv.alignment = BoxContainer.ALIGNMENT_CENTER
	uv.add_theme_constant_override("separation", 10)
	uh.add_child(uv)
	uv.add_child(_make_label("★  终 极 奥 义  ·  ASTRAL BURST  ★", 23, Color(0.78, 0.90, 1.0, 0.95)))
	_ult_title_lbl = _make_label("", 48, Color(1.0, 0.88, 0.46, 1.0))
	_ult_quote_lbl = _make_label("", 26, Color(0.96, 0.94, 0.88, 0.96))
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

func _make_cmd_button(txt: String, icon_tex: Texture2D) -> Button:
	var b: Button = Button.new()
	b.text = "  " + txt
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.expand_icon = true
	b.custom_minimum_size = Vector2(0, 54)
	if icon_tex != null:
		b.icon = icon_tex
	b.add_theme_color_override("font_color", Color(0.96, 0.93, 0.86, 1.0))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.88, 0.52, 1.0))
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.44, 0.42, 0.65))
	b.add_theme_font_size_override("font_size", 23)
	if font_resource != null:
		b.add_theme_font_override("font", font_resource)
	return b

func _start_boss_battle() -> void:
	GameState.current_scene = "res://scenes/world/act1_furnace_boss.tscn"
	_play_bgm("boss")
	if _camera_rig != null:
		_camera_rig.set_mode(Hd2dCameraRig.Mode.TACTICS)

	# 4-Hero Party (East side, entering Furnace Core)
	_spawn_unit("ash", "艾什", "碎星剑士", "player", "hero_ash", Vector2i(8, 2), GameState.get_hero_max_hp("ash"), 3, 4, 1, GameState.get_hero_atk("ash"), "碎星斩(击退)", 1, GameState.get_hero_atk("ash") + 9, true, false, "星陨断空斩", "以碎星之名——斩断前路！")
	_spawn_unit("baldo", "巴尔多", "重装锻造盾卫", "player", "hero_baldo", Vector2i(7, 3), GameState.get_hero_max_hp("baldo"), 3, 3, 1, GameState.get_hero_atk("baldo"), "裂地重锤(击退)", 1, GameState.get_hero_atk("baldo") + 8, true, false, "熔岩锻魂破", "红铁的炉火，绝不向王庭低头！")
	_spawn_unit("lyra", "莱拉", "元素术师", "player", "hero_lyra", Vector2i(9, 1), GameState.get_hero_max_hp("lyra"), 3, 3, 3, GameState.get_hero_atk("lyra"), "苍雷术(远程)", 4, GameState.get_hero_atk("lyra") + 15, false, false, "天穹极雷葬", "星海听吾号令，天雷降临！")
	_spawn_unit("mia", "米娅", "星光咏者", "player", "hero_mia", Vector2i(9, 4), GameState.get_hero_max_hp("mia"), 3, 3, 2, GameState.get_hero_atk("mia"), "星光愈合", 3, 36 + GameState.get_hero_atk("mia") - 10, false, true, "星穹圣光降临", "愿星光庇护我们的归途！")

	# Boss Captain Kain + 4 Varied Royal Guards on the West Furnace Altar
	_spawn_unit("kain", "猎星队长 凯恩", "王庭第一剑客 [BOSS]", "enemy", "boss_kain", Vector2i(1, 2), 195, 0, 4, 1, 20, "星蚀十字斩", 2, 26, false, false, "星穹裁决", "为了艾瑟兰的存续——挡路者斩！", true)
	_spawn_unit("royal_lancer", "王庭禁卫枪兵", "精锐前卫", "enemy", "enemy_raider", Vector2i(3, 2), 54, 0, 3, 1, 14, "贯甲突刺", 1, 18, false, false)
	_spawn_unit("royal_shield", "暗铁重盾卫", "重装护卫", "enemy", "enemy_shield_guard", Vector2i(3, 3), 66, 0, 2, 1, 14, "塔盾猛击", 1, 18, true, false)
	_spawn_unit("royal_archer", "高台星弩手", "高台狙击", "enemy", "enemy_crossbow", Vector2i(2, 4), 44, 0, 3, 3, 13, "星蚀破甲弩", 3, 17, false, false)
	_spawn_unit("royal_mage", "星枢秘术士", "星蚀术师", "enemy", "enemy_spy_mage", Vector2i(2, 1), 42, 0, 3, 3, 14, "紫星裂魂术", 3, 19, false, false)

	_refresh_boss_bar()

	if _story_mgr != null and FileAccess.file_exists("res://data/story/act1_boss_intro.json"):
		_story_mgr.start_story("res://data/story/act1_boss_intro.json")
		await _story_mgr.sequence_finished

	_hud_root.visible = true
	_sfx.play_ultimate_cutin()
	_show_banner("★  第一章 终极 BOSS 战 · 猎星队长 凯恩  ★", 1.55)
	await get_tree().create_timer(1.6).timeout
	_start_next_turn()

func _spawn_unit(id: String, uname: String, role: String, team: String, asset_stem: String, cell: Vector2i, hp: int, sp: int, move_r: int, atk_r: int, atk_dmg: int, sk_name: String, sk_r: int, sk_pow: int, knock: bool, is_heal: bool, ult_name: String = "", ult_quote: String = "", is_boss: bool = false) -> void:
	var root: Node3D = Node3D.new()
	root.name = id
	_unit_root.add_child(root)
	root.global_position = RedIronFurnaceBossBuilder.grid_to_world(cell)

	var is_elite: bool = (not is_boss) and (id == "royal_shield" or id == "royal_lancer")
	var target_h: float = 2.18 if is_boss else (1.82 if is_elite else 1.52)

	var sh: MeshInstance3D = MeshInstance3D.new()
	var sh_m: PlaneMesh = PlaneMesh.new()
	sh_m.size = Vector2(1.65, 1.12) if is_boss else (Vector2(1.28, 0.88) if is_elite else Vector2(1.05, 0.72))
	var sh_mat: ShaderMaterial = ShaderMaterial.new()
	sh_mat.shader = _shadow_shader
	sh_m.material = sh_mat
	sh.mesh = sh_m
	sh.position = Vector3(0.0, 0.025, 0.0)
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sh)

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
			if is_boss:
				mat.set_shader_parameter("rim_color", Vector3(0.88, 0.30, 1.0))
				mat.set_shader_parameter("rim_strength", 0.95)
			elif id == "baldo":
				mat.set_shader_parameter("rim_color", Vector3(1.0, 0.68, 0.28))
				mat.set_shader_parameter("rim_strength", 0.75)
			elif is_elite:
				mat.set_shader_parameter("rim_color", Vector3(1.0, 0.44, 0.28))
				mat.set_shader_parameter("rim_strength", 0.72)
			elif team == "enemy":
				mat.set_shader_parameter("rim_color", Vector3(0.95, 0.28, 0.42))
				mat.set_shader_parameter("rim_strength", 0.55)
			sp_node.material_override = mat
	root.add_child(sp_node)

	var facing: Vector3 = Vector3.LEFT if team == "player" else Vector3.RIGHT
	var animator: TacticsSpriteAnimator = TacticsSpriteAnimator.new(sp_node, asset_stem, facing)
	var hp_bar: Node3D = _attach_hp_bar(root, team == "player", is_boss, is_elite)
	_units.append({
		"id": id,
		"asset_stem": asset_stem,
		"name": uname,
		"role": role,
		"team": team,
		"is_boss": is_boss,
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

func _get_boss_unit() -> Dictionary:
	for u: Dictionary in _units:
		if bool(u.get("is_boss", false)):
			return u
	return {}

func _refresh_boss_bar() -> void:
	var boss: Dictionary = _get_boss_unit()
	if boss.is_empty():
		_boss_bar_panel.visible = false
		return
	_boss_bar_panel.visible = true
	_boss_hp_bar.max_value = int(boss["max_hp"])
	_boss_hp_bar.value = int(boss["hp"])
	_boss_hp_lbl.text = str(boss["hp"]) + " / " + str(boss["max_hp"])
	if _boss_phase == 1:
		_boss_phase_lbl.text = "PHASE I · 猎星之刃"
		_boss_phase_lbl.add_theme_color_override("font_color", Color(1.0, 0.62, 0.50, 1.0))
	else:
		_boss_phase_lbl.text = "PHASE II · ★ 星穹解放 ★"
		_boss_phase_lbl.add_theme_color_override("font_color", Color(0.95, 0.45, 1.0, 1.0))

func _check_boss_phase2() -> void:
	if _phase2_triggered:
		return
	var boss: Dictionary = _get_boss_unit()
	if boss.is_empty() or not bool(boss["alive"]):
		return
	if int(boss["hp"]) <= int(boss["max_hp"]) / 2:
		_phase2_triggered = true
		_boss_phase = 2
		boss["atk_dmg"] = int(boss["atk_dmg"]) + 5
		boss["skill_pow"] = int(boss["skill_pow"]) + 6
		boss["hp"] = mini(int(boss["max_hp"]), int(boss["hp"]) + 20)
		_update_hp_bar(boss)
		_refresh_boss_bar()

		var bnode: Node3D = boss["node"] as Node3D
		if _camera_rig != null and bnode != null:
			_camera_rig.set_tactics_focus(bnode.global_position)
		_vfx.play_boss_cleave(bnode.global_position)
		_sfx.play_ultimate_cutin()
		if _camera_rig != null:
			_camera_rig.shake(0.55, 0.45)

		_hud_root.visible = false
		if _story_mgr != null and FileAccess.file_exists("res://data/story/act1_boss_phase2.json"):
			_story_mgr.start_story("res://data/story/act1_boss_phase2.json")
			await _story_mgr.sequence_finished
		_hud_root.visible = true

		# Spawn 2 elite reinforcements (Assassin + Spy Mage) on the West altar
		var reinforce_defs: Array = [
			["royal_reinforce_1", "星枢暗影刺客", "增援刺客", "enemy_spy_assassin", Vector2i(0, 3), 46, 4, 1, 16, "影袭双刃", 1, 20],
			["royal_reinforce_2", "星枢秘术增援", "增援术士", "enemy_spy_mage", Vector2i(0, 1), 42, 3, 3, 14, "紫雷星芒", 3, 18],
		]
		for rd: Array in reinforce_defs:
			var sc: Vector2i = rd[4] as Vector2i
			if not _get_unit_at(sc).is_empty():
				sc = Vector2i(1, 0) if _get_unit_at(Vector2i(1, 0)).is_empty() else Vector2i(1, 5)
			if _get_unit_at(sc).is_empty():
				_spawn_unit(str(rd[0]), str(rd[1]), str(rd[2]), "enemy", str(rd[3]), sc, int(rd[5]), 0, int(rd[6]), int(rd[7]), int(rd[8]), str(rd[9]), int(rd[10]), int(rd[11]), false, false)

		# Phase II Lava Fissure Spread across central magma bridge
		for lc: Vector2i in [Vector2i(3, 1), Vector2i(3, 4), Vector2i(4, 2), Vector2i(4, 3)]:
			if not (lc in _extra_lava_cells):
				_extra_lava_cells.append(lc)
				_set_tile_mat(lc, _mat_tile_lava)

		_play_bgm("boss_phase2")
		_show_banner("★ 凯恩觉醒 · PHASE II 星穹解放（双援军抵达 · 熔岩裂隙扩散 · 解锁十字斩）★", 2.2)
		await get_tree().create_timer(2.2).timeout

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
			var ptr_y: float = 2.54 if bool(_active_unit.get("is_boss", false)) else (2.26 if bool(_active_unit.get("is_elite", false)) else 2.14)
			_active_pointer.position.y = ptr_y + sin(_indicator_time * 6.0) * 0.14
			_active_pointer.rotation.y = _indicator_time * 2.8

	if state == BattleState.PLAYER_COMMAND or state == BattleState.PLAYER_MOVE or state == BattleState.PLAYER_TARGET:
		_update_mouse_hover_3d()

func _unhandled_input(event: InputEvent) -> void:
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
			elif ke.physical_keycode == KEY_F5:
				get_tree().change_scene_to_file("res://scenes/world/act2_frostlake_village.tscn")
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
	return c.x >= 0 and c.x < RedIronFurnaceBossBuilder.GRID_W and c.y >= 0 and c.y < RedIronFurnaceBossBuilder.GRID_H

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
	var half: float = RedIronFurnaceBossBuilder.CELL_SIZE * 0.5
	for elev: int in [2, 1, 0]:
		var plane_y: float = RedIronFurnaceBossBuilder.elevation_to_y(elev) + 0.04
		var t: float = (plane_y - ray_orig.y) / ray_dir.y
		if t <= 0.0 or t >= best_t:
			continue
		var hit: Vector3 = ray_orig + ray_dir * t
		var gx: int = int(round((hit.x - RedIronFurnaceBossBuilder.ORIGIN_X) / RedIronFurnaceBossBuilder.CELL_SIZE))
		var gz: int = int(round((hit.z - RedIronFurnaceBossBuilder.ORIGIN_Z) / RedIronFurnaceBossBuilder.CELL_SIZE))
		var c: Vector2i = Vector2i(gx, gz)
		if _is_in_bounds(c) and RedIronFurnaceBossBuilder.get_cell_elevation(c) == elev:
			var center: Vector3 = RedIronFurnaceBossBuilder.grid_to_world(c)
			if absf(hit.x - center.x) <= half and absf(hit.z - center.z) <= half:
				best_t = t
				best_cell = c

	if _is_in_bounds(best_cell):
		_hovered_cell = best_cell
		_hover_cursor.visible = true
		_hover_cursor.position = RedIronFurnaceBossBuilder.grid_to_world(best_cell) + Vector3(0.0, 0.06, 0.0)
		_update_forecast_card(best_cell)
	else:
		_hovered_cell = Vector2i(-1, -1)
		_hover_cursor.visible = false
		_forecast_panel.visible = false

func _get_effective_range(unit: Dictionary, base_range: int) -> int:
	var elev: int = RedIronFurnaceBossBuilder.get_cell_elevation(unit["cell"])
	if base_range >= 2 and elev >= 2:
		return base_range + 1
	return base_range

func _compute_elevation_damage(attacker: Dictionary, target: Dictionary, base_pow: int) -> int:
	var a_elev: int = RedIronFurnaceBossBuilder.get_cell_elevation(attacker["cell"])
	var t_elev: int = RedIronFurnaceBossBuilder.get_cell_elevation(target["cell"])
	var diff: int = a_elev - t_elev
	if diff > 0:
		return int(round(float(base_pow) * 1.20))
	elif diff < 0:
		return int(round(float(base_pow) * 0.85))
	return base_pow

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
		var cur_h: int = RedIronFurnaceBossBuilder.get_cell_elevation(cur)
		for d: Vector2i in dirs:
			var nxt: Vector2i = cur + d
			if not _is_in_bounds(nxt) or visited.has(nxt):
				continue
			if absi(RedIronFurnaceBossBuilder.get_cell_elevation(nxt) - cur_h) > 1:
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

func _is_lava_tile(c: Vector2i) -> bool:
	return RedIronFurnaceBossBuilder.is_lava_cell(c) or (c in _extra_lava_cells)

func _apply_lava_burn_if_standing(u: Dictionary) -> void:
	if u.is_empty() or not bool(u["alive"]):
		return
	var c: Vector2i = u["cell"]
	if _is_lava_tile(c):
		var pos: Vector3 = (u["node"] as Node3D).global_position
		_vfx.play_hit_impact(pos)
		u["hp"] = maxi(0, int(u["hp"]) - LAVA_BURN_DAMAGE)
		_update_hp_bar(u)
		_refresh_boss_bar()
		_spawn_floating_text(pos + Vector3.UP * 1.85, "熔岩灼烧 -" + str(LAVA_BURN_DAMAGE) + "!", Color(1.0, 0.42, 0.14))
		if int(u["hp"]) == 0:
			_kill_unit(u)

func _start_next_turn() -> void:
	await _check_boss_phase2()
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

	_active_unit = _units[_turn_idx]
	_turn_idx = (_turn_idx + 1) % _units.size()
	_has_moved = false
	_active_unit["sp"] = mini(int(_active_unit["max_sp"]), int(_active_unit["sp"]) + 1)

	# Lava burn at turn start if standing on a lava grate
	_apply_lava_burn_if_standing(_active_unit)
	if not bool(_active_unit["alive"]):
		_start_next_turn()
		return

	var is_hero: bool = (str(_active_unit["team"]) == "player")
	var is_boss: bool = bool(_active_unit.get("is_boss", false))
	_refresh_turn_bar()
	_refresh_unit_card()
	_refresh_boss_bar()
	_clear_tile_highlights()

	var active_node: Node3D = _active_unit.get("node", null) as Node3D
	if active_node != null:
		_active_indicator.global_position = active_node.global_position
		_trigger_turn_indicator(is_hero, is_boss)
		if _camera_rig != null:
			_camera_rig.set_tactics_focus(active_node.global_position)

	_sfx.play_turn_chime()
	var turn_txt: String = ("◆  " + str(_active_unit["name"]) + " 的回合  ◆") if is_hero else ("★ BOSS 行动：" + str(_active_unit["name"]) + " ★" if is_boss else "◆ 敌军行动：" + str(_active_unit["name"]) + " ◆")
	_show_banner(turn_txt, 0.70, true)

	if is_hero:
		state = BattleState.PLAYER_MOVE
		_set_commands_enabled(true)
		_reachable_cells = _compute_reachable_bfs(_active_unit["cell"], int(_active_unit["move"]))
		for c: Vector2i in _reachable_cells:
			_set_tile_mat(c, _mat_tile_move)
		_btn_move.grab_focus()
	else:
		state = BattleState.ENEMY_TURN
		_set_commands_enabled(false)
		_run_enemy_ai()

func _refresh_turn_bar() -> void:
	_round_lbl.text = "回合 " + str(_round_num) + "\n熔炉决战"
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
		var is_hero: bool = (str(u["team"]) == "player")
		var is_boss: bool = bool(u.get("is_boss", false))
		var slot: PanelContainer = PanelContainer.new()
		var border_col: Color = Color(1.0, 0.88, 0.42, 1.0) if is_cur else (Color(0.86, 0.34, 1.0, 0.90) if is_boss else (Color(0.45, 0.72, 0.96, 0.75) if is_hero else Color(0.92, 0.36, 0.36, 0.75)))
		var bg_col: Color = Color(0.22, 0.17, 0.08, 0.96) if is_cur else Color(0.08, 0.08, 0.13, 0.86)
		var style: StyleBoxFlat = _make_panel_style(bg_col, border_col)
		style.set_border_width_all(2 if is_cur else 1)
		style.content_margin_left = 7
		style.content_margin_right = 7
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		slot.add_theme_stylebox_override("panel", style)
		var hbox: HBoxContainer = HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 5)
		slot.add_child(hbox)
		var icon: TextureRect = TextureRect.new()
		icon.custom_minimum_size = Vector2(30, 30) if is_cur else Vector2(22, 22)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var pkey: String = str(u["id"]) if (is_hero or is_boss) else str(u.get("asset_stem", "enemy"))
		icon.texture = _portraits.get(pkey, _portraits.get("enemy", null)) as Texture2D
		hbox.add_child(icon)
		var lbl: Label = _make_label(("▶ " if is_cur else "") + str(u["name"]), 14 if is_cur else 12, Color(1.0, 0.92, 0.60, 1.0) if is_cur else (Color(0.96, 0.68, 1.0, 0.96) if is_boss else (Color(0.88, 0.92, 0.98, 0.92) if is_hero else Color(0.98, 0.62, 0.58, 0.92))))
		hbox.add_child(lbl)
		_turn_bar_box.add_child(slot)

func _refresh_unit_card() -> void:
	var uid: String = str(_active_unit["id"])
	var is_hero: bool = (str(_active_unit["team"]) == "player")
	var is_boss: bool = bool(_active_unit.get("is_boss", false))
	var elev: int = RedIronFurnaceBossBuilder.get_cell_elevation(_active_unit["cell"])
	_unit_name_lbl.text = str(_active_unit["name"])
	_unit_role_lbl.text = "· " + str(_active_unit["role"]) + "  [海拔 " + str(elev) + "层]"
	_unit_hp_bar.max_value = int(_active_unit["max_hp"])
	_unit_hp_bar.value = int(_active_unit["hp"])
	_unit_hp_lbl.text = str(_active_unit["hp"]) + "/" + str(_active_unit["max_hp"])
	var sp_val: int = int(_active_unit["sp"])
	_unit_sp_bar.max_value = int(_active_unit["max_sp"])
	_unit_sp_bar.value = sp_val
	_unit_sp_lbl.text = str(sp_val) + "/" + str(_active_unit["max_sp"])
	var eff_rng: int = _get_effective_range(_active_unit, int(_active_unit["atk_range"]))
	_unit_stats_lbl.text = "移动 " + str(_active_unit["move"]) + "  ·  射程 " + str(eff_rng) + "  ·  攻击 " + str(_active_unit["atk_dmg"])
	var ckey: String = uid if (is_hero or is_boss) else str(_active_unit.get("asset_stem", "enemy"))
	_unit_portrait.texture = _portraits.get(ckey, _portraits.get("enemy", null)) as Texture2D
	_btn_skill.text = "  " + str(_active_unit["skill_name"]) + " (2 SP)"
	if _icons.has(uid + "_skill"):
		_btn_skill.icon = _icons[uid + "_skill"] as Texture2D
	var ult_title: String = str(_active_unit.get("ult_name", ""))
	_btn_ult.text = "  ★ " + (ult_title if ult_title != "" else "终极奥义") + " (3 SP)"
	if _icons.has(uid + "_ult"):
		_btn_ult.icon = _icons[uid + "_ult"] as Texture2D

func _set_commands_enabled(enabled: bool) -> void:
	var sp_val: int = int(_active_unit.get("sp", 0))
	var is_hero: bool = (str(_active_unit.get("team", "")) == "player")
	_btn_move.disabled = (not enabled) or _has_moved
	_btn_attack.disabled = not enabled
	_btn_skill.disabled = (not enabled) or sp_val < 2
	_btn_ult.disabled = (not enabled) or (not is_hero) or sp_val < 3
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
	state = BattleState.PLAYER_TARGET
	_active_skill_mode = mode_name
	_targetable_cells.clear()
	_clear_tile_highlights()
	var origin: Vector2i = _active_unit["cell"]
	for x: int in range(RedIronFurnaceBossBuilder.GRID_W):
		for z: int in range(RedIronFurnaceBossBuilder.GRID_H):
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
	for x: int in range(RedIronFurnaceBossBuilder.GRID_W):
		for z: int in range(RedIronFurnaceBossBuilder.GRID_H):
			var c: Vector2i = Vector2i(x, z)
			_set_tile_mat(c, _mat_tile_lava if _is_lava_tile(c) else _mat_tile_base)
	_hover_cursor.visible = false

func _update_forecast_card(cell: Vector2i) -> void:
	var target: Dictionary = _get_unit_at(cell)
	if target.is_empty():
		_forecast_panel.visible = false
		return
	_forecast_panel.visible = true
	var t_elev: int = RedIronFurnaceBossBuilder.get_cell_elevation(cell)
	_forecast_title_lbl.text = str(target["name"]) + "  [海拔 " + str(t_elev) + "层]"
	_forecast_hp_bar.max_value = int(target["max_hp"])
	_forecast_hp_bar.value = int(target["hp"])
	_forecast_hp_lbl.text = "HP  " + str(target["hp"]) + " / " + str(target["max_hp"])

	if state == BattleState.PLAYER_TARGET and cell in _targetable_cells:
		var a_elev: int = RedIronFurnaceBossBuilder.get_cell_elevation(_active_unit["cell"])
		var diff: int = a_elev - t_elev
		var elev_note: String = "【高地+20%】" if diff > 0 else ("【仰攻-15%】" if diff < 0 else "")
		if _active_skill_mode == "ultimate" and str(target["team"]) == "enemy":
			var u_dmg: int = _compute_elevation_damage(_active_unit, target, 46)
			_forecast_dmg_lbl.text = "★ 奥义：-" + str(u_dmg) + " " + elev_note
			_forecast_dmg_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36, 1.0))
			return
		var use_sk: bool = (_active_skill_mode == "skill")
		var is_heal: bool = use_sk and bool(_active_unit["is_heal"])
		var base_pow: int = int(_active_unit["skill_pow"]) if use_sk else int(_active_unit["atk_dmg"])
		if is_heal and str(target["team"]) == "player":
			_forecast_dmg_lbl.text = "预计恢复：+" + str(base_pow) + " HP"
			_forecast_dmg_lbl.add_theme_color_override("font_color", Color(0.42, 1.0, 0.64, 1.0))
		elif not is_heal and str(target["team"]) == "enemy":
			var dmg: int = _compute_elevation_damage(_active_unit, target, base_pow)
			var extra_note: String = ""
			if use_sk and bool(_active_unit["knockback"]):
				var push_dest: Vector2i = cell + (cell - _active_unit["cell"]).sign()
				if _is_in_bounds(push_dest) and _get_unit_at(push_dest).is_empty():
					var drop: int = t_elev - RedIronFurnaceBossBuilder.get_cell_elevation(push_dest)
					if drop > 0:
						extra_note += " [坠落-" + str(drop * 12) + "]"
					if _is_lava_tile(push_dest):
						extra_note += " [熔岩-10!]"
			_forecast_dmg_lbl.text = "预计伤害：-" + str(dmg) + " " + elev_note + extra_note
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
		_has_moved = true
		_refresh_unit_card()
		state = BattleState.PLAYER_COMMAND
		_set_commands_enabled(true)
	elif state == BattleState.PLAYER_TARGET and cell in _targetable_cells:
		var target: Dictionary = _get_unit_at(cell)
		if target.is_empty():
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
	var node: Node3D = u["node"]
	var animator: TacticsSpriteAnimator = u["animator"]
	var start_pos: Vector3 = node.global_position
	var end_pos: Vector3 = RedIronFurnaceBossBuilder.grid_to_world(dest)
	var travel: Vector3 = end_pos - start_pos
	if animator != null:
		animator.play_walk(travel)
	u["cell"] = dest
	if _camera_rig != null:
		_camera_rig.set_tactics_focus(end_pos)
	var duration: float = clampf(travel.length() / 5.8, 0.30, 0.80)
	var mid_y: float = maxf(start_pos.y, end_pos.y) + (0.42 if absf(end_pos.y - start_pos.y) > 0.2 else 0.08)
	var tw: Tween = create_tween()
	tw.tween_method(func(t: float) -> void:
		var p: Vector3 = start_pos.lerp(end_pos, t)
		var arc: float = 4.0 * t * (1.0 - t) * (mid_y - lerpf(start_pos.y, end_pos.y, t))
		node.global_position = Vector3(p.x, p.y + arc, p.z)
	, 0.0, 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	if animator != null:
		animator.play_idle()

func _play_ultimate_cutin(caster: Dictionary) -> void:
	var uid: String = str(caster["id"])
	_ult_portrait.texture = _portraits.get(uid, _portraits.get("ash", null)) as Texture2D
	_ult_title_lbl.text = str(caster.get("ult_name", "终极奥义"))
	_ult_quote_lbl.text = "「" + str(caster.get("ult_quote", "")) + "」"
	_ult_overlay.visible = true
	_ult_backdrop.color.a = 0.0
	_ult_band.modulate.a = 0.0
	_ult_band.scale = Vector2(1.0, 0.15)
	_ult_portrait.modulate.a = 0.0
	_ult_portrait.position.x = -80.0
	_sfx.play_ultimate_cutin()
	var intro: Tween = create_tween().set_parallel(true)
	intro.tween_property(_ult_backdrop, "color:a", 0.74, 0.18)
	intro.tween_property(_ult_band, "modulate:a", 1.0, 0.16)
	intro.tween_property(_ult_band, "scale:y", 1.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	intro.tween_property(_ult_portrait, "modulate:a", 1.0, 0.22)
	intro.tween_property(_ult_portrait, "position:x", 0.0, 0.26).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	await intro.finished
	await get_tree().create_timer(0.62).timeout
	var outro: Tween = create_tween().set_parallel(true)
	outro.tween_property(_ult_backdrop, "color:a", 0.0, 0.20)
	outro.tween_property(_ult_band, "modulate:a", 0.0, 0.18)
	outro.tween_property(_ult_band, "scale:y", 0.2, 0.20)
	await outro.finished
	_ult_overlay.visible = false

func _execute_ultimate(caster: Dictionary, primary_target: Dictionary) -> void:
	caster["sp"] = maxi(0, int(caster["sp"]) - 3)
	_refresh_unit_card()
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
			_camera_rig.focus_action(hit_pos + Vector3.UP * 0.85)
		if animator != null:
			animator.play_action_auto(direction, false, TacticsSpriteAnimator.ACTION_FPS)
		await get_tree().create_timer(0.24).timeout
		_sfx.play_slash()
		_vfx.play_ultimate_ash(hit_pos)
		if _camera_rig != null:
			_camera_rig.shake(0.54, 0.36)
		var center_cell: Vector2i = primary_target["cell"]
		for u: Dictionary in _units:
			if bool(u["alive"]) and str(u["team"]) == "enemy":
				var d: int = absi(u["cell"].x - center_cell.x) + absi(u["cell"].y - center_cell.y)
				if d == 0:
					_apply_damage_and_knockback(caster, u, direction, _compute_elevation_damage(caster, u, 46), true, true)
				elif d == 1:
					_apply_damage_and_knockback(caster, u, direction, _compute_elevation_damage(caster, u, 30), false, true)
		await _do_hitstop(ULT_HITSTOP_SECONDS)
		await get_tree().create_timer(0.35).timeout
	elif uid == "baldo":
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
			_camera_rig.focus_action(impact_pos + Vector3.UP * 0.9)
		if animator != null:
			animator.play_action_auto(origin.direction_to(impact_pos), false, TacticsSpriteAnimator.ACTION_FPS)
		await get_tree().create_timer(0.28).timeout
		_sfx.play_slash()
		_vfx.play_ultimate_baldo(impact_pos)
		if _camera_rig != null:
			_camera_rig.shake(0.60, 0.44)
		for u: Dictionary in _units:
			if bool(u["alive"]) and str(u["team"]) == "enemy":
				var d: int = absi(u["cell"].x - impact_cell.x) + absi(u["cell"].y - impact_cell.y)
				if d <= 2:
					var unode: Node3D = u["node"]
					_apply_damage_and_knockback(caster, u, origin.direction_to(unode.global_position), _compute_elevation_damage(caster, u, 40), true, true)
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
			animator.play_action_auto(Vector3.LEFT, true, TacticsSpriteAnimator.CAST_FPS)
		await get_tree().create_timer(0.45).timeout
		_sfx.play_thunder()
		_vfx.play_ultimate_lyra(origin, positions)
		if _camera_rig != null:
			_camera_rig.shake(0.50, 0.42)
		for u: Dictionary in enemies:
			var unode: Node3D = u["node"]
			_apply_damage_and_knockback(caster, u, origin.direction_to(unode.global_position), _compute_elevation_damage(caster, u, 36), false, true)
		await _do_hitstop(ULT_HITSTOP_SECONDS)
		await get_tree().create_timer(0.45).timeout
	elif uid == "mia":
		var allies: Array[Vector3] = []
		for u: Dictionary in _units:
			if bool(u["alive"]) and str(u["team"]) == "player":
				allies.append((u["node"] as Node3D).global_position)
		if animator != null:
			animator.play_action_auto(Vector3.LEFT, true, TacticsSpriteAnimator.CAST_FPS)
		await get_tree().create_timer(0.48).timeout
		_sfx.play_heal()
		_vfx.play_ultimate_mia(allies)
		for u: Dictionary in _units:
			if bool(u["alive"]) and str(u["team"]) == "player":
				var anode: Node3D = u["node"]
				u["hp"] = mini(int(u["max_hp"]), int(u["hp"]) + 48)
				u["sp"] = mini(int(u["max_sp"]), int(u["sp"]) + 1)
				_update_hp_bar(u)
				_spawn_floating_text(anode.global_position + Vector3.UP * 1.72, "+48 HP  +1 SP", Color(0.50, 1.0, 0.72))
		_refresh_unit_card()
		await get_tree().create_timer(0.65).timeout

	if animator != null:
		animator.play_idle()
	if _camera_rig != null:
		_camera_rig.clear_action_focus()

func _execute_action(attacker: Dictionary, target: Dictionary, use_skill: bool) -> void:
	var actor: Node3D = attacker["node"]
	var victim: Node3D = target["node"]
	var origin: Vector3 = actor.global_position
	var direction: Vector3 = origin.direction_to(victim.global_position)
	var caster: bool = str(attacker["id"]) in ["lyra", "mia"]
	var animator: TacticsSpriteAnimator = attacker["animator"]
	var sheet_frames: int = animator.play_action(direction, caster) if animator != null else 0
	var frames: int = sheet_frames if sheet_frames > 1 else 6
	var contact: int = mini(CONTACT_FRAME, frames - 1)
	var frame_time: float = 1.0 / (TacticsSpriteAnimator.CAST_FPS if caster else TacticsSpriteAnimator.ACTION_FPS)
	var windup_time: float = contact * frame_time

	if use_skill:
		if str(attacker["team"]) == "player":
			attacker["sp"] = maxi(0, int(attacker["sp"]) - 2)
			_refresh_unit_card()
		_show_banner("◆  " + str(attacker["skill_name"]) + "  ◆", 0.58, true)
		if _camera_rig != null:
			_camera_rig.focus_action(victim.global_position + Vector3.UP * 0.8)

	var windup: Tween = create_tween().set_parallel(true)
	windup.tween_property(actor, "global_position", origin + direction * (0.14 if caster else 0.36), windup_time)
	if sheet_frames > 1:
		windup.tween_method(func(phase: float) -> void: animator.set_action_frame(mini(floori(phase), contact - 1)), 0.0, float(contact), windup_time)
	await windup.finished

	if sheet_frames > 1:
		animator.set_action_frame(contact)
	var heal: bool = use_skill and bool(attacker["is_heal"])
	var base_pow: int = int(attacker["skill_pow"]) if use_skill else int(attacker["atk_dmg"])
	if heal:
		_sfx.play_heal()
		_vfx.play_starlight_heal(victim.global_position)
		target["hp"] = mini(int(target["max_hp"]), int(target["hp"]) + base_pow)
		_update_hp_bar(target)
		_spawn_floating_text(victim.global_position + Vector3.UP * 1.65, "+" + str(base_pow), Color(0.45, 1.0, 0.66))
	else:
		var is_boss_cross: bool = bool(attacker.get("is_boss", false)) and use_skill
		var dmg: int = _compute_elevation_damage(attacker, target, base_pow)
		if is_boss_cross:
			_sfx.play_thunder()
			_vfx.play_boss_cleave(victim.global_position)
			if _camera_rig != null:
				_camera_rig.shake(0.45, 0.34)
			var center_c: Vector2i = target["cell"]
			for u: Dictionary in _units:
				if bool(u["alive"]) and str(u["team"]) == "player":
					var d: int = absi(u["cell"].x - center_c.x) + absi(u["cell"].y - center_c.y)
					if d <= 1:
						_apply_damage_and_knockback(attacker, u, origin.direction_to((u["node"] as Node3D).global_position), dmg if d == 0 else int(dmg * 0.72), false, true)
		else:
			if use_skill and str(attacker["id"]) == "lyra":
				_sfx.play_thunder()
				_vfx.play_azure_thunder(origin, victim.global_position)
			else:
				_sfx.play_slash()
				if use_skill:
					_vfx.play_shatter_slash(victim.global_position)
				else:
					_vfx.play_basic_slash(victim.global_position)
			if _camera_rig != null:
				_camera_rig.shake(0.32 if use_skill else 0.16, 0.24)
			_apply_damage_and_knockback(attacker, target, direction, dmg, use_skill and bool(attacker["knockback"]), use_skill)
		await _do_hitstop(HITSTOP_SECONDS)

	var recovery_time: float = (frames - contact) * frame_time
	var recovery: Tween = create_tween().set_parallel(true)
	recovery.tween_property(actor, "global_position", origin, recovery_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if sheet_frames > 1:
		recovery.tween_method(func(phase: float) -> void: animator.set_action_frame(mini(floori(phase), frames - 1)), float(contact), float(frames), recovery_time)
	await recovery.finished
	if animator != null:
		animator.play_idle()
	if use_skill and _camera_rig != null:
		_camera_rig.clear_action_focus()

func _apply_damage_and_knockback(attacker: Dictionary, target: Dictionary, direction: Vector3, dmg: int, knockback: bool, is_heavy: bool) -> void:
	var victim: Node3D = target["node"]
	var hit_pos: Vector3 = victim.global_position
	_vfx.play_hit_impact(hit_pos)
	var anim: TacticsSpriteAnimator = target["animator"]
	if anim != null:
		anim.play_hurt(0.28)
	_flash_hit(victim, direction)

	target["hp"] = maxi(0, int(target["hp"]) - dmg)
	_update_hp_bar(target)
	_refresh_boss_bar()
	_spawn_floating_text(hit_pos + Vector3.UP * 1.65, "-" + str(dmg) + ("!" if is_heavy else ""), Color(1.0, 0.88, 0.36) if is_heavy else Color(1.0, 0.44, 0.34))

	if int(target["hp"]) == 0:
		_kill_unit(target)
		return

	if knockback:
		var cur_cell: Vector2i = target["cell"]
		var offset: Vector2i = cur_cell - attacker["cell"]
		var dest: Vector2i = cur_cell + offset.sign()
		if _is_in_bounds(dest) and _get_unit_at(dest).is_empty():
			var prev_elev: int = RedIronFurnaceBossBuilder.get_cell_elevation(cur_cell)
			var dest_elev: int = RedIronFurnaceBossBuilder.get_cell_elevation(dest)
			if dest_elev <= prev_elev:
				target["cell"] = dest
				var dest_world: Vector3 = RedIronFurnaceBossBuilder.grid_to_world(dest)
				var push: Tween = create_tween()
				push.tween_property(victim, "global_position", dest_world, 0.18).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
				var drop: int = prev_elev - dest_elev
				var hit_lava: bool = _is_lava_tile(dest)
				if drop > 0 or hit_lava:
					push.tween_callback(func() -> void:
						var extra: int = drop * 12 + (LAVA_BURN_DAMAGE if hit_lava else 0)
						var tag: String = ("坠落+熔岩 -" if (drop > 0 and hit_lava) else ("熔岩灼烧 -" if hit_lava else "坠落 -")) + str(extra) + "!"
						_vfx.play_shatter_slash(dest_world)
						if _camera_rig != null:
							_camera_rig.shake(0.40, 0.25)
						target["hp"] = maxi(0, int(target["hp"]) - extra)
						_update_hp_bar(target)
						_refresh_boss_bar()
						_spawn_floating_text(dest_world + Vector3.UP * 1.95, tag, Color(1.0, 0.46, 0.16))
						if int(target["hp"]) == 0:
							_kill_unit(target)
					)

func _kill_unit(target: Dictionary) -> void:
	target["alive"] = false
	var victim: Node3D = target["node"]
	var defeat: Tween = create_tween()
	defeat.tween_property(victim, "scale", Vector3.ONE * 0.01, 0.22)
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

	var is_boss: bool = bool(_active_unit.get("is_boss", false))
	var use_boss_cross: bool = is_boss and _boss_phase >= 2
	var desired_rng: int = int(_active_unit["skill_range"]) if use_boss_cross else _get_effective_range(_active_unit, int(_active_unit["atk_range"]))

	if best_dist > desired_rng:
		var reachable: Array[Vector2i] = _compute_reachable_bfs(_active_unit["cell"], int(_active_unit["move"]))
		var best_cell: Vector2i = _active_unit["cell"]
		var best_score: float = -9999.0
		for c: Vector2i in reachable:
			var d: int = absi(c.x - nearest["cell"].x) + absi(c.y - nearest["cell"].y)
			var elev_bonus: float = float(RedIronFurnaceBossBuilder.get_cell_elevation(c)) * 0.8
			var lava_penalty: float = -8.0 if _is_lava_tile(c) else 0.0
			var score: float = -float(d) + elev_bonus + lava_penalty
			if score > best_score:
				best_score = score
				best_cell = c
		if best_cell != _active_unit["cell"]:
			await _move_unit_smooth(_active_unit, best_cell)

	var final_dist: int = absi(_active_unit["cell"].x - nearest["cell"].x) + absi(_active_unit["cell"].y - nearest["cell"].y)
	if final_dist <= desired_rng:
		await _execute_action(_active_unit, nearest, use_boss_cross)
	_start_next_turn()

func _check_battle_end() -> bool:
	var boss: Dictionary = _get_boss_unit()
	var boss_dead: bool = (not boss.is_empty()) and (not bool(boss["alive"]))
	var enemies_alive: int = 0
	var heroes_alive: int = 0
	for u: Dictionary in _units:
		if bool(u["alive"]):
			if str(u["team"]) == "enemy":
				enemies_alive += 1
			else:
				heroes_alive += 1
	if boss_dead or enemies_alive == 0:
		state = BattleState.VICTORY
		_active_indicator.visible = false
		_clear_tile_highlights()
		_forecast_panel.visible = false
		_set_commands_enabled(false)
		GameState.flags["act1_boss_cleared"] = true
		if GameState.quests.has("mq_boss"):
			GameState.quests["mq_boss"]["status"] = "completed"
		var lvs: Array[String] = GameState.grant_battle_rewards(420, 600, true)
		var lv_note: String = (" · 升级：" + ", ".join(lvs)) if not lvs.is_empty() else ""
		_sfx.play_victory()
		_show_banner("★ 凯恩击退 · 第一幕完结 · +420 EXP · +600 星币" + lv_note + " ★", 2.4)
		_finish_boss_victory()
		return true
	if heroes_alive == 0:
		_active_indicator.visible = false
		_show_banner("旅团暂退红铁镇休整", 1.8)
		_return_to_town_deferred()
		return true
	return false

func _finish_boss_victory() -> void:
	await get_tree().create_timer(2.2).timeout
	_hud_root.visible = false
	if _story_mgr != null and FileAccess.file_exists("res://data/story/act1_boss_victory.json"):
		_story_mgr.start_story("res://data/story/act1_boss_victory.json")
		await _story_mgr.sequence_finished
	GameState.current_scene = "res://scenes/world/act2_frostlake_village.tscn"
	GameState.save_game()
	if ResourceLoader.exists("res://scenes/world/act2_frostlake_village.tscn"):
		get_tree().change_scene_to_file("res://scenes/world/act2_frostlake_village.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_town.tscn")

func _return_to_town_deferred() -> void:
	await get_tree().create_timer(1.8).timeout
	get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_town.tscn")

func _attach_hp_bar(node: Node3D, is_player: bool, is_boss: bool = false, is_elite: bool = false) -> Node3D:
	var bar_root: Node3D = Node3D.new()
	bar_root.position = Vector3(0.0, 2.24 if is_boss else (1.92 if is_elite else 1.56), 0.0)
	node.add_child(bar_root)
	var bg: MeshInstance3D = MeshInstance3D.new()
	var bg_m: QuadMesh = QuadMesh.new()
	bg_m.size = Vector2(1.24, 0.15) if is_boss else (Vector2(0.98, 0.125) if is_elite else Vector2(0.84, 0.11))
	var bg_mat: StandardMaterial3D = StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bg_mat.albedo_color = Color(0.06, 0.05, 0.09, 0.88)
	bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bg_m.material = bg_mat
	bg.mesh = bg_m
	bar_root.add_child(bg)
	var fill: MeshInstance3D = MeshInstance3D.new()
	fill.name = "Fill"
	var fw: float = 1.16 if is_boss else (0.92 if is_elite else 0.78)
	var fh: float = 0.095 if is_boss else (0.075 if is_elite else 0.065)
	var f_m: QuadMesh = QuadMesh.new()
	f_m.size = Vector2(fw, fh)
	var f_mat: StandardMaterial3D = StandardMaterial3D.new()
	f_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	f_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	f_mat.albedo_color = Color(0.32, 0.90, 0.56, 1.0) if is_player else (Color(0.88, 0.24, 0.95, 1.0) if is_boss else Color(0.95, 0.30, 0.28, 1.0))
	f_m.material = f_mat
	fill.mesh = f_m
	fill.position = Vector3(0.0, 0.0, 0.01)
	bar_root.add_child(fill)
	bar_root.set_meta("half_w", fw * 0.5)
	return bar_root

func _update_hp_bar(u: Dictionary) -> void:
	var hb: Node3D = u.get("hp_bar", null) as Node3D
	if hb == null:
		return
	var fill: MeshInstance3D = hb.get_node_or_null("Fill") as MeshInstance3D
	if fill != null:
		var ratio: float = clampf(float(u["hp"]) / float(maxi(int(u["max_hp"]), 1)), 0.0, 1.0)
		var half_w: float = float(hb.get_meta("half_w", 0.52 if bool(u.get("is_boss", false)) else 0.39))
		fill.scale.x = maxf(0.001, ratio)
		fill.position.x = -half_w * (1.0 - ratio)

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
	var local_dir: Vector3 = node.global_basis.inverse() * hit_dir
	var stagger: Tween = create_tween()
	stagger.tween_property(sprite, "position", rest + local_dir * 0.16, 0.045)
	stagger.tween_property(sprite, "position", rest, 0.11)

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

func _show_banner(txt: String, duration: float, skill: bool = false) -> void:
	if _banner_tween != null:
		_banner_tween.kill()
	if skill:
		_banner_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_banner_panel.offset_left = -310
		_banner_panel.offset_right = 310
		_banner_panel.offset_top = 186.0
		_banner_panel.offset_bottom = 242.0
	else:
		_banner_panel.set_anchors_preset(Control.PRESET_CENTER)
		_banner_panel.offset_left = -380
		_banner_panel.offset_right = 380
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
