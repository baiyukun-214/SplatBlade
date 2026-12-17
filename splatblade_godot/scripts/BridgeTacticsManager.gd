extends Node3D
class_name BridgeTacticsManager

const SwordVfx := preload("res://scripts/SwordVfx.gd")
const Spells := preload("res://scripts/SpellCombat.gd")
var _spell_view := preload("res://scripts/SpellPreview.gd").new()
const Paths := preload("res://scripts/SwordPaths.gd")
const Focus := preload("res://scripts/CombatFocus.gd")

const HITSTOP_SECONDS: float = 0.065
const ULT_HITSTOP_SECONDS: float = 0.095
const CONTACT_FRAME: int = 3
const ASH_HOP_HEIGHT := 0.30
const ASH_HOP_DURATION := 0.24
const GRID_W: int = 12
const GRID_H: int = 4
const CELL_SIZE: float = 1.35
const ORIGIN_X: float = -7.425
const ORIGIN_Z: float = -2.025
const ESCAPE_CELL := Vector2i(3, 3)
const GUARD_INSPECT_RADIUS := 1.95
const TOUCH_SNAP_RADIUS_PX := 76.0
const FAST_FORWARD_SCALE: float = 1.7
const FORECAST_HALF_WIDTH := 255.0
const FORECAST_CONFIRM_WIDTH := 212.0
const AshUltimatePresentation := preload("res://scripts/BridgeAshUltimate.gd")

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
var _breach_open := false
var _escape_label: Label3D
var _guard_marker: Node3D
var _guard_prompt: Label3D
var _guard_cough_clock := 0.0
var _relay := preload("res://scripts/BridgeRelay.gd").new()
var _field := preload("res://scripts/FieldHud.gd").new()
var _story_emblems: Array[Dictionary] = []
var _emblem_tex_cache: Dictionary = {}
var _spark_tex: Texture2D
var _beam_fade_tex: Texture2D
var _tactics_ring_tex: Texture2D
var _turn_pointer_tex: Texture2D
var _bottom_vignette_tex: Texture2D
var _hp_frame_tex: Texture2D
var _hp_boss_frame_tex: Texture2D
var _hp_fill_tex: Texture2D
var _boss_flash_rect: ColorRect
var _camera_rig: Hd2dCameraRig
var _hero_ash: Hd2dHeroController
var _hero_lyra: Node3D
var _hero_mia: Node3D
var _story_mgr: StoryDialogueManager
var _sfx: SfxManager
var _vfx: Hd2dCombatVfx
var _popup: CombatPopup

var _units: Array[Dictionary] = []
var _prior_time_scale: float = 1.0
var _holding_impact: bool = false
var _round_num: int = 1
var _active_unit: Dictionary = {}
var _active_skill_mode: String = "attack"
var _tutorial_step: int = 1
var _player_phase: bool = false
var _acted_ids: Dictionary = {}          # hero id -> true, for heroes that already acted this phase
var _origin_cells: Dictionary = {}       # unit id -> cell it held when the phase selected it (for undo)
var _enemy_queue: Array[Dictionary] = [] # enemies still to act this enemy phase
var _pending_action: Dictionary = {}     # action staged by a touch tap, waiting for its confirm
var _touch_input: bool = false           # the last pointer was a finger, not a mouse
var _fast_forward: bool = false
var _indicator_time: float = 0.0
var _kain_aura_light: OmniLight3D
var _kain_aura_ring_mat: StandardMaterial3D
var _kain_aura_shroud_mat: StandardMaterial3D
var _kain_aura_ring: MeshInstance3D

var _grid_root: Node3D
var _enemy_root: Node3D
var _tile_meshes: Array = []
var _hover_cursor: MeshInstance3D
var _move_path: MeshInstance3D
var _move_path_cell := Vector2i(-1, -1)
var _move_parents: Dictionary[Vector2i, Vector2i] = {}
var _grid_touch_index := -1
var _mat_tile_destination: ShaderMaterial
var _reachable_cells: Array[Vector2i] = []
var _targetable_cells: Array[Vector2i] = []
var _hovered_cell: Vector2i = Vector2i(-1, -1)

# 3D Active-Unit Turn Indicator (Astrolabe Ring + Crisp Chevron Pointer + Turn Start Pillar)
var _active_indicator: Node3D
var _active_ring: MeshInstance3D
var _active_ring_mat: StandardMaterial3D
var _active_pointer: Sprite3D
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

# Ornate Dark-Gold Filigree Frame Overlay (Double Hairline + Corner Brackets + Top Sheen)
class OrnateFrameOverlay extends Control:
	var gold_color: Color = Color(0.96, 0.82, 0.46, 0.82)
	var bracket_len: float = 11.0
	var inset: float = 4.0

	func _init(b_len: float = 11.0, ins: float = 4.0) -> void:
		bracket_len = b_len
		inset = ins
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 24.0 or h < 20.0:
			return
		var i: float = inset
		# Inner double-hairline gold frame
		var inner_rect: Rect2 = Rect2(i, i, w - i * 2.0, h - i * 2.0)
		draw_rect(inner_rect, Color(gold_color.r, gold_color.g, gold_color.b, 0.22), false, 1.0)
		# Subtle top metallic sheen
		draw_line(Vector2(i + bracket_len, i), Vector2(w - i - bracket_len, i), Color(1.0, 0.94, 0.72, 0.34), 1.2, true)
		# 4 Corner L-Brackets + tiny gold rivets
		var bl: float = minf(bracket_len, minf(w, h) * 0.28)
		var bc: Color = Color(gold_color.r, gold_color.g, gold_color.b, 0.90)
		# Top-Left
		draw_polyline(PackedVector2Array([Vector2(i, i + bl), Vector2(i, i), Vector2(i + bl, i)]), bc, 1.8, true)
		# Top-Right
		draw_polyline(PackedVector2Array([Vector2(w - i - bl, i), Vector2(w - i, i), Vector2(w - i, i + bl)]), bc, 1.8, true)
		# Bottom-Left
		draw_polyline(PackedVector2Array([Vector2(i, h - i - bl), Vector2(i, h - i), Vector2(i + bl, h - i)]), bc, 1.8, true)
		# Bottom-Right
		draw_polyline(PackedVector2Array([Vector2(w - i - bl, h - i), Vector2(w - i, h - i), Vector2(w - i, h - i - bl)]), bc, 1.8, true)
		# Tiny diamond rivets at 4 corners
		for pt: Vector2 in [Vector2(i, i), Vector2(w - i, i), Vector2(i, h - i), Vector2(w - i, h - i)]:
			var d: PackedVector2Array = PackedVector2Array([
				pt + Vector2(0.0, -2.5), pt + Vector2(2.5, 0.0), pt + Vector2(0.0, 2.5), pt + Vector2(-2.5, 0.0)
			])
			draw_colored_polygon(d, Color(1.0, 0.92, 0.64, 0.95))

# Glossy Specular Highlight & Segment Ticks Overlay for Progress Bars
class HpBarGlossOverlay extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 12.0 or h < 4.0:
			return
		draw_rect(Rect2(2.0, 1.0, w - 4.0, h * 0.42), Color(1.0, 1.0, 1.0, 0.22), true)
		for i: int in range(1, 4):
			var tx: float = w * (float(i) / 4.0)
			draw_line(Vector2(tx, 1.0), Vector2(tx, h - 1.0), Color(0.04, 0.05, 0.08, 0.38), 1.0, false)

# Tapered Horizontal Gradient Ribbon Backdrop for Turn & Phase Banners
class TaperedBannerBg extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 40.0 or h < 12.0:
			return
		var steps: int = 28
		var sw: float = w / float(steps)
		for i: int in range(steps):
			var u: float = (float(i) + 0.5) / float(steps)
			var fade: float = clampf(1.0 - pow(absf(u * 2.0 - 1.0), 2.2), 0.0, 1.0)
			draw_rect(Rect2(float(i) * sw, 0.0, sw + 1.0, h), Color(0.04, 0.05, 0.10, 0.88 * fade), true)
			if fade > 0.08:
				var gc: Color = Color(1.0, 0.86, 0.46, 0.92 * fade)
				draw_line(Vector2(float(i) * sw, 1.0), Vector2(float(i + 1) * sw, 1.0), gc, 1.6, false)
				draw_line(Vector2(float(i) * sw, h - 1.0), Vector2(float(i + 1) * sw, h - 1.0), gc, 1.6, false)
				var sub_gc: Color = Color(1.0, 0.92, 0.66, 0.32 * fade)
				draw_line(Vector2(float(i) * sw, 4.0), Vector2(float(i + 1) * sw, 4.0), sub_gc, 1.0, false)
				draw_line(Vector2(float(i) * sw, h - 4.0), Vector2(float(i + 1) * sw, h - 4.0), sub_gc, 1.0, false)

# UI Nodes (Plan B: Cross-Platform Flagship Battle HUD)
var _ui_layer: CanvasLayer
var _hud_root: Control
const BridgeHeader := preload("res://scripts/BridgeTurnHeader.gd")
var _turn_header: BridgeHeader
var _tutorial_panel: PanelContainer
var _tutorial_lbl: Label
var _escort_guide := preload("res://scripts/BridgeEscortGuide.gd").new()

const BridgeDock := preload("res://scripts/BridgeBattleDock.gd")
var _dock: BridgeDock
var _left_panel: Control
var _ash_result_active := false

# Target Forecast VS Bar (Bottom-Center)
var _forecast_panel: Control
var _forecast_left_bg: PanelContainer
var _forecast_badge_panel: PanelContainer
var _forecast_badge_lbl: Label
var _forecast_title_lbl: Label
var _forecast_hp_bar: ProgressBar
var _forecast_hp_lbl: Label
var _forecast_dmg_lbl: Label
var _forecast_sub_lbl: Label
var _forecast_confirm: Button

# Command Action Bar (Bottom-Right: 技能 / 待机 / 撤销 / 加速 + 1 Ultimate Card)
var _btn_skill: Button
var _btn_ult: Button
var _btn_wait: Button
var _btn_undo: Button
var _btn_fast: Button

# Center Banner
var _banner_panel: PanelContainer
var _banner_lbl: Label
var _banner_tween: Tween

