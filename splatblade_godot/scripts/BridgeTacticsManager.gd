extends Node3D
class_name BridgeTacticsManager

const HITSTOP_SECONDS: float = 0.065
const ULT_HITSTOP_SECONDS: float = 0.095
const CONTACT_FRAME: int = 3
const GRID_W: int = 12
const GRID_H: int = 4
const CELL_SIZE: float = 1.35
const ORIGIN_X: float = -7.425
const ORIGIN_Z: float = -2.025

enum BattleState { INACTIVE, PLAYER_COMMAND, PLAYER_MOVE, PLAYER_TARGET, ANIMATING, ENEMY_TURN, VICTORY }

@export var camera_rig_path: NodePath
@export var hero_controller_path: NodePath
@export var hero_lyra_path: NodePath
@export var hero_mia_path: NodePath
@export var story_manager_path: NodePath
@export var font_resource: Font

var state: BattleState = BattleState.INACTIVE
var _battle_completed: bool = false
var _guard_event_done: bool = false
var _resonance_event_done: bool = false
var _story_event_busy: bool = false
var _kain_ult_hit_spoken: bool = false
var _kain_forced_ult_done: bool = false
var _guard_marker: Node3D
var _resonance_marker: Node3D
var _story_emblems: Array[Dictionary] = []
var _emblem_tex_cache: Dictionary = {}
var _spark_tex: Texture2D
var _beam_fade_tex: Texture2D
var _boss_flash_rect: ColorRect
var _camera_rig: Hd2dCameraRig
var _hero_ash: Hd2dHeroController
var _hero_lyra: Node3D
var _hero_mia: Node3D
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
var _tutorial_step: int = 1
var _indicator_time: float = 0.0
var _kain_aura_light: OmniLight3D
var _kain_aura_ring_mat: StandardMaterial3D
var _kain_aura_shroud_mat: StandardMaterial3D
var _kain_aura_ring: MeshInstance3D

var _grid_root: Node3D
var _enemy_root: Node3D
var _tile_meshes: Array = []
var _hover_cursor: MeshInstance3D
var _reachable_cells: Array[Vector2i] = []
var _targetable_cells: Array[Vector2i] = []
var _hovered_cell: Vector2i = Vector2i(-1, -1)

# 3D Active-Unit Turn Indicator (Ring + Bobbing Pointer + Turn Start Pillar)
var _active_indicator: Node3D
var _active_ring: MeshInstance3D
var _active_ring_mat: StandardMaterial3D
var _active_pointer: MeshInstance3D
var _active_pointer_mat: StandardMaterial3D
var _turn_pillar: MeshInstance3D
var _turn_pillar_mat: StandardMaterial3D
var _pillar_tween: Tween

# 3D Grid Materials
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
var _round_lbl: Label
var _turn_bar_box: HBoxContainer
var _tutorial_panel: PanelContainer
var _tutorial_lbl: Label

# Active Unit Card (Bottom-Left)
var _left_panel: PanelContainer
var _unit_portrait: TextureRect
var _unit_name_lbl: Label
var _unit_role_lbl: Label
var _unit_hp_bar: ProgressBar
var _unit_hp_lbl: Label
var _unit_sp_bar: ProgressBar
var _unit_sp_lbl: Label
var _unit_stats_lbl: Label

# Target Forecast Card (Top-Right)
var _forecast_panel: PanelContainer
var _forecast_title_lbl: Label
var _forecast_hp_bar: ProgressBar
var _forecast_hp_lbl: Label
var _forecast_dmg_lbl: Label

# Command Menu (Bottom-Right)
var _btn_move: Button
var _btn_attack: Button
var _btn_skill: Button
var _btn_ult: Button
var _btn_wait: Button

# Center Banner
var _banner_panel: PanelContainer
var _banner_lbl: Label
var _banner_tween: Tween

# Ultimate Cut-In Overlay
var _ult_overlay: Control
var _ult_backdrop: ColorRect
var _ult_band: PanelContainer
var _ult_portrait: TextureRect
var _ult_tag_lbl: Label
var _ult_title_lbl: Label
var _ult_quote_lbl: Label

var _portraits: Dictionary = {}
var _icons: Dictionary = {}