var _ult_stage_dim: ColorRect
var _ult_overlay: Control
var _ash_ultimate: AshUltimatePresentation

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
	add_child(_spell_view)
	_popup = CombatPopup.new()
	add_child(_popup)

	if font_resource == null and ResourceLoader.exists("res://assets/fonts/classical_serif.tres"):
		font_resource = load("res://assets/fonts/classical_serif.tres") as Font
	_volume_shader = load("res://shaders/hd2d_sprite_volume.gdshader") as Shader
	_shadow_shader = load("res://shaders/hd2d_contact_shadow.gdshader") as Shader

	for id: String in ["ash", "lyra", "mia", "kain"]:
		var p: String = "res://assets/portraits/portrait_" + id + ".png"
		if ResourceLoader.exists(p):
			_portraits[id] = load(p) as Texture2D
		for emo: String in ["determined", "angry", "surprised", "smile", "sad"]:
			var ep: String = "res://assets/portraits/portrait_" + id + "_" + emo + ".png"
			if ResourceLoader.exists(ep):
				_portraits[id + "_" + emo] = load(ep) as Texture2D
	for estem: String in ["enemy_raider", "enemy_iron_heavy", "enemy_astral_crossbow"]:
		var esp: String = "res://assets/sprites/" + estem + ".png"
		if ResourceLoader.exists(esp):
			_portraits[estem] = load(esp) as Texture2D
	if _portraits.has("enemy_raider"):
		_portraits["enemy"] = _portraits["enemy_raider"]

	var icon_map: Dictionary = {
		"lyra_skill": "res://assets/icons/skill_lyra_bolt.webp",
		"mia_skill": "res://assets/icons/skill_lyra_heal.webp",
		"ash_ult": "res://assets/icons/skill_ash_meteor.webp",
		"lyra_ult": "res://assets/icons/spell_chain_lightning.webp",
		"mia_ult": "res://assets/icons/skill_sera_sanctuary.webp",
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
	# 待命底格：淡石色 inlay，不当成调试蓝棋盘；亮色移动范围仅在选「移动」后画在可达格
	_mat_tile_base = _make_tile_mat(Color(0.72, 0.66, 0.54, 0.012), Color(0.86, 0.78, 0.62, 0.115), 0.015, 0.0)
	_mat_tile_move = ShaderMaterial.new()
	_mat_tile_move.shader = preload("res://shaders/bridge_move_tile.gdshader")
	_mat_tile_move.render_priority = -4
	_mat_tile_destination = _mat_tile_move.duplicate() as ShaderMaterial
	_mat_tile_destination.set_shader_parameter("destination", true)
	_mat_tile_attack = _make_tile_mat(Color(0.96, 0.28, 0.24, 0.30), Color(1.0, 0.52, 0.42, 0.90), 0.055, 3.4)
	_mat_tile_heal = _make_tile_mat(Color(0.28, 0.90, 0.54, 0.28), Color(0.56, 1.0, 0.74, 0.90), 0.055, 2.8)
	_mat_cursor = _make_tile_mat(Color(1.0, 0.86, 0.40, 0.34), Color(1.0, 0.94, 0.62, 0.98), 0.075, 4.5)

func _make_tile_mat(fill_col: Color, border_col: Color, b_width: float, p_speed: float) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = _tile_shader
	m.render_priority = -4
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

	_escape_label = Label3D.new()
	_escape_label.text = "撤离"
	_escape_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_escape_label.font_size = 43
	_escape_label.outline_size = 9
	_escape_label.modulate = Color(0.62, 1.0, 0.80)
	if font_resource != null:
		_escape_label.font = font_resource
	_escape_label.position = _grid_to_world(ESCAPE_CELL) + Vector3(0.0, 0.33, 0.28)
	_escape_label.visible = false
	_grid_root.add_child(_escape_label)

	var cursor_mesh: PlaneMesh = PlaneMesh.new()
	cursor_mesh.size = Vector2(CELL_SIZE - 0.04, CELL_SIZE - 0.04)
	_hover_cursor = MeshInstance3D.new()
	_hover_cursor.mesh = cursor_mesh
	_hover_cursor.material_override = _mat_cursor
	_hover_cursor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hover_cursor.visible = false
	_grid_root.add_child(_hover_cursor)

	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	ink.vertex_color_use_as_albedo = true
	ink.vertex_color_is_srgb = true
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.render_priority = -2
	_move_path = MeshInstance3D.new()
	_move_path.name = "MovePath"
	_move_path.mesh = ImmediateMesh.new()
	_move_path.material_override = ink
	_move_path.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_move_path.visible = false
	_grid_root.add_child(_move_path)

func _build_active_indicator() -> void:
	_active_indicator = Node3D.new()
	_active_indicator.visible = false
	add_child(_active_indicator)

	# 1. Sleek rotating dual-ring golden astrolabe decal at active unit's feet
	_active_ring = MeshInstance3D.new()
	var ring_plane: PlaneMesh = PlaneMesh.new()
	ring_plane.size = Vector2(1.56, 1.56)
	_active_ring.mesh = ring_plane
	_active_ring.position = Vector3(0.0, 0.055, 0.0)
	_active_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_active_ring_mat = StandardMaterial3D.new()
	_active_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_active_ring_mat.albedo_texture = _get_tactics_ring_tex()
	_active_ring_mat.albedo_color = Color(1.0, 0.88, 0.42, 0.96)
	_active_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_active_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	_active_ring_mat.render_priority = -1
	_active_ring.material_override = _active_ring_mat
	_active_indicator.add_child(_active_ring)

	# 2. Crisp faceted diamond-chevron Sprite3D pointer above active unit's head
	_active_pointer = Sprite3D.new()
	_active_pointer.texture = _get_turn_pointer_tex()
	_active_pointer.pixel_size = 0.0085
	_active_pointer.position = Vector3(0.0, 2.02, 0.0)
	_active_pointer.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_active_pointer.shaded = false
	_active_pointer.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_active_pointer.render_priority = 4
	_active_pointer.modulate = Color(1.0, 0.90, 0.44, 0.98)
	_active_indicator.add_child(_active_pointer)

	# 3. Turn-start vertical top-fading light beacon (flashes on turn switch)
	_turn_pillar = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.46
	cyl.bottom_radius = 0.58
	cyl.height = 3.2
	cyl.radial_segments = 24
	cyl.cap_top = false
	cyl.cap_bottom = false
	_turn_pillar.mesh = cyl
	_turn_pillar.position = Vector3(0.0, 1.65, 0.0)
	_turn_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_turn_pillar_mat = StandardMaterial3D.new()
	_turn_pillar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_turn_pillar_mat.albedo_texture = _get_beam_fade_tex()
	_turn_pillar_mat.albedo_color = Color(1.0, 0.88, 0.42, 0.0)
	_turn_pillar_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_turn_pillar_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_turn_pillar_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_turn_pillar.material_override = _turn_pillar_mat
	_turn_pillar.visible = false
	_active_indicator.add_child(_turn_pillar)

func _trigger_turn_indicator(is_hero: bool) -> void:
	var col: Color = Color(0.43, 0.94, 1.0, 1.0) if is_hero else Color(1.0, 0.34, 0.30, 0.98)
	_active_ring_mat.albedo_color = col
	_active_pointer.modulate = col
	_active_pointer.visible = not is_hero
	_active_indicator.visible = true

	if _pillar_tween != null:
		_pillar_tween.kill()
	if is_hero:
		_turn_pillar.hide()
		return
	_turn_pillar.visible = true
	_turn_pillar.scale = Vector3(1.12, 1.0, 1.12)
	_turn_pillar_mat.albedo_color = Color(col.r, col.g, col.b, 0.46)
	_pillar_tween = create_tween().set_parallel(true)
	_pillar_tween.tween_property(_turn_pillar, "scale", Vector3(0.58, 1.18, 0.58), 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pillar_tween.tween_property(_turn_pillar_mat, "albedo_color:a", 0.0, 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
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

	# --- 0. Soft Bottom Atmospheric Vignette (anchors HUD smoothly over the stone bridge) ---
	var bot_vig: TextureRect = TextureRect.new()
	bot_vig.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_vig.offset_top = -230
	bot_vig.offset_bottom = 0
	bot_vig.texture = _get_bottom_vignette_tex()
	bot_vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bot_vig.stretch_mode = TextureRect.STRETCH_SCALE
	bot_vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(bot_vig)
	_escort_guide.battle = self
	_hud_root.add_child(_escort_guide)

	_turn_header = BridgeHeader.new()
	_turn_header.name = "BridgeTurnHeader"
	_turn_header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_turn_header.offset_bottom = 245
	_turn_header.hint_requested.connect(_on_toggle_tutorial_hint)
	_hud_root.add_child(_turn_header)

	_tutorial_panel = PanelContainer.new()
	_tutorial_panel.position = Vector2(38, 160)
	_tutorial_panel.size = Vector2(494, 78)
	var tut_style := _make_panel_style(Color("1b2935f5"), Color("b7a17a"))
	tut_style.content_margin_left = 16
	tut_style.content_margin_right = 16
	tut_style.content_margin_top = 8
	tut_style.content_margin_bottom = 8
	_tutorial_panel.add_theme_stylebox_override("panel", tut_style)
	_tutorial_panel.visible = false
	_hud_root.add_child(_tutorial_panel)
	_tutorial_lbl = _make_label("", 20, Color("f6ead0"))
	_tutorial_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tutorial_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tutorial_panel.add_child(_tutorial_lbl)

	_dock = BridgeDock.new()
	_dock.name = "BridgeBattleDock"
	_dock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_root.add_child(_dock)
	_left_panel = _dock.actor_card
	_btn_skill = _dock.buttons.skill
	_btn_wait = _dock.buttons.wait
	_btn_undo = _dock.buttons.undo
	_btn_fast = _dock.buttons.fast
	_btn_ult = _dock.buttons.ultimate
	_btn_skill.pressed.connect(_on_cmd_skill)
	_btn_wait.pressed.connect(_on_cmd_wait)
	_btn_undo.pressed.connect(_on_cmd_undo)
	_btn_fast.pressed.connect(_on_cmd_fast)
	_btn_ult.pressed.connect(_on_cmd_ultimate)

	# --- 4. Bottom-Center Symmetrical Combat Forecast VS Bar ---
	_forecast_panel = Control.new()
	_forecast_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_forecast_panel.offset_left = -FORECAST_HALF_WIDTH
	_forecast_panel.offset_right = FORECAST_HALF_WIDTH
	_forecast_panel.offset_top = -335
	_forecast_panel.offset_bottom = -221
	_forecast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_forecast_panel.visible = false
	_hud_root.add_child(_forecast_panel)

	# Top floating amber pill badge (击退 1格 / 可击杀! / 必杀!)
	_forecast_badge_panel = PanelContainer.new()
	_forecast_badge_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_forecast_badge_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_forecast_badge_panel.offset_left = 0
	_forecast_badge_panel.offset_right = 0
	_forecast_badge_panel.offset_top = -2
	var badge_st: StyleBoxFlat = _make_panel_style(Color(0.24, 0.14, 0.04, 0.94), Color(1.0, 0.78, 0.34, 0.95))
	badge_st.set_corner_radius_all(10)
	badge_st.content_margin_left = 12
	badge_st.content_margin_right = 12
	badge_st.content_margin_top = 2
	badge_st.content_margin_bottom = 2
	_forecast_badge_panel.add_theme_stylebox_override("panel", badge_st)
	_forecast_badge_panel.visible = false
	_forecast_panel.add_child(_forecast_badge_panel)

	_forecast_badge_lbl = _make_label("", 15, Color(1.0, 0.90, 0.56, 1.0))
	_forecast_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_forecast_badge_panel.add_child(_forecast_badge_lbl)

	var vs_frame: PanelContainer = PanelContainer.new()
	vs_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	vs_frame.offset_top = 26
	var vs_style: StyleBoxFlat = _make_panel_style(Color(0.05, 0.06, 0.11, 0.92), Color(0.92, 0.78, 0.46, 0.84))
	vs_style.set_corner_radius_all(7)
	vs_style.content_margin_left = 5
	vs_style.content_margin_right = 5
	vs_style.content_margin_top = 5
	vs_style.content_margin_bottom = 5
	vs_frame.add_theme_stylebox_override("panel", vs_style)
	_forecast_panel.add_child(vs_frame)
	vs_frame.add_child(OrnateFrameOverlay.new(10.0, 3.0))

	var vs_hbox: HBoxContainer = HBoxContainer.new()
	vs_hbox.add_theme_constant_override("separation", 4)
	vs_frame.add_child(vs_hbox)

	# Left Half: Target Info & HP Preview
	_forecast_left_bg = PanelContainer.new()
	_forecast_left_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var left_vs_st: StyleBoxFlat = _make_panel_style(Color(0.24, 0.07, 0.09, 0.82), Color(0.92, 0.36, 0.36, 0.45))
	left_vs_st.set_corner_radius_all(4)
	left_vs_st.content_margin_left = 12
	left_vs_st.content_margin_right = 12
	left_vs_st.content_margin_top = 6
	left_vs_st.content_margin_bottom = 6
	_forecast_left_bg.add_theme_stylebox_override("panel", left_vs_st)
	vs_hbox.add_child(_forecast_left_bg)

	var fl_vbox: VBoxContainer = VBoxContainer.new()
	fl_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	fl_vbox.add_theme_constant_override("separation", 3)
	_forecast_left_bg.add_child(fl_vbox)

	_forecast_title_lbl = _make_label("", 23, Color(1.0, 0.92, 0.68, 1.0))
	_forecast_hp_lbl = _make_label("", 20, Color(0.98, 0.95, 0.90, 0.98))
	_forecast_hp_bar = _make_progress_bar(Color(0.92, 0.28, 0.28, 1.0), 10)
	fl_vbox.add_child(_forecast_title_lbl)
	fl_vbox.add_child(_forecast_hp_lbl)
	fl_vbox.add_child(_forecast_hp_bar)

	# Center Emblem: Gold VS Divider
	var vs_mid: Label = _make_label("VS", 18, Color(1.0, 0.86, 0.46, 0.98))
	vs_mid.custom_minimum_size = Vector2(36, 0)
	vs_mid.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vs_mid.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vs_hbox.add_child(vs_mid)

	# Right Half: Projected Damage / Heal & Accuracy
	var forecast_right_bg: PanelContainer = PanelContainer.new()
	forecast_right_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var right_vs_st: StyleBoxFlat = _make_panel_style(Color(0.07, 0.12, 0.22, 0.82), Color(0.42, 0.72, 0.96, 0.45))
	right_vs_st.set_corner_radius_all(4)
	right_vs_st.content_margin_left = 12
	right_vs_st.content_margin_right = 12
	right_vs_st.content_margin_top = 6
	right_vs_st.content_margin_bottom = 6
	forecast_right_bg.add_theme_stylebox_override("panel", right_vs_st)
	vs_hbox.add_child(forecast_right_bg)

	var fr_vbox: VBoxContainer = VBoxContainer.new()
	fr_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	fr_vbox.add_theme_constant_override("separation", 4)
	forecast_right_bg.add_child(fr_vbox)

	_forecast_dmg_lbl = _make_label("", 23, Color(1.0, 0.88, 0.46, 1.0))
	_forecast_dmg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_forecast_sub_lbl = _make_label("", 19, Color(0.84, 0.91, 0.98, 0.95))
	_forecast_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fr_vbox.add_child(_forecast_dmg_lbl)
	fr_vbox.add_child(_forecast_sub_lbl)

	# Touch players cannot hover to read a forecast first: their first tap stages the
	# action and this button (or a second tap on the same unit) commits it.
	_forecast_confirm = Button.new()
	_forecast_confirm.name = "ForecastConfirm"
	_forecast_confirm.focus_mode = Control.FOCUS_NONE
	_forecast_confirm.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_forecast_confirm.custom_minimum_size = Vector2(FORECAST_CONFIRM_WIDTH, 0)
	var confirm_st: StyleBoxFlat = _make_panel_style(Color(0.17, 0.30, 0.20, 0.96), Color(0.96, 0.86, 0.56, 0.95))
	confirm_st.set_corner_radius_all(6)
	_forecast_confirm.add_theme_stylebox_override("normal", confirm_st)
	var confirm_hot: StyleBoxFlat = confirm_st.duplicate() as StyleBoxFlat
	confirm_hot.bg_color = Color(0.24, 0.42, 0.26, 0.98)
	_forecast_confirm.add_theme_stylebox_override("hover", confirm_hot)
	_forecast_confirm.add_theme_stylebox_override("pressed", confirm_hot)
	_forecast_confirm.add_theme_font_size_override("font_size", 34)
	_forecast_confirm.add_theme_color_override("font_color", Color(1.0, 0.96, 0.80))
	_forecast_confirm.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.92))
	_forecast_confirm.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 0.92))
	_forecast_confirm.pressed.connect(_commit_pending_action)
	_forecast_confirm.visible = false
	vs_hbox.add_child(_forecast_confirm)

	# --- 6. Phase / Turn / Skill / Victory Banner (Tapered Gold-Filigree Ribbon) ---
	_banner_panel = PanelContainer.new()
	var banner_st: StyleBoxEmpty = StyleBoxEmpty.new()
	_banner_panel.add_theme_stylebox_override("panel", banner_st)
	_banner_panel.visible = false
	_hud_root.add_child(_banner_panel)
	_banner_panel.add_child(TaperedBannerBg.new())

	var banner_margin: MarginContainer = MarginContainer.new()
	banner_margin.add_theme_constant_override("margin_left", 32)
	banner_margin.add_theme_constant_override("margin_right", 32)
	banner_margin.add_theme_constant_override("margin_top", 7)
	banner_margin.add_theme_constant_override("margin_bottom", 7)
	_banner_panel.add_child(banner_margin)

	_banner_lbl = _make_label("", 24, Color(1.0, 0.93, 0.62, 1.0))
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner_margin.add_child(_banner_lbl)

	# The compact cut-in leaves the attacking units visible on the bridge.
	_ult_stage_dim = ColorRect.new()
	_ult_stage_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ult_stage_dim.color = Color(0.02, 0.02, 0.06, 0.0)
	_ult_stage_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_ult_stage_dim)

	_ash_ultimate = AshUltimatePresentation.new()
	_ash_ultimate.result_slot = _dock.result_slot
	_ui_layer.add_child(_ash_ultimate)
	_ult_overlay = _ash_ultimate

	# Fullscreen Crimson / White Flash overlay for Kain's Ultimate & Defeat Transition
	_boss_flash_rect = ColorRect.new()
	_boss_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_flash_rect.color = Color(0.95, 0.14, 0.18, 0.0)
	_boss_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_boss_flash_rect)

func _on_toggle_tutorial_hint() -> void:
	_sfx.play_ui_move()
	_tutorial_panel.visible = not _tutorial_panel.visible
	if _tutorial_panel.visible:
		_update_tutorial_hint()

func _make_panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	s.shadow_size = 8
	s.shadow_offset = Vector2(0, 3)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

func _make_progress_bar(fill_col: Color, h: int) -> ProgressBar:
	var pb: ProgressBar = ProgressBar.new()
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(100, h)
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.06, 0.10, 0.95)
	bg.border_color = Color(0.76, 0.64, 0.38, 0.65)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(3)
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.set_corner_radius_all(2)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fill)
	pb.add_child(HpBarGlossOverlay.new())
	return pb

func _make_label(txt: String, sz: int, col: Color) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", sz)
	if font_resource != null:
		l.add_theme_font_override("font", font_resource)
	return l

func _grid_to_world(cell: Vector2i) -> Vector3:
	return Vector3(ORIGIN_X + float(cell.x) * CELL_SIZE, 0.0, ORIGIN_Z + float(cell.y) * CELL_SIZE)

func _world_to_grid(pos: Vector3) -> Vector2i:
	var gx: int = int(round((pos.x - ORIGIN_X) / CELL_SIZE))
	var gz: int = int(round((pos.z - ORIGIN_Z) / CELL_SIZE))
	return Vector2i(gx, gz)

func _is_in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.x < GRID_W and c.y >= 0 and c.y < GRID_H

func _build_bridge_story_markers() -> void:
	_guard_event_done = bool(GameState.flags.get("prologue_guard_examined", false))
	_resonance_event_done = bool(GameState.flags.get("prologue_resonance_seen", false))
	_guard_marker = _make_wounded_guard()
	_guard_marker.position = Vector3(-2.1, 0.0, -1.55)
	add_child(_guard_marker)
	_ui_layer.add_child(_field)
	_field.prompt.pressed.connect(_inspect_guard)
	add_child(_relay)
	_relay.position=Vector3(-3.84,0,-2.42)
	_relay.build(true,GameState.flags.get("bridge_reply",""))

func _make_wounded_guard() -> Node3D:
	var root := Node3D.new()
	# Grounded contact shadow under the slumped wounded bridge guard
	var sh: MeshInstance3D = MeshInstance3D.new()
	var sh_mesh: PlaneMesh = PlaneMesh.new()
	sh_mesh.size = Vector2(1.36, 0.88)
	if _shadow_shader != null:
		var sh_mat: ShaderMaterial = ShaderMaterial.new()
		sh_mat.shader = _shadow_shader
		sh_mesh.material = sh_mat
	sh.mesh = sh_mesh
	sh.position = Vector3(0.0, 0.025, 0.0)
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sh)

	# Slumped wounded bridge guard sprite (commercial HD-2D asset with fallback)
	var sp: Sprite3D = Sprite3D.new()
	var has_wounded_art: bool = ResourceLoader.exists("res://assets/sprites/npc_guard_wounded.png")
	var tex_path: String = "res://assets/sprites/npc_guard_wounded.png" if has_wounded_art else ("res://assets/sprites/npc_guard.png" if ResourceLoader.exists("res://assets/sprites/npc_guard.png") else "res://assets/sprites/enemy_raider.png")
	var target_h: float = 1.24 if has_wounded_art else 1.38
	if ResourceLoader.exists(tex_path):
		var tex: Texture2D = load(tex_path) as Texture2D
		sp.texture = tex
		sp.pixel_size = target_h / float(maxi(tex.get_height(), 64))
		if _volume_shader != null:
			var gmat: ShaderMaterial = ShaderMaterial.new()
			gmat.shader = _volume_shader
			gmat.set_shader_parameter("sprite_tex", tex)
			gmat.set_shader_parameter("frame_count", 1.0)
			gmat.set_shader_parameter("rim_color", Vector3(1.0, 0.78, 0.48))
			gmat.set_shader_parameter("rim_strength", 0.30)
			sp.material_override = gmat
	sp.position = Vector3(0.0, target_h * 0.5, 0.0)
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.shaded = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.modulate = Color(0.96, 0.92, 0.88, 1.0) if has_wounded_art else Color(0.84, 0.80, 0.78, 1.0)
	root.add_child(sp)

	_guard_prompt = Label3D.new()
	_guard_prompt.position = Vector3(0.0, 1.48, 0.0)
	_guard_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_guard_prompt.font = font_resource
	_guard_prompt.font_size = 34
	_guard_prompt.pixel_size = 0.007
	_guard_prompt.modulate = Color(1.0, 0.94, 0.80)
	_guard_prompt.outline_size = 8
	_guard_prompt.visible = false
	root.add_child(_guard_prompt)
	return root