func _ready() -> void:
	_camera_rig = get_node_or_null(camera_rig_path) as Hd2dCameraRig
	_hero_ash = get_node_or_null(hero_controller_path) as Hd2dHeroController
	_hero_lyra = get_node_or_null(hero_lyra_path) as Node3D
	_hero_mia = get_node_or_null(hero_mia_path) as Node3D
	_story_mgr = get_node_or_null(story_manager_path) as StoryDialogueManager
	_sfx = SfxManager.new()
	add_child(_sfx)
	_vfx = Hd2dCombatVfx.new()
	add_child(_vfx)

	if font_resource == null and ResourceLoader.exists("res://assets/fonts/classical_serif.tres"):
		font_resource = load("res://assets/fonts/classical_serif.tres") as Font
	_volume_shader = load("res://shaders/hd2d_sprite_volume.gdshader") as Shader
	_shadow_shader = load("res://shaders/hd2d_contact_shadow.gdshader") as Shader

	for id: String in ["ash", "lyra", "mia", "kain"]:
		var p: String = "res://assets/portraits/portrait_" + id + ".png"
		if ResourceLoader.exists(p):
			_portraits[id] = load(p) as Texture2D
	if ResourceLoader.exists("res://assets/sprites/enemy_raider.png"):
		_portraits["enemy"] = load("res://assets/sprites/enemy_raider.png") as Texture2D

	var icon_map: Dictionary = {
		"ash_skill": "res://assets/icons/skill_ash_slash.webp",
		"lyra_skill": "res://assets/icons/skill_lyra_bolt.webp",
		"mia_skill": "res://assets/icons/skill_lyra_heal.webp",
		"ash_ult": "res://assets/icons/skill_ash_meteor.webp",
		"lyra_ult": "res://assets/icons/spell_chain_lightning.webp",
		"mia_ult": "res://assets/icons/skill_sera_sanctuary.webp",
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
	_grid_root.visible = false
	add_child(_grid_root)

	_enemy_root = Node3D.new()
	add_child(_enemy_root)

	_build_3d_grid()
	_build_active_indicator()
	_build_tactics_ui()
	_build_bridge_story_markers()

func _init_grid_materials() -> void:
	_tile_shader = load("res://shaders/hd2d_tactics_tile.gdshader") as Shader
	_mat_tile_base = _make_tile_mat(Color(0.95, 0.88, 0.72, 0.02), Color(0.98, 0.90, 0.68, 0.24), 0.035, 0.0)
	_mat_tile_move = _make_tile_mat(Color(0.24, 0.74, 0.98, 0.28), Color(0.54, 0.90, 1.0, 0.88), 0.055, 2.8)
	_mat_tile_attack = _make_tile_mat(Color(0.96, 0.28, 0.24, 0.30), Color(1.0, 0.52, 0.42, 0.90), 0.055, 3.4)
	_mat_tile_heal = _make_tile_mat(Color(0.28, 0.90, 0.54, 0.28), Color(0.56, 1.0, 0.74, 0.90), 0.055, 2.8)
	_mat_cursor = _make_tile_mat(Color(1.0, 0.86, 0.40, 0.34), Color(1.0, 0.94, 0.62, 0.98), 0.075, 4.5)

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
	quad.size = Vector2(CELL_SIZE - 0.10, CELL_SIZE - 0.10)
	for x: int in range(GRID_W):
		var col_arr: Array = []
		for z: int in range(GRID_H):
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = quad
			mi.material_override = _mat_tile_base
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = _grid_to_world(Vector2i(x, z)) + Vector3(0.0, 0.04, 0.0)
			_grid_root.add_child(mi)
			col_arr.append(mi)
		_tile_meshes.append(col_arr)

	var cursor_mesh: PlaneMesh = PlaneMesh.new()
	cursor_mesh.size = Vector2(CELL_SIZE - 0.04, CELL_SIZE - 0.04)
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

	# 1. Glowing rotating ring at active unit's feet
	_active_ring = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.50
	torus.outer_radius = 0.62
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

	# 2. Floating downward-pointing diamond above active unit's head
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

	# 3. Turn-start vertical light beacon (flashes on turn switch)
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

func _build_tactics_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 15
	add_child(_ui_layer)

	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.visible = false
	_ui_layer.add_child(_hud_root)

	# --- 1. Top Turn-Order Timeline Bar (Mobile-Readable) ---
	var top_panel: PanelContainer = PanelContainer.new()
	top_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_panel.offset_left = -640
	top_panel.offset_right = 640
	top_panel.offset_top = 14
	top_panel.offset_bottom = 104
	top_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.05, 0.09, 0.90), Color(0.88, 0.74, 0.46, 0.80)))
	_hud_root.add_child(top_panel)

	var top_hbox: HBoxContainer = HBoxContainer.new()
	top_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top_hbox.add_theme_constant_override("separation", 16)
	top_panel.add_child(top_hbox)

	_round_lbl = _make_label("回合 1\n行动顺位", 20, Color(0.95, 0.82, 0.52, 0.98))
	_round_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_hbox.add_child(_round_lbl)

	_turn_bar_box = HBoxContainer.new()
	_turn_bar_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_turn_bar_box.add_theme_constant_override("separation", 10)
	top_hbox.add_child(_turn_bar_box)

	# --- 2. Contextual First-Battle Tutorial Coach Strip ---
	_tutorial_panel = PanelContainer.new()
	_tutorial_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_tutorial_panel.offset_left = -560
	_tutorial_panel.offset_right = 560
	_tutorial_panel.offset_top = 112
	_tutorial_panel.offset_bottom = 166
	_tutorial_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.11, 0.09, 0.05, 0.90), Color(1.0, 0.84, 0.44, 0.84)))
	_hud_root.add_child(_tutorial_panel)

	_tutorial_lbl = _make_label("", 22, Color(1.0, 0.94, 0.76, 1.0))
	_tutorial_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tutorial_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tutorial_panel.add_child(_tutorial_lbl)

	# --- 3. Top-Right Target & Damage Forecast Card ---
	_forecast_panel = PanelContainer.new()
	_forecast_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_forecast_panel.offset_left = -440
	_forecast_panel.offset_right = -32
	_forecast_panel.offset_top = 114
	_forecast_panel.offset_bottom = 278
	_forecast_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.05, 0.10, 0.94), Color(0.96, 0.48, 0.42, 0.85)))
	_forecast_panel.visible = false
	_hud_root.add_child(_forecast_panel)

	var f_vbox: VBoxContainer = VBoxContainer.new()
	f_vbox.add_theme_constant_override("separation", 8)
	_forecast_panel.add_child(f_vbox)

	_forecast_title_lbl = _make_label("", 25, Color(1.0, 0.88, 0.56, 1.0))
	_forecast_hp_bar = _make_progress_bar(Color(0.92, 0.28, 0.26, 1.0), 18)
	_forecast_hp_lbl = _make_label("", 20, Color(0.92, 0.90, 0.86, 0.98))
	_forecast_dmg_lbl = _make_label("", 22, Color(1.0, 0.78, 0.42, 1.0))
	f_vbox.add_child(_forecast_title_lbl)
	f_vbox.add_child(_forecast_hp_bar)
	f_vbox.add_child(_forecast_hp_lbl)
	f_vbox.add_child(_forecast_dmg_lbl)

	# --- 4. Bottom-Left Active Unit Status Card ---
	_left_panel = PanelContainer.new()
	_left_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_left_panel.offset_left = 36
	_left_panel.offset_right = 560
	_left_panel.offset_top = -234
	_left_panel.offset_bottom = -26
	_left_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.05, 0.09, 0.94), Color(0.88, 0.74, 0.46, 0.85)))
	_hud_root.add_child(_left_panel)

	var l_hbox: HBoxContainer = HBoxContainer.new()
	l_hbox.add_theme_constant_override("separation", 18)
	_left_panel.add_child(l_hbox)

	_unit_portrait = TextureRect.new()
	_unit_portrait.custom_minimum_size = Vector2(142, 142)
	_unit_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_unit_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	l_hbox.add_child(_unit_portrait)

	var info_box: VBoxContainer = VBoxContainer.new()
	info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_box.alignment = BoxContainer.ALIGNMENT_CENTER
	info_box.add_theme_constant_override("separation", 7)
	l_hbox.add_child(info_box)

	var name_row: HBoxContainer = HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 12)
	_unit_name_lbl = _make_label("", 28, Color(1.0, 0.90, 0.58, 1.0))
	_unit_role_lbl = _make_label("", 20, Color(0.76, 0.74, 0.70, 0.94))
	name_row.add_child(_unit_name_lbl)
	name_row.add_child(_unit_role_lbl)
	info_box.add_child(name_row)

	var hp_row: HBoxContainer = HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 10)
	_unit_hp_bar = _make_progress_bar(Color(0.28, 0.86, 0.52, 1.0), 18)
	_unit_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unit_hp_lbl = _make_label("", 20, Color(0.95, 0.94, 0.90, 1.0))
	hp_row.add_child(_make_label("HP", 18, Color(0.65, 0.96, 0.75, 1.0)))
	hp_row.add_child(_unit_hp_bar)
	hp_row.add_child(_unit_hp_lbl)
	info_box.add_child(hp_row)

	var sp_row: HBoxContainer = HBoxContainer.new()
	sp_row.add_theme_constant_override("separation", 10)
	_unit_sp_bar = _make_progress_bar(Color(0.32, 0.76, 1.0, 1.0), 16)
	_unit_sp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unit_sp_lbl = _make_label("", 20, Color(0.68, 0.90, 1.0, 1.0))
	sp_row.add_child(_make_label("SP", 18, Color(0.60, 0.88, 1.0, 1.0)))
	sp_row.add_child(_unit_sp_bar)
	sp_row.add_child(_unit_sp_lbl)
	info_box.add_child(sp_row)

	_unit_stats_lbl = _make_label("", 18, Color(0.84, 0.80, 0.72, 0.94))
	info_box.add_child(_unit_stats_lbl)

	# --- 5. Bottom-Right Iconified Tactical Command Menu (5 Large Mobile-Friendly Buttons) ---
	var cmd_panel: PanelContainer = PanelContainer.new()
	cmd_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cmd_panel.offset_left = -456
	cmd_panel.offset_right = -36
	cmd_panel.offset_top = -366
	cmd_panel.offset_bottom = -26
	cmd_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.05, 0.09, 0.94), Color(0.88, 0.74, 0.46, 0.85)))
	_hud_root.add_child(cmd_panel)

	var cmd_box: VBoxContainer = VBoxContainer.new()
	cmd_box.alignment = BoxContainer.ALIGNMENT_CENTER
	cmd_box.add_theme_constant_override("separation", 8)
	cmd_panel.add_child(cmd_box)

	_btn_move = _make_cmd_button("移 动", _icons.get("move", null) as Texture2D)
	_btn_attack = _make_cmd_button("普 通 攻 击", _icons.get("attack", null) as Texture2D)
	_btn_skill = _make_cmd_button("专 属 技 能", _icons.get("ash_skill", null) as Texture2D)
	_btn_ult = _make_cmd_button("★ 奥义 (3 SP)", _icons.get("ash_ult", null) as Texture2D)
	_btn_ult.add_theme_color_override("font_color", Color(1.0, 0.88, 0.46, 1.0))
	_btn_ult.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.72, 1.0))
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

	# --- 6. Phase / Turn / Skill / Victory Banner ---
	_banner_panel = PanelContainer.new()
	_banner_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.05, 0.10, 0.94), Color(1.0, 0.84, 0.46, 0.88)))
	_banner_panel.visible = false
	_hud_root.add_child(_banner_panel)

	_banner_lbl = _make_label("", 28, Color(1.0, 0.90, 0.56, 1.0))
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_panel.add_child(_banner_lbl)

	# --- 7. Full-Screen Ultimate Cut-In Overlay ---
	_ult_overlay = Control.new()
	_ult_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ult_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_ult_overlay.visible = false
	_ui_layer.add_child(_ult_overlay)

	_ult_backdrop = ColorRect.new()
	_ult_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ult_backdrop.color = Color(0.02, 0.02, 0.05, 0.72)
	_ult_overlay.add_child(_ult_backdrop)

	_ult_band = PanelContainer.new()
	_ult_band.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	_ult_band.anchor_top = 0.5
	_ult_band.anchor_bottom = 0.5
	_ult_band.offset_top = -126
	_ult_band.offset_bottom = 126
	var band_style: StyleBoxFlat = StyleBoxFlat.new()
	band_style.bg_color = Color(0.07, 0.06, 0.14, 0.96)
	band_style.border_color = Color(1.0, 0.84, 0.42, 0.98)
	band_style.border_width_top = 3
	band_style.border_width_bottom = 3
	band_style.content_margin_left = 72
	band_style.content_margin_right = 72
	band_style.content_margin_top = 12
	band_style.content_margin_bottom = 12
	_ult_band.add_theme_stylebox_override("panel", band_style)
	_ult_overlay.add_child(_ult_band)

	var ult_hbox: HBoxContainer = HBoxContainer.new()
	ult_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	ult_hbox.add_theme_constant_override("separation", 44)
	_ult_band.add_child(ult_hbox)

	_ult_portrait = TextureRect.new()
	_ult_portrait.custom_minimum_size = Vector2(228, 228)
	_ult_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ult_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ult_hbox.add_child(_ult_portrait)

	var ult_vbox: VBoxContainer = VBoxContainer.new()
	ult_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	ult_vbox.add_theme_constant_override("separation", 10)
	ult_hbox.add_child(ult_vbox)

	_ult_tag_lbl = _make_label("★  终 极 奥 义  ·  ASTRAL BURST  ★", 18, Color(0.76, 0.88, 1.0, 0.95))
	_ult_title_lbl = _make_label("", 48, Color(1.0, 0.90, 0.48, 1.0))
	_ult_quote_lbl = _make_label("", 22, Color(0.96, 0.94, 0.88, 0.96))
	ult_vbox.add_child(_ult_tag_lbl)
	ult_vbox.add_child(_ult_title_lbl)
	ult_vbox.add_child(_ult_quote_lbl)

	# Fullscreen Crimson / White Flash overlay for Kain's Ultimate & Defeat Transition
	_boss_flash_rect = ColorRect.new()
	_boss_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_flash_rect.color = Color(0.95, 0.14, 0.18, 0.0)
	_boss_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_boss_flash_rect)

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
	b.custom_minimum_size = Vector2(0, 56)
	if icon_tex != null:
		b.icon = icon_tex
	b.add_theme_color_override("font_color", Color(0.96, 0.93, 0.86, 1.0))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.88, 0.52, 1.0))
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.44, 0.42, 0.65))
	b.add_theme_font_size_override("font_size", 25)
	if font_resource != null:
		b.add_theme_font_override("font", font_resource)
	return b

func _grid_to_world(cell: Vector2i) -> Vector3:
	return Vector3(ORIGIN_X + float(cell.x) * CELL_SIZE, 0.0, ORIGIN_Z + float(cell.y) * CELL_SIZE)

func _world_to_grid(pos: Vector3) -> Vector2i:
	var gx: int = int(round((pos.x - ORIGIN_X) / CELL_SIZE))
	var gz: int = int(round((pos.z - ORIGIN_Z) / CELL_SIZE))
	return Vector2i(gx, gz)

func _is_in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.x < GRID_W and c.y >= 0 and c.y < GRID_H

func _build_bridge_story_markers() -> void:
	# Unified Red Iron Town style: 48x48 pixel diamond emblem + top-fading soft light beacon + crisp nameplate
	_guard_marker = _make_grounded_story_marker(Vector3(-2.1, 0.0, -1.55), Color(1.0, 0.84, 0.38, 1.0), "main_quest", "！", "【主线】倒地的守桥卫兵", true)
	add_child(_guard_marker)
	_resonance_marker = _make_grounded_story_marker(Vector3(-4.0, 0.0, 0.0), Color(0.56, 0.88, 1.0, 1.0), "side_avail", "✦", "【异动】圣骸紫雷共鸣", false)
	add_child(_resonance_marker)