func _guard_in_reach() -> bool:
	var offset := _hero_ash.global_position - _guard_marker.global_position
	return Vector2(offset.x, offset.z).length_squared() <= GUARD_INSPECT_RADIUS * GUARD_INSPECT_RADIUS

func _update_guard_discovery(delta: float) -> void:
	if _guard_cough_clock <= 0.0:
		_sfx.play_guard_cough(_guard_marker.global_position + Vector3.UP * 0.55)
		_guard_cough_clock = 12.0
	_guard_cough_clock -= delta
	if _guard_in_reach():
		_guard_prompt.hide()
		_field.offer("查看  ·  石栏旁的伤兵")
	else:
		if _hero_ash.global_position.x < _guard_marker.position.x-.4:
			_field.prompt.hide()
			_guard_prompt.text="伤兵在这里"
			_guard_prompt.show()
			return
		_field.prompt.hide()
		_guard_prompt.text = "咳……"
		_guard_prompt.visible = _guard_cough_clock > 10.5

func _inspect_guard() -> void:
	if _guard_event_done or _story_event_busy or not _guard_in_reach() or not _hero_ash.input_enabled or GameState.exploration_blocked(): return
	_guard_event_done=true
	_field.prompt.hide()
	_guard_prompt.hide()
	_hero_ash.face_point(_guard_marker.position)
	_camera_rig.focus_dialogue(_guard_marker.position+Vector3(.34,.46,.2),-21.,14.,6.46,32.)
	await _trigger_bridge_story_beat("res://data/story/prologue_guard.json","prologue_guard_examined")
	_field.objective("半张密令","沿石栏向西，寻找渡口的铜钟和提灯。")

func _choose_reply() -> void:
	var reply := preload("res://scripts/BridgeReply.gd").new()
	_ui_layer.add_child(reply)
	var choice: String=await reply.selected
	GameState.flags["bridge_reply"]=choice
	_relay.set_reply(choice)
	if choice=="lamp": _sfx.play_ember_pulse()
	else: _sfx.play_rail_signal()
	await get_tree().create_timer(.92).timeout

func _trigger_bridge_story_beat(json_path: String, flag: String) -> void:
	_story_event_busy = true
	_hero_ash.input_enabled = false
	if _story_mgr != null:
		_story_mgr.start_story(json_path)
		await _story_mgr.sequence_finished
	_hero_ash.input_enabled=false
	if flag=="prologue_resonance_seen" and not GameState.flags.has("bridge_reply"):
		await _choose_reply()
	GameState.flags[flag] = true
	_camera_rig.clear_action_focus()
	if state == BattleState.INACTIVE:
		_hero_ash.input_enabled = true
	_story_event_busy = false
	GameState.auto_save("渡口回信" if flag=="prologue_resonance_seen" else "半张密令",true)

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
		if GameState.exploration_blocked():
			_field.prompt.hide()
			return
		if _hero_ash != null and _hero_ash.input_enabled and not _story_event_busy:
			var hx: float = _hero_ash.global_position.x
			if _battle_completed:
				if hx < -10.2:
					_transition_to_red_iron_town()
			elif not _guard_event_done:
				_update_guard_discovery(delta)
			elif not _resonance_event_done and hx < -3.8:
				_resonance_event_done = true
				_field.notice.hide()
				_hero_ash.face_point(_relay.position)
				_camera_rig.focus_dialogue(_relay.position+Vector3(0,.99,.29),14.,12.,6.44,34.)
				_trigger_bridge_story_beat("res://data/story/prologue_resonance.json", "prologue_resonance_seen")
			elif _resonance_event_done and hx < -5.8:
				start_bridge_ambush()
		return

	var camera: Camera3D = get_viewport().get_camera_3d()
	for unit: Dictionary in _units:
		var animator: TacticsSpriteAnimator = unit["animator"]
		if animator != null and bool(unit["alive"]):
			animator.update(delta, camera)

	# Keep 3D Active-Unit Astrolabe Ring & Crisp Chevron Pointer synced, spinning, and bobbing
	if _active_indicator.visible and not _active_unit.is_empty():
		var active_node: Node3D = _active_unit.get("node", null) as Node3D
		if active_node != null and is_instance_valid(active_node) and bool(_active_unit.get("alive", false)):
			_active_indicator.global_position = Vector3(active_node.global_position.x, _grid_to_world(_active_unit["cell"]).y, active_node.global_position.z)
			_active_ring.rotation.y = _indicator_time * 0.15
			var pulse: float = 1.0 + sin(_indicator_time * 3.2) * 0.016
			_active_ring.scale = Vector3(pulse, 1.0, pulse)
			var uid_act: String = str(_active_unit.get("id", ""))
			var ptr_base_y: float = 2.54 if uid_act == "kain" else (2.24 if uid_act == "captain" else (2.06 if uid_act.begins_with("heavy_") else 1.96))
			_active_pointer.position.y = ptr_base_y + sin(_indicator_time * 5.4) * 0.09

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

	if not MobileTouchOverlay.mobile_active and (state == BattleState.PLAYER_COMMAND or state == BattleState.PLAYER_TARGET) and not _ash_result_active:
		_update_mouse_hover(get_viewport().get_mouse_position())

func _unhandled_input(event: InputEvent) -> void:
	if GameState.exploration_blocked():
		return
	if state == BattleState.INACTIVE:
		if not _guard_event_done and not _story_event_busy and _hero_ash != null and _hero_ash.input_enabled:
			var inspect := event.is_action_pressed("ui_accept")
			if event is InputEventKey:
				inspect = inspect or (event.pressed and not event.echo and event.physical_keycode == KEY_F)
			if inspect and _guard_in_reach():
				get_viewport().set_input_as_handled()
				_inspect_guard()
				return
		if event is InputEventKey:
			var ke: InputEventKey = event as InputEventKey
			if OS.is_debug_build() and ke.pressed and not ke.echo:
				if ke.physical_keycode == KEY_F2:
					_request_scene_change("res://scenes/world/act1_red_iron_town.tscn", "前往红铁镇")
					return
				elif ke.physical_keycode == KEY_F3:
					_request_scene_change("res://scenes/world/act1_red_iron_mine.tscn", "前往红铁矿道")
					return
				elif ke.physical_keycode == KEY_F4:
					_request_scene_change("res://scenes/world/act1_furnace_boss.tscn", "前往熔炉核心")
					return
				elif ke.physical_keycode == KEY_F5:
					_request_scene_change("res://scenes/world/act2_frostlake_village.tscn", "前往霜冻之湖")
					return
				if _hero_ash != null and _hero_ash.input_enabled and (ke.physical_keycode == KEY_F6 or (ke.shift_pressed and ke.physical_keycode == KEY_B)):
					start_bridge_ambush()
		return

	if state == BattleState.PLAYER_COMMAND or state == BattleState.PLAYER_TARGET:
		if event is InputEventKey:
			var bke: InputEventKey = event as InputEventKey
			if bke.pressed and not bke.echo and _handle_battle_key(bke.physical_keycode):
				get_viewport().set_input_as_handled()
				return

	if state == BattleState.PLAYER_COMMAND or state == BattleState.PLAYER_TARGET:
		# Godot also sends a mouse event for the primary finger on iOS.
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if event is InputEventScreenTouch:
			if event.pressed:
				_touch_input = true
				_grid_touch_index = event.index
			elif event.index == _grid_touch_index:
				_grid_touch_index = -1
				if MobileTouchOverlay.is_grid_tap(event):
					_pick_grid_position(event.position)
		elif event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				_touch_input = false
				_pick_grid_position(mb.position)
			elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
				_cancel_grid_selection()
	elif state == BattleState.ENEMY_TURN and event is InputEventKey:
		var fke: InputEventKey = event as InputEventKey
		if fke.pressed and not fke.echo and fke.physical_keycode == KEY_4:
			_on_cmd_fast()
			get_viewport().set_input_as_handled()

## Keyboard shortcuts for the dock; returns whether the key was used.
func _handle_battle_key(keycode: Key) -> bool:
	match keycode:
		KEY_1:
			if not _btn_skill.disabled:
				_on_cmd_skill()
			else:
				return false
		KEY_2:
			if not _btn_wait.disabled:
				_on_cmd_wait()
			else:
				return false
		KEY_3:
			if not _btn_undo.disabled:
				_on_cmd_undo()
			else:
				return false
		KEY_4:
			_on_cmd_fast()
		KEY_R:
			if not _btn_ult.disabled:
				_on_cmd_ultimate()
			else:
				return false
		KEY_ESCAPE:
			if state == BattleState.PLAYER_TARGET or not _pending_action.is_empty():
				_cancel_grid_selection()
			else:
				return false
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if _pending_action.is_empty():
				return false
			_commit_pending_action()
		_:
			return false
	return true

func _pick_grid_position(position_in_viewport: Vector2) -> void:
	_update_mouse_hover(position_in_viewport)
	_on_cell_clicked(_hovered_cell)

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
	_field.hide()
	_relay.hide()
	if _hero_ash != null:
		_hero_ash.input_enabled = false
		_hero_ash.in_tactics = true
	if _camera_rig != null:
		_camera_rig.set_mode(Hd2dCameraRig.Mode.TACTICS)

	_deploy_bridge_units()
	await _ash_ultimate.play_intro()

	if _story_mgr != null and FileAccess.file_exists("res://data/story/prologue_ambush.json"):
		_story_mgr.start_story("res://data/story/prologue_ambush.json")
		await _story_mgr.sequence_finished

	_hud_root.visible = true
	_tutorial_panel.visible = false
	_refresh_turn_bar()
	_sfx.play_ui_confirm()
	_show_banner("击退一名暗铁重卫，护送米娅从西侧缺口撤离", 1.35)
	await get_tree().create_timer(1.4).timeout
	_begin_player_phase()

func _deploy_bridge_units() -> void:
	_breach_open = false
	_escape_label.visible = false
	_active_unit = {}
	_clear_tile_highlights()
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
	_add_unit("mia", "米娅", "星光咏者", "player", _hero_mia, Vector2i(10, 2), GameState.get_hero_max_hp("mia"), 3, 4, 2, GameState.get_hero_atk("mia"), "星光愈合", 3, 30 + GameState.get_hero_atk("mia") - 10, false, true, "星穹圣光降临", "愿星光庇护我们的归途！")

	# 6-Unit Royal Starhunter Elite Formation on the western bridgehead (x = 0..4)
	_spawn_enemy("heavy_1", "暗铁重卫·甲", "暗铁重卫", Vector2i(4, 1), 78, 16, 3, 1, "enemy_iron_heavy", "盾矛压制", 1, 20)
	_spawn_enemy("heavy_2", "暗铁重卫·乙", "暗铁重卫", Vector2i(4, 2), 78, 16, 3, 1, "enemy_iron_heavy", "盾矛压制", 1, 20)
	_spawn_enemy("captain", "暗铁队长", "王庭暗铁队长", Vector2i(2, 2), 92, 19, 3, 1, "enemy_raider", "暗铁裂斩", 1, 24)
	_spawn_enemy("xbow_1", "星枢弩手·北", "星枢弩手", Vector2i(1, 0), 58, 15, 3, 3, "enemy_astral_crossbow", "星枢贯射", 3, 19)
	_spawn_enemy("xbow_2", "星枢弩手·南", "星枢弩手", Vector2i(1, 3), 58, 15, 3, 3, "enemy_astral_crossbow", "星枢贯射", 3, 19)
	_spawn_enemy("kain", "猎星队长 凯恩", "王庭猎星队长", Vector2i(0, 1), 420, 28, 4, 2, "boss_kain", "星蚀断刺", 2, 34, "★ 猎星断罪斩", "星钥不属于叛徒——在这道绯红余烬下跪伏吧！")

	for ally in _units:
		if ally.id=="mia" and GameState.flags.get("bridge_reply","")=="lamp": ally.move+=1
		if ally.id=="lyra" and GameState.flags.get("bridge_reply","")=="bell": ally.skill_range+=1
	_grid_root.visible = true
	_round_num = 1
	_tutorial_step = 1
	_fast_forward = false
	_pending_action = {}
	if _dock != null:
		_dock.set_fast_forward(false)

func _add_unit(id: String, uname: String, role: String, team: String, node: Node3D, cell: Vector2i, hp: int, sp: int, move_r: int, atk_r: int, atk_dmg: int, sk_name: String, sk_r: int, sk_pow: int, knock: bool, is_heal: bool, ult_name: String = "", ult_quote: String = "", sprite_stem: String = "") -> void:
	var resolved_stem: String = sprite_stem
	if resolved_stem == "":
		resolved_stem = ("hero_" + id) if team == "player" else "enemy_raider"
	var animator: TacticsSpriteAnimator
	if node != null:
		node.global_position = _grid_to_world(cell)
		var sprite: Sprite3D = node.get_node_or_null("Sprite3D") as Sprite3D
		if sprite != null:
			var facing: Vector3 = Vector3.LEFT if team == "player" else Vector3.RIGHT
			animator = TacticsSpriteAnimator.new(sprite, resolved_stem, facing)
	var hp_tier: String = "boss" if id == "kain" else ("elite" if id == "captain" else ("heavy" if id.begins_with("heavy_") else "normal"))
	var hp_bar: Hd2dOverheadHpBar = _attach_hp_bar(node, team == "player", hp_tier, sp)
	_units.append({
		"id": id,
		"sprite_stem": resolved_stem,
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
	Paths.prepare(_units.back())
	preload("res://scripts/SkillPaths.gd").prepare(_units.back())
	Focus.prepare(_units.back())

func _spawn_enemy(id: String, uname: String, role_name: String, cell: Vector2i, hp: int, dmg: int, move_r: int = 3, atk_r: int = 1, sprite_stem: String = "enemy_raider", sk_name: String = "暗矛突刺", sk_r: int = 1, sk_pow: int = 18, ult_name: String = "", ult_quote: String = "") -> void:
	var root: Node3D = Node3D.new()
	root.name = id
	_enemy_root.add_child(root)
	root.global_position = _grid_to_world(cell)

	var is_boss: bool = (id == "kain")
	var is_elite: bool = (id == "captain")
	var is_heavy: bool = id.begins_with("heavy_")
	var target_h: float = 2.18 if is_boss else (1.88 if is_elite else (1.70 if is_heavy else 1.52))

	var sh: MeshInstance3D = MeshInstance3D.new()
	var sh_mesh: PlaneMesh = PlaneMesh.new()
	sh_mesh.size = Vector2(1.65, 1.12) if is_boss else (Vector2(1.34, 0.92) if is_elite else (Vector2(1.20, 0.82) if is_heavy else Vector2(1.05, 0.72)))
	var sh_mat: ShaderMaterial = ShaderMaterial.new()
	sh_mat.shader = _shadow_shader
	sh_mesh.material = sh_mat
	sh.mesh = sh_mesh
	sh.position = Vector3(0.0, 0.025, 0.0)
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sh)

	var sp: Sprite3D = Sprite3D.new()
	sp.name = "Sprite3D"
	sp.position = Vector3(0.0, target_h * 0.5, 0.0)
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
		sp.pixel_size = target_h / float(maxi(tex.get_height(), 64))
		if _volume_shader != null:
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = _volume_shader
			mat.set_shader_parameter("sprite_tex", tex)
			mat.set_shader_parameter("frame_count", 1.0)
			mat.set_shader_parameter("rim_color", Vector3(1.0, 0.38, 0.22) if is_boss else (Vector3(0.95, 0.44, 0.28) if is_elite else Vector3(0.75, 0.34, 0.46)))
			mat.set_shader_parameter("rim_strength", 0.78 if is_boss else (0.46 if is_elite else 0.24))
			sp.material_override = mat
	root.add_child(sp)
	if is_boss:
		_attach_kain_boss_aura(root)

	_add_unit(id, uname, role_name, "enemy", root, cell, hp, 0, move_r, atk_r, dmg, sk_name, sk_r, sk_pow, false, false, ult_name, ult_quote, sprite_stem)

func _attach_kain_boss_aura(root: Node3D) -> void:
	# 1. Ground crimson-gold aura halo (moves with Kain during dashes)
	var disc: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(2.15, 2.15)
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
	torus.inner_radius = 0.72
	torus.outer_radius = 0.82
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
	cm.top_radius = 0.50
	cm.bottom_radius = 0.78
	cm.height = 2.35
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
	shroud.position = Vector3(0.0, 1.18, 0.0)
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

# ---------------------------------------------------------------------------
# Turn flow
# A round is a player phase followed by an enemy phase. Heroes act in any order
# and the next ready hero is selected automatically, so picking a hero costs no
# tap. Selecting a hero already lights the tiles it can move to and the units it
# can act on: tapping a teal tile moves, tapping a marked unit acts. The dock
# only holds what has no tile to tap.
# ---------------------------------------------------------------------------

func _begin_player_phase() -> void:
	if _check_battle_end():
		return
	_player_phase = true
	_acted_ids.clear()
	_origin_cells.clear()
	_enemy_queue.clear()
	for unit: Dictionary in _units:
		if str(unit["team"]) == "player" and bool(unit["alive"]):
			_set_unit_spent(unit, false)
	var heading := "我  方  阶  段"
	if _round_num==1:
		match GameState.flags.get("bridge_reply",""):
			"lamp": heading="渡口亮灯    ·    米娅移动 +1"
			"bell": heading="河谷鸣钟    ·    苍雷术射程 +1"
	_select_next_ready_hero()
	if state == BattleState.PLAYER_COMMAND:
		_show_banner(heading,1.26 if _round_num==1 else .85, false, true)

func _select_next_ready_hero() -> void:
	if _check_battle_end():
		return
	for unit: Dictionary in _units:
		if str(unit["team"]) == "player" and bool(unit["alive"]) and not _acted_ids.has(unit["id"]):
			_activate_unit(unit)
			return
	_begin_enemy_phase()

func _activate_unit(unit: Dictionary) -> void:
	if MobileTouchOverlay.mobile_active:
		_banner_panel.hide()
	_active_unit = unit
	if not _origin_cells.has(unit["id"]):
		unit["sp"] = mini(int(unit["max_sp"]), int(unit["sp"]) + 1)
		_origin_cells[unit["id"]] = unit["cell"]
	if int(unit["sp"]) >= 3:
		_ash_ultimate.prepare(str(unit["id"]))
	_pending_action = {}
	_forecast_panel.visible = false
	_forecast_confirm.visible = false
	_clear_tile_highlights()
	_clear_hp_bar_previews()

	var is_hero: bool = (str(unit["team"]) == "player")
	_refresh_turn_bar()
	_refresh_unit_card()

	# Turn-switch signals: camera focus + 3D ring + chime + announcement
	var active_node: Node3D = unit.get("node", null) as Node3D
	if active_node != null:
		_active_indicator.global_position = Vector3(active_node.global_position.x, _grid_to_world(unit["cell"]).y, active_node.global_position.z)
		_trigger_turn_indicator(is_hero)
		if _camera_rig != null:
			_camera_rig.set_tactics_focus(active_node.global_position)
	_sfx.play_turn_chime()
	_turn_header.announce(str(unit["name"]), "我方阶段" if is_hero else "敌方阶段")

	# Pop-in pulse on the bottom-left Active Unit Card
	var fitted_scale := _dock.commands.scale
	_left_panel.scale = fitted_scale * 0.95
	_left_panel.modulate = Color(1.18, 1.12, 0.96, 1.0)
	var card_tw: Tween = create_tween().set_parallel(true)
	card_tw.tween_property(_left_panel, "scale", fitted_scale, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	card_tw.tween_property(_left_panel, "modulate", Color.WHITE, 0.28)

	_update_tutorial_hint()
	if is_hero:
		state = BattleState.PLAYER_COMMAND
		_show_movement_range()
	else:
		state = BattleState.ENEMY_TURN
		_apply_time_scale()
	_set_commands_enabled(is_hero)

func _begin_enemy_phase() -> void:
	if _check_battle_end():
		return
	_player_phase = false
	_active_unit = {}
	_reachable_cells.clear()
	_enemy_queue.clear()
	for unit: Dictionary in _units:
		if bool(unit["alive"]) and str(unit["team"]) != "player":
			_enemy_queue.append(unit)
	_pending_action = {}
	_forecast_panel.visible = false
	_forecast_confirm.visible = false
	_clear_tile_highlights()
	_clear_hp_bar_previews()
	_active_indicator.visible = false
	state = BattleState.ENEMY_TURN
	_apply_time_scale()
	_set_commands_enabled(false)
	_refresh_turn_bar()
	_show_banner("敌  方  阶  段", 0.8)
	await get_tree().create_timer(0.8).timeout
	_run_next_enemy()

func _run_next_enemy() -> void:
	if state != BattleState.ENEMY_TURN or _check_battle_end():
		return
	# _run_enemy_ai hands the phase on to the next enemy when it is done.
	while not _enemy_queue.is_empty():
		var unit: Dictionary = _enemy_queue.pop_front()
		if not bool(unit["alive"]):
			continue
		_activate_unit(unit)
		await get_tree().create_timer(0.4).timeout
		if state != BattleState.ENEMY_TURN:
			return
		await _run_enemy_ai()
		return
	_round_num += 1
	_begin_player_phase()

func _finish_unit_action() -> void:
	if state == BattleState.VICTORY or state == BattleState.INACTIVE or _battle_completed:
		return
	if not _active_unit.is_empty():
		_acted_ids[_active_unit["id"]] = true
		_set_unit_spent(_active_unit, true)
	_select_next_ready_hero()

# A hero may move once per phase. The cell it started from is remembered so the
# move can be taken back, and so selecting another hero does not refund it.
func _has_unit_moved(unit: Dictionary) -> bool:
	if unit.is_empty():
		return false
	return _origin_cells.get(unit["id"], unit["cell"]) != unit["cell"]

func _can_undo() -> bool:
	if state!=BattleState.PLAYER_COMMAND or _ash_result_active or not _has_unit_moved(_active_unit):
		return false
	# Another unspent ally may have stepped into the origin after a switch.
	return _get_unit_at(_origin_cells[_active_unit.id]).is_empty()

func _set_unit_spent(unit: Dictionary, spent: bool) -> void:
	var node: Node3D = unit.get("node", null) as Node3D
	if node == null:
		return
	var sprite: Sprite3D = node.get_node_or_null("Sprite3D") as Sprite3D
	var mat: ShaderMaterial = sprite.material_override as ShaderMaterial if sprite != null else null
	if mat != null:
		mat.set_shader_parameter(&"spent_dim", 1.0 if spent else 0.0)

func _apply_time_scale() -> void:
	# Only the enemy phase is sped up. A hero's own actions keep their timing.
	Engine.time_scale = FAST_FORWARD_SCALE if (_fast_forward and state == BattleState.ENEMY_TURN) else 1.0

func _cell_distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

func _update_tutorial_hint() -> void:
	var uid: String = str(_active_unit.get("id", ""))
	if MobileTouchOverlay.mobile_active:
		_tutorial_panel.position = Vector2(MobileTouchOverlay._pad_left,119)
		if not _player_phase:
			_tutorial_lbl.text = "敌方依次行动。点加速可快进，拖动可旋转镜头。"
		elif _breach_open:
			_tutorial_lbl.text = "只有米娅能从绿格撤离。点她切换，走不到就分两回合。"
		else:
			_tutorial_lbl.text = "青格移动，出手前可撤销。点敌人看预报，再点一次确认。击退重卫打开缺口。"
		return
	if str(_active_unit.get("team", "")) == "enemy":
		_tutorial_lbl.text = "◆ 敌方阶段：敌军依次行动。点【加速】可快进，Q/E 或右键拖拽旋转视角"
	elif _tutorial_step == 1:
		_tutorial_lbl.text = "◆ 首战教学 1/2：青色格点一下即可移动，脚下带红格的敌人点一下即可攻击"
	elif _tutorial_step == 2:
		_tutorial_lbl.text = "◆ 首战教学 2/2：移动后仍可出手。走错了点【撤销】，不出手点【待机】"
	elif uid == "lyra":
		_tutorial_lbl.text = "◆ 莱拉：点【技能】释放苍雷术，攒满 3 SP 可放全屏奥义【天穹极雷葬】"
	elif uid == "mia":
		_tutorial_lbl.text = "◆ 米娅：点脚下带绿格的队友可治疗。缺口打开后移动到西侧绿格撤离"
	else:
		_tutorial_lbl.text = "◆ 战术提示：每名角色每回合可移动一次、行动一次，行动顺序自由"

func _refresh_turn_bar() -> void:
	var ordered: Array[Dictionary] = []
	var spent: Array[String] = []
	# The acting unit leads, then the heroes still waiting, then those that acted, then the enemy phase.
	for rank: int in range(4):
		for unit: Dictionary in _units:
			if not bool(unit["alive"]):
				continue
			var is_hero: bool = (str(unit["team"]) == "player")
			var unit_rank: int = 0 if unit == _active_unit else ((2 if _acted_ids.has(unit["id"]) else 1) if is_hero else 3)
			if unit_rank != rank:
				continue
			ordered.append(unit)
			if unit_rank == 2:
				spent.append(str(unit["id"]))
	_turn_header.set_order(ordered, _portraits, _round_num, _breach_open, spent)

func _strip_skill_tag(raw_name: String) -> String:
	var cleaned: String = raw_name.replace("★", "").strip_edges()
	var p_idx: int = cleaned.find("(")
	if p_idx > 0:
		cleaned = cleaned.substr(0, p_idx).strip_edges()
	return cleaned

func _refresh_unit_card() -> void:
	_dock.show_unit(_active_unit, _portraits, _icons, _strip_skill_tag(str(_active_unit["skill_name"])), _strip_skill_tag(str(_active_unit["ult_name"])))
	_sync_overhead_bars_state()

func _update_cmd_highlight(active_mode: String) -> void:
	_dock.select_action(active_mode)

func _sync_dock_mode() -> void:
	if _dock == null:
		return
	_dock.show_mode(_player_phase and not _ash_result_active, _ash_result_active)

func _set_ash_result_hud(active: bool) -> void:
	_ash_result_active = active
	_turn_header.visible = not active and state!=BattleState.ANIMATING
	if active:
		_tutorial_panel.hide()
		_banner_panel.hide()
		_forecast_panel.hide()
		_forecast_confirm.hide()
		_refresh_unit_card()
	_sync_dock_mode()

func _set_commands_enabled(enabled: bool) -> void:
	var cinematic := state in [BattleState.ANIMATING,BattleState.VICTORY]
	_turn_header.fold(cinematic)
	_dock.fold(cinematic)
	var sp_val: int = int(_active_unit.get("sp", 0))
	var is_hero: bool = (str(_active_unit.get("team", "")) == "player")
	_btn_skill.disabled = (not enabled) or sp_val < 2
	_btn_wait.disabled = not enabled
	_sync_cancel_button()
	_btn_ult.disabled = (not enabled) or (not is_hero) or sp_val < 3
	if state != BattleState.PLAYER_TARGET:
		_update_cmd_highlight("")
	for b: Button in [_btn_skill, _btn_ult, _btn_wait, _btn_undo]:
		b.modulate = Color("a3aec4ec") if b.disabled else Color.WHITE
	_sync_dock_mode()

func _on_cmd_skill() -> void:
	if (state != BattleState.PLAYER_COMMAND and state != BattleState.PLAYER_TARGET) or int(_active_unit.get("sp", 0)) < 2:
		return
	_sfx.play_ui_move()
	_clear_pending_action()
	_enter_target_mode("skill", int(_active_unit["skill_range"]), bool(_active_unit["is_heal"]))

func _on_cmd_ultimate() -> void:
	if (state != BattleState.PLAYER_COMMAND and state != BattleState.PLAYER_TARGET) or int(_active_unit.get("sp", 0)) < 3:
		return
	_sfx.play_ui_confirm()
	_clear_pending_action()
	if str(_active_unit["id"]) == "ash":
		# Ash picks an enemy within 3 tiles for his colossal AoE cleave.
		_show_banner("请选择 3 格内敌军释放【星陨断空斩】", 0.9, true)
		_enter_target_mode("ultimate", 3, false)
	else:
		# Lyra (all enemies) & Mia (all allies) fire immediately with the full cut-in.
		_commit_action({"mode": "ultimate", "target": _active_unit, "cell": _active_unit["cell"]})

func _on_cmd_wait() -> void:
	if state != BattleState.PLAYER_COMMAND and state != BattleState.PLAYER_TARGET:
		return
	_sfx.play_ui_move()
	_clear_pending_action()
	_turn_header.dismiss_announcement()
	state = BattleState.ANIMATING
	_clear_tile_highlights()
	_forecast_panel.visible = false
	_update_cmd_highlight("")
	_set_commands_enabled(false)
	_finish_unit_action()

func _on_cmd_undo() -> void:
	if state==BattleState.PLAYER_TARGET or has_pending_action():
		_cancel_grid_selection()
		return
	if not _can_undo():
		return
	var unit: Dictionary = _active_unit
	var origin: Vector2i = _origin_cells[unit["id"]]
	_sfx.play_ui_move()
	_clear_pending_action()
	_turn_header.dismiss_announcement()
	state = BattleState.ANIMATING
	_forecast_panel.visible = false
	_clear_tile_highlights()
	_set_commands_enabled(false)
	unit["cell"] = origin
	var back: Tween = create_tween()
	back.tween_property(unit["node"] as Node3D, "global_position", _grid_to_world(origin), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await back.finished
	if state != BattleState.ANIMATING:
		return
	state = BattleState.PLAYER_COMMAND
	_show_movement_range()
	_set_commands_enabled(true)

func _on_cmd_fast() -> void:
	_fast_forward = not _fast_forward
	_sfx.play_ui_move()
	_dock.set_fast_forward(_fast_forward)
	_apply_time_scale()
	_show_banner("敌方行动加速 · 开" if _fast_forward else "敌方行动加速 · 关", 0.7, true)

func _enter_target_mode(mode_name: String, rng: int, is_heal: bool) -> void:
	if state==BattleState.PLAYER_TARGET and _active_skill_mode==mode_name:
		_cancel_grid_selection()
		return
	state = BattleState.PLAYER_TARGET
	_turn_header.dismiss_announcement()
	_turn_header.intel.close()
	_active_skill_mode = mode_name
	_sync_cancel_button()
	_update_cmd_highlight(mode_name)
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

func _compute_reachable(start: Vector2i, move_range: int, can_escape: bool = false) -> Array[Vector2i]:
	if _get_unit_at(start).get("team") == "player":
		return _compute_player_routes(start, move_range, can_escape)
	var result: Array[Vector2i] = []
	for x: int in range(GRID_W):
		for z: int in range(GRID_H):
			var c: Vector2i = Vector2i(x, z)
			var dist: int = absi(x - start.x) + absi(z - start.y)
			if c == ESCAPE_CELL and not can_escape:
				continue
			if dist > 0 and dist <= move_range and _get_unit_at(c).is_empty():
				result.append(c)
	return result

# A player can pass an ally but must stop on an empty tile. An enemy blocks transit.
func _compute_player_routes(start: Vector2i, move_range: int, can_escape: bool) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var frontier: Array[Vector2i] = [start]
	_move_parents.clear()
	_move_parents[start] = start
	for _step in move_range:
		var next_frontier: Array[Vector2i] = []
		for origin in frontier:
			for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var cell := origin + direction
				if not _is_in_bounds(cell) or _move_parents.has(cell):
					continue
				var occupant := _get_unit_at(cell)
				if occupant.get("team") == "enemy":
					continue
				_move_parents[cell] = origin
				next_frontier.append(cell)
				if occupant.is_empty() and (cell != ESCAPE_CELL or can_escape):
					result.append(cell)
		frontier = next_frontier
	return result

func _get_unit_at(cell: Vector2i) -> Dictionary:
	for u: Dictionary in _units:
		if bool(u["alive"]) and u["cell"] == cell:
			return u
	return {}

func _move_steps(dest: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var cell := dest
	while _move_parents.has(cell) and _move_parents[cell] != cell:
		result.append(cell)
		cell = _move_parents[cell]
	result.reverse()
	return result

# What a tap on target does for the acting hero: "" when it does nothing.
func _tap_action_mode(target: Dictionary) -> String:
	if _active_unit.is_empty() or target.is_empty() or not bool(target.get("alive", false)):
		return ""
	if str(target["team"]) == "enemy":
		return "attack"
	if bool(_active_unit.get("is_heal", false)) and int(_active_unit.get("sp", 0)) >= 2:
		return "skill"
	return ""

func _tap_reach() -> int:
	return int(_active_unit["skill_range"]) if bool(_active_unit["is_heal"]) else int(_active_unit["atk_range"])

func _show_movement_range() -> void:
	_reachable_cells.clear()
	_clear_tile_highlights()
	if _active_unit.is_empty() or not _player_phase:
		return
	if not _has_unit_moved(_active_unit):
		var can_escape: bool = _breach_open and str(_active_unit["id"]) == "mia"
		_reachable_cells = _compute_reachable(_active_unit["cell"], int(_active_unit["move"]), can_escape)
		for c: Vector2i in _reachable_cells:
			_set_tile_mat(c, _mat_tile_move)
	# After the move is spent only the units still within reach stay marked.
	for unit: Dictionary in _units:
		if not bool(unit["alive"]) or unit == _active_unit:
			continue
		if _tap_action_mode(unit) != "" and _cell_distance(_active_unit["cell"], unit["cell"]) <= _tap_reach():
			_set_tile_mat(unit["cell"], _mat_tile_heal if str(unit["team"]) == "player" else _mat_tile_attack)

# Where the hero must stand to act on target with mode, or (-1, -1) when it cannot.
func _strike_cell_for(target: Dictionary, mode: String) -> Vector2i:
	var none := Vector2i(-1, -1)
	if mode == "" or target.is_empty():
		return none
	var reach: int = int(_active_unit["skill_range"]) if mode == "skill" else (3 if mode == "ultimate" else int(_active_unit["atk_range"]))
	var here: Vector2i = _active_unit["cell"]
	if _cell_distance(here, target["cell"]) <= reach:
		return here
	if mode == "ultimate" or _has_unit_moved(_active_unit):
		return none
	return _best_quick_action_cell(_reachable_cells, target["cell"], reach)

func _show_move_path(cell: Vector2i) -> void:
	var steps := _move_steps(cell)
	if steps.is_empty():
		return
	if _move_path_cell == cell and _move_path.visible:
		return
	_clear_move_path()
	_move_path_cell = cell
	var tile := _tile_meshes[cell.x][cell.y] as MeshInstance3D
	tile.material_override = _mat_tile_destination
	var previous := _grid_to_world(_active_unit["cell"]) + Vector3.UP * 0.068
	var mesh := _move_path.mesh as ImmediateMesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for step in steps:
		var point := _grid_to_world(step) + Vector3.UP * 0.068
		var direction := (point - previous).normalized()
		var side := direction.cross(Vector3.UP)
		_path_segment(mesh, previous + direction * 0.14, point - direction * 0.035, 0.035)
		_path_segment(mesh, point - direction * 0.22 + side * 0.13, point, 0.040)
		_path_segment(mesh, point - direction * 0.22 - side * 0.13, point, 0.040)
		previous = point
	mesh.surface_end()
	_move_path.show()

func _path_segment(mesh: ImmediateMesh, start: Vector3, end: Vector3, width: float) -> void:
	var normal := (end - start).normalized().cross(Vector3.UP)
	for outline: bool in [true, false]:
		var side := normal * (width + 0.022 if outline else width)
		var lift := Vector3.ZERO if outline else Vector3.UP * 0.005
		mesh.surface_set_color(Color(0.17, 0.17, 0.12, 0.88) if outline else Color(1.0, 0.91, 0.62))
		mesh.surface_add_vertex(start + side + lift)
		mesh.surface_add_vertex(start - side + lift)
		mesh.surface_add_vertex(end - side + lift)
		mesh.surface_add_vertex(start + side + lift)
		mesh.surface_add_vertex(end + side + lift)
		mesh.surface_add_vertex(end + side + lift)

func _clear_move_path() -> void:
	if _is_in_bounds(_move_path_cell):
		_set_tile_mat(_move_path_cell, _mat_tile_move)
		_move_path_cell = Vector2i(-1, -1)
	_move_path.hide()

func _set_tile_mat(c: Vector2i, mat: Material) -> void:
	if _is_in_bounds(c):
		var mi: MeshInstance3D = _tile_meshes[c.x][c.y] as MeshInstance3D
		mi.material_override = _mat_tile_heal if c == ESCAPE_CELL and _breach_open else mat

func _clear_tile_highlights() -> void:
	_spell_view.clear()
	_grid_touch_index = -1
	_clear_move_path()
	for x: int in range(GRID_W):
		for z: int in range(GRID_H):
			_set_tile_mat(Vector2i(x, z), _mat_tile_base)
	_hover_cursor.visible = false

func _pick_unit_body(cam: Camera3D, mpos: Vector2) -> Vector2i:
	var touch_boost: float = 1.45 if (_touch_input or MobileTouchOverlay.mobile_active) else 1.0
	var min_r: float = 48.0 if touch_boost > 1.0 else 28.0
	var best_cell := Vector2i(-1, -1)
	var best_score := 1.0
	for u: Dictionary in _units:
		if not bool(u.get("alive", false)):
			continue
		var c: Vector2i = u["cell"]
		if state == BattleState.PLAYER_TARGET:
			if c not in _targetable_cells:
				continue
			var want_ally: bool = (_active_skill_mode == "skill" and bool(_active_unit.get("is_heal", false)))
			if (str(u["team"]) == "player") != want_ally:
				continue
		elif state == BattleState.PLAYER_COMMAND:
			if u == _active_unit:
				continue
		var node: Node3D = u["node"] as Node3D
		if node == null or cam.is_position_behind(node.global_position):
			continue
		var foot := cam.unproject_position(node.global_position)
		var mid := cam.unproject_position(node.global_position + Vector3.UP * 0.82)
		var radius := maxf(min_r, foot.distance_to(mid) * 1.35 * touch_boost)
		var score := ((mpos - mid) / Vector2(radius * 0.85, radius)).length()
		if score < best_score:
			best_score = score
			best_cell = c
	return best_cell

func _snap_touch_cell(cam: Camera3D, mpos: Vector2, raw_cell: Vector2i) -> Vector2i:
	if not (_touch_input or MobileTouchOverlay.mobile_active):
		return raw_cell
	var candidates: Array[Vector2i] = []
	if state == BattleState.PLAYER_TARGET:
		var want_ally: bool = (_active_skill_mode == "skill" and bool(_active_unit.get("is_heal", false)))
		for u: Dictionary in _units:
			if bool(u.get("alive", false)) and u["cell"] in _targetable_cells and ((str(u["team"]) == "player") == want_ally):
				candidates.append(u["cell"])
		if candidates.is_empty():
			candidates = _targetable_cells
	elif state == BattleState.PLAYER_COMMAND:
		if _is_in_bounds(raw_cell):
			var occ := _get_unit_at(raw_cell)
			if (occ.is_empty() and raw_cell in _reachable_cells) or (not occ.is_empty() and _tap_action_mode(occ) != ""):
				return raw_cell
		for u: Dictionary in _units:
			if bool(u.get("alive", false)) and u != _active_unit and _tap_action_mode(u) != "":
				var s_cell := _strike_cell_for(u, _tap_action_mode(u))
				if s_cell != Vector2i(-1, -1):
					candidates.append(u["cell"])
		for c: Vector2i in _reachable_cells:
			if c not in candidates:
				candidates.append(c)
	else:
		return raw_cell
	if raw_cell in candidates:
		return raw_cell
	var best := raw_cell
	var best_d := TOUCH_SNAP_RADIUS_PX
	for c: Vector2i in candidates:
		var wpos := _grid_to_world(c) + Vector3.UP * 0.12
		if cam.is_position_behind(wpos):
			continue
		var d := mpos.distance_to(cam.unproject_position(wpos))
		if d < best_d:
			best_d = d
			best = c
	return best

func _update_mouse_hover(mpos: Vector2) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var ray_orig: Vector3 = cam.project_ray_origin(mpos)
	var ray_dir: Vector3 = cam.project_ray_normal(mpos)
	var cell := Vector2i(-1, -1)
	if absf(ray_dir.y) >= 0.001:
		var t: float = -ray_orig.y / ray_dir.y
		if t >= 0.0:
			cell = _world_to_grid(ray_orig + ray_dir * t)
	if not _is_in_bounds(cell):
		cell = Vector2i(-1, -1)
	# Prioritize tapping/pointing directly on unit bodies (solves angled perspective overshoot)
	var body_cell := _pick_unit_body(cam, mpos)
	if _is_in_bounds(body_cell):
		cell = body_cell
	else:
		cell = _snap_touch_cell(cam, mpos, cell)
	_hovered_cell = cell if _is_in_bounds(cell) else Vector2i(-1, -1)
	# A staged action keeps its route and forecast until it is confirmed or cancelled.
	if not _pending_action.is_empty():
		return
	if _hovered_cell == Vector2i(-1, -1):
		_hover_cursor.visible = false
		_clear_move_path()
		_forecast_panel.visible = false
		_clear_hp_bar_previews()
		return
	_preview_cell(_hovered_cell)

func _preview_cell(cell: Vector2i) -> void:
	var occupant: Dictionary = _get_unit_at(cell)
	var cursor_on: bool = state == BattleState.PLAYER_TARGET and _targetable_cells.has(cell)
	var route_cell := Vector2i(-1, -1)
	if state == BattleState.PLAYER_COMMAND:
		if occupant.is_empty():
			if _reachable_cells.has(cell):
				route_cell = cell
		else:
			var mode: String = _tap_action_mode(occupant)
			route_cell = _strike_cell_for(occupant, mode)
			# Out of reach: the unit can only be inspected.
			cursor_on = route_cell != Vector2i(-1, -1)
	if route_cell != _move_path_cell or not _move_path.visible:
		if route_cell == Vector2i(-1, -1):
			_clear_move_path()
		else:
			_show_move_path(route_cell)
	_hover_cursor.visible = cursor_on
	if cursor_on:
		_hover_cursor.position = _grid_to_world(cell) + Vector3(0.0, 0.06, 0.0)
	if occupant.is_empty():
		_forecast_panel.visible = false
		_clear_hp_bar_previews()
	else:
		var mode := _preview_mode_for(cell)
		if state == BattleState.PLAYER_COMMAND and route_cell == Vector2i(-1, -1):
			mode = ""
		_update_forecast_card(cell, mode)

func _preview_mode_for(cell: Vector2i) -> String:
	if state == BattleState.PLAYER_TARGET:
		return _active_skill_mode if cell in _targetable_cells else ""
	if state != BattleState.PLAYER_COMMAND:
		return ""
	return _tap_action_mode(_get_unit_at(cell))

func _update_forecast_card(cell: Vector2i, mode: String = "") -> void:
	_clear_hp_bar_previews()
	var target: Dictionary = _get_unit_at(cell)
	if target.is_empty() or mode == "":
		_forecast_panel.visible = false
		return
	_forecast_panel.visible = true
	var is_enemy: bool = (str(target["team"]) == "enemy")
	var cur_hp: int = int(target["hp"])
	var max_hp: int = int(target["max_hp"])
	_forecast_title_lbl.text = str(target["name"])
	_forecast_hp_bar.max_value = max_hp
	_forecast_hp_bar.value = cur_hp
	_forecast_badge_panel.visible = false

	# Tint left half crimson for enemies, emerald-slate for allies
	var left_st: StyleBoxFlat = _forecast_left_bg.get_theme_stylebox("panel") as StyleBoxFlat
	if left_st != null:
		left_st.bg_color = Color(0.24, 0.07, 0.09, 0.82) if is_enemy else Color(0.06, 0.18, 0.14, 0.82)
		left_st.border_color = Color(0.92, 0.36, 0.36, 0.45) if is_enemy else Color(0.32, 0.86, 0.56, 0.45)

	if mode == "":
		# Just inspecting: no action is projected on this unit.
		_forecast_hp_lbl.text = "HP " + str(cur_hp) + "/" + str(max_hp)
		_forecast_dmg_lbl.text = "移动 " + str(target["move"]) + " · 攻 " + str(target["atk_dmg"])
		_forecast_dmg_lbl.add_theme_color_override("font_color", Color(0.88, 0.86, 0.80, 0.96))
		_forecast_sub_lbl.text = str(target["role"])
		return
	if mode == "ultimate" and is_enemy:
		var remain_u: int = maxi(target.get("locked_min_hp", 0), cur_hp - 42)
		var thb_u: Hd2dOverheadHpBar = target.get("hp_bar", null) as Hd2dOverheadHpBar
		if thb_u != null:
			thb_u.set_preview_hp(remain_u, max_hp)
		_forecast_hp_lbl.text = "HP " + str(cur_hp) + " → " + str(remain_u)
		_forecast_dmg_lbl.text = "奥义伤害 %d" % (cur_hp - remain_u)
		_forecast_dmg_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.40, 1.0))
		_forecast_sub_lbl.text = "命中 100%"
		_forecast_badge_lbl.text = "★ 必杀!" if remain_u == 0 else "周围溅射 28"
		_forecast_badge_panel.visible = true
		return
	var use_sk: bool = (mode == "skill")
	var is_heal: bool = use_sk and bool(_active_unit["is_heal"])
	var spell_note := ""
	if use_sk and _active_unit.has("spell"):
		var plan := Spells.plan(_active_unit,target,_units)
		_spell_view.aim(_active_unit,plan)
		spell_note = Spells.summary(_active_unit,plan)
	var pow_val: int = Spells.power(_active_unit,target) if use_sk else int(_active_unit["atk_dmg"])
	if is_heal and not is_enemy:
		var healed_hp: int = mini(max_hp, cur_hp + pow_val)
		var actual_heal: int = maxi(0, healed_hp - cur_hp)
		_forecast_hp_lbl.text = "HP " + str(cur_hp) + " → " + str(healed_hp)
		_forecast_dmg_lbl.text = "预计恢复 +" + str(actual_heal)
		_forecast_dmg_lbl.add_theme_color_override("font_color", Color(0.42, 1.0, 0.64, 1.0))
		_forecast_sub_lbl.text = spell_note if not spell_note.is_empty() else "命中 100%"
	elif not is_heal and is_enemy:
		pow_val = Focus.direct(_active_unit, target, pow_val)
		var remain: int = maxi(target.get("locked_min_hp", 0), cur_hp - pow_val)
		var thb: Hd2dOverheadHpBar = target.get("hp_bar", null) as Hd2dOverheadHpBar
		if thb != null:
			thb.set_preview_hp(remain, max_hp)
		_forecast_hp_lbl.text = "HP " + str(cur_hp) + " → " + str(remain)
		_forecast_dmg_lbl.text = ("暴击伤害 " if Focus.ready(_active_unit) else "预计伤害 ") + str(cur_hp - remain)
		_forecast_dmg_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.38, 1.0))
		_forecast_sub_lbl.text = spell_note if not spell_note.is_empty() else "命中 100%"
		if use_sk and not Paths.forecast(_active_unit).is_empty():
			_forecast_sub_lbl.text = Paths.forecast(_active_unit)
		if remain == 0:
			_forecast_badge_lbl.text = "可击杀!"
			_forecast_badge_panel.visible = true
		elif use_sk and bool(_active_unit["knockback"]):
			_forecast_badge_lbl.text = "无法击退" if _push_destination(_active_unit.cell,target)==target.cell else "击退 1格"
			_forecast_badge_panel.visible = true
	else:
		_forecast_hp_lbl.text = "HP " + str(cur_hp) + "/" + str(max_hp)
		_forecast_dmg_lbl.text = "不可选目标"
		_forecast_dmg_lbl.add_theme_color_override("font_color", Color(0.68, 0.66, 0.64, 0.85))
		_forecast_sub_lbl.text = str(target["role"])