func _make_grounded_story_marker(pos: Vector3, col: Color, emblem_kind: String, glyph: String, caption: String, is_guard: bool) -> Node3D:
	var root: Node3D = Node3D.new()
	root.position = pos

	if is_guard:
		# Fallen pixel guard sprite + subtle ground contact halo
		var sp: Sprite3D = Sprite3D.new()
		var tex_path: String = "res://assets/sprites/npc_guard.png" if ResourceLoader.exists("res://assets/sprites/npc_guard.png") else "res://assets/sprites/enemy_raider.png"
		if ResourceLoader.exists(tex_path):
			var tex: Texture2D = load(tex_path) as Texture2D
			sp.texture = tex
			sp.pixel_size = 1.38 / float(maxi(tex.get_height(), 64))
		sp.position = Vector3(0.0, 0.34, 0.0)
		sp.rotation_degrees = Vector3(0.0, 0.0, -68.0)
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.shaded = true
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.modulate = Color(0.84, 0.80, 0.78, 1.0)
		root.add_child(sp)
	else:
		# Rising starlight stardust motes instead of glowing smooth 3D sphere
		_add_story_stardust(root, col, 14, Vector3(0.0, 0.25, 0.0))

	# Soft floor glow shimmer disc + vertical top-fading additive light beacon
	var disc: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(0.88, 0.88)
	var dmat: StandardMaterial3D = StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.albedo_texture = _get_spark_tex()
	dmat.albedo_color = Color(col.r, col.g, col.b, 0.28)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.material = dmat
	disc.mesh = pm
	disc.position = Vector3(0.0, 0.03, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)

	var col_mi: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.22
	cm.bottom_radius = 0.34
	cm.height = 2.35
	cm.radial_segments = 16
	cm.cap_top = false
	cm.cap_bottom = false
	var bmat: StandardMaterial3D = StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bmat.albedo_texture = _get_beam_fade_tex()
	bmat.albedo_color = Color(col.r, col.g, col.b, 0.34)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cm.material = bmat
	col_mi.mesh = cm
	col_mi.position = Vector3(0.0, 1.18, 0.0)
	col_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(col_mi)

	var glight: OmniLight3D = OmniLight3D.new()
	glight.position = Vector3(0.0, 0.65, 0.0)
	glight.light_color = col
	glight.light_energy = 1.05
	glight.omni_range = 3.2
	root.add_child(glight)

	# 48x48 pixel diamond emblem badge above interaction point
	var emb: Node3D = _build_emblem_badge(emblem_kind, glyph, col, 44, 0.0138)
	var emb_y: float = 1.88 if is_guard else 1.76
	emb.position = Vector3(0.0, emb_y, 0.0)
	root.add_child(emb)
	_story_emblems.append({"node": emb, "base_y": emb_y, "beam_mat": bmat, "col": col, "phase": randf() * 6.0})

	var lbl: Label3D = Label3D.new()
	lbl.text = caption
	lbl.font_size = 28
	lbl.outline_size = 9
	lbl.outline_modulate = Color(0.05, 0.04, 0.08, 1.0)
	lbl.modulate = col
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, emb_y - 0.50, 0.0)
	root.add_child(lbl)
	return root

func _set_bridge_quest_hint(txt: String) -> void:
	var hint := get_node_or_null("../TitleOverlay/ExploreHud/QuestPanel/QuestHint") as Label
	if hint != null:
		hint.text = txt

func _trigger_bridge_story_beat(json_path: String, marker: Node3D, next_hint: String) -> void:
	_story_event_busy = true
	if _hero_ash != null:
		_hero_ash.input_enabled = false
	if marker != null and is_instance_valid(marker):
		marker.visible = false
	if _story_mgr != null and FileAccess.file_exists(json_path):
		_story_mgr.start_story(json_path)
		await _story_mgr.sequence_finished
	_set_bridge_quest_hint(next_hint)
	if _hero_ash != null and state == BattleState.INACTIVE:
		_hero_ash.input_enabled = true
	_story_event_busy = false

func _process(delta: float) -> void:
	_indicator_time += delta
	if state == BattleState.INACTIVE:
		for se: Dictionary in _story_emblems:
			var sn: Node3D = se["node"] as Node3D
			var bmat: StandardMaterial3D = se["beam_mat"] as StandardMaterial3D
			var scol: Color = se["col"] as Color
			var ph: float = float(se["phase"])
			if sn != null and sn.is_visible_in_tree():
				sn.position.y = float(se["base_y"]) + sin(_indicator_time * 3.8 + ph) * 0.075
				sn.scale = Vector3.ONE * (1.0 + sin(_indicator_time * 3.2 + ph) * 0.05)
			if bmat != null:
				bmat.albedo_color = Color(scol.r, scol.g, scol.b, 0.28 + sin(_indicator_time * 3.0 + ph) * 0.09)
		if _hero_ash != null and _hero_ash.input_enabled and not _story_event_busy:
			var hx: float = _hero_ash.global_position.x
			if not _guard_event_done and hx < -1.8:
				_guard_event_done = true
				_trigger_bridge_story_beat("res://data/story/prologue_guard.json", _guard_marker, "◆ 序章 · 继续向西穿行，留意米娅怀中烬星灯的异动")
			elif not _resonance_event_done and hx < -3.8:
				_resonance_event_done = true
				_trigger_bridge_story_beat("res://data/story/prologue_resonance.json", _resonance_marker, "◆ 序章 · 前往西桥头哨站迎战王庭猎星队伏兵（或按 B 开战）")
			elif not _battle_completed and hx < -5.8:
				if _guard_marker != null: _guard_marker.visible = false
				if _resonance_marker != null: _resonance_marker.visible = false
				start_bridge_ambush()
			elif _battle_completed and hx < -10.2:
				_transition_to_red_iron_town()
		return

	var camera: Camera3D = get_viewport().get_camera_3d()
	for unit: Dictionary in _units:
		var animator: TacticsSpriteAnimator = unit["animator"]
		if animator != null and bool(unit["alive"]):
			animator.update(delta, camera)

	# Keep 3D Active-Unit Ring & Pointer synced, spinning, and bobbing
	if _active_indicator.visible and not _active_unit.is_empty():
		var active_node: Node3D = _active_unit.get("node", null) as Node3D
		if active_node != null and is_instance_valid(active_node) and bool(_active_unit.get("alive", false)):
			_indicator_time += delta
			_active_indicator.global_position = active_node.global_position
			_active_ring.rotation.y = _indicator_time * 2.2
			var pulse: float = 1.0 + sin(_indicator_time * 5.2) * 0.08
			_active_ring.scale = Vector3(pulse, 0.25, pulse)
			_active_pointer.position.y = 2.12 + sin(_indicator_time * 6.0) * 0.14
			_active_pointer.rotation.y = _indicator_time * 2.8

	# Gentle breathing pulse on Captain Kain's crimson-gold boss sword-aura
	if _kain_aura_light != null and is_instance_valid(_kain_aura_light):
		var boss_pulse: float = 0.5 + 0.5 * sin(_indicator_time * 3.1)
		_kain_aura_light.light_energy = 1.45 + boss_pulse * 0.55
		if _kain_aura_ring_mat != null:
			_kain_aura_ring_mat.albedo_color = Color(1.0, 0.36, 0.22, 0.36 + boss_pulse * 0.20)
		if _kain_aura_shroud_mat != null:
			_kain_aura_shroud_mat.albedo_color = Color(1.0, 0.32, 0.20, 0.15 + boss_pulse * 0.09)
		if _kain_aura_ring != null and is_instance_valid(_kain_aura_ring):
			var aura_s: float = 0.96 + boss_pulse * 0.09
			_kain_aura_ring.scale = Vector3(aura_s, 1.0, aura_s)

	if state == BattleState.PLAYER_COMMAND or state == BattleState.PLAYER_MOVE or state == BattleState.PLAYER_TARGET:
		_update_mouse_hover(get_viewport().get_mouse_position())

func _unhandled_input(event: InputEvent) -> void:
	if state == BattleState.INACTIVE:
		if event is InputEventKey:
			var ke: InputEventKey = event as InputEventKey
			if ke.pressed and not ke.echo:
				if ke.physical_keycode == KEY_F2:
					_transition_to_red_iron_town()
					return
				elif ke.physical_keycode == KEY_F3:
					get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_mine.tscn")
					return
				elif ke.physical_keycode == KEY_F4:
					get_tree().change_scene_to_file("res://scenes/world/act1_furnace_boss.tscn")
					return
				elif ke.physical_keycode == KEY_F5:
					get_tree().change_scene_to_file("res://scenes/world/act2_frostlake_village.tscn")
					return
				if _hero_ash != null and _hero_ash.input_enabled and ke.physical_keycode == KEY_B:
					start_bridge_ambush()
		return

	if state == BattleState.PLAYER_MOVE or state == BattleState.PLAYER_TARGET:
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				_update_mouse_hover(mb.position)
				if _is_in_bounds(_hovered_cell):
					_on_cell_clicked(_hovered_cell)
			elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
				state = BattleState.PLAYER_COMMAND
				_clear_tile_highlights()