func _cancel_grid_selection() -> void:
	if state != BattleState.PLAYER_COMMAND and state != BattleState.PLAYER_TARGET:
		return
	_turn_header.dismiss_announcement()
	state = BattleState.PLAYER_COMMAND
	_clear_pending_action()
	_forecast_panel.visible = false
	_update_cmd_highlight("")
	_show_movement_range()
	_set_commands_enabled(true)

func _on_cell_clicked(cell: Vector2i) -> void:
	if state == BattleState.PLAYER_TARGET:
		_pick_target(cell)
	elif state == BattleState.PLAYER_COMMAND:
		_pick_command_cell(cell)

func _pick_command_cell(cell: Vector2i) -> void:
	if _ash_result_active:
		return
	var occupant: Dictionary = _get_unit_at(cell)
	if not occupant.is_empty() and occupant != _active_unit:
		if not _pending_action.is_empty() and _pending_action["target"] == occupant:
			_commit_action(_pending_action)
			return
		var mode: String = _tap_action_mode(occupant)
		if mode != "":
			_request_tap_action(occupant, mode)
			return
		if str(occupant["team"]) == "player":
			if bool(_active_unit.get("is_heal", false)):
				_show_banner("SP 不足，无法治疗", 0.8, true)
			elif _acted_ids.has(occupant["id"]):
				_show_banner("%s 本回合已行动" % str(occupant["name"]), 0.8, true)
			else:
				_activate_unit(occupant)
		return
	if not _pending_action.is_empty():
		# Tapping anywhere else abandons the staged action.
		_cancel_grid_selection()
		return
	if _has_unit_moved(_active_unit) or not _reachable_cells.has(cell):
		return
	_move_active_to(cell)

func _pick_target(cell: Vector2i) -> void:
	if cell not in _targetable_cells:
		return
	var target: Dictionary = _get_unit_at(cell)
	if target.is_empty():
		return
	var is_enemy: bool = (str(target["team"]) == "enemy")
	if _active_skill_mode == "ultimate":
		if not is_enemy:
			return
	elif bool(_active_unit["is_heal"]):
		if is_enemy:
			return
	elif not is_enemy:
		return
	if not _pending_action.is_empty() and _pending_action["target"] == target:
		_commit_action(_pending_action)
		return
	_request_tap_action(target, _active_skill_mode)

func _request_tap_action(target: Dictionary, mode: String) -> void:
	var strike_cell: Vector2i = _strike_cell_for(target, mode)
	if not _is_in_bounds(strike_cell):
		_sfx.play_ui_move()
		var notice: String
		if str(target["team"]) == "enemy":
			notice = "本回合已移动，够不到 %s" if _has_unit_moved(_active_unit) else "移动范围外，够不到 %s"
		else:
			notice = "距离过远，无法治疗 %s"
		_show_banner(notice % str(target["name"]), 0.9, true)
		return
	if _touch_input:
		# A finger cannot hover to read the forecast first, so the first tap only stages the action.
		_stage_action(mode, target, strike_cell)
	else:
		_commit_action({"mode": mode, "target": target, "cell": strike_cell})

func _stage_action(mode: String, target: Dictionary, strike_cell: Vector2i) -> void:
	_pending_action = {"mode": mode, "target": target, "cell": strike_cell}
	_sfx.play_ui_move()
	_turn_header.dismiss_announcement()
	_update_cmd_highlight(mode)
	_clear_move_path()
	if strike_cell != _active_unit["cell"]:
		_show_move_path(strike_cell)
	_hover_cursor.visible = true
	_hover_cursor.position = _grid_to_world(target["cell"]) + Vector3(0.0, 0.06, 0.0)
	_update_forecast_card(target["cell"], mode)
	_forecast_confirm.text = "释放奥义" if mode == "ultimate" else ("确认治疗" if mode == "skill" and bool(_active_unit["is_heal"]) else ("释放技能" if mode == "skill" else "确认攻击"))
	_forecast_confirm.visible = true
	_sync_cancel_button()
	_forecast_panel.offset_left = -(FORECAST_HALF_WIDTH + FORECAST_CONFIRM_WIDTH * 0.5)
	_forecast_panel.offset_right = FORECAST_HALF_WIDTH + FORECAST_CONFIRM_WIDTH * 0.5

func has_pending_action() -> bool:
	return not _pending_action.is_empty()

func _sync_cancel_button() -> void:
	var cancel := state==BattleState.PLAYER_TARGET or has_pending_action()
	_dock.cancel_target = cancel
	_btn_undo.disabled = not cancel and not _can_undo()
	_btn_undo.modulate = Color("a3aec4ec") if _btn_undo.disabled else Color.WHITE
	_btn_undo.queue_redraw()

func _commit_pending_action() -> void:
	if _pending_action.is_empty():
		return
	_commit_action(_pending_action)

func _clear_pending_action() -> void:
	_pending_action = {}
	_forecast_confirm.visible = false
	_forecast_panel.offset_left = -FORECAST_HALF_WIDTH
	_forecast_panel.offset_right = FORECAST_HALF_WIDTH

func _commit_action(action: Dictionary) -> void:
	if state != BattleState.PLAYER_COMMAND and state != BattleState.PLAYER_TARGET:
		return
	var target: Dictionary = action["target"]
	if not bool(target.get("alive", false)):
		_cancel_grid_selection()
		return
	var mode: String = str(action["mode"])
	var strike_cell: Vector2i = action["cell"]
	state = BattleState.ANIMATING
	_clear_pending_action()
	_turn_header.dismiss_announcement()
	_clear_tile_highlights()
	_forecast_panel.visible = false
	_clear_hp_bar_previews()
	_update_cmd_highlight("")
	_set_commands_enabled(false)
	if strike_cell != _active_unit["cell"]:
		if _camera_rig != null:
			_camera_rig.set_tactics_focus(_grid_to_world(strike_cell).lerp((target["node"] as Node3D).global_position, 0.4))
		await _move_unit_smooth(_active_unit, strike_cell)
	if _tutorial_step <= 3:
		_tutorial_step = 4
	if mode == "ultimate":
		await _execute_ultimate(_active_unit, target if str(_active_unit["id"]) == "ash" else {})
	else:
		await _execute_action(_active_unit, target, mode == "skill")
	_finish_unit_action()

func _move_active_to(destination: Vector2i) -> void:
	if state != BattleState.PLAYER_COMMAND or _has_unit_moved(_active_unit) or not _reachable_cells.has(destination):
		return
	_clear_pending_action()
	_turn_header.dismiss_announcement()
	state = BattleState.ANIMATING
	_forecast_panel.visible = false
	_clear_tile_highlights()
	_set_commands_enabled(false)
	_sfx.play_ui_confirm()
	await _move_unit_smooth(_active_unit, destination)
	if str(_active_unit["id"]) == "mia" and _breach_open and destination == ESCAPE_CELL:
		await _complete_bridge_escort()
		return
	if _tutorial_step == 1:
		_tutorial_step = 2
	state = BattleState.PLAYER_COMMAND
	_show_movement_range()
	_set_commands_enabled(true)
	_update_tutorial_hint()

func _best_quick_action_cell(reachable: Array[Vector2i], target_cell: Vector2i, action_range: int) -> Vector2i:
	# Fewest steps wins; ties stay on the hero's own side of the target instead of walking around it.
	var best := Vector2i(-1, -1)
	var best_score: int = 999
	for candidate: Vector2i in reachable:
		var dist: int = _cell_distance(candidate, target_cell)
		if dist > action_range:
			continue
		var score: int = _move_steps(candidate).size() * 10
		if candidate.x <= target_cell.x:
			score += 3
		if candidate.y != int(_active_unit["cell"].y):
			score += 1
		if score < best_score:
			best_score = score
			best = candidate
	return best

func _move_unit_smooth(u: Dictionary, dest: Vector2i) -> void:
	var node: Node3D = u["node"]
	var animator: TacticsSpriteAnimator = u["animator"]
	var end_pos: Vector3 = _grid_to_world(dest)
	var travel: Vector3 = end_pos - node.global_position
	var steps: Array[Vector2i] = [dest]
	if str(u["team"]) == "player":
		steps = _move_steps(dest)
	if steps.is_empty():
		return
	u["cell"] = dest
	if _camera_rig != null:
		_camera_rig.set_tactics_focus(end_pos)
	var walk: Tween = create_tween()
	var duration: float = clampf(travel.length() / 6.0, 0.28, 0.85)
	var previous := node.global_position
	for step in steps:
		var where := _grid_to_world(step)
		if animator != null:
			walk.tween_callback(animator.play_walk.bind(where - previous))
		walk.tween_property(node, "global_position", where, duration / steps.size())
		previous = where
	await walk.finished
	if animator != null:
		animator.play_idle()
func _enter_ultimate_stage(dim_tint: Color) -> void:
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_hud_root, "modulate:a", 0.0, 0.20)
	tween.tween_property(_ult_stage_dim, "color", Color(dim_tint, 0.11), 0.24)
	if _camera_rig != null:
		_camera_rig.clear_action_focus()

func _exit_ultimate_stage() -> void:
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_hud_root, "modulate:a", 1.0, 0.24)
	tween.tween_property(_ult_stage_dim, "color:a", 0.0, 0.23)