func start_bridge_ambush() -> void:
	if state != BattleState.INACTIVE:
		return
	var bgm: Node = get_node_or_null("/root/BgmManager")
	if bgm != null and bgm.has_method("play_track"):
		bgm.call("play_track", "boss")
	state = BattleState.ANIMATING
	_kain_ult_hit_spoken = false
	_kain_forced_ult_done = false
	if _guard_marker != null:
		_guard_marker.visible = false
	if _resonance_marker != null:
		_resonance_marker.visible = false
	if _hero_ash != null:
		_hero_ash.input_enabled = false
		_hero_ash.in_tactics = true
	if _camera_rig != null:
		_camera_rig.set_mode(Hd2dCameraRig.Mode.TACTICS)

	_units.clear()
	_kain_aura_light = null
	_kain_aura_ring_mat = null
	_kain_aura_shroud_mat = null
	_kain_aura_ring = null
	for child: Node in _enemy_root.get_children():
		child.queue_free()

	# Heroes start with 3 SP so Ultimate Skills (3 SP) can take down vanguard guards in rounds 1-2
	_add_unit("ash", "艾什", "碎星剑士", "player", _hero_ash, Vector2i(8, 2), GameState.get_hero_max_hp("ash"), 3, 4, 1, GameState.get_hero_atk("ash"), "碎星斩(击退)", 1, GameState.get_hero_atk("ash") + 8, true, false, "星陨断空斩", "以碎星之名——斩断前路！")
	_add_unit("lyra", "莱拉", "元素术师", "player", _hero_lyra, Vector2i(9, 1), GameState.get_hero_max_hp("lyra"), 3, 3, 3, GameState.get_hero_atk("lyra"), "苍雷术(远程)", 4, GameState.get_hero_atk("lyra") + 14, false, false, "天穹极雷葬", "星海听吾号令，天雷降临！")
	_add_unit("mia", "米娅", "星光咏者", "player", _hero_mia, Vector2i(10, 2), GameState.get_hero_max_hp("mia"), 3, 3, 2, GameState.get_hero_atk("mia"), "星光愈合", 3, 30 + GameState.get_hero_atk("mia") - 10, false, true, "星穹圣光降临", "愿星光庇护我们的归途！")

	# 6-Unit Royal Starhunter Elite Formation on the western bridgehead (x = 0..4)
	_spawn_enemy("heavy_1", "暗铁重卫·甲", "暗铁重卫", Vector2i(4, 1), 78, 16, 3, 1, "enemy_iron_heavy", "盾矛压制", 1, 20)
	_spawn_enemy("heavy_2", "暗铁重卫·乙", "暗铁重卫", Vector2i(4, 2), 78, 16, 3, 1, "enemy_iron_heavy", "盾矛压制", 1, 20)
	_spawn_enemy("captain", "暗铁队长", "王庭暗铁队长", Vector2i(2, 2), 92, 19, 3, 1, "enemy_raider", "暗铁裂斩", 1, 24)
	_spawn_enemy("xbow_1", "星枢弩手·北", "星枢弩手", Vector2i(1, 0), 58, 15, 3, 3, "enemy_astral_crossbow", "星枢贯射", 3, 19)
	_spawn_enemy("xbow_2", "星枢弩手·南", "星枢弩手", Vector2i(1, 3), 58, 15, 3, 3, "enemy_astral_crossbow", "星枢贯射", 3, 19)
	_spawn_enemy("kain", "猎星队长 凯恩", "王庭猎星队长", Vector2i(0, 1), 420, 28, 4, 2, "boss_kain", "星蚀断刺", 2, 34, "★ 猎星断罪斩", "星钥不属于叛徒——在这道绯红余烬下跪伏吧！")

	_grid_root.visible = true
	_turn_idx = 0
	_round_num = 1
	_tutorial_step = 1

	if _story_mgr != null and FileAccess.file_exists("res://data/story/prologue_ambush.json"):
		_story_mgr.start_story("res://data/story/prologue_ambush.json")
		await _story_mgr.sequence_finished

	_hud_root.visible = true
	_tutorial_panel.visible = true
	_sfx.play_ui_confirm()
	_show_banner("◆  王 庭 猎 星 队 合 围  ◆", 1.35)
	await get_tree().create_timer(1.4).timeout
	_start_next_turn()