func _flash_screen(col: Color, duration: float = 0.36) -> void:
	if _boss_flash_rect == null or GameState.low_flash:
		return
	_boss_flash_rect.color = col
	var ftw: Tween = create_tween()
	ftw.tween_property(_boss_flash_rect, "color:a", 0.0, duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

func _play_ultimate_cutin(caster: Dictionary) -> void:
	var uid := str(caster["id"])
	var expression := "_angry" if uid == "kain" else "_determined"
	var portrait := _portraits.get(uid + expression, _portraits.get(uid)) as Texture2D
	if GameState.cutin_mode != GameState.CutinMode.OFF:
		_sfx.play_ultimate_cutin()
	await _ash_ultimate.play_cutin(caster, portrait)
	create_tween().tween_property(_ult_stage_dim, "color:a", 0.0, 0.22)

func _execute_ultimate(caster: Dictionary, primary_target: Dictionary) -> void:
	var sp_before := int(caster["sp"])
	caster["sp"] = maxi(0, sp_before - 3)
	_refresh_unit_card()

	var uid: String = str(caster["id"])
	var actor: Node3D = caster["node"]
	var origin: Vector3 = actor.global_position
	var animator: TacticsSpriteAnimator = caster["animator"]
	var sprite_node: Sprite3D = actor.get_node_or_null("Sprite3D") as Sprite3D

	# Charge in the tactical camera so the banner and both formations share a frame.
	var stage_tint: Color = Color(0.02, 0.02, 0.07)
	var charge_primary: Color = Color(1.0, 0.80, 0.30)
	var charge_accent: Color = Color(1.0, 0.96, 0.72)
	if uid == "lyra":
		stage_tint = Color(0.01, 0.03, 0.09)
		charge_primary = Color(0.38, 0.88, 1.0)
		charge_accent = Color(0.84, 0.98, 1.0)
	elif uid == "mia":
		stage_tint = Color(0.01, 0.05, 0.05)
		charge_primary = Color(0.46, 1.0, 0.74)
		charge_accent = Color(1.0, 0.94, 0.60)

	add_to_group("battle_camera_locked")
	_enter_ultimate_stage(stage_tint)
	_sfx.play_ult_charge()
	_vfx.play_ult_charge_aura(origin, charge_primary, charge_accent, 0.72, true)
	var facing := Vector3.LEFT
	if not primary_target.is_empty():
		facing = origin.direction_to((primary_target["node"] as Node3D).global_position)
	if animator != null:
		animator.play_action(facing, uid != "ash", true)

	var rest_y := sprite_node.position.y if sprite_node != null else 0.0
	var bar := caster.get("hp_bar") as Hd2dOverheadHpBar
	var bar_was_visible := bar != null and bar.visible
	if bar != null:
		bar.hide()
	var pointer_was_visible := _active_pointer.visible
	_active_pointer.hide()
	var charge_tw := create_tween().set_parallel(true)
	if uid == "ash":
		charge_tw.tween_property(actor, "global_position", origin - facing * 0.15, 0.36).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	elif sprite_node != null:
		charge_tw.tween_property(sprite_node, "position:y", rest_y + 0.24, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	charge_tw.tween_interval(0.42)
	if animator != null:
		charge_tw.tween_callback(animator.set_action_frame.bind(1)).set_delay(0.16)
	await charge_tw.finished

	# --- BEAT 2: Snappy Speed-Line Cut-In Flash ---
	await _play_ultimate_cutin(caster)

	# --- BEAT 3: Bespoke 3D Impact Choreography ---
	if uid == "ash" and not primary_target.is_empty():
		var victim: Node3D = primary_target["node"]
		var hit_pos: Vector3 = victim.global_position
		var direction: Vector3 = origin.direction_to(hit_pos)
		if _camera_rig != null:
			_camera_rig.set_tactics_focus(origin.lerp(hit_pos, 0.52))

		var strike_pos := hit_pos - direction * 0.72
		var travel_time := maxf(ASH_HOP_DURATION, actor.global_position.distance_to(strike_pos) / 6.8)
		var takeoff := travel_time - ASH_HOP_DURATION
		var hop := create_tween().set_parallel(true)
		hop.tween_property(actor, "global_position", strike_pos, travel_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		if sprite_node != null:
			# Close longer gaps on the deck, then lift the sprite for the final step.
			hop.tween_method(func(phase: float) -> void:
				sprite_node.position.y = rest_y + 4.0 * ASH_HOP_HEIGHT * phase * (1.0 - phase)
			, 0.0, 1.0, ASH_HOP_DURATION).set_delay(takeoff)
		if animator != null:
			hop.tween_callback(animator.set_action_frame.bind(2)).set_delay(takeoff)
			hop.tween_callback(animator.set_action_frame.bind(3)).set_delay(takeoff + ASH_HOP_DURATION * 0.5)
		hop.tween_callback(_sfx.play_meteor_plunge).set_delay(takeoff)
		await hop.finished

		if animator != null:
			animator.set_action_frame(4)
		_sfx.play_slash()
		_ash_ultimate.play_impact(self, hit_pos)
		_set_ash_result_hud(true)
		_hud_root.modulate.a = 1.0
		if _camera_rig != null:
			_camera_rig.shake(0.12, 0.22)

		# Primary target hit immediately + Hitstop freeze
		var center_cell: Vector2i = primary_target["cell"]
		var main_damage := 0
		var splash_hits: Array[int] = []
		var splash_targets: Array[Dictionary] = []
		for u: Dictionary in _units:
			if bool(u["alive"]) and str(u["team"]) == "enemy":
				var d: int = absi(u["cell"].x - center_cell.x) + absi(u["cell"].y - center_cell.y)
				if d == 0:
					main_damage = _deal_ultimate_damage(caster, u, direction, 42, true)
				elif d == 1:
					splash_targets.append(u)

		_prior_time_scale = Engine.time_scale
		_holding_impact = true
		Engine.time_scale = 0.0
		await get_tree().create_timer(ULT_HITSTOP_SECONDS * 1.15, true, false, true).timeout
		_release_hitstop()

		if animator != null:
			animator.set_action_frame(5)
		# Staggered secondary shockwave hits adjacent enemies
		if not splash_targets.is_empty():
			await get_tree().create_timer(0.14).timeout
			for su: Dictionary in splash_targets:
				if bool(su["alive"]):
					splash_hits.append(_deal_ultimate_damage(caster, su, direction, 28, false))

		_ash_ultimate.show_result(main_damage, splash_hits, sp_before, int(caster["sp"]))
		await get_tree().create_timer(0.22).timeout
		if animator != null:
			animator.set_action_frame(6)
		await get_tree().create_timer(0.14).timeout
		var recovery := create_tween()
		recovery.tween_property(actor, "global_position", origin, 0.29).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		await recovery.finished
		if animator != null:
			animator.play_idle()
		await get_tree().create_timer(0.76).timeout
		await _ash_ultimate.fade_result()
		_set_ash_result_hud(false)

	elif uid == "lyra":
		var enemies: Array[Dictionary] = []
		var avg_pos: Vector3 = Vector3.ZERO
		for u: Dictionary in _units:
			if bool(u["alive"]) and str(u["team"]) == "enemy":
				enemies.append(u)
				var en_node: Node3D = u["node"]
				avg_pos += en_node.global_position
		if not enemies.is_empty():
			avg_pos /= float(enemies.size())
			if _camera_rig != null:
				_camera_rig.focus_cinematic_action(avg_pos + Vector3.UP * 1.2, -20.0, 24.0, 0.72, 36.0, 2.8)
		var sweep := create_tween().set_parallel(true)
		sweep.tween_property(actor, "global_position", origin + origin.direction_to(avg_pos) * 0.12, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if sprite_node != null:
			sweep.tween_property(sprite_node, "position:y", rest_y + 0.36, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		await sweep.finished
		if animator != null:
			animator.set_action_frame(2)
		_sfx.play_thunder()
		_vfx.play_bridge_lyra_release(origin)
		if _camera_rig != null:
			_camera_rig.punch_fov(-1.0, 0.20)
			_camera_rig.shake(0.11, 0.18)

		# Staggered damage pop synced to each descending 3D lightning bolt
		for idx: int in range(enemies.size()):
			var u: Dictionary = enemies[idx]
			if idx > 0:
				await get_tree().create_timer(0.11).timeout
			if bool(u["alive"]):
				var unode: Node3D = u["node"]
				_vfx.play_bridge_lyra_strike(unode.global_position)
				_deal_ultimate_damage(caster, u, origin.direction_to(unode.global_position), 34, false)
				if idx == 0:
					_prior_time_scale = Engine.time_scale
					_holding_impact = true
					Engine.time_scale = 0.0
					await get_tree().create_timer(ULT_HITSTOP_SECONDS, true, false, true).timeout
					_release_hitstop()

		if animator != null:
			animator.set_action_frame(3)
		await get_tree().create_timer(0.23).timeout
		var land_tw: Tween = create_tween().set_parallel(true)
		land_tw.tween_property(actor, "global_position", origin, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if sprite_node != null:
			land_tw.tween_property(sprite_node, "position:y", rest_y, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if animator != null:
			land_tw.parallel().tween_callback(animator.set_action_frame.bind(4))
			land_tw.parallel().tween_callback(animator.set_action_frame.bind(5)).set_delay(0.14)
		await land_tw.finished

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
				_camera_rig.focus_cinematic_action(avg_ally + Vector3.UP * 1.0, 18.0, 20.0, 0.60, 35.0, 2.4)
		var lift := create_tween()
		if sprite_node != null:
			lift.tween_property(sprite_node, "position:y", rest_y + 0.44, 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		else:
			lift.tween_interval(0.20)
		await lift.finished
		if animator != null:
			animator.set_action_frame(2)
		_sfx.play_heal()
		_sfx.play_ember_pulse()

		var blessed := 0
		for u: Dictionary in _units:
			if bool(u["alive"]) and str(u["team"]) == "player":
				if blessed > 0:
					await get_tree().create_timer(0.09).timeout
				blessed += 1
				var anode: Node3D = u["node"]
				_vfx.play_bridge_mia_blessing(anode.global_position)
				var hp_before := int(u["hp"])
				var spirit_before := int(u["sp"])
				u["hp"] = mini(int(u["max_hp"]), int(u["hp"]) + 45)
				u["sp"] = mini(int(u["max_sp"]), int(u["sp"]) + 1)
				_update_hp_bar(u)
				_spawn_floating_text(anode.global_position + Vector3.UP * 1.72, "+%d HP  +%d SP" % [int(u["hp"]) - hp_before, int(u["sp"]) - spirit_before], Color(0.50, 1.0, 0.72))
		_refresh_unit_card()
		await get_tree().create_timer(0.12).timeout
		if animator != null:
			animator.set_action_frame(3)
		await get_tree().create_timer(0.29).timeout
		var desc_tw: Tween = create_tween()
		if sprite_node != null:
			desc_tw.tween_property(sprite_node, "position:y", rest_y, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		else:
			desc_tw.tween_interval(0.28)
		if animator != null:
			desc_tw.parallel().tween_callback(animator.set_action_frame.bind(4))
			desc_tw.parallel().tween_callback(animator.set_action_frame.bind(5)).set_delay(0.14)
		await desc_tw.finished

	if bar != null:
		bar.visible = bar_was_visible
	_active_pointer.visible = pointer_was_visible
	if sprite_node != null:
		sprite_node.position.y = rest_y
	if animator != null:
		animator.play_idle()
	if _camera_rig != null:
		_camera_rig.clear_action_focus()
	remove_from_group("battle_camera_locked")
	if uid != "ash":
		_exit_ultimate_stage()

func _push_destination(origin: Vector2i, target: Dictionary) -> Vector2i:
	var cell: Vector2i = target.cell
	var dest := cell + (cell-origin).sign()
	if target.id=="kain" or dest==ESCAPE_CELL or not _is_in_bounds(dest) or not _get_unit_at(dest).is_empty():
		return cell
	return dest

func _apply_unit_damage(attacker: Dictionary, target: Dictionary, direction: Vector3, power: int, from_ultimate: bool, knockback: bool, use_skill: bool) -> int:
	var victim: Node3D = target["node"]
	var hit_pos: Vector3 = victim.global_position
	var uid: String = str(target["id"])
	var min_hp: int = int(target.get("locked_min_hp", 0))
	var old_hp: int = int(target["hp"])
	var critical := false
	var blocked := 0
	if not from_ultimate:
		var amount := Focus.direct(attacker, target, power)
		blocked = maxi(0, power - amount)
		power = amount
		Focus.consume_direct(target)
		critical = Focus.connect_hit(attacker)
		if critical:
			_sfx.play_crystal_crack()
			_vfx.play_crit_burst(hit_pos)
			if _camera_rig != null:
				_camera_rig.punch_fov(-1.35, 0.16)
	var next_hp: int = maxi(min_hp, old_hp - power)
	var actual_dmg: int = maxi(0, old_hp - next_hp)
	target["hp"] = next_hp
	_update_hp_bar(target)

	var float_col: Color = Color(1.0, 0.90, 0.34) if from_ultimate else (Color(1.0, 0.86, 0.36) if use_skill else Color(1.0, 0.42, 0.34))
	var prefix_txt: String = "★ -" if from_ultimate else "-"
	var suffix_txt: String = "!" if (from_ultimate or use_skill) else ""
	if critical:
		prefix_txt = "暴击 −"
		float_col = Color("fff092")
	elif blocked > 0:
		suffix_txt = "  格挡 %d" % blocked
		float_col = Color("90dcff")
	if from_ultimate and attacker["id"] == "ash":
		_ash_ultimate.show_damage(self, hit_pos, actual_dmg, knockback)
	else:
		_spawn_floating_text(hit_pos + Vector3.UP * 1.70, prefix_txt + str(actual_dmg) + suffix_txt, float_col)

	if uid == "kain" and next_hp <= min_hp and (from_ultimate or use_skill) and not _kain_ult_hit_spoken:
		_kain_ult_hit_spoken = true
		_spawn_floating_text(hit_pos + Vector3.UP * 2.25, "「雕虫小技，连星钥的皮毛都未触及！」", Color(1.0, 0.46, 0.40))
		_show_banner("猎星队长 凯恩：「雕虫小技，连星钥的皮毛都未触及！」", 1.85, true)

	var old_cell: Vector2i = target["cell"]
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
	elif knockback:
		var dest := _push_destination(attacker.cell,target)
		if dest != old_cell:
			target["cell"] = dest
			var push: Tween = create_tween()
			push.tween_property(victim, "global_position", _grid_to_world(dest), 0.18).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)

	if uid.begins_with("heavy_") and not _breach_open and (next_hp == 0 or target["cell"] != old_cell):
		_breach_open = true
		_escape_label.visible = true
		_set_tile_mat(ESCAPE_CELL, _mat_tile_heal)
		_refresh_turn_bar()
		if MobileTouchOverlay.mobile_active:
			# Keep the breach notice on the landing, clear of the moving guard.
			_escape_label.text = "撤离"
		elif from_ultimate and attacker["id"] == "ash":
			var notice := _escape_label.create_tween()
			notice.tween_interval(0.92)
			notice.tween_callback(_escape_label.set_text.bind("缺口已打开"))
			notice.tween_interval(1.42)
			notice.tween_callback(_escape_label.set_text.bind("撤离"))
		else:
			_spawn_floating_text(_grid_to_world(ESCAPE_CELL) + Vector3.UP, "缺口已打开", Color(0.60, 1.0, 0.78))
	elif next_hp == 0:
		_refresh_turn_bar()
	return actual_dmg

func _deal_ultimate_damage(attacker: Dictionary, target: Dictionary, direction: Vector3, power: int, knockback: bool) -> int:
	var victim: Node3D = target["node"]
	_flash_hit(victim, direction)
	return _apply_unit_damage(attacker, target, direction, power, true, knockback, true)

func _execute_kain_ultimate(caster: Dictionary, scripted_finish: bool) -> void:
	caster["sp"] = 0
	_refresh_unit_card()

	var actor: Node3D = caster["node"]
	var origin: Vector3 = actor.global_position
	var animator: TacticsSpriteAnimator = caster["animator"]
	var sprite_node: Sprite3D = actor.get_node_or_null("Sprite3D") as Sprite3D

	_ash_ultimate.prepare("kain")
	add_to_group("battle_camera_locked")
	# Beat 1: Crimson Eclipse charge in the tactical view
	_enter_ultimate_stage(Color(0.08, 0.01, 0.03))
	_sfx.play_ult_charge()
	_vfx.play_ult_charge_aura(origin, Color(1.0, 0.22, 0.28), Color(0.88, 0.24, 1.0), 0.68)
	await get_tree().create_timer(0.42).timeout

	# Beat 2: Crimson Speed-Line Cut-In
	await _play_ultimate_cutin(caster)

	# Beat 3: Blink-Dash Flurry & 3D Crimson X-Slash across all heroes
	var heroes: Array[Dictionary] = []
	var avg_pos: Vector3 = Vector3.ZERO
	for u: Dictionary in _units:
		if bool(u["alive"]) and str(u["team"]) == "player":
			if scripted_finish and u["id"] != "ash":
				continue
			heroes.append(u)
			avg_pos += (u["node"] as Node3D).global_position
	if heroes.is_empty():
		remove_from_group("battle_camera_locked")
		_exit_ultimate_stage()
		return
	avg_pos /= float(heroes.size())
	var shown_bars: Array[Hd2dOverheadHpBar] = []
	for unit: Dictionary in _units:
		var bar := unit.get("hp_bar") as Hd2dOverheadHpBar
		if bar != null and bar.is_visible_in_tree():
			shown_bars.append(bar)
			bar.hide()
	var charge_dir: Vector3 = origin.direction_to(avg_pos)
	if _camera_rig != null:
		_camera_rig.focus_cinematic_action(avg_pos + Vector3.UP * 0.90, 20.0, 22.0, 0.56, 33.0, 3.4)

	var dash_pos: Vector3 = avg_pos - charge_dir * 1.35
	var dedicated := animator != null and animator.play_action(charge_dir, false, true) == 8
	_sfx.play_blade_flurry()
	var dash_tw := create_tween().set_parallel()
	dash_tw.tween_property(actor, "global_position", dash_pos, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if dedicated:
		for index in range(1,4):
			dash_tw.tween_callback(animator.set_action_frame.bind(index)).set_delay(index * 0.055)
	# Space the echoes along the acceleration curve, away from the standing start.
	for delay in ([0.15] if GameState.low_flash else [0.075,0.125,0.166,0.197]):
		dash_tw.tween_callback(func() -> void:
			_vfx.spawn_afterimage(sprite_node, actor.global_position, Color("ee4966"), 0.23)
		).set_delay(delay)
	await dash_tw.finished
	if animator != null:
		animator.set_action_frame(4 if dedicated else 3)
	_sfx.play_slash()
	_sfx.play_boom()

	_flash_screen(Color(0.81, 0.12, 0.18, 0.095), 0.20)
	if _camera_rig != null:
		_camera_rig.punch_fov(-2.6, 0.26)
		_camera_rig.shake(0.24, 0.26)

	for h: Dictionary in heroes:
		var hnode: Node3D = h["node"] as Node3D
		var hp_pos: Vector3 = hnode.global_position
		_vfx.play_boss_cleave(hp_pos)
		_flash_hit(hnode, charge_dir)
		var dmg: int = 38
		if scripted_finish:
			dmg = int(h["hp"])
		_apply_unit_damage(caster, h, charge_dir, dmg, true, false, true)

	_prior_time_scale = Engine.time_scale
	_holding_impact = true
	Engine.time_scale = 0.0
	await get_tree().create_timer(ULT_HITSTOP_SECONDS * 1.4, true, false, true).timeout
	_release_hitstop()

	var back_tw := create_tween().set_parallel()
	if dedicated:
		animator.set_action_frame(5)
		back_tw.tween_callback(animator.set_action_frame.bind(6)).set_delay(0.115)
		back_tw.tween_callback(animator.set_action_frame.bind(7)).set_delay(0.230)
	back_tw.tween_property(actor, "global_position", origin, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await back_tw.finished
	for bar in shown_bars:
		if bar.get_parent().visible:
			bar.show()
	remove_from_group("battle_camera_locked")
	if animator != null:
		animator.play_idle()
	if _camera_rig != null:
		_camera_rig.clear_action_focus()
	_exit_ultimate_stage()

func _execute_action(attacker: Dictionary, target: Dictionary, use_skill: bool) -> void:
	var spell_targets: Array[Dictionary] = []
	if use_skill and attacker.has("spell"):
		spell_targets = Spells.plan(attacker,target,_units)
	var actor: Node3D = attacker["node"]
	var victim: Node3D = target["node"]
	var origin: Vector3 = actor.global_position
	var direction: Vector3 = origin.direction_to(victim.global_position)
	var uid := str(attacker["id"])
	var caster := uid in ["lyra", "mia"]
	var animator: TacticsSpriteAnimator = attacker["animator"]
	var sheet_frames: int = animator.play_strike(direction, caster, use_skill) if animator != null else 0
	var job_skill := use_skill and animator != null and animator.has_job_action()
	var sprite := actor.get_node_or_null("Sprite3D") as Sprite3D
	var rest_y := sprite.position.y if sprite != null else 0.0
	var frames: int = sheet_frames if sheet_frames > 1 else 6
	var contact: int = mini(2 if caster and not job_skill else CONTACT_FRAME, frames - 1)
	var frame_time: float = 1.0 / (TacticsSpriteAnimator.CAST_FPS if caster else TacticsSpriteAnimator.ACTION_FPS)
	var windup_time: float = contact * frame_time
	if uid == "ash":
		windup_time = 0.30 if use_skill else 0.22
	elif caster:
		windup_time = 0.36 if use_skill else 0.25

	if use_skill:
		attacker["sp"] = maxi(0, int(attacker["sp"]) - 2)
		_refresh_unit_card()
		_show_banner("◆  " + str(attacker["skill_name"]) + "  ◆", 0.55, true)
		if _camera_rig != null:
			var sk_yaw: float = -12.0 if str(attacker["team"]) == "player" else 12.0
			var focus := origin.lerp(victim.global_position, 0.49) if caster else victim.global_position
			_camera_rig.focus_cinematic_action(focus + Vector3.UP * 0.85, sk_yaw, 24.0, 0.78 if caster else 0.66, 36.0, 2.4)

	var windup: Tween = create_tween().set_parallel(true)
	if not spell_targets.is_empty():
		Spells.Vfx.prime(_vfx,attacker.spell,origin,spell_targets,windup_time)
	elif use_skill and uid=="lyra" and not attacker.has("spell"):
		Spells.Vfx.draw_thunder(_vfx,origin,victim.global_position,windup_time)
	elif use_skill and uid=="ash" and not attacker.has("sword_path"):
		SwordVfx.draw_star(_vfx,origin,direction,windup_time)
	var charge: OmniLight3D
	if caster:
		charge = OmniLight3D.new()
		charge.position = direction * 0.27 + Vector3.UP * 0.72
		charge.light_color = Color("#85ffbc") if bool(attacker["is_heal"]) else Color("#83bfff")
		charge.light_energy = 0.0
		charge.omni_range = 2.1
		actor.add_child(charge)
		windup.tween_property(charge, "light_energy", 1.7, windup_time)
		var gather_pos := origin - direction * 0.11 if uid == "lyra" else origin
		if sprite != null:
			windup.tween_property(sprite, "position:y", rest_y + (0.045 if uid == "lyra" else 0.10), windup_time)
		windup.tween_property(actor, "global_position", gather_pos, windup_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		windup.tween_property(charge, "position:y", 1.35, windup_time)
	else:
		var ready_pos: Vector3 = origin - direction * (0.25 if uid == "ash" and use_skill else 0.14)
		windup.tween_property(actor, "global_position", ready_pos, windup_time * 0.65)
		var reach := 0.48 if uid == "ash" and use_skill else 0.34
		windup.tween_property(actor, "global_position", origin + direction * reach, windup_time * 0.35).from(ready_pos).set_delay(windup_time * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if sheet_frames > 1:
		if uid == "ash" and not job_skill:
			animator.set_action_frame(1)
			windup.tween_callback(animator.set_action_frame.bind(0)).set_delay(windup_time * 0.25)
			windup.tween_callback(animator.set_action_frame.bind(2)).set_delay(windup_time * 0.74)
		else:
			windup.tween_method(func(phase: float) -> void: animator.set_action_frame(mini(floori(phase), contact - 1)), 0.0, float(contact), windup_time)
	await windup.finished

	if sheet_frames > 1:
		animator.set_action_frame(contact)
	if charge != null:
		var release := charge.create_tween()
		release.tween_property(charge, "light_energy", 0.0, 0.17)
		release.tween_callback(charge.queue_free)
	var heal: bool = use_skill and bool(attacker["is_heal"])
	var power: int = Spells.power(attacker,target) if use_skill else int(attacker["atk_dmg"])
	if heal:
		_sfx.play_heal()
		if spell_targets.is_empty():
			_vfx.play_starlight_heal(victim.global_position)
		else:
			Spells.Vfx.cast(_vfx,attacker.spell,origin,victim.global_position)
			await Spells.apply(self,attacker,spell_targets)
		var hp_before := int(target["hp"])
		target["hp"] = mini(int(target["max_hp"]), hp_before + power)
		_update_hp_bar(target)
		_spawn_floating_text(victim.global_position + Vector3.UP * 1.65, "+" + str(int(target["hp"]) - hp_before), Color(0.45, 1.0, 0.66))
	else:
		if use_skill and attacker.has("sword_path"):
			await SwordVfx.cast(_vfx,attacker.get("spell",attacker.sword_path),actor.global_position,victim.global_position)
		_apply_strike(attacker, target, origin, direction, use_skill, power)
		if not spell_targets.is_empty():
			await Spells.apply(self,attacker,spell_targets)
		if use_skill and attacker.has("restore"):
			Paths.on_hit(self,attacker)
			_refresh_unit_card()
		if use_skill and _camera_rig != null:
			_camera_rig.punch_fov(-3.0, 0.24)
		_prior_time_scale = Engine.time_scale
		_holding_impact = true
		Engine.time_scale = 0.0
		await get_tree().create_timer(HITSTOP_SECONDS, true, false, true).timeout
		_release_hitstop()

	var recovery_time: float = (frames - contact) * frame_time
	var recovery: Tween = create_tween().set_parallel(true)
	recovery.tween_property(actor, "global_position", origin, recovery_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if caster and sprite != null:
		recovery.tween_property(sprite, "position:y", rest_y, recovery_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if sheet_frames > 1:
		recovery.tween_method(func(phase: float) -> void: animator.set_action_frame(mini(floori(phase), frames - 1)), float(contact), float(frames), recovery_time)
	await recovery.finished
	if animator != null:
		animator.play_idle()
	if use_skill and _camera_rig != null:
		_camera_rig.clear_action_focus()

func _spell_echo(actor: Dictionary, foe: Dictionary, damage: int) -> void:
	var origin: Vector3 = actor.node.global_position
	_apply_unit_damage(actor,foe,origin.direction_to(foe.node.global_position),damage,true,false,true)

func _apply_strike(attacker: Dictionary, target: Dictionary, origin: Vector3, direction: Vector3, use_skill: bool, power: int) -> void:
	var victim: Node3D = target["node"]
	var hit_pos: Vector3 = victim.global_position
	var uid := str(attacker["id"])
	var shake: float = 0.16
	if use_skill and uid == "lyra":
		_sfx.play_thunder()
		if attacker.has("spell"): Spells.Vfx.cast(_vfx,attacker.spell,origin,hit_pos)
		else: _vfx.play_azure_thunder(origin, hit_pos)
		shake = 0.38
	elif uid == "lyra":
		_sfx.play_mine_release(false, false)
		_vfx.play_star_bolt(origin, hit_pos)
		shake = 0.14
	elif uid == "mia":
		_sfx.play_turn_chime()
		_vfx.play_holy_arc(hit_pos)
		shake = 0.12
	else:
		_sfx.play_slash()
		if use_skill and uid == "ash":
			if not attacker.has("sword_path"): SwordVfx.shatter(_vfx,hit_pos,direction)
			shake = 0.32
		else:
			_vfx.play_basic_slash(hit_pos)
	if not use_skill or uid not in ["ash","lyra"]:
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
	Engine.time_scale = 1.0

func _spawn_floating_text(world_pos: Vector3, txt: String, col: Color) -> void:
	if _popup != null:
		_popup.spawn(world_pos, txt, col)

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
		_run_next_enemy()
		return

	var reach_rng: int = int(_active_unit["atk_range"])
	# The crossbows cover the west exit. Kain holds the rear while the vanguard advances.
	var holds_position: bool = _active_unit["id"] == "kain" or str(_active_unit["id"]).begins_with("xbow_")
	if best_dist > reach_rng and not holds_position:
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
	_run_next_enemy()

func _complete_bridge_escort() -> void:
	_kain_forced_ult_done = true
	_active_indicator.visible = false
	_forecast_panel.visible = false
	_forecast_confirm.visible = false
	_clear_pending_action()
	_enemy_queue.clear()
	_apply_time_scale()
	_sfx.play_victory()
	_show_banner("护送成功 · 米娅已穿过缺口", 1.4)
	# Stop at the head of the stairs. The next tile west can still hold a guard.
	_active_unit = {}
	for unit: Dictionary in _units:
		if unit["id"] == "mia":
			_active_unit = unit
	var mia_pos := _hero_mia.global_position
	var retreat := create_tween()
	var mia_animator: TacticsSpriteAnimator = _active_unit.get("animator") as TacticsSpriteAnimator
	if mia_animator != null:
		mia_animator.play_walk(Vector3.LEFT)
	retreat.tween_property(_hero_mia, "global_position", mia_pos + Vector3.LEFT * .38, .22)
	await retreat.finished
	if mia_animator != null:
		mia_animator.play_idle()
	await get_tree().create_timer(0.85).timeout
	for unit: Dictionary in _units:
		if unit["id"] == "kain":
			_active_unit = unit
			_refresh_turn_bar()
			_refresh_unit_card()
			await _execute_kain_ultimate(unit, true)
			break
	_check_battle_end()

func _check_battle_end() -> bool:
	if _battle_completed:
		return true
	if not _kain_forced_ult_done:
		for unit: Dictionary in _units:
			if unit["id"] in ["ash", "mia"] and not unit["alive"]:
				_restart_bridge_battle(str(unit["name"]))
				return true
		return false
	state = BattleState.VICTORY
	_battle_completed = true
	_active_indicator.visible = false
	_pending_action = {}
	_enemy_queue.clear()
	_apply_time_scale()
	_clear_tile_highlights()
	_forecast_panel.visible = false
	_forecast_confirm.visible = false
	_tutorial_panel.visible = false
	_set_commands_enabled(false)
	_dock.show_mode(false, false)

	# Dramatic defeat & white/crimson flash before mysterious rescue sequence
	_sfx.play_boom()
	if _camera_rig != null:
		_camera_rig.shake(0.19, 0.28)
	if _boss_flash_rect != null and not GameState.low_flash:
		_boss_flash_rect.color = Color(1.0, 0.84, 0.76, 0.18)
		var ftw: Tween = create_tween()
		ftw.tween_property(_boss_flash_rect, "color:a", 0.0, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_show_banner("◆  剑 折 石 桥  ·  绝 境 降 临  ◆", 1.75)
	_finish_battle_deferred(true)
	return true

func _restart_bridge_battle(fallen_name: String) -> void:
	state = BattleState.ANIMATING
	_apply_time_scale()
	_active_indicator.visible = false
	_forecast_panel.visible = false
	_set_commands_enabled(false)
	_show_banner("%s倒下了 · 重新集结护送队伍" % fallen_name, 1.45)
	await get_tree().create_timer(1.7).timeout
	for unit: Dictionary in _units:
		if unit["team"] == "player":
			var animator: TacticsSpriteAnimator = unit["animator"]
			if animator != null:
				animator.restore_exploration()
			var hp_bar: Node3D = unit["hp_bar"]
			if hp_bar != null:
				hp_bar.queue_free()
	_kain_ult_hit_spoken = false
	_deploy_bridge_units()
	_begin_player_phase()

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
			_set_unit_spent(u, false)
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
		GameState.current_scene="res://scenes/world/act1_red_iron_town.tscn"
		GameState.restore_full_party_status("逃离石桥·重整")
		_transition_to_red_iron_town()
		return
	state = BattleState.INACTIVE
	if _hero_ash != null:
		_hero_ash.in_tactics = false
		_hero_ash.input_enabled = true

func _attach_hp_bar(node: Node3D, is_player: bool, tier: String = "normal", sp: int = 0) -> Hd2dOverheadHpBar:
	if node == null:
		return null
	var is_boss: bool = (tier == "boss")
	var is_elite: bool = (tier == "elite")
	var is_heavy: bool = (tier == "heavy")
	# Position above the visible hair, nudging ally bars slightly higher so bottom-left SP diamonds clear hair cleanly.
	var bar_y: float = 1.19 if node == _hero_mia else 1.24
	if not is_player:
		bar_y = 1.81 if is_boss else (1.77 if is_elite else (1.59 if is_heavy else 1.43))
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

func _transition_to_red_iron_town() -> void:
	_request_scene_change("res://scenes/world/act1_red_iron_town.tscn", "前往红铁镇")

func _request_scene_change(path: String, label: String) -> void:
	var transition: Node = get_node_or_null("/root/SceneTransition")
	if transition != null and transition.has_method("change_scene"):
		transition.call("change_scene", path, label)
	elif ResourceLoader.exists(path):
		call_deferred("_change_scene_fallback", path)

func _change_scene_fallback(path: String) -> void:
	get_tree().change_scene_to_file(path)

func _flash_hit(node: Node3D, hit_dir: Vector3 = Vector3.RIGHT) -> void:
	if node == null:
		return
	var anim: TacticsSpriteAnimator = null
	for u: Dictionary in _units:
		if u.get("node", null) == node:
			anim = u.get("animator", null) as TacticsSpriteAnimator
			if anim != null:
				anim.play_hurt(0.28)
			break
	var sprite: Sprite3D = node.get_node_or_null("Sprite3D") as Sprite3D
	if sprite == null:
		return
	if anim == null:
		var mat: ShaderMaterial = sprite.material_override as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter(&"hit_flash", 0.58)
			var recoil: Tween = create_tween()
			recoil.tween_method(func(value: float) -> void: mat.set_shader_parameter(&"hit_flash", value), 0.58, 0.0, 0.14)
	var rest: Vector3 = sprite.position
	var local_dir: Vector3 = node.global_basis.inverse() * hit_dir
	var stagger: Tween = create_tween()
	stagger.tween_property(sprite, "position", rest + local_dir * 0.16, 0.045)
	stagger.tween_property(sprite, "position", rest, 0.11)

func _show_banner(txt: String, duration: float, skill: bool = false, phase_start: bool = false) -> void:
	_turn_header.dismiss_announcement()
	if _banner_tween != null:
		_banner_tween.kill()
	if (phase_start or skill) and MobileTouchOverlay.mobile_active:
		_banner_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_banner_panel.offset_left = -268
		_banner_panel.offset_right = 268
		_banner_panel.offset_top = 100 if _turn_header.visible else 22
		_banner_panel.offset_bottom = _banner_panel.offset_top + 58
	elif skill:
		_banner_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_banner_panel.offset_left = -260
		_banner_panel.offset_right = 260
		_banner_panel.offset_top = 177.0
		_banner_panel.offset_bottom = 239.0
	else:
		_banner_panel.set_anchors_preset(Control.PRESET_CENTER)
		_banner_panel.offset_left = -310
		_banner_panel.offset_right = 310
		_banner_panel.offset_top = -44
		_banner_panel.offset_bottom = 44
	_banner_lbl.text = txt
	_banner_panel.visible = true
	_banner_panel.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner_panel, "modulate:a", 1.0, 0.16)
	_banner_tween.tween_interval(duration)
	_banner_tween.tween_property(_banner_panel, "modulate:a", 0.0, 0.22)
	_banner_tween.tween_callback(_banner_panel.hide)

# === Procedural AAA HD-2D Tactical UI & 3D Indicator Textures ===

func _get_tactics_ring_tex() -> Texture2D:
	if _tactics_ring_tex != null:
		return _tactics_ring_tex
	var sz: int = 128
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = 63.5
	for py: int in range(sz):
		for px: int in range(sz):
			var dx: float = float(px) - half
			var dy: float = float(py) - half
			var r: float = sqrt(dx * dx + dy * dy) / half
			var a: float = 0.0
			# Crisp outer astrolabe ring
			var d_out: float = absf(r - 0.86)
			if d_out < 0.06:
				a = maxf(a, pow(1.0 - d_out / 0.06, 1.4) * 0.98)
			# Fine inner ring
			var d_in: float = absf(r - 0.72)
			if d_in < 0.032:
				a = maxf(a, pow(1.0 - d_in / 0.032, 1.5) * 0.62)
			# 8 Cardinal astrolabe ticks between inner and outer rings
			if r >= 0.72 and r <= 0.94:
				var ang: float = atan2(dy, dx)
				var step_a: float = PI * 0.25
				var rem: float = absf(fmod(ang + PI + step_a * 0.5, step_a) - step_a * 0.5)
				if rem < 0.055:
					a = maxf(a, (1.0 - rem / 0.055) * 0.92)
			# Four slim star points on the outer circle remain legible at the tactical distance.
			var major: float = maxf(absf(dx), absf(dy)) / half
			var minor: float = minf(absf(dx), absf(dy)) / half
			var point: float = absf(major - 0.86) / 0.125 + minor / 0.045
			a = maxf(a, 1.0 - smoothstep(0.72, 1.0, point))
			# Soft inner radial aura
			if r < 0.86:
				a = maxf(a, pow(r / 0.86, 2.4) * 0.16)
			img.set_pixel(px, py, Color(1.0, 1.0, 1.0, clampf(a, 0.0, 1.0)))
	_tactics_ring_tex = ImageTexture.create_from_image(img)
	return _tactics_ring_tex

func _get_turn_pointer_tex() -> Texture2D:
	if _turn_pointer_tex != null:
		return _turn_pointer_tex
	var sz: int = 48
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var cx: float = 23.5
	for py: int in range(sz):
		for px: int in range(sz):
			var dx: float = absf(float(px) - cx)
			var y: float = float(py)
			# Downward-pointing faceted kite/diamond chevron (tip at y=42, crown at y=6)
			var half_w: float = 0.0
			if y >= 6.0 and y <= 17.0:
				half_w = (y - 6.0) * 1.25
			elif y > 17.0 and y <= 42.0:
				half_w = (42.0 - y) * 0.55
			var col: Color = Color(0.0, 0.0, 0.0, 0.0)
			if half_w > 0.0:
				var margin: float = half_w - dx
				if margin >= 2.2:
					var shade: float = 1.0 if float(px) <= cx else 0.84
					var core: float = clampf(1.0 - absf(y - 19.0) / 16.0, 0.0, 1.0) * 0.25
					col = Color(minf(shade + core, 1.0), minf(shade + core * 0.85, 1.0), minf(shade * 0.85 + core, 1.0), 1.0)
				elif margin >= 0.0:
					col = Color(0.10, 0.07, 0.05, 0.95)
				elif margin >= -3.5:
					var ga: float = clampf((margin + 3.5) / 3.5, 0.0, 1.0)
					col = Color(1.0, 0.95, 0.72, pow(ga, 1.8) * 0.40)
			img.set_pixel(px, py, col)
	_turn_pointer_tex = ImageTexture.create_from_image(img)
	return _turn_pointer_tex

func _get_bottom_vignette_tex() -> Texture2D:
	if _bottom_vignette_tex != null:
		return _bottom_vignette_tex
	var img: Image = Image.create(4, 64, false, Image.FORMAT_RGBA8)
	for py: int in range(64):
		var t: float = float(py) / 63.0
		var a: float = pow(t, 1.9) * 0.70
		for px: int in range(4):
			img.set_pixel(px, py, Color(0.02, 0.03, 0.06, a))
	_bottom_vignette_tex = ImageTexture.create_from_image(img)
	return _bottom_vignette_tex

func _get_hp_frame_tex(is_boss: bool) -> Texture2D:
	if is_boss and _hp_boss_frame_tex != null:
		return _hp_boss_frame_tex
	if (not is_boss) and _hp_frame_tex != null:
		return _hp_frame_tex
	var w: int = 96 if is_boss else 64
	var h: int = 16 if is_boss else 12
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var trim_hi: Color = Color(1.0, 0.86, 0.42, 0.98) if is_boss else Color(0.88, 0.76, 0.48, 0.92)
	var trim_lo: Color = Color(0.72, 0.48, 0.20, 0.96) if is_boss else Color(0.56, 0.46, 0.28, 0.90)
	for py: int in range(h):
		for px: int in range(w):
			var is_outer: bool = (px == 0 or px == w - 1 or py == 0 or py == h - 1)
			var is_gold: bool = (px == 1 or px == w - 2 or py == 1 or py == h - 2)
			if is_outer:
				img.set_pixel(px, py, Color(0.03, 0.03, 0.06, 0.96))
			elif is_gold:
				img.set_pixel(px, py, trim_hi if py <= h / 2 else trim_lo)
			else:
				img.set_pixel(px, py, Color(0.07, 0.07, 0.12, 0.92))
	var tex: Texture2D = ImageTexture.create_from_image(img)
	if is_boss:
		_hp_boss_frame_tex = tex
	else:
		_hp_frame_tex = tex
	return tex

func _get_hp_fill_tex() -> Texture2D:
	if _hp_fill_tex != null:
		return _hp_fill_tex
	var img: Image = Image.create(4, 12, false, Image.FORMAT_RGBA8)
	for py: int in range(12):
		var fy: float = float(py) / 11.0
		var lum: float = 1.15 if fy < 0.35 else (1.0 - (fy - 0.35) * 0.38)
		var c: Color = Color(minf(lum, 1.0), minf(lum, 1.0), minf(lum, 1.0), 1.0)
		for px: int in range(4):
			img.set_pixel(px, py, c)
	_hp_fill_tex = ImageTexture.create_from_image(img)
	return _hp_fill_tex