func _add_unit(id: String, uname: String, role: String, team: String, node: Node3D, cell: Vector2i, hp: int, sp: int, move_r: int, atk_r: int, atk_dmg: int, sk_name: String, sk_r: int, sk_pow: int, knock: bool, is_heal: bool, ult_name: String = "", ult_quote: String = "", sprite_stem: String = "") -> void:
	var animator: TacticsSpriteAnimator
	if node != null:
		node.global_position = _grid_to_world(cell)
		var sprite: Sprite3D = node.get_node_or_null("Sprite3D") as Sprite3D
		if sprite != null:
			var resolved_stem: String = sprite_stem
			if resolved_stem == "":
				resolved_stem = ("hero_" + id) if team == "player" else "enemy_raider"
			var facing: Vector3 = Vector3.LEFT if team == "player" else Vector3.RIGHT
			animator = TacticsSpriteAnimator.new(sprite, resolved_stem, facing)
	var hp_bar: Node3D = _attach_hp_bar(node, team == "player", id == "kain")
	_units.append({
		"id": id,
		"name": uname,
		"role": role,
		"team": team,
		"node": node,
		"hp_bar": hp_bar,
		"animator": animator,
		"cell": cell,
		"hp": hp,
		"max_hp": hp,
		"locked_min_hp": int(float(hp) * 0.35) if id == "kain" else 0,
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

func _spawn_enemy(id: String, uname: String, role_name: String, cell: Vector2i, hp: int, dmg: int, move_r: int = 3, atk_r: int = 1, sprite_stem: String = "enemy_raider", sk_name: String = "暗矛突刺", sk_r: int = 1, sk_pow: int = 18, ult_name: String = "", ult_quote: String = "") -> void:
	var root: Node3D = Node3D.new()
	root.name = id
	_enemy_root.add_child(root)
	root.global_position = _grid_to_world(cell)

	var is_boss: bool = (id == "kain")
	var sh: MeshInstance3D = MeshInstance3D.new()
	var sh_mesh: PlaneMesh = PlaneMesh.new()
	sh_mesh.size = Vector2(1.25, 0.85) if is_boss else Vector2(1.05, 0.72)
	var sh_mat: ShaderMaterial = ShaderMaterial.new()
	sh_mat.shader = _shadow_shader
	sh_mesh.material = sh_mat
	sh.mesh = sh_mesh
	sh.position = Vector3(0.0, 0.025, 0.0)
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sh)

	var sp: Sprite3D = Sprite3D.new()
	sp.name = "Sprite3D"
	sp.position = Vector3(0.0, 0.84 if is_boss else 0.74, 0.0)
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.shaded = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var tex_path: String = "res://assets/sprites/" + sprite_stem + ".png"
	var tex: Texture2D = null
	if ResourceLoader.exists(tex_path):
		tex = load(tex_path) as Texture2D
	elif ResourceLoader.exists("res://assets/sprites/enemy_raider.png"):
		tex = load("res://assets/sprites/enemy_raider.png") as Texture2D
	if tex != null:
		sp.texture = tex
		var target_h: float = 1.72 if is_boss else (1.58 if id == "captain" else 1.50)
		sp.pixel_size = target_h / float(maxi(tex.get_height(), 64))
		if _volume_shader != null:
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = _volume_shader
			mat.set_shader_parameter("sprite_tex", tex)
			mat.set_shader_parameter("frame_count", 1.0)
			mat.set_shader_parameter("rim_color", Vector3(1.0, 0.38, 0.22) if is_boss else Vector3(0.75, 0.34, 0.46))
			mat.set_shader_parameter("rim_strength", 0.78 if is_boss else 0.24)
			sp.material_override = mat
	root.add_child(sp)
	if is_boss:
		_attach_kain_boss_aura(root)

	_add_unit(id, uname, role_name, "enemy", root, cell, hp, 0, move_r, atk_r, dmg, sk_name, sk_r, sk_pow, false, false, ult_name, ult_quote, sprite_stem)

func _attach_kain_boss_aura(root: Node3D) -> void:
	# 1. Ground crimson-gold aura halo (moves with Kain during dashes)
	var disc: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(1.75, 1.75)
	var dmat: StandardMaterial3D = StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.albedo_texture = _get_spark_tex()
	dmat.albedo_color = Color(1.0, 0.36, 0.22, 0.44)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.material = dmat
	disc.mesh = pm
	disc.position = Vector3(0.0, 0.045, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)
	_kain_aura_ring = disc
	_kain_aura_ring_mat = dmat

	# Crisp inner crimson-gold swordmaster ring
	var inner_ring: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.58
	torus.outer_radius = 0.66
	torus.rings = 28
	torus.ring_segments = 10
	inner_ring.mesh = torus
	inner_ring.scale = Vector3(1.0, 0.20, 1.0)
	inner_ring.position = Vector3(0.0, 0.06, 0.0)
	inner_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rmat: StandardMaterial3D = StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(1.0, 0.52, 0.24, 0.72)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	inner_ring.material_override = rmat
	root.add_child(inner_ring)

	# 2. Subtle top-fading vertical crimson-amber sword-aura shroud
	var shroud: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.40
	cm.bottom_radius = 0.64
	cm.height = 1.95
	cm.radial_segments = 20
	cm.cap_top = false
	cm.cap_bottom = false
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	smat.albedo_texture = _get_beam_fade_tex()
	smat.albedo_color = Color(1.0, 0.32, 0.20, 0.20)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cm.material = smat
	shroud.mesh = cm
	shroud.position = Vector3(0.0, 0.98, 0.0)
	shroud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(shroud)
	_kain_aura_shroud_mat = smat

	# 3. Rising crimson-gold sword-aura embers around armor & greatsword
	var pt: GPUParticles3D = GPUParticles3D.new()
	pt.position = Vector3(0.0, 0.38, 0.0)
	pt.amount = 18
	pt.lifetime = 1.45
	var ppm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	ppm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	ppm.emission_sphere_radius = 0.48
	ppm.direction = Vector3(0.0, 1.0, 0.0)
	ppm.spread = 18.0
	ppm.initial_velocity_min = 0.45
	ppm.initial_velocity_max = 0.95
	ppm.gravity = Vector3(0.0, 0.16, 0.0)
	pt.process_material = ppm
	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(0.085, 0.085)
	var pmat: StandardMaterial3D = StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pmat.albedo_texture = _get_spark_tex()
	pmat.albedo_color = Color(1.0, 0.50, 0.24, 0.92)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	qm.material = pmat
	pt.draw_pass_1 = qm
	root.add_child(pt)

	# 4. Dynamic crimson-gold OmniLight3D illuminating surrounding cobblestones
	var aura_light: OmniLight3D = OmniLight3D.new()
	aura_light.position = Vector3(0.0, 0.85, 0.18)
	aura_light.light_color = Color(1.0, 0.40, 0.24)
	aura_light.light_energy = 1.65
	aura_light.omni_range = 4.2
	root.add_child(aura_light)
	_kain_aura_light = aura_light

func _start_next_turn() -> void:
	if _check_battle_end():
		return

	var prev_idx: int = _turn_idx
	var safety: int = 0
	while safety < _units.size():
		_turn_idx = _turn_idx % _units.size()
		if _units[_turn_idx]["alive"]:
			break
		_turn_idx += 1
		safety += 1

	if _turn_idx < prev_idx:
		_round_num += 1

	_active_unit = _units[_turn_idx]
	_turn_idx = (_turn_idx + 1) % _units.size()
	_has_moved = false
	_active_unit["sp"] = mini(int(_active_unit["max_sp"]), int(_active_unit["sp"]) + 1)

	var is_hero: bool = (str(_active_unit["team"]) == "player")
	_refresh_turn_bar()
	_refresh_unit_card()
	_update_tutorial_hint()
	_clear_tile_highlights()

	# Clear turn-switch signals: camera center shift + 3D golden/crimson ring + light pillar + chime + banner
	var active_node: Node3D = _active_unit.get("node", null) as Node3D
	if active_node != null:
		_active_indicator.global_position = active_node.global_position
		_trigger_turn_indicator(is_hero)
		if _camera_rig != null:
			_camera_rig.set_tactics_focus(active_node.global_position)

	_sfx.play_turn_chime()
	var turn_txt: String = ("◆  " + str(_active_unit["name"]) + " 的回合  ◆") if is_hero else ("◆  敌军行动：" + str(_active_unit["name"]) + "  ◆")
	_show_banner(turn_txt, 0.72, true)

	# Pop-in pulse on the bottom-left Active Unit Card
	_left_panel.scale = Vector2(0.95, 0.95)
	_left_panel.modulate = Color(1.18, 1.12, 0.96, 1.0)
	var card_tw: Tween = create_tween().set_parallel(true)
	card_tw.tween_property(_left_panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	card_tw.tween_property(_left_panel, "modulate", Color.WHITE, 0.28)

	if is_hero:
		state = BattleState.PLAYER_MOVE
		_set_commands_enabled(true)
		_reachable_cells = _compute_reachable(_active_unit["cell"], int(_active_unit["move"]))
		for c: Vector2i in _reachable_cells:
			_set_tile_mat(c, _mat_tile_move)
		_btn_move.grab_focus()
	else:
		state = BattleState.ENEMY_TURN
		_set_commands_enabled(false)
		if str(_active_unit["id"]) == "kain" and _round_num >= 3 and not _kain_forced_ult_done:
			_kain_forced_ult_done = true
			await _execute_kain_ultimate(_active_unit, true)
			_start_next_turn()
		else:
			_run_enemy_ai()

func _update_tutorial_hint() -> void:
	if not _tutorial_panel.visible:
		return
	var uid: String = str(_active_unit.get("id", ""))
	if str(_active_unit.get("team", "")) == "enemy":
		_tutorial_lbl.text = "◆ 敌军行动回合 · 镜头已自动跟随当前行动单位（按 Q/E 或右键拖拽可自由旋转视角）"
		return
	if uid == "ash" and _tutorial_step == 1:
		_tutorial_lbl.text = "◆ 首战教学 1/4：点击【移动】靠近西侧伏兵，或体验全新【★ 星陨断空斩】终极奥义！"
	elif uid == "ash" and _tutorial_step == 2:
		_tutorial_lbl.text = "◆ 首战教学 2/4：左键点击蓝色高亮格移动到敌军身旁（右键可取消）"
	elif uid == "ash" and _tutorial_step == 3:
		_tutorial_lbl.text = "◆ 首战教学 3/4：点击【碎星斩】或【★ 星陨断空斩 (3 SP)】释放必杀技！"
	elif uid == "lyra":
		_tutorial_lbl.text = "◆ 首战教学 4/4：莱拉可释放【苍雷术】或全屏奥义【★ 天穹极雷葬 (3 SP)】！"
	elif uid == "mia":
		_tutorial_lbl.text = "◆ 战术提示：米娅的【★ 星穹圣光降临】可为全体友军大幅回血并回复 SP！"
	else:
		_tutorial_lbl.text = "◆ 战术提示：积攒 3 SP 可释放专属奥义 · Q/E 或右键拖拽旋转视角 · 悬停单位查看伤害预测"

func _refresh_turn_bar() -> void:
	_round_lbl.text = "回合 " + str(_round_num) + "\n行动次序"
	for c: Node in _turn_bar_box.get_children():
		c.queue_free()

	var ordered: Array[Dictionary] = [_active_unit]
	var cur_pos: int = _turn_idx
	for _i: int in range(_units.size()):
		var u: Dictionary = _units[cur_pos % _units.size()]
		cur_pos += 1
		if bool(u["alive"]) and str(u["id"]) != str(_active_unit["id"]):
			ordered.append(u)

	for idx: int in range(ordered.size()):
		var u: Dictionary = ordered[idx]
		var is_cur: bool = (idx == 0)
		var is_hero: bool = (str(u["team"]) == "player")

		var slot: PanelContainer = PanelContainer.new()
		var border_col: Color = Color(1.0, 0.88, 0.42, 1.0) if is_cur else (Color(0.45, 0.72, 0.96, 0.75) if is_hero else Color(0.92, 0.36, 0.36, 0.75))
		var bg_col: Color = Color(0.22, 0.17, 0.08, 0.96) if is_cur else Color(0.08, 0.08, 0.13, 0.86)
		var style: StyleBoxFlat = _make_panel_style(bg_col, border_col)
		style.set_border_width_all(2 if is_cur else 1)
		style.content_margin_left = 8
		style.content_margin_right = 8
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		slot.add_theme_stylebox_override("panel", style)

		var hbox: HBoxContainer = HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 6)
		slot.add_child(hbox)

		var icon: TextureRect = TextureRect.new()
		icon.custom_minimum_size = Vector2(46, 46) if is_cur else Vector2(36, 36)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var uid_i: String = str(u["id"])
		var pkey: String = uid_i if _portraits.has(uid_i) else "enemy"
		icon.texture = _portraits.get(pkey, null) as Texture2D
		hbox.add_child(icon)

		var tag_txt: String = ("▶ " if is_cur else "") + str(u["name"])
		var lbl: Label = _make_label(tag_txt, 22 if is_cur else 18, Color(1.0, 0.92, 0.60, 1.0) if is_cur else (Color(0.88, 0.92, 0.98, 0.92) if is_hero else Color(0.98, 0.62, 0.58, 0.92)))
		hbox.add_child(lbl)
		_turn_bar_box.add_child(slot)

func _refresh_unit_card() -> void:
	var uid: String = str(_active_unit["id"])
	var is_hero: bool = (str(_active_unit["team"]) == "player")
	_unit_name_lbl.text = str(_active_unit["name"])
	_unit_role_lbl.text = "· " + str(_active_unit["role"])

	_unit_hp_bar.max_value = int(_active_unit["max_hp"])
	_unit_hp_bar.value = int(_active_unit["hp"])
	_unit_hp_lbl.text = str(_active_unit["hp"]) + "/" + str(_active_unit["max_hp"])

	var sp_val: int = int(_active_unit["sp"])
	_unit_sp_bar.max_value = int(_active_unit["max_sp"])
	_unit_sp_bar.value = sp_val
	_unit_sp_lbl.text = str(sp_val) + "/" + str(_active_unit["max_sp"])

	_unit_stats_lbl.text = "移动 " + str(_active_unit["move"]) + "  ·  射程 " + str(_active_unit["atk_range"]) + "  ·  攻击 " + str(_active_unit["atk_dmg"])
	var pkey_c: String = uid if _portraits.has(uid) else "enemy"
	_unit_portrait.texture = _portraits.get(pkey_c, null) as Texture2D

	_btn_skill.text = "  " + str(_active_unit["skill_name"]) + " (2 SP)"
	var sk_key: String = uid + "_skill"
	if _icons.has(sk_key):
		_btn_skill.icon = _icons[sk_key] as Texture2D

	var ult_title: String = str(_active_unit.get("ult_name", ""))
	_btn_ult.text = "  ★ " + (ult_title if ult_title != "" else "终极奥义") + " (3 SP)"
	var ult_key: String = uid + "_ult"
	if _icons.has(ult_key):
		_btn_ult.icon = _icons[ult_key] as Texture2D

func _set_commands_enabled(enabled: bool) -> void:
	var sp_val: int = int(_active_unit.get("sp", 0))
	var is_hero: bool = (str(_active_unit.get("team", "")) == "player")
	_btn_move.disabled = (not enabled) or _has_moved
	_btn_attack.disabled = not enabled
	_btn_skill.disabled = (not enabled) or sp_val < 2
	_btn_ult.disabled = (not enabled) or (not is_hero) or sp_val < 3
	_btn_wait.disabled = not enabled

func _on_cmd_move() -> void:
	if state != BattleState.PLAYER_COMMAND and state != BattleState.PLAYER_TARGET:
		return
	if _has_moved:
		return
	_sfx.play_ui_move()
	state = BattleState.PLAYER_MOVE
	if _tutorial_step == 1:
		_tutorial_step = 2
		_update_tutorial_hint()
	_reachable_cells = _compute_reachable(_active_unit["cell"], int(_active_unit["move"]))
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

func _on_cmd_ultimate() -> void:
	if int(_active_unit["sp"]) < 3:
		return
	_sfx.play_ui_confirm()
	var uid: String = str(_active_unit["id"])
	if uid == "ash":
		# Ash targets an enemy within 3 tiles for his colossal AoE cleave
		_show_banner("请选择 3 格内敌军释放【星陨断空斩】", 0.9, true)
		_enter_target_mode("ultimate", 3, false)
	else:
		# Lyra (all enemies) & Mia (all allies) fire immediately with full Cut-In!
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
	for x: int in range(GRID_W):
		for z: int in range(GRID_H):
			var c: Vector2i = Vector2i(x, z)
			var dist: int = absi(x - origin.x) + absi(z - origin.y)
			if dist > 0 and dist <= rng:
				_targetable_cells.append(c)
				_set_tile_mat(c, _mat_tile_heal if is_heal else _mat_tile_attack)

func _compute_reachable(start: Vector2i, move_range: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for x: int in range(GRID_W):
		for z: int in range(GRID_H):
			var c: Vector2i = Vector2i(x, z)
			var dist: int = absi(x - start.x) + absi(z - start.y)
			if dist > 0 and dist <= move_range and _get_unit_at(c).is_empty():
				result.append(c)
	return result

func _get_unit_at(cell: Vector2i) -> Dictionary:
	for u: Dictionary in _units:
		if bool(u["alive"]) and u["cell"] == cell:
			return u
	return {}

func _set_tile_mat(c: Vector2i, mat: Material) -> void:
	if _is_in_bounds(c):
		var mi: MeshInstance3D = _tile_meshes[c.x][c.y] as MeshInstance3D
		mi.material_override = mat

func _clear_tile_highlights() -> void:
	for x: int in range(GRID_W):
		for z: int in range(GRID_H):
			_set_tile_mat(Vector2i(x, z), _mat_tile_base)
	_hover_cursor.visible = false

func _update_mouse_hover(mpos: Vector2) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var ray_orig: Vector3 = cam.project_ray_origin(mpos)
	var ray_dir: Vector3 = cam.project_ray_normal(mpos)
	if absf(ray_dir.y) < 0.001:
		return
	var t: float = -ray_orig.y / ray_dir.y
	if t < 0.0:
		return
	var hit: Vector3 = ray_orig + ray_dir * t
	var cell: Vector2i = _world_to_grid(hit)
	if _is_in_bounds(cell):
		_hovered_cell = cell
		_hover_cursor.visible = true
		_hover_cursor.position = _grid_to_world(cell) + Vector3(0.0, 0.06, 0.0)
		_update_forecast_card(cell)
	else:
		_hovered_cell = Vector2i(-1, -1)
		_hover_cursor.visible = false
		_forecast_panel.visible = false

func _update_forecast_card(cell: Vector2i) -> void:
	var target: Dictionary = _get_unit_at(cell)
	if target.is_empty():
		_forecast_panel.visible = false
		return
	_forecast_panel.visible = true
	_forecast_title_lbl.text = str(target["name"]) + "  (" + str(target["role"]) + ")"
	_forecast_hp_bar.max_value = int(target["max_hp"])
	_forecast_hp_bar.value = int(target["hp"])
	_forecast_hp_lbl.text = "HP  " + str(target["hp"]) + " / " + str(target["max_hp"])

	if state == BattleState.PLAYER_TARGET and cell in _targetable_cells:
		if _active_skill_mode == "ultimate" and str(target["team"]) == "enemy":
			var remain_u: int = maxi(0, int(target["hp"]) - 42)
			var tag_u: String = "  [必杀!]" if remain_u == 0 else "  [周围溅射28]"
			_forecast_dmg_lbl.text = "★ 奥义伤害：-42 · 命中 100%" + tag_u
			_forecast_dmg_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36, 1.0))
			return
		var use_sk: bool = (_active_skill_mode == "skill")
		var is_heal: bool = use_sk and bool(_active_unit["is_heal"])
		var pow_val: int = int(_active_unit["skill_pow"]) if use_sk else int(_active_unit["atk_dmg"])
		if is_heal and str(target["team"]) == "player":
			_forecast_dmg_lbl.text = "预计恢复：+" + str(pow_val) + " HP · 命中 100%"
			_forecast_dmg_lbl.add_theme_color_override("font_color", Color(0.42, 1.0, 0.64, 1.0))
		elif not is_heal and str(target["team"]) == "enemy":
			var remain: int = maxi(0, int(target["hp"]) - pow_val)
			var extra: String = "  [可击杀!]" if remain == 0 else ("  [击退1格]" if (use_sk and bool(_active_unit["knockback"])) else "")
			_forecast_dmg_lbl.text = "预计伤害：-" + str(pow_val) + " · 命中 100%" + extra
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
		if _tutorial_step == 2:
			_tutorial_step = 3
			_update_tutorial_hint()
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
			if _tutorial_step <= 3:
				_tutorial_step = 4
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
		if _tutorial_step <= 3:
			_tutorial_step = 4
		await _execute_action(_active_unit, target, _active_skill_mode == "skill")
		_start_next_turn()

func _move_unit_smooth(u: Dictionary, dest: Vector2i) -> void:
	var node: Node3D = u["node"]
	var animator: TacticsSpriteAnimator = u["animator"]
	var end_pos: Vector3 = _grid_to_world(dest)
	var travel: Vector3 = end_pos - node.global_position
	if animator != null:
		animator.play_walk(travel)
	u["cell"] = dest
	if _camera_rig != null:
		_camera_rig.set_tactics_focus(end_pos)
	var walk: Tween = create_tween()
	var duration: float = clampf(travel.length() / 6.0, 0.28, 0.85)
	walk.tween_property(node, "global_position", end_pos, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await walk.finished
	if animator != null:
		animator.play_idle()

func _play_ultimate_cutin(caster: Dictionary) -> void:
	var uid: String = str(caster["id"])
	_ult_portrait.texture = _portraits.get(uid, _portraits.get("enemy", null)) as Texture2D
	_ult_title_lbl.text = str(caster.get("ult_name", "终极奥义"))
	_ult_quote_lbl.text = "「" + str(caster.get("ult_quote", "")) + "」"

	var band_style: StyleBoxFlat = _ult_band.get_theme_stylebox("panel") as StyleBoxFlat
	if uid == "kain":
		_ult_tag_lbl.text = "★  王 庭 猎 星 奥 义  ·  STARHUNTER JUDGMENT  ★"
		_ult_tag_lbl.add_theme_color_override("font_color", Color(1.0, 0.56, 0.50, 0.98))
		_ult_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.36, 0.32, 1.0))
		if band_style != null:
			band_style.bg_color = Color(0.14, 0.04, 0.06, 0.96)
			band_style.border_color = Color(1.0, 0.34, 0.28, 0.98)
	else:
		_ult_tag_lbl.text = "★  终 极 奥 义  ·  ASTRAL BURST  ★"
		_ult_tag_lbl.add_theme_color_override("font_color", Color(0.76, 0.88, 1.0, 0.95))
		_ult_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.48, 1.0))
		if band_style != null:
			band_style.bg_color = Color(0.07, 0.06, 0.14, 0.96)
			band_style.border_color = Color(1.0, 0.84, 0.42, 0.98)

	_ult_overlay.visible = true
	_ult_backdrop.color.a = 0.0
	_ult_band.modulate.a = 0.0
	_ult_band.scale = Vector2(1.0, 0.15)
	_ult_portrait.modulate.a = 0.0
	_ult_portrait.position.x = -80.0

	_sfx.play_ultimate_cutin()

	var intro: Tween = create_tween().set_parallel(true)
	intro.tween_property(_ult_backdrop, "color:a", 0.72, 0.18)
	intro.tween_property(_ult_band, "modulate:a", 1.0, 0.16)
	intro.tween_property(_ult_band, "scale:y", 1.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	intro.tween_property(_ult_portrait, "modulate:a", 1.0, 0.22)
	intro.tween_property(_ult_portrait, "position:x", 0.0, 0.26).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	await intro.finished

	await get_tree().create_timer(0.68).timeout

	var outro: Tween = create_tween().set_parallel(true)
	outro.tween_property(_ult_backdrop, "color:a", 0.0, 0.20)
	outro.tween_property(_ult_band, "modulate:a", 0.0, 0.18)
	outro.tween_property(_ult_band, "scale:y", 0.2, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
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
		var sheet_frames: int = animator.play_action(direction, false) if animator != null else 0
		var frames: int = sheet_frames if sheet_frames > 1 else 6
		var contact: int = mini(CONTACT_FRAME, frames - 1)
		var frame_time: float = 1.0 / TacticsSpriteAnimator.ACTION_FPS
		var windup_time: float = contact * frame_time

		var windup: Tween = create_tween().set_parallel(true)
		windup.tween_property(actor, "global_position", origin + direction * 0.45, windup_time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		if sheet_frames > 1:
			windup.tween_method(func(phase: float) -> void: animator.set_action_frame(mini(floori(phase), contact - 1)), 0.0, float(contact), windup_time)
		await windup.finished

		if sheet_frames > 1:
			animator.set_action_frame(contact)
		_sfx.play_slash()
		_vfx.play_ultimate_ash(hit_pos)
		if _camera_rig != null:
			_camera_rig.shake(0.52, 0.36)

		# Primary target (42 dmg + knockback) + adjacent 1-tile AoE enemies (28 dmg)
		var center_cell: Vector2i = primary_target["cell"]
		for u: Dictionary in _units:
			if bool(u["alive"]) and str(u["team"]) == "enemy":
				var d: int = absi(u["cell"].x - center_cell.x) + absi(u["cell"].y - center_cell.y)
				if d == 0:
					_deal_ultimate_damage(caster, u, direction, 42, true)
				elif d == 1:
					_deal_ultimate_damage(caster, u, direction, 28, false)

		_prior_time_scale = Engine.time_scale
		_holding_impact = true
		Engine.time_scale = 0.0
		await get_tree().create_timer(ULT_HITSTOP_SECONDS, true, false, true).timeout
		_release_hitstop()

		var recovery_time: float = (frames - contact) * frame_time
		var recovery: Tween = create_tween().set_parallel(true)
		recovery.tween_property(actor, "global_position", origin, recovery_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if sheet_frames > 1:
			recovery.tween_method(func(phase: float) -> void: animator.set_action_frame(mini(floori(phase), frames - 1)), float(contact), float(frames), recovery_time)
		await recovery.finished
	elif uid == "lyra":
		var enemies: Array[Dictionary] = []
		var target_positions: Array[Vector3] = []
		var avg_pos: Vector3 = Vector3.ZERO
		for u: Dictionary in _units:
			if bool(u["alive"]) and str(u["team"]) == "enemy":
				enemies.append(u)
				var en_node: Node3D = u["node"]
				target_positions.append(en_node.global_position)
				avg_pos += en_node.global_position
		if not enemies.is_empty():
			avg_pos /= float(enemies.size())
			if _camera_rig != null:
				_camera_rig.focus_action(avg_pos + Vector3.UP * 0.9)
		if animator != null:
			animator.play_action_auto(Vector3.LEFT, true, TacticsSpriteAnimator.CAST_FPS)
		await get_tree().create_timer(0.45).timeout
		_sfx.play_thunder()
		_vfx.play_ultimate_lyra(origin, target_positions)
		if _camera_rig != null:
			_camera_rig.shake(0.50, 0.42)
		for u: Dictionary in enemies:
			var unode: Node3D = u["node"]
			_deal_ultimate_damage(caster, u, origin.direction_to(unode.global_position), 34, false)
		_prior_time_scale = Engine.time_scale
		_holding_impact = true
		Engine.time_scale = 0.0
		await get_tree().create_timer(ULT_HITSTOP_SECONDS, true, false, true).timeout
		_release_hitstop()
		await get_tree().create_timer(0.45).timeout
	elif uid == "mia":
		var ally_positions: Array[Vector3] = []
		var avg_ally: Vector3 = Vector3.ZERO
		for u: Dictionary in _units:
			if bool(u["alive"]) and str(u["team"]) == "player":
				var anode: Node3D = u["node"]
				ally_positions.append(anode.global_position)
				avg_ally += anode.global_position
		if not ally_positions.is_empty():
			avg_ally /= float(ally_positions.size())
			if _camera_rig != null:
				_camera_rig.focus_action(avg_ally + Vector3.UP * 0.8)
		if animator != null:
			animator.play_action_auto(Vector3.LEFT, true, TacticsSpriteAnimator.CAST_FPS)
		await get_tree().create_timer(0.48).timeout
		_sfx.play_heal()
		_vfx.play_ultimate_mia(ally_positions)
		for u: Dictionary in _units:
			if bool(u["alive"]) and str(u["team"]) == "player":
				var anode: Node3D = u["node"]
				u["hp"] = mini(int(u["max_hp"]), int(u["hp"]) + 45)
				u["sp"] = mini(int(u["max_sp"]), int(u["sp"]) + 1)
				_update_hp_bar(u)
				_spawn_floating_text(anode.global_position + Vector3.UP * 1.72, "+45 HP  +1 SP", Color(0.50, 1.0, 0.72))
		_refresh_unit_card()
		await get_tree().create_timer(0.65).timeout

	if animator != null:
		animator.play_idle()
	if _camera_rig != null:
		_camera_rig.clear_action_focus()

func _apply_unit_damage(attacker: Dictionary, target: Dictionary, direction: Vector3, power: int, from_ultimate: bool, knockback: bool, use_skill: bool) -> void:
	var victim: Node3D = target["node"]
	var hit_pos: Vector3 = victim.global_position
	var uid: String = str(target["id"])
	var min_hp: int = int(target.get("locked_min_hp", 0))
	var old_hp: int = int(target["hp"])
	var next_hp: int = maxi(min_hp, old_hp - power)
	var actual_dmg: int = maxi(0, old_hp - next_hp)
	target["hp"] = next_hp
	_update_hp_bar(target)

	var float_col: Color = Color(1.0, 0.90, 0.34) if from_ultimate else (Color(1.0, 0.86, 0.36) if use_skill else Color(1.0, 0.42, 0.34))
	var prefix_txt: String = "★ -" if from_ultimate else "-"
	var suffix_txt: String = "!" if (from_ultimate or use_skill) else ""
	_spawn_floating_text(hit_pos + Vector3.UP * 1.70, prefix_txt + str(actual_dmg) + suffix_txt, float_col)

	if uid == "kain" and next_hp <= min_hp and (from_ultimate or use_skill) and not _kain_ult_hit_spoken:
		_kain_ult_hit_spoken = true
		_spawn_floating_text(hit_pos + Vector3.UP * 2.25, "「雕虫小技，连星钥的皮毛都未触及！」", Color(1.0, 0.46, 0.40))
		_show_banner("猎星队长 凯恩：「雕虫小技，连星钥的皮毛都未触及！」", 1.85, true)

	if next_hp == 0:
		target["alive"] = false
		var defeat: Tween = create_tween()
		if str(target["team"]) == "player":
			# Hero falls down cleanly on bridge instead of vanishing
			var sp_hero: Sprite3D = victim.get_node_or_null("Sprite3D") as Sprite3D
			if sp_hero != null:
				defeat.tween_property(sp_hero, "rotation_degrees:z", -74.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				defeat.parallel().tween_property(sp_hero, "position:y", 0.34, 0.28)
		else:
			defeat.tween_property(victim, "scale", Vector3.ONE * 0.01, 0.22)
			defeat.tween_callback(victim.hide)
	elif knockback and uid != "kain":
		var offset: Vector2i = target["cell"] - attacker["cell"]
		var dest: Vector2i = target["cell"] + offset.sign()
		if _is_in_bounds(dest) and _get_unit_at(dest).is_empty():
			target["cell"] = dest
			var push: Tween = create_tween()
			push.tween_property(victim, "global_position", _grid_to_world(dest), 0.18).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)

func _deal_ultimate_damage(attacker: Dictionary, target: Dictionary, direction: Vector3, power: int, knockback: bool) -> void:
	var victim: Node3D = target["node"]
	var hit_pos: Vector3 = victim.global_position
	_vfx.play_hit_impact(hit_pos)
	_flash_hit(victim, direction)
	_apply_unit_damage(attacker, target, direction, power, true, knockback, true)

func _execute_kain_ultimate(caster: Dictionary, scripted_finish: bool) -> void:
	caster["sp"] = 0
	_refresh_unit_card()
	await _play_ultimate_cutin(caster)

	var actor: Node3D = caster["node"]
	var origin: Vector3 = actor.global_position
	var animator: TacticsSpriteAnimator = caster["animator"]
	var heroes: Array[Dictionary] = []
	var avg_pos: Vector3 = Vector3.ZERO
	for u: Dictionary in _units:
		if bool(u["alive"]) and str(u["team"]) == "player":
			heroes.append(u)
			avg_pos += (u["node"] as Node3D).global_position
	if heroes.is_empty():
		return
	avg_pos /= float(heroes.size())
	var charge_dir: Vector3 = origin.direction_to(avg_pos)
	if _camera_rig != null:
		_camera_rig.focus_action(avg_pos + Vector3.UP * 0.85)

	var dash_pos: Vector3 = avg_pos - charge_dir * 1.4
	if animator != null:
		animator.play_action(charge_dir, false)
	var dash_tw: Tween = create_tween()
	dash_tw.tween_property(actor, "global_position", dash_pos, 0.24).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	await dash_tw.finished

	if animator != null:
		animator.set_action_frame(3)
	_sfx.play_slash()
	_sfx.play_boom()

	# Fullscreen crimson sword-aura flash + heavy shake (kept translucent so cleave VFX stays razor-sharp)
	if _boss_flash_rect != null:
		_boss_flash_rect.color = Color(0.92, 0.14, 0.18, 0.34)
		var f_tw: Tween = create_tween()
		f_tw.tween_property(_boss_flash_rect, "color:a", 0.0, 0.58).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _camera_rig != null:
		_camera_rig.shake(0.82, 0.58)

	for h: Dictionary in heroes:
		var hnode: Node3D = h["node"] as Node3D
		var hp_pos: Vector3 = hnode.global_position
		_vfx.play_boss_cleave(hp_pos)
		_flash_hit(hnode, charge_dir)
		var dmg: int = 38
		if scripted_finish:
			var hid: String = str(h["id"])
			if hid == "ash":
				dmg = int(h["hp"]) + 24
			else:
				var keep_hp: int = clampi(int(float(h["max_hp"]) * 0.14), 8, 18)
				dmg = maxi(18, int(h["hp"]) - keep_hp)
		_apply_unit_damage(caster, h, charge_dir, dmg, true, false, true)

	_prior_time_scale = Engine.time_scale
	_holding_impact = true
	Engine.time_scale = 0.0
	await get_tree().create_timer(ULT_HITSTOP_SECONDS * 1.35, true, false, true).timeout
	_release_hitstop()

	var back_tw: Tween = create_tween()
	back_tw.tween_property(actor, "global_position", origin, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await back_tw.finished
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
		attacker["sp"] = maxi(0, int(attacker["sp"]) - 2)
		_refresh_unit_card()
		_show_banner("◆  " + str(attacker["skill_name"]) + "  ◆", 0.55, true)
		if _camera_rig != null:
			_camera_rig.focus_action(victim.global_position + Vector3.UP * 0.8)

	var windup: Tween = create_tween().set_parallel(true)
	var charge: OmniLight3D
	if caster:
		charge = OmniLight3D.new()
		charge.position.y = 0.9
		charge.light_color = Color("#85ffbc") if bool(attacker["is_heal"]) else Color("#83bfff")
		charge.light_energy = 0.0
		charge.omni_range = 2.1
		actor.add_child(charge)
		windup.tween_property(charge, "light_energy", 1.7, windup_time)
		windup.tween_property(actor, "global_position", origin + Vector3.UP * 0.14, windup_time)
	else:
		var ready_pos: Vector3 = origin - direction * 0.14
		windup.tween_property(actor, "global_position", ready_pos, windup_time * 0.65)
		windup.tween_property(actor, "global_position", origin + direction * 0.34, windup_time * 0.35).from(ready_pos).set_delay(windup_time * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if sheet_frames > 1:
		windup.tween_method(func(phase: float) -> void: animator.set_action_frame(mini(floori(phase), contact - 1)), 0.0, float(contact), windup_time)
	await windup.finished

	if sheet_frames > 1:
		animator.set_action_frame(contact)
	if charge != null:
		charge.queue_free()
	var heal: bool = use_skill and bool(attacker["is_heal"])
	var power: int = int(attacker["skill_pow"]) if use_skill else int(attacker["atk_dmg"])
	if heal:
		_sfx.play_heal()
		_vfx.play_starlight_heal(victim.global_position)
		target["hp"] = mini(int(target["max_hp"]), int(target["hp"]) + power)
		_update_hp_bar(target)
		_spawn_floating_text(victim.global_position + Vector3.UP * 1.65, "+" + str(power), Color(0.45, 1.0, 0.66))
	else:
		_apply_strike(attacker, target, origin, direction, use_skill, power)
		_prior_time_scale = Engine.time_scale
		_holding_impact = true
		Engine.time_scale = 0.0
		await get_tree().create_timer(HITSTOP_SECONDS, true, false, true).timeout
		_release_hitstop()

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

func _apply_strike(attacker: Dictionary, target: Dictionary, origin: Vector3, direction: Vector3, use_skill: bool, power: int) -> void:
	var victim: Node3D = target["node"]
	var hit_pos: Vector3 = victim.global_position
	var shake: float = 0.16
	if use_skill and str(attacker["id"]) == "lyra":
		_sfx.play_thunder()
		_vfx.play_azure_thunder(origin, hit_pos)
		shake = 0.38
	else:
		_sfx.play_slash()
		if use_skill and str(attacker["id"]) == "ash":
			_vfx.play_shatter_slash(hit_pos)
			shake = 0.32
		else:
			_vfx.play_basic_slash(hit_pos)
	_vfx.play_hit_impact(hit_pos)
	_flash_hit(victim, direction)
	if _camera_rig != null:
		_camera_rig.shake(shake, 0.24)
	_apply_unit_damage(attacker, target, direction, power, false, use_skill and bool(attacker["knockback"]), use_skill)

func _release_hitstop() -> void:
	if _holding_impact:
		Engine.time_scale = _prior_time_scale
		_holding_impact = false

func _exit_tree() -> void:
	_release_hitstop()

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

# === Shared Red Iron Town Pixel Emblem & Top-Fading Light Beacon Helpers ===

func _get_emblem_tex(kind: String) -> Texture2D:
	if _emblem_tex_cache.has(kind):
		return _emblem_tex_cache[kind] as Texture2D
	var fill_c: Color = Color(0.38, 0.22, 0.05, 1.0)
	var border_c: Color = Color(1.0, 0.88, 0.34, 1.0)
	var glow_c: Color = Color(1.0, 0.78, 0.24, 1.0)
	if kind == "side_avail":
		fill_c = Color(0.08, 0.22, 0.44, 1.0)
		border_c = Color(0.46, 0.90, 1.0, 1.0)
		glow_c = Color(0.36, 0.82, 1.0, 1.0)
	var sz: int = 48
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = 23.5
	for py: int in range(sz):
		for px: int in range(sz):
			var md: float = absf(float(px) - half) + absf(float(py) - half)
			var col: Color = Color(0.0, 0.0, 0.0, 0.0)
			if md <= 13.5:
				var grad: float = clampf(1.0 - (md / 13.5) * 0.42, 0.52, 1.05)
				var top_lit: float = 1.12 if float(py) < half else 0.88
				col = Color(minf(fill_c.r * grad * top_lit, 1.0), minf(fill_c.g * grad * top_lit, 1.0), minf(fill_c.b * grad * top_lit, 1.0), 0.96)
			elif md <= 15.2:
				col = Color(0.06, 0.05, 0.08, 1.0)
			elif md <= 18.2:
				var top_b: float = 1.10 if float(py) <= half else 0.78
				col = Color(minf(border_c.r * top_b, 1.0), minf(border_c.g * top_b, 1.0), minf(border_c.b * top_b, 1.0), 1.0)
			elif md <= 19.8:
				col = Color(0.05, 0.04, 0.07, 0.92)
			elif md <= 24.5:
				var ga: float = clampf((24.5 - md) / 4.7, 0.0, 1.0)
				col = Color(glow_c.r, glow_c.g, glow_c.b, pow(ga, 1.8) * 0.42)
			img.set_pixel(px, py, col)
	var tex: Texture2D = ImageTexture.create_from_image(img)
	_emblem_tex_cache[kind] = tex
	return tex

func _build_emblem_badge(kind: String, glyph: String, glyph_col: Color, glyph_sz: int, px_sz: float) -> Node3D:
	var holder: Node3D = Node3D.new()
	var bg: Sprite3D = Sprite3D.new()
	bg.texture = _get_emblem_tex(kind)
	bg.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bg.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bg.shaded = false
	bg.pixel_size = px_sz
	bg.render_priority = 1
	holder.add_child(bg)

	var lbl: Label3D = Label3D.new()
	lbl.text = glyph
	lbl.font_size = glyph_sz
	lbl.outline_size = 9
	lbl.outline_modulate = Color(0.05, 0.04, 0.08, 1.0)
	lbl.modulate = glyph_col
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.render_priority = 3
	lbl.position = Vector3(0.0, 0.01, 0.02)
	holder.add_child(lbl)
	return holder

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

func _get_beam_fade_tex() -> Texture2D:
	if _beam_fade_tex != null:
		return _beam_fade_tex
	var img: Image = Image.create(4, 32, false, Image.FORMAT_RGBA8)
	for py: int in range(32):
		# uv.y = 0 at top -> alpha 0.0; bottom -> soft peak tapering at base
		var fy: float = float(py) / 31.0
		var alpha: float = clampf(pow(fy, 1.75) * smoothstep(0.0, 0.14, 1.0 - fy), 0.0, 1.0)
		for px: int in range(4):
			img.set_pixel(px, py, Color(1.0, 1.0, 1.0, alpha))
	_beam_fade_tex = ImageTexture.create_from_image(img)
	return _beam_fade_tex

func _add_story_stardust(parent: Node3D, col: Color, amount: int, origin: Vector3) -> GPUParticles3D:
	var pt: GPUParticles3D = GPUParticles3D.new()
	pt.position = origin
	pt.amount = amount
	pt.lifetime = 1.7
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.36
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 16.0
	pm.initial_velocity_min = 0.34
	pm.initial_velocity_max = 0.72
	pm.gravity = Vector3(0.0, 0.10, 0.0)
	pt.process_material = pm
	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(0.09, 0.09)
	var pmat: StandardMaterial3D = StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pmat.albedo_texture = _get_spark_tex()
	pmat.albedo_color = Color(col.r, col.g, col.b, 0.90)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	qm.material = pmat
	pt.draw_pass_1 = qm
	parent.add_child(pt)
	return pt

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
	if nearest.is_empty():
		_start_next_turn()
		return

	var reach_rng: int = int(_active_unit["atk_range"])
	if best_dist > reach_rng:
		var reachable: Array[Vector2i] = _compute_reachable(_active_unit["cell"], int(_active_unit["move"]))
		var best_cell: Vector2i = _active_unit["cell"]
		var best_cell_dist: int = best_dist
		for c: Vector2i in reachable:
			var d: int = absi(c.x - nearest["cell"].x) + absi(c.y - nearest["cell"].y)
			if d < best_cell_dist:
				best_cell_dist = d
				best_cell = c
		if best_cell != _active_unit["cell"]:
			await _move_unit_smooth(_active_unit, best_cell)

	var final_dist: int = absi(_active_unit["cell"].x - nearest["cell"].x) + absi(_active_unit["cell"].y - nearest["cell"].y)
	if final_dist <= reach_rng:
		var use_sk: bool = (int(_active_unit["sp"]) >= 2 and str(_active_unit["id"]) == "kain")
		await _execute_action(_active_unit, nearest, use_sk)
	_start_next_turn()

func _check_battle_end() -> bool:
	var enemies_alive: int = 0
	var heroes_alive: int = 0
	var ash_down: bool = false
	for u: Dictionary in _units:
		if str(u["team"]) == "enemy":
			if bool(u["alive"]):
				enemies_alive += 1
		else:
			if bool(u["alive"]) and int(u["hp"]) > 0:
				heroes_alive += 1
			elif str(u["id"]) == "ash":
				ash_down = true

	if ash_down or heroes_alive == 0 or enemies_alive == 0:
		state = BattleState.VICTORY
		_battle_completed = true
		_active_indicator.visible = false
		_clear_tile_highlights()
		_forecast_panel.visible = false
		_tutorial_panel.visible = false
		_set_commands_enabled(false)

		# Dramatic defeat & white/crimson flash before mysterious rescue sequence
		_sfx.play_boom()
		if _camera_rig != null:
			_camera_rig.shake(0.70, 0.50)
		if _boss_flash_rect != null:
			_boss_flash_rect.color = Color(1.0, 0.96, 0.92, 0.85)
			var ftw: Tween = create_tween()
			ftw.tween_property(_boss_flash_rect, "color:a", 0.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_show_banner("◆  剑 折 石 桥  ·  绝 境 降 临  ◆", 1.75)
		_finish_battle_deferred(true)
		return true
	return false

func _finish_battle_deferred(trigger_aftermath: bool) -> void:
	await get_tree().create_timer(1.65).timeout
	_grid_root.visible = false
	_hud_root.visible = false
	_active_indicator.visible = false
	for u: Dictionary in _units:
		var hb: Node3D = u.get("hp_bar", null) as Node3D
		if hb != null:
			hb.queue_free()
	if _camera_rig != null:
		_camera_rig.set_mode(Hd2dCameraRig.Mode.EXPLORE)
	var bgm: Node = get_node_or_null("/root/BgmManager")
	if bgm != null and bgm.has_method("play_track"):
		bgm.call("play_track", "title")

	for u: Dictionary in _units:
		var animator: TacticsSpriteAnimator = u["animator"]
		if animator != null and str(u["team"]) == "player":
			animator.restore_exploration()
		var sp_node: Node3D = u.get("node", null) as Node3D
		if sp_node != null and str(u["team"]) == "player":
			var spr: Sprite3D = sp_node.get_node_or_null("Sprite3D") as Sprite3D
			if spr != null:
				spr.rotation_degrees = Vector3.ZERO
				spr.position.y = 0.72

	if trigger_aftermath and _story_mgr != null and FileAccess.file_exists("res://data/story/prologue_aftermath.json"):
		_story_mgr.start_story("res://data/story/prologue_aftermath.json")
		await _story_mgr.sequence_finished
		GameState.flags["prologue_won"] = true
		GameState.restore_full_party_status("逃离石桥·重整")
		GameState.save_game()
		_transition_to_red_iron_town()
		return
	state = BattleState.INACTIVE
	if _hero_ash != null:
		_hero_ash.in_tactics = false
		_hero_ash.input_enabled = true

func _attach_hp_bar(node: Node3D, is_player: bool, is_boss: bool = false) -> Node3D:
	if node == null:
		return null
	var bar_root: Node3D = Node3D.new()
	bar_root.position = Vector3(0.0, 1.78 if is_boss else 1.56, 0.0)
	node.add_child(bar_root)
	var bw: float = 1.24 if is_boss else 0.84
	var fw: float = bw - 0.06
	var bg: MeshInstance3D = MeshInstance3D.new()
	var bg_m: QuadMesh = QuadMesh.new()
	bg_m.size = Vector2(bw, 0.14 if is_boss else 0.11)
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
	var f_m: QuadMesh = QuadMesh.new()
	f_m.size = Vector2(fw, 0.09 if is_boss else 0.065)
	var f_mat: StandardMaterial3D = StandardMaterial3D.new()
	f_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	f_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	f_mat.albedo_color = Color(0.32, 0.90, 0.56, 1.0) if is_player else (Color(0.96, 0.18, 0.24, 1.0) if is_boss else Color(0.95, 0.30, 0.28, 1.0))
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
		var hw: float = float(hb.get_meta("half_w", 0.39))
		fill.scale.x = maxf(0.001, ratio)
		fill.position.x = -hw * (1.0 - ratio)

func _transition_to_red_iron_town() -> void:
	if ResourceLoader.exists("res://scenes/world/act1_red_iron_town.tscn"):
		get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_town.tscn")

func _flash_hit(node: Node3D, hit_dir: Vector3 = Vector3.RIGHT) -> void:
	if node == null:
		return
	for u: Dictionary in _units:
		if u.get("node", null) == node:
			var anim: TacticsSpriteAnimator = u.get("animator", null) as TacticsSpriteAnimator
			if anim != null:
				anim.play_hurt(0.28)
			break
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

func _show_banner(txt: String, duration: float, skill: bool = false) -> void:
	if _banner_tween != null:
		_banner_tween.kill()
	if skill:
		_banner_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_banner_panel.offset_left = -240
		_banner_panel.offset_right = 240
		_banner_panel.offset_top = _tutorial_panel.offset_bottom + 8.0 if _tutorial_panel.visible else 94.0
		_banner_panel.offset_bottom = _banner_panel.offset_top + 56.0
	else:
		_banner_panel.set_anchors_preset(Control.PRESET_CENTER)
		_banner_panel.offset_left = -290
		_banner_panel.offset_right = 290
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
