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
const ESCAPE_CELL := Vector2i(3, 3)
const GUARD_INSPECT_RADIUS := 1.95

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
var _resonance_marker: Node3D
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

# Custom Diamond SP Pips Control (Plan B Hero Status Card — Crystal Facets + Ult-Ready Pulse)
class SpDiamondsControl extends Control:
	var current_sp: int = 3
	var max_sp: int = 4
	var _t: float = 0.0

	func set_sp(cur: int, mx: int) -> void:
		current_sp = cur
		max_sp = maxi(1, mx)
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		if current_sp >= 3:
			_t += delta
			queue_redraw()

	func _draw() -> void:
		var cy: float = size.y * 0.5
		var step: float = 24.0
		var start_x: float = 12.0
		var ult_ready: bool = current_sp >= 3
		var pulse: float = (0.5 + 0.5 * sin(_t * 4.8)) if ult_ready else 0.0
		for i: int in range(max_sp):
			var cx: float = start_x + float(i) * step
			var lit: bool = i < current_sp
			if lit:
				var halo_r: float = 11.8 + pulse * 2.0
				var halo_col: Color = Color(1.0, 0.84, 0.36, 0.22 + pulse * 0.18) if ult_ready else Color(0.28, 0.86, 1.0, 0.30)
				draw_colored_polygon(_diamond_pts(cx, cy, halo_r), halo_col)
				draw_colored_polygon(_diamond_pts(cx, cy, 8.2), Color(0.22, 0.78, 0.98, 0.98))
				# Top-left crystal specular facet
				var facet_pts: PackedVector2Array = PackedVector2Array([
					Vector2(cx, cy - 8.2), Vector2(cx + 2.2, cy - 1.2), Vector2(cx - 2.2, cy + 1.0), Vector2(cx - 8.2, cy)
				])
				draw_colored_polygon(facet_pts, Color(0.76, 0.97, 1.0, 0.85))
				draw_colored_polygon(_diamond_pts(cx, cy, 3.6), Color(0.94, 0.99, 1.0, 0.98))
				var ring_pts: PackedVector2Array = _diamond_pts(cx, cy, 8.2)
				ring_pts.append(ring_pts[0])
				var rim_col: Color = Color(1.0, 0.92, 0.64, 0.96) if ult_ready else Color(0.88, 0.97, 1.0, 0.95)
				draw_polyline(ring_pts, rim_col, 1.4, true)
			else:
				var dim_pts: PackedVector2Array = _diamond_pts(cx, cy, 7.2)
				draw_colored_polygon(dim_pts, Color(0.06, 0.08, 0.13, 0.84))
				dim_pts.append(dim_pts[0])
				draw_polyline(dim_pts, Color(0.46, 0.54, 0.66, 0.52), 1.2, true)

	func _diamond_pts(cx: float, cy: float, r: float) -> PackedVector2Array:
		return PackedVector2Array([
			Vector2(cx, cy - r),
			Vector2(cx + r, cy),
			Vector2(cx, cy + r),
			Vector2(cx - r, cy),
		])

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

# Gilded Astrolabe Medallion Backdrop behind Bottom-Left Breakout Portrait
class PortraitMedallionBackdrop extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.45
		if r < 10.0:
			return
		draw_circle(c, r + 6.0, Color(0.98, 0.80, 0.36, 0.09))
		draw_circle(c, r, Color(0.07, 0.08, 0.14, 0.86))
		draw_circle(c, r * 0.72, Color(0.14, 0.17, 0.28, 0.42))
		draw_arc(c, r, 0.0, TAU, 48, Color(0.96, 0.82, 0.46, 0.78), 2.0, true)
		draw_arc(c, r - 5.0, 0.0, TAU, 48, Color(0.96, 0.82, 0.46, 0.30), 1.0, true)
		for k: int in range(4):
			var ang: float = float(k) * PI * 0.5
			var p: Vector2 = c + Vector2(cos(ang), sin(ang)) * r
			var d: PackedVector2Array = PackedVector2Array([
				p + Vector2(0.0, -3.5), p + Vector2(3.5, 0.0), p + Vector2(0.0, 3.5), p + Vector2(-3.5, 0.0)
			])
			draw_colored_polygon(d, Color(1.0, 0.90, 0.56, 0.95))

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

# Animated Rotating Golden Astrolabe Halo around the Circular Ultimate Orb
class UltOrbHalo extends Control:
	var _is_ready: bool = true
	var _t: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_ready(is_ready: bool) -> void:
		_is_ready = is_ready
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		if _is_ready:
			_t += delta
			queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.45
		if r < 16.0:
			return
		if _is_ready:
			var pulse: float = 0.5 + 0.5 * sin(_t * 4.2)
			draw_circle(c, r + 5.0 + pulse * 3.0, Color(1.0, 0.78, 0.26, 0.14 + pulse * 0.12))
			draw_arc(c, r + 2.0, 0.0, TAU, 56, Color(1.0, 0.86, 0.42, 0.42 + pulse * 0.26), 1.6, true)
			# Rotating segmented astrolabe arcs
			for k: int in range(4):
				var a0: float = _t * 0.85 + float(k) * (PI * 0.5)
				draw_arc(c, r + 6.5, a0, a0 + 0.75, 16, Color(1.0, 0.92, 0.58, 0.86), 2.0, true)
				var p: Vector2 = c + Vector2(cos(a0 - 0.16), sin(a0 - 0.16)) * (r + 6.5)
				draw_circle(p, 2.2, Color(1.0, 0.96, 0.76, 0.95))
		else:
			draw_arc(c, r + 2.0, 0.0, TAU, 48, Color(0.50, 0.46, 0.40, 0.28), 1.2, true)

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
var _round_lbl: Label
var _btn_hint_toggle: Button
var _turn_bar_box: HBoxContainer
var _tutorial_panel: PanelContainer
var _tutorial_lbl: Label

# Active Unit Card (Bottom-Left, Breakout Portrait + Diamond SP Pips)
var _left_panel: Control
var _unit_portrait: TextureRect
var _unit_name_lbl: Label
var _unit_role_lbl: Label
var _unit_hp_bar: ProgressBar
var _unit_hp_lbl: Label
var _sp_diamonds: SpDiamondsControl
var _unit_sp_lbl: Label
var _stat_move_lbl: Label
var _stat_range_lbl: Label
var _stat_atk_lbl: Label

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

# Command Action Bar (Bottom-Right: 4 Square Icon Cards + 1 Glowing Circular Ult)
var _btn_move: Button
var _btn_attack: Button
var _btn_skill: Button
var _btn_ult: Button
var _btn_wait: Button
var _ult_halo: UltOrbHalo
var _skill_icon_rect: TextureRect
var _skill_name_lbl: Label
var _ult_icon_rect: TextureRect
var _ult_name_lbl: Label

# Center Banner
var _banner_panel: PanelContainer
var _banner_lbl: Label
var _banner_tween: Tween

# Animated Procedural Speed-Line & Energy Streak Canvas for Ultimate Cut-In
class UltCutinFxCanvas extends Control:
	var accent_color: Color = Color(1.0, 0.84, 0.36, 1.0)
	var secondary_color: Color = Color(1.0, 0.96, 0.78, 1.0)
	var _t: float = 0.0

	func set_theme_colors(primary: Color, secondary: Color) -> void:
		accent_color = primary
		secondary_color = secondary
		_t = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 1.0 or h <= 1.0:
			return
		var cy: float = h * 0.5
		# Diagonal racing speed-lines across the cut-in band
		for i: int in range(28):
			var fi: float = float(i)
			var y_off: float = (fmod(fi * 37.0, 260.0) - 130.0)
			var speed: float = 1900.0 + fmod(fi * 431.0, 1400.0)
			var x_head: float = fmod(_t * speed + fi * 197.0, w + 520.0) - 260.0
			var seg_len: float = 160.0 + fmod(fi * 89.0, 280.0)
			var p1: Vector2 = Vector2(x_head, cy + y_off - x_head * 0.075)
			var p2: Vector2 = Vector2(x_head - seg_len, cy + y_off - (x_head - seg_len) * 0.075)
			var is_bright: bool = (i % 3 == 0)
			var col: Color = secondary_color if is_bright else accent_color
			col.a = 0.52 if is_bright else 0.28
			draw_line(p1, p2, col, 3.2 if is_bright else 1.6, true)

		# Radial burst lines behind the portrait area (left-center)
		var origin: Vector2 = Vector2(w * 0.34, cy)
		for k: int in range(18):
			var ang: float = (float(k) / 18.0) * TAU + _t * 1.4
			var r_in: float = 68.0 + sin(_t * 14.0 + float(k)) * 12.0
			var r_out: float = 290.0 + fmod(float(k) * 53.0, 140.0)
			var c_ray: Color = secondary_color if (k % 2 == 0) else accent_color
			c_ray.a = 0.26
			draw_line(origin + Vector2(cos(ang), sin(ang)) * r_in, origin + Vector2(cos(ang), sin(ang)) * r_out, c_ray, 2.0, true)

# Ultimate Cut-In & Cinematic Stage Dimming / Letterbox Overlay
var _ult_stage_dim: ColorRect
var _ult_letterbox_top: ColorRect
var _ult_letterbox_bot: ColorRect
var _ult_overlay: Control
var _ult_backdrop: ColorRect
var _ult_fx_canvas: UltCutinFxCanvas
var _ult_band: PanelContainer
var _ult_portrait: TextureRect
var _ult_tag_lbl: Label
var _ult_title_lbl: Label
var _ult_quote_lbl: Label
var _saved_dir_light: DirectionalLight3D
var _saved_dir_light_energy: float = 1.0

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
	# 待命底格：淡石色 inlay，不当成调试蓝棋盘；亮色移动范围仅在选「移动」后画在可达格
	_mat_tile_base = _make_tile_mat(Color(0.72, 0.66, 0.54, 0.06), Color(0.86, 0.78, 0.62, 0.22), 0.028, 0.0)
	_mat_tile_move = _make_tile_mat(Color(0.24, 0.70, 0.94, 0.20), Color(0.56, 0.88, 1.0, 0.72), 0.050, 2.2)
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

	_escape_label = Label3D.new()
	_escape_label.text = "撤离"
	_escape_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_escape_label.font_size = 24
	_escape_label.outline_size = 6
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
	_active_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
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
	var col: Color = Color(1.0, 0.88, 0.42, 0.98) if is_hero else Color(1.0, 0.34, 0.30, 0.98)
	_active_ring_mat.albedo_color = col
	_active_pointer.modulate = col
	_active_indicator.visible = true

	if _pillar_tween != null:
		_pillar_tween.kill()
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

	# --- 1. Top-Left Ornate Round Pill + Collapsible 'i' Tactical Hint Toggle ---
	var tl_row: HBoxContainer = HBoxContainer.new()
	tl_row.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tl_row.offset_left = 26
	tl_row.offset_top = 18
	tl_row.add_theme_constant_override("separation", 8)
	_hud_root.add_child(tl_row)

	var round_pill: PanelContainer = PanelContainer.new()
	var round_style: StyleBoxFlat = _make_panel_style(Color(0.05, 0.06, 0.11, 0.88), Color(0.92, 0.78, 0.46, 0.82))
	round_style.set_corner_radius_all(6)
	round_style.content_margin_left = 18
	round_style.content_margin_right = 18
	round_style.content_margin_top = 6
	round_style.content_margin_bottom = 6
	round_pill.add_theme_stylebox_override("panel", round_style)
	tl_row.add_child(round_pill)
	round_pill.add_child(OrnateFrameOverlay.new(7.0, 3.0))

	_round_lbl = _make_label("回合 1", 20, Color(1.0, 0.90, 0.60, 1.0))
	round_pill.add_child(_round_lbl)

	_btn_hint_toggle = Button.new()
	_btn_hint_toggle.text = "i"
	_btn_hint_toggle.tooltip_text = "展开 / 收起战术提示"
	_btn_hint_toggle.custom_minimum_size = Vector2(38, 38)
	_btn_hint_toggle.add_theme_font_size_override("font_size", 19)
	_btn_hint_toggle.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56, 1.0))
	_btn_hint_toggle.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.78, 1.0))
	if font_resource != null:
		_btn_hint_toggle.add_theme_font_override("font", font_resource)
	var hint_n: StyleBoxFlat = _make_panel_style(Color(0.05, 0.06, 0.11, 0.88), Color(0.92, 0.78, 0.46, 0.82))
	hint_n.set_corner_radius_all(19)
	hint_n.content_margin_left = 0
	hint_n.content_margin_right = 0
	hint_n.content_margin_top = 0
	hint_n.content_margin_bottom = 0
	var hint_h: StyleBoxFlat = hint_n.duplicate() as StyleBoxFlat
	hint_h.bg_color = Color(0.18, 0.14, 0.08, 0.95)
	hint_h.border_color = Color(1.0, 0.90, 0.52, 0.98)
	_btn_hint_toggle.add_theme_stylebox_override("normal", hint_n)
	_btn_hint_toggle.add_theme_stylebox_override("hover", hint_h)
	_btn_hint_toggle.add_theme_stylebox_override("pressed", hint_h)
	_btn_hint_toggle.add_theme_stylebox_override("focus", hint_h)
	_btn_hint_toggle.pressed.connect(_on_toggle_tutorial_hint)
	tl_row.add_child(_btn_hint_toggle)

	# Collapsible compact tactical tooltip strip (hidden by default so sky stays unobstructed)
	_tutorial_panel = PanelContainer.new()
	_tutorial_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_tutorial_panel.offset_left = 26
	_tutorial_panel.offset_right = 640
	_tutorial_panel.offset_top = 64
	_tutorial_panel.offset_bottom = 110
	var tut_style: StyleBoxFlat = _make_panel_style(Color(0.05, 0.06, 0.11, 0.92), Color(0.96, 0.82, 0.46, 0.84))
	tut_style.set_corner_radius_all(6)
	_tutorial_panel.add_theme_stylebox_override("panel", tut_style)
	_tutorial_panel.add_child(OrnateFrameOverlay.new(8.0, 3.0))
	_tutorial_panel.visible = false
	_hud_root.add_child(_tutorial_panel)

	_tutorial_lbl = _make_label("", 18, Color(0.98, 0.92, 0.76, 1.0))
	_tutorial_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tutorial_panel.add_child(_tutorial_lbl)

	# --- 2. Top-Center Ornate Turn Order Strip (Active Crown Pointer + Distinct Portraits + Mini-HP) ---
	var top_panel: PanelContainer = PanelContainer.new()
	top_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top_panel.offset_left = 0
	top_panel.offset_right = 0
	top_panel.offset_top = 12
	var top_style: StyleBoxFlat = _make_panel_style(Color(0.04, 0.05, 0.10, 0.84), Color(0.90, 0.76, 0.46, 0.74))
	top_style.set_corner_radius_all(7)
	top_style.content_margin_left = 14
	top_style.content_margin_right = 14
	top_style.content_margin_top = 4
	top_style.content_margin_bottom = 7
	top_panel.add_theme_stylebox_override("panel", top_style)
	_hud_root.add_child(top_panel)
	top_panel.add_child(OrnateFrameOverlay.new(9.0, 3.0))

	_turn_bar_box = HBoxContainer.new()
	_turn_bar_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_turn_bar_box.add_theme_constant_override("separation", 8)
	top_panel.add_child(_turn_bar_box)

	# --- 3. Bottom-Left Active Unit Status Card (Gilded Medallion + Breakout Portrait + Stat Pills) ---
	_left_panel = Control.new()
	_left_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_left_panel.offset_left = 26
	_left_panel.offset_right = 492
	_left_panel.offset_top = -188
	_left_panel.offset_bottom = -20
	_left_panel.pivot_offset = Vector2(0, 168)
	_left_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_left_panel)

	var card_bg: PanelContainer = PanelContainer.new()
	card_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	card_bg.offset_top = 24
	var card_style: StyleBoxFlat = _make_panel_style(Color(0.05, 0.06, 0.11, 0.90), Color(0.92, 0.78, 0.46, 0.82))
	card_style.border_width_left = 3
	card_style.set_corner_radius_all(7)
	card_style.content_margin_left = 18
	card_style.content_margin_right = 156
	card_style.content_margin_top = 12
	card_style.content_margin_bottom = 12
	card_bg.add_theme_stylebox_override("panel", card_style)
	_left_panel.add_child(card_bg)
	card_bg.add_child(OrnateFrameOverlay.new(12.0, 4.0))

	var info_box: VBoxContainer = VBoxContainer.new()
	info_box.alignment = BoxContainer.ALIGNMENT_CENTER
	info_box.add_theme_constant_override("separation", 7)
	card_bg.add_child(info_box)

	var name_row: HBoxContainer = HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	_unit_name_lbl = _make_label("", 26, Color(1.0, 0.93, 0.64, 1.0))
	_unit_role_lbl = _make_label("", 16, Color(0.78, 0.75, 0.68, 0.92))
	_unit_role_lbl.size_flags_vertical = Control.SIZE_SHRINK_END
	name_row.add_child(_unit_name_lbl)
	name_row.add_child(_unit_role_lbl)
	info_box.add_child(name_row)

	var hp_row: HBoxContainer = HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 8)
	_unit_hp_bar = _make_progress_bar(Color(0.24, 0.88, 0.54, 1.0), 13)
	_unit_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unit_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_unit_hp_lbl = _make_label("", 17, Color(0.96, 0.96, 0.92, 1.0))
	hp_row.add_child(_make_label("HP", 14, Color(0.58, 0.96, 0.72, 1.0)))
	hp_row.add_child(_unit_hp_bar)
	hp_row.add_child(_unit_hp_lbl)
	info_box.add_child(hp_row)

	var sp_row: HBoxContainer = HBoxContainer.new()
	sp_row.add_theme_constant_override("separation", 8)
	_sp_diamonds = SpDiamondsControl.new()
	_sp_diamonds.custom_minimum_size = Vector2(102, 24)
	_sp_diamonds.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_unit_sp_lbl = _make_label("", 15, Color(0.72, 0.94, 1.0, 0.95))
	sp_row.add_child(_make_label("SP", 14, Color(0.56, 0.88, 1.0, 1.0)))
	sp_row.add_child(_sp_diamonds)
	sp_row.add_child(_unit_sp_lbl)
	info_box.add_child(sp_row)

	var stat_row: HBoxContainer = HBoxContainer.new()
	stat_row.add_theme_constant_override("separation", 6)
	var p_move: Dictionary = _make_stat_pill("移动 4")
	var p_range: Dictionary = _make_stat_pill("射程 1")
	var p_atk: Dictionary = _make_stat_pill("攻 20")
	_stat_move_lbl = p_move["label"] as Label
	_stat_range_lbl = p_range["label"] as Label
	_stat_atk_lbl = p_atk["label"] as Label
	stat_row.add_child(p_move["panel"] as PanelContainer)
	stat_row.add_child(p_range["panel"] as PanelContainer)
	stat_row.add_child(p_atk["panel"] as PanelContainer)
	info_box.add_child(stat_row)

	# Gilded astrolabe medallion backdrop behind breakout portrait
	var medallion: PortraitMedallionBackdrop = PortraitMedallionBackdrop.new()
	medallion.anchor_left = 1.0
	medallion.anchor_right = 1.0
	medallion.anchor_top = 0.0
	medallion.anchor_bottom = 1.0
	medallion.offset_left = -152
	medallion.offset_right = -8
	medallion.offset_top = 18
	medallion.offset_bottom = -8
	_left_panel.add_child(medallion)

	# Breakout hero portrait overlapping top-right edge of the status card
	_unit_portrait = TextureRect.new()
	_unit_portrait.anchor_left = 1.0
	_unit_portrait.anchor_right = 1.0
	_unit_portrait.anchor_top = 0.0
	_unit_portrait.anchor_bottom = 1.0
	_unit_portrait.offset_left = -158
	_unit_portrait.offset_right = -4
	_unit_portrait.offset_top = -14
	_unit_portrait.offset_bottom = -4
	_unit_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_unit_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_unit_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left_panel.add_child(_unit_portrait)

	# --- 4. Bottom-Center Symmetrical Combat Forecast VS Bar ---
	_forecast_panel = Control.new()
	_forecast_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_forecast_panel.offset_left = -255
	_forecast_panel.offset_right = 255
	_forecast_panel.offset_top = -134
	_forecast_panel.offset_bottom = -20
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

	_forecast_title_lbl = _make_label("", 19, Color(1.0, 0.90, 0.64, 1.0))
	_forecast_hp_lbl = _make_label("", 16, Color(0.96, 0.92, 0.88, 0.96))
	_forecast_hp_bar = _make_progress_bar(Color(0.92, 0.28, 0.28, 1.0), 8)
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

	_forecast_dmg_lbl = _make_label("", 19, Color(1.0, 0.84, 0.42, 1.0))
	_forecast_dmg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_forecast_sub_lbl = _make_label("", 15, Color(0.76, 0.84, 0.94, 0.90))
	_forecast_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fr_vbox.add_child(_forecast_dmg_lbl)
	fr_vbox.add_child(_forecast_sub_lbl)

	# --- 5. Bottom-Right Cross-Platform Action Dock (Ornate Plinth + 4 Hotkey Cards + Animated Ult Orb) ---
	var cmd_hbox: HBoxContainer = HBoxContainer.new()
	cmd_hbox.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cmd_hbox.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	cmd_hbox.offset_right = -24
	cmd_hbox.offset_left = -560
	cmd_hbox.offset_top = -156
	cmd_hbox.offset_bottom = -18
	cmd_hbox.alignment = BoxContainer.ALIGNMENT_END
	cmd_hbox.add_theme_constant_override("separation", 12)
	_hud_root.add_child(cmd_hbox)

	var cmd_dock: PanelContainer = PanelContainer.new()
	cmd_dock.size_flags_vertical = Control.SIZE_SHRINK_END
	var dock_st: StyleBoxFlat = _make_panel_style(Color(0.04, 0.05, 0.10, 0.84), Color(0.90, 0.76, 0.46, 0.72))
	dock_st.set_corner_radius_all(8)
	dock_st.content_margin_left = 10
	dock_st.content_margin_right = 10
	dock_st.content_margin_top = 9
	dock_st.content_margin_bottom = 9
	cmd_dock.add_theme_stylebox_override("panel", dock_st)
	cmd_hbox.add_child(cmd_dock)
	cmd_dock.add_child(OrnateFrameOverlay.new(9.0, 3.0))

	var dock_row: HBoxContainer = HBoxContainer.new()
	dock_row.add_theme_constant_override("separation", 8)
	cmd_dock.add_child(dock_row)

	var move_pack: Dictionary = _make_square_action_btn("移动", _icons.get("move", null) as Texture2D, "", "1")
	_btn_move = move_pack["btn"] as Button
	var atk_pack: Dictionary = _make_square_action_btn("普攻", _icons.get("attack", null) as Texture2D, "", "2")
	_btn_attack = atk_pack["btn"] as Button
	var sk_pack: Dictionary = _make_square_action_btn("技能", _icons.get("ash_skill", null) as Texture2D, "2◆", "3")
	_btn_skill = sk_pack["btn"] as Button
	_skill_icon_rect = sk_pack["icon"] as TextureRect
	_skill_name_lbl = sk_pack["label"] as Label
	var wait_pack: Dictionary = _make_square_action_btn("待机", _icons.get("wait", null) as Texture2D, "", "4")
	_btn_wait = wait_pack["btn"] as Button

	var ult_pack: Dictionary = _make_ult_circle_btn("终极奥义", _icons.get("ash_ult", null) as Texture2D, "R")
	_btn_ult = ult_pack["btn"] as Button
	_ult_icon_rect = ult_pack["icon"] as TextureRect
	_ult_name_lbl = ult_pack["label"] as Label
	_ult_halo = ult_pack["halo"] as UltOrbHalo

	_btn_move.pressed.connect(_on_cmd_move)
	_btn_attack.pressed.connect(_on_cmd_attack)
	_btn_skill.pressed.connect(_on_cmd_skill)
	_btn_ult.pressed.connect(_on_cmd_ultimate)
	_btn_wait.pressed.connect(_on_cmd_wait)

	dock_row.add_child(_btn_move)
	dock_row.add_child(_btn_attack)
	dock_row.add_child(_btn_skill)
	dock_row.add_child(_btn_wait)
	cmd_hbox.add_child(ult_pack["holder"] as Control)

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

	# --- 6.5. Dramatic Ultimate Stage Dimming & Cinema Letterbox Bars ---
	_ult_stage_dim = ColorRect.new()
	_ult_stage_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ult_stage_dim.color = Color(0.02, 0.02, 0.06, 0.0)
	_ult_stage_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_ult_stage_dim)

	_ult_letterbox_top = ColorRect.new()
	_ult_letterbox_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_ult_letterbox_top.offset_top = -72
	_ult_letterbox_top.offset_bottom = 0
	_ult_letterbox_top.color = Color(0.01, 0.01, 0.02, 0.96)
	_ult_letterbox_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_ult_letterbox_top)

	_ult_letterbox_bot = ColorRect.new()
	_ult_letterbox_bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_ult_letterbox_bot.offset_top = 0
	_ult_letterbox_bot.offset_bottom = 72
	_ult_letterbox_bot.color = Color(0.01, 0.01, 0.02, 0.96)
	_ult_letterbox_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_ult_letterbox_bot)

	# --- 7. Full-Screen Ultimate Cut-In Overlay (with Speed-Lines & Radial Burst) ---
	_ult_overlay = Control.new()
	_ult_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ult_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_ult_overlay.visible = false
	_ui_layer.add_child(_ult_overlay)

	_ult_backdrop = ColorRect.new()
	_ult_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ult_backdrop.color = Color(0.02, 0.02, 0.05, 0.65)
	_ult_overlay.add_child(_ult_backdrop)

	_ult_band = PanelContainer.new()
	_ult_band.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	_ult_band.anchor_top = 0.5
	_ult_band.anchor_bottom = 0.5
	_ult_band.offset_top = -126
	_ult_band.offset_bottom = 126
	_ult_band.rotation_degrees = -4.5
	var band_style: StyleBoxFlat = StyleBoxFlat.new()
	band_style.bg_color = Color(0.07, 0.06, 0.14, 0.92)
	band_style.border_color = Color(1.0, 0.84, 0.42, 0.98)
	band_style.border_width_top = 3
	band_style.border_width_bottom = 3
	band_style.content_margin_left = 72
	band_style.content_margin_right = 72
	band_style.content_margin_top = 12
	band_style.content_margin_bottom = 12
	_ult_band.add_theme_stylebox_override("panel", band_style)
	_ult_overlay.add_child(_ult_band)

	_ult_fx_canvas = UltCutinFxCanvas.new()
	_ult_fx_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ult_fx_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ult_overlay.add_child(_ult_fx_canvas)
	_ult_overlay.move_child(_ult_fx_canvas, _ult_band.get_index())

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

	_ult_tag_lbl = _make_label("★  终 极 奥 义  ★", 20, Color(0.76, 0.88, 1.0, 0.95))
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

func _make_stat_pill(initial_txt: String) -> Dictionary:
	var p: PanelContainer = PanelContainer.new()
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.09, 0.10, 0.16, 0.90)
	st.border_color = Color(0.84, 0.72, 0.44, 0.48)
	st.set_border_width_all(1)
	st.set_corner_radius_all(4)
	st.content_margin_left = 8
	st.content_margin_right = 8
	st.content_margin_top = 2
	st.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", st)
	var l: Label = _make_label(initial_txt, 14, Color(0.92, 0.88, 0.78, 0.96))
	p.add_child(l)
	return {"panel": p, "label": l}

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

func _make_square_action_btn(title: String, icon_tex: Texture2D, sp_cost: String, hotkey: String = "") -> Dictionary:
	var b: Button = Button.new()
	b.text = ""
	b.custom_minimum_size = Vector2(86, 94)
	b.size_flags_vertical = Control.SIZE_SHRINK_END

	var st_n: StyleBoxFlat = _make_panel_style(Color(0.07, 0.08, 0.14, 0.92), Color(0.86, 0.74, 0.46, 0.76))
	st_n.set_corner_radius_all(7)
	st_n.shadow_size = 4
	st_n.content_margin_left = 4
	st_n.content_margin_right = 4
	st_n.content_margin_top = 4
	st_n.content_margin_bottom = 4
	var st_h: StyleBoxFlat = st_n.duplicate() as StyleBoxFlat
	st_h.bg_color = Color(0.18, 0.15, 0.10, 0.96)
	st_h.border_color = Color(1.0, 0.90, 0.50, 0.98)
	st_h.set_border_width_all(2)
	st_h.shadow_color = Color(1.0, 0.82, 0.34, 0.36)
	st_h.shadow_size = 7
	var st_d: StyleBoxFlat = st_n.duplicate() as StyleBoxFlat
	st_d.bg_color = Color(0.05, 0.05, 0.08, 0.62)
	st_d.border_color = Color(0.38, 0.36, 0.34, 0.40)
	st_d.shadow_size = 0

	b.add_theme_stylebox_override("normal", st_n)
	b.add_theme_stylebox_override("hover", st_h)
	b.add_theme_stylebox_override("pressed", st_h)
	b.add_theme_stylebox_override("focus", st_h)
	b.add_theme_stylebox_override("disabled", st_d)
	b.set_meta("st_normal", st_n)
	b.set_meta("st_active", st_h)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 4
	vb.offset_right = -4
	vb.offset_top = 10
	vb.offset_bottom = -5
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 5)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(vb)

	var ico: TextureRect = TextureRect.new()
	ico.custom_minimum_size = Vector2(44, 44)
	ico.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture = icon_tex
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(ico)

	var lbl: Label = _make_label(title, 15, Color(0.96, 0.93, 0.86, 1.0))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(lbl)

	if hotkey != "":
		var hk_bg: PanelContainer = PanelContainer.new()
		hk_bg.set_anchors_preset(Control.PRESET_TOP_LEFT)
		hk_bg.offset_left = 5
		hk_bg.offset_top = 4
		hk_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var hk_st: StyleBoxFlat = StyleBoxFlat.new()
		hk_st.bg_color = Color(0.04, 0.05, 0.09, 0.86)
		hk_st.border_color = Color(0.86, 0.74, 0.46, 0.62)
		hk_st.set_border_width_all(1)
		hk_st.set_corner_radius_all(3)
		hk_st.content_margin_left = 4
		hk_st.content_margin_right = 4
		hk_st.content_margin_top = 0
		hk_st.content_margin_bottom = 0
		hk_bg.add_theme_stylebox_override("panel", hk_st)
		var hk_lbl: Label = _make_label(hotkey, 11, Color(0.92, 0.84, 0.62, 0.92))
		hk_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hk_bg.add_child(hk_lbl)
		b.add_child(hk_bg)

	if sp_cost != "":
		var sp_badge: Label = _make_label(sp_cost, 13, Color(0.46, 0.92, 1.0, 1.0))
		sp_badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		sp_badge.offset_left = -36
		sp_badge.offset_right = -5
		sp_badge.offset_top = 3
		sp_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sp_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(sp_badge)

	return {"btn": b, "icon": ico, "label": lbl}

func _make_ult_circle_btn(title: String, icon_tex: Texture2D, hotkey: String = "R") -> Dictionary:
	var holder: VBoxContainer = VBoxContainer.new()
	holder.alignment = BoxContainer.ALIGNMENT_END
	holder.add_theme_constant_override("separation", 2)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var orb_wrap: Control = Control.new()
	orb_wrap.custom_minimum_size = Vector2(118, 118)
	orb_wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	orb_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(orb_wrap)

	var halo: UltOrbHalo = UltOrbHalo.new()
	halo.set_anchors_preset(Control.PRESET_FULL_RECT)
	orb_wrap.add_child(halo)

	var b: Button = Button.new()
	b.text = ""
	b.set_anchors_preset(Control.PRESET_CENTER)
	b.offset_left = -49
	b.offset_right = 49
	b.offset_top = -49
	b.offset_bottom = 49

	var st_n: StyleBoxFlat = _make_panel_style(Color(0.16, 0.11, 0.05, 0.95), Color(1.0, 0.86, 0.42, 0.98))
	st_n.set_border_width_all(2)
	st_n.set_corner_radius_all(49)
	st_n.shadow_color = Color(1.0, 0.78, 0.28, 0.44)
	st_n.shadow_size = 10
	var st_h: StyleBoxFlat = st_n.duplicate() as StyleBoxFlat
	st_h.bg_color = Color(0.28, 0.20, 0.08, 0.98)
	st_h.border_color = Color(1.0, 0.96, 0.68, 1.0)
	st_h.set_border_width_all(3)
	st_h.shadow_size = 14
	var st_d: StyleBoxFlat = st_n.duplicate() as StyleBoxFlat
	st_d.bg_color = Color(0.06, 0.06, 0.09, 0.68)
	st_d.border_color = Color(0.42, 0.38, 0.32, 0.45)
	st_d.shadow_size = 0

	b.add_theme_stylebox_override("normal", st_n)
	b.add_theme_stylebox_override("hover", st_h)
	b.add_theme_stylebox_override("pressed", st_h)
	b.add_theme_stylebox_override("focus", st_h)
	b.add_theme_stylebox_override("disabled", st_d)
	b.set_meta("st_normal", st_n)
	b.set_meta("st_active", st_h)
	orb_wrap.add_child(b)

	var ico: TextureRect = TextureRect.new()
	ico.set_anchors_preset(Control.PRESET_CENTER)
	ico.offset_left = -28
	ico.offset_right = 28
	ico.offset_top = -32
	ico.offset_bottom = 24
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture = icon_tex
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ico)

	var sp_tag: Label = _make_label("3◆", 13, Color(1.0, 0.92, 0.52, 1.0))
	sp_tag.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	sp_tag.offset_left = -24
	sp_tag.offset_right = 24
	sp_tag.offset_top = -23
	sp_tag.offset_bottom = -4
	sp_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sp_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(sp_tag)

	if hotkey != "":
		var hk_bg: PanelContainer = PanelContainer.new()
		hk_bg.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		hk_bg.offset_left = -26
		hk_bg.offset_right = -4
		hk_bg.offset_top = 4
		hk_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var hk_st: StyleBoxFlat = StyleBoxFlat.new()
		hk_st.bg_color = Color(0.08, 0.06, 0.04, 0.92)
		hk_st.border_color = Color(1.0, 0.86, 0.44, 0.85)
		hk_st.set_border_width_all(1)
		hk_st.set_corner_radius_all(4)
		hk_st.content_margin_left = 4
		hk_st.content_margin_right = 4
		hk_st.content_margin_top = 0
		hk_st.content_margin_bottom = 0
		hk_bg.add_theme_stylebox_override("panel", hk_st)
		var hk_lbl: Label = _make_label(hotkey, 11, Color(1.0, 0.92, 0.58, 1.0))
		hk_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hk_bg.add_child(hk_lbl)
		orb_wrap.add_child(hk_bg)

	var ribbon: PanelContainer = PanelContainer.new()
	ribbon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rib_st: StyleBoxFlat = StyleBoxFlat.new()
	rib_st.bg_color = Color(0.06, 0.05, 0.10, 0.88)
	rib_st.border_color = Color(0.96, 0.82, 0.44, 0.72)
	rib_st.set_border_width_all(1)
	rib_st.set_corner_radius_all(8)
	rib_st.content_margin_left = 10
	rib_st.content_margin_right = 10
	rib_st.content_margin_top = 2
	rib_st.content_margin_bottom = 2
	ribbon.add_theme_stylebox_override("panel", rib_st)
	holder.add_child(ribbon)

	var lbl: Label = _make_label(title, 14, Color(1.0, 0.92, 0.58, 1.0))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.add_child(lbl)

	return {"holder": holder, "btn": b, "icon": ico, "label": lbl, "halo": halo}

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
	_resonance_marker = _make_resonance_marker()
	_resonance_marker.position = Vector3(-4.0, 0.0, 0.0)
	_resonance_marker.visible = _guard_event_done and not _resonance_event_done
	add_child(_resonance_marker)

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

func _make_resonance_marker() -> Node3D:
	var root := Node3D.new()
	var col := Color(0.56, 0.88, 1.0)
	_add_story_stardust(root, col, 14, Vector3(0.0, 0.25, 0.0))

	# Soft floor glow shimmer disc + vertical top-fading additive light beacon
	var disc: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(0.88, 0.88)
	var dmat: StandardMaterial3D = StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.albedo_texture = _get_spark_tex()
	dmat.albedo_color = Color(col.r, col.g, col.b, 0.16)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.material = dmat
	disc.mesh = pm
	disc.position = Vector3(0.0, 0.03, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)

	var col_mi: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.16
	cm.bottom_radius = 0.26
	cm.height = 1.70
	cm.radial_segments = 16
	cm.cap_top = false
	cm.cap_bottom = false
	var bmat: StandardMaterial3D = StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bmat.albedo_texture = _get_beam_fade_tex()
	bmat.albedo_color = Color(col.r, col.g, col.b, 0.18)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cm.material = bmat
	col_mi.mesh = cm
	col_mi.position = Vector3(0.0, 0.95, 0.0)
	col_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(col_mi)

	var glight: OmniLight3D = OmniLight3D.new()
	glight.position = Vector3(0.0, 0.55, 0.0)
	glight.light_color = col
	glight.light_energy = 0.55
	glight.omni_range = 2.4
	root.add_child(glight)

	# 48x48 pixel diamond emblem badge above interaction point
	var emb: Node3D = _build_emblem_badge("side_avail", "✦", col, 36, 0.0120)
	var emb_y := 1.42
	emb.position = Vector3(0.0, emb_y, 0.0)
	root.add_child(emb)
	_story_emblems.append({"node": emb, "base_y": emb_y, "beam_mat": bmat, "col": col, "phase": randf() * 6.0})

	# 弱化调试感浮字：缩小字号与不透明度，触发逻辑不变
	var lbl: Label3D = Label3D.new()
	lbl.text = "星灯共鸣"
	lbl.font_size = 18
	lbl.outline_size = 6
	lbl.outline_modulate = Color(0.05, 0.04, 0.08, 0.85)
	lbl.modulate = Color(col.r, col.g, col.b, 0.72)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, emb_y - 0.42, 0.0)
	root.add_child(lbl)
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
		if DisplayServer.is_touchscreen_available():
			_guard_prompt.text = "查看伤兵"
		elif not Input.get_connected_joypads().is_empty():
			_guard_prompt.text = "Ⓐ  查看伤兵"
		else:
			_guard_prompt.text = "[F]  查看伤兵"
		_guard_prompt.visible = true
	else:
		_guard_prompt.text = "咳……"
		_guard_prompt.visible = _guard_cough_clock > 10.5

func _inspect_guard() -> void:
	_guard_event_done = true
	_guard_prompt.visible = false
	await _trigger_bridge_story_beat("res://data/story/prologue_guard.json", "prologue_guard_examined")
	_resonance_marker.visible = not _resonance_event_done

func _trigger_bridge_story_beat(json_path: String, flag: String) -> void:
	_story_event_busy = true
	_hero_ash.input_enabled = false
	if _story_mgr != null:
		_story_mgr.start_story(json_path)
		await _story_mgr.sequence_finished
	GameState.flags[flag] = true
	if state == BattleState.INACTIVE:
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
			if _battle_completed:
				if hx < -10.2:
					_transition_to_red_iron_town()
			elif not _guard_event_done:
				_update_guard_discovery(delta)
			elif not _resonance_event_done and hx < -3.8:
				_resonance_event_done = true
				_resonance_marker.visible = false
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
			_active_indicator.global_position = active_node.global_position
			_active_ring.rotation.y = _indicator_time * 1.15
			var pulse: float = 1.0 + sin(_indicator_time * 4.2) * 0.045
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

	if state == BattleState.PLAYER_COMMAND or state == BattleState.PLAYER_MOVE or state == BattleState.PLAYER_TARGET:
		_update_mouse_hover(get_viewport().get_mouse_position())

func _unhandled_input(event: InputEvent) -> void:
	var party_menu: Node = get_node_or_null("/root/PartyMenuOverlay")
	if party_menu != null and bool(party_menu.get("_is_open")):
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
				if _hero_ash != null and _hero_ash.input_enabled and (ke.physical_keycode == KEY_F6 or (ke.shift_pressed and ke.physical_keycode == KEY_B)):
					start_bridge_ambush()
		return

	if state == BattleState.PLAYER_COMMAND or state == BattleState.PLAYER_MOVE or state == BattleState.PLAYER_TARGET:
		if event is InputEventKey:
			var bke: InputEventKey = event as InputEventKey
			if bke.pressed and not bke.echo:
				if bke.physical_keycode == KEY_1 and not _btn_move.disabled:
					_on_cmd_move()
					return
				elif bke.physical_keycode == KEY_2 and not _btn_attack.disabled:
					_on_cmd_attack()
					return
				elif bke.physical_keycode == KEY_3 and not _btn_skill.disabled:
					_on_cmd_skill()
					return
				elif bke.physical_keycode == KEY_4 and not _btn_wait.disabled:
					_on_cmd_wait()
					return
				elif bke.physical_keycode == KEY_R and not _btn_ult.disabled:
					_on_cmd_ultimate()
					return
				elif bke.physical_keycode == KEY_ESCAPE and state != BattleState.PLAYER_COMMAND:
					state = BattleState.PLAYER_COMMAND
					_clear_tile_highlights()
					_update_cmd_highlight("")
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
				_update_cmd_highlight("")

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

	_deploy_bridge_units()

	if _story_mgr != null and FileAccess.file_exists("res://data/story/prologue_ambush.json"):
		_story_mgr.start_story("res://data/story/prologue_ambush.json")
		await _story_mgr.sequence_finished

	_hud_root.visible = true
	_tutorial_panel.visible = false
	_sfx.play_ui_confirm()
	_show_banner("击退一名暗铁重卫，护送米娅从西侧缺口撤离", 1.35)
	await get_tree().create_timer(1.4).timeout
	_start_next_turn()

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

	_grid_root.visible = true
	_turn_idx = 0
	_round_num = 1
	_tutorial_step = 1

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
	var hp_bar: Node3D = _attach_hp_bar(node, team == "player", hp_tier)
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
	_turn_idx += 1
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
		# 先停在指令选择：底格保持淡石色；点「移动」后才亮可达格（避免玩家半场常驻亮蓝）
		state = BattleState.PLAYER_COMMAND
		_reachable_cells.clear()
		_set_commands_enabled(true)
		_btn_move.grab_focus()
	else:
		state = BattleState.ENEMY_TURN
		_set_commands_enabled(false)
		_run_enemy_ai()

func _update_tutorial_hint() -> void:
	var uid: String = str(_active_unit.get("id", ""))
	if str(_active_unit.get("team", "")) == "enemy":
		_tutorial_lbl.text = "◆ 敌军行动回合 · 镜头已自动跟随（Q/E 或右键拖拽旋转视角）"
		return
	if uid == "ash" and _tutorial_step == 1:
		_tutorial_lbl.text = "◆ 首战教学 1/4：点击【移动】靠近西侧伏兵，或释放【星陨断空斩】奥义"
	elif uid == "ash" and _tutorial_step == 2:
		_tutorial_lbl.text = "◆ 首战教学 2/4：左键点击蓝色高亮格移动到敌军身旁（右键可取消）"
	elif uid == "ash" and _tutorial_step == 3:
		_tutorial_lbl.text = "◆ 首战教学 3/4：点击【碎星斩】或右下圆形【星陨断空斩 (3◆)】释放必杀技"
	elif uid == "lyra":
		_tutorial_lbl.text = "◆ 首战教学 4/4：莱拉可释放【苍雷术】或全屏奥义【天穹极雷葬 (3◆)】"
	elif uid == "mia":
		_tutorial_lbl.text = "◆ 护送目标：移动到西侧标有「撤离」的绿格" if _breach_open else "◆ 向西侧石栏靠近。米娅的奥义可为全队恢复生命"
	else:
		_tutorial_lbl.text = "◆ 战术提示：3◆ SP 可释放专属奥义 · 悬停单位查看 VS 战果预测"

func _refresh_turn_bar() -> void:
	var objective := "护送米娅至撤离格" if _breach_open else "击退一名重卫"
	_round_lbl.text = "回合 %d · %s" % [_round_num, objective]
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
		var uid_i: String = str(u["id"])
		var is_boss: bool = (uid_i == "kain")
		var sz: int = 60 if is_cur else 48

		var col_wrap: VBoxContainer = VBoxContainer.new()
		col_wrap.alignment = BoxContainer.ALIGNMENT_END
		col_wrap.add_theme_constant_override("separation", 1)

		var crown_lbl: Label = _make_label("▼" if is_cur else ("★" if is_boss else " "), 11, Color(1.0, 0.90, 0.44, 1.0) if is_cur else Color(1.0, 0.42, 0.34, 0.92))
		crown_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		crown_lbl.custom_minimum_size = Vector2(sz, 13)
		col_wrap.add_child(crown_lbl)

		var slot: PanelContainer = PanelContainer.new()
		slot.custom_minimum_size = Vector2(sz, sz)
		slot.size_flags_vertical = Control.SIZE_SHRINK_END
		slot.tooltip_text = str(u["name"]) + " · " + str(u["role"]) + " (HP " + str(u["hp"]) + "/" + str(u["max_hp"]) + ")"
		var border_col: Color = Color(1.0, 0.90, 0.46, 1.0) if is_cur else (Color(0.96, 0.36, 0.28, 0.88) if is_boss else (Color(0.42, 0.80, 0.96, 0.56) if is_hero else Color(0.62, 0.46, 0.44, 0.52)))
		var bg_col: Color = Color(0.24, 0.18, 0.08, 0.95) if is_cur else (Color(0.18, 0.06, 0.08, 0.92) if is_boss else Color(0.07, 0.08, 0.14, 0.92))
		var style: StyleBoxFlat = _make_panel_style(bg_col, border_col)
		style.set_border_width_all(2 if (is_cur or is_boss) else 1)
		style.set_corner_radius_all(5)
		style.shadow_size = 7 if is_cur else 2
		if is_cur:
			style.shadow_color = Color(1.0, 0.82, 0.34, 0.48)
		style.content_margin_left = 2
		style.content_margin_right = 2
		style.content_margin_top = 2
		style.content_margin_bottom = 2
		slot.add_theme_stylebox_override("panel", style)

		var inner: Control = Control.new()
		inner.custom_minimum_size = Vector2(sz - 4, sz - 4)
		slot.add_child(inner)

		var icon: TextureRect = TextureRect.new()
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon.offset_bottom = -4
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var stem_i: String = str(u.get("sprite_stem", ""))
		var pkey: String = uid_i if _portraits.has(uid_i) else (stem_i if _portraits.has(stem_i) else "enemy")
		icon.texture = _portraits.get(pkey, null) as Texture2D
		inner.add_child(icon)

		# Live mini-HP track + fill at the bottom of each portrait slot
		var hp_track: ColorRect = ColorRect.new()
		hp_track.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		hp_track.offset_top = -4
		hp_track.color = Color(0.05, 0.05, 0.09, 0.92)
		inner.add_child(hp_track)

		var hp_ratio: float = clampf(float(u["hp"]) / float(maxi(int(u["max_hp"]), 1)), 0.0, 1.0)
		var hp_fill: ColorRect = ColorRect.new()
		hp_fill.anchor_left = 0.0
		hp_fill.anchor_right = hp_ratio
		hp_fill.anchor_top = 1.0
		hp_fill.anchor_bottom = 1.0
		hp_fill.offset_top = -4
		hp_fill.offset_bottom = 0
		hp_fill.color = Color(0.28, 0.90, 0.56, 1.0) if is_hero else (Color(1.0, 0.56, 0.24, 1.0) if is_boss else Color(0.95, 0.30, 0.28, 1.0))
		inner.add_child(hp_fill)

		col_wrap.add_child(slot)
		_turn_bar_box.add_child(col_wrap)

func _strip_skill_tag(raw_name: String) -> String:
	var cleaned: String = raw_name.replace("★", "").strip_edges()
	var p_idx: int = cleaned.find("(")
	if p_idx > 0:
		cleaned = cleaned.substr(0, p_idx).strip_edges()
	return cleaned

func _refresh_unit_card() -> void:
	var uid: String = str(_active_unit["id"])
	_unit_name_lbl.text = str(_active_unit["name"])
	_unit_role_lbl.text = "· " + str(_active_unit["role"])

	_unit_hp_bar.max_value = int(_active_unit["max_hp"])
	_unit_hp_bar.value = int(_active_unit["hp"])
	_unit_hp_lbl.text = str(_active_unit["hp"]) + "/" + str(_active_unit["max_hp"])

	var sp_val: int = int(_active_unit["sp"])
	var sp_max: int = int(_active_unit["max_sp"])
	_sp_diamonds.set_sp(sp_val, sp_max)
	_unit_sp_lbl.text = str(sp_val) + "/" + str(sp_max)

	_stat_move_lbl.text = "移动 " + str(_active_unit["move"])
	_stat_range_lbl.text = "射程 " + str(_active_unit["atk_range"])
	_stat_atk_lbl.text = "攻 " + str(_active_unit["atk_dmg"])
	var stem_c: String = str(_active_unit.get("sprite_stem", ""))
	var pkey_c: String = uid if _portraits.has(uid) else (stem_c if _portraits.has(stem_c) else "enemy")
	_unit_portrait.texture = _portraits.get(pkey_c, null) as Texture2D

	var sk_short: String = _strip_skill_tag(str(_active_unit["skill_name"]))
	_skill_name_lbl.text = sk_short if sk_short != "" else "技能"
	var sk_key: String = uid + "_skill"
	if _icons.has(sk_key):
		_skill_icon_rect.texture = _icons[sk_key] as Texture2D

	var ult_short: String = _strip_skill_tag(str(_active_unit.get("ult_name", "")))
	_ult_name_lbl.text = ult_short if ult_short != "" else "终极奥义"
	var ult_key: String = uid + "_ult"
	if _icons.has(ult_key):
		_ult_icon_rect.texture = _icons[ult_key] as Texture2D

func _update_cmd_highlight(active_mode: String) -> void:
	var mapping: Dictionary = {
		"move": _btn_move,
		"attack": _btn_attack,
		"skill": _btn_skill,
		"ultimate": _btn_ult,
	}
	for k: String in mapping.keys():
		var btn: Button = mapping[k] as Button
		if btn == null:
			continue
		var st_key: String = "st_active" if (k == active_mode) else "st_normal"
		if btn.has_meta(st_key):
			btn.add_theme_stylebox_override("normal", btn.get_meta(st_key) as StyleBoxFlat)

func _set_commands_enabled(enabled: bool) -> void:
	var sp_val: int = int(_active_unit.get("sp", 0))
	var is_hero: bool = (str(_active_unit.get("team", "")) == "player")
	_btn_move.disabled = (not enabled) or _has_moved
	_btn_attack.disabled = not enabled
	_btn_skill.disabled = (not enabled) or sp_val < 2
	_btn_ult.disabled = (not enabled) or (not is_hero) or sp_val < 3
	_btn_wait.disabled = not enabled
	if _ult_halo != null:
		_ult_halo.set_ready(not _btn_ult.disabled)
	if not enabled:
		_update_cmd_highlight("")
	for b: Button in [_btn_move, _btn_attack, _btn_skill, _btn_ult, _btn_wait]:
		b.modulate = Color(0.56, 0.56, 0.60, 0.68) if b.disabled else Color.WHITE

func _on_cmd_move() -> void:
	if state != BattleState.PLAYER_COMMAND and state != BattleState.PLAYER_TARGET:
		return
	if _has_moved:
		return
	_sfx.play_ui_move()
	state = BattleState.PLAYER_MOVE
	_update_cmd_highlight("move")
	if _tutorial_step == 1:
		_tutorial_step = 2
		_update_tutorial_hint()
	var can_escape: bool = _breach_open and _active_unit["id"] == "mia"
	_reachable_cells = _compute_reachable(_active_unit["cell"], int(_active_unit["move"]), can_escape)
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
	_update_cmd_highlight("")
	_start_next_turn()

func _enter_target_mode(mode_name: String, rng: int, is_heal: bool) -> void:
	state = BattleState.PLAYER_TARGET
	_active_skill_mode = mode_name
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

func _get_unit_at(cell: Vector2i) -> Dictionary:
	for u: Dictionary in _units:
		if bool(u["alive"]) and u["cell"] == cell:
			return u
	return {}

func _set_tile_mat(c: Vector2i, mat: Material) -> void:
	if _is_in_bounds(c):
		var mi: MeshInstance3D = _tile_meshes[c.x][c.y] as MeshInstance3D
		mi.material_override = _mat_tile_heal if c == ESCAPE_CELL and _breach_open else mat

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

	if state == BattleState.PLAYER_TARGET and cell in _targetable_cells:
		if _active_skill_mode == "ultimate" and is_enemy:
			var remain_u: int = maxi(0, cur_hp - 42)
			_forecast_hp_lbl.text = "HP " + str(cur_hp) + " → " + str(remain_u)
			_forecast_dmg_lbl.text = "奥义伤害 42"
			_forecast_dmg_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.40, 1.0))
			_forecast_sub_lbl.text = "命中 100%"
			_forecast_badge_lbl.text = "★ 必杀!" if remain_u == 0 else "周围溅射 28"
			_forecast_badge_panel.visible = true
			return
		var use_sk: bool = (_active_skill_mode == "skill")
		var is_heal: bool = use_sk and bool(_active_unit["is_heal"])
		var pow_val: int = int(_active_unit["skill_pow"]) if use_sk else int(_active_unit["atk_dmg"])
		if is_heal and not is_enemy:
			var healed_hp: int = mini(max_hp, cur_hp + pow_val)
			_forecast_hp_lbl.text = "HP " + str(cur_hp) + " → " + str(healed_hp)
			_forecast_dmg_lbl.text = "预计恢复 +" + str(pow_val)
			_forecast_dmg_lbl.add_theme_color_override("font_color", Color(0.42, 1.0, 0.64, 1.0))
			_forecast_sub_lbl.text = "命中 100%"
		elif not is_heal and is_enemy:
			var remain: int = maxi(0, cur_hp - pow_val)
			_forecast_hp_lbl.text = "HP " + str(cur_hp) + " → " + str(remain)
			_forecast_dmg_lbl.text = "预计伤害 " + str(pow_val)
			_forecast_dmg_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.38, 1.0))
			_forecast_sub_lbl.text = "命中 100%"
			if remain == 0:
				_forecast_badge_lbl.text = "可击杀!"
				_forecast_badge_panel.visible = true
			elif use_sk and bool(_active_unit["knockback"]):
				_forecast_badge_lbl.text = "击退 1格"
				_forecast_badge_panel.visible = true
		else:
			_forecast_hp_lbl.text = "HP " + str(cur_hp) + "/" + str(max_hp)
			_forecast_dmg_lbl.text = "不可选目标"
			_forecast_dmg_lbl.add_theme_color_override("font_color", Color(0.68, 0.66, 0.64, 0.85))
			_forecast_sub_lbl.text = str(target["role"])
	else:
		_forecast_hp_lbl.text = "HP " + str(cur_hp) + "/" + str(max_hp)
		_forecast_dmg_lbl.text = "移动 " + str(target["move"]) + " · 攻 " + str(target["atk_dmg"])
		_forecast_dmg_lbl.add_theme_color_override("font_color", Color(0.88, 0.86, 0.80, 0.96))
		_forecast_sub_lbl.text = str(target["role"])

func _on_cell_clicked(cell: Vector2i) -> void:
	if state == BattleState.PLAYER_MOVE and cell in _reachable_cells:
		state = BattleState.ANIMATING
		_set_commands_enabled(false)
		_sfx.play_ui_confirm()
		_clear_tile_highlights()
		await _move_unit_smooth(_active_unit, cell)
		if _active_unit["id"] == "mia" and _breach_open and cell == ESCAPE_CELL:
			await _complete_bridge_escort()
			return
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

func _find_scene_directional_light() -> DirectionalLight3D:
	if _saved_dir_light != null and is_instance_valid(_saved_dir_light):
		return _saved_dir_light
	var root: Node = get_tree().current_scene
	if root == null:
		return null
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is DirectionalLight3D:
			_saved_dir_light = n as DirectionalLight3D
			_saved_dir_light_energy = _saved_dir_light.light_energy
			return _saved_dir_light
		for ch: Node in n.get_children():
			stack.append(ch)
	return null

func _enter_ultimate_stage(dim_tint: Color) -> void:
	# Hide HUD cleanly, slide in cinema letterbox bars, and dim stage lighting so 3D VFX pop dramatically
	var dlight: DirectionalLight3D = _find_scene_directional_light()
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(_hud_root, "modulate:a", 0.0, 0.22)
	tw.tween_property(_ult_stage_dim, "color", Color(dim_tint.r, dim_tint.g, dim_tint.b, 0.36), 0.28)
	tw.tween_property(_ult_letterbox_top, "offset_top", 0.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_ult_letterbox_top, "offset_bottom", 64.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_ult_letterbox_bot, "offset_top", -64.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_ult_letterbox_bot, "offset_bottom", 0.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if dlight != null:
		tw.tween_property(dlight, "light_energy", _saved_dir_light_energy * 0.28, 0.30)

func _exit_ultimate_stage() -> void:
	var dlight: DirectionalLight3D = _find_scene_directional_light()
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(_hud_root, "modulate:a", 1.0, 0.28)
	tw.tween_property(_ult_stage_dim, "color:a", 0.0, 0.34)
	tw.tween_property(_ult_letterbox_top, "offset_top", -72.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_ult_letterbox_top, "offset_bottom", 0.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_ult_letterbox_bot, "offset_top", 0.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_ult_letterbox_bot, "offset_bottom", 72.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if dlight != null:
		tw.tween_property(dlight, "light_energy", _saved_dir_light_energy, 0.38)

func _flash_screen(col: Color, duration: float = 0.36) -> void:
	if _boss_flash_rect == null:
		return
	_boss_flash_rect.color = col
	var ftw: Tween = create_tween()
	ftw.tween_property(_boss_flash_rect, "color:a", 0.0, duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

func _play_ultimate_cutin(caster: Dictionary) -> void:
	var uid: String = str(caster["id"])
	var cutin_emo: String = "angry" if (uid == "kain" or uid == "ash") else "determined"
	_ult_portrait.texture = _portraits.get(uid + "_" + cutin_emo, _portraits.get(uid, _portraits.get("enemy", null))) as Texture2D
	_ult_title_lbl.text = str(caster.get("ult_name", "终极奥义"))
	_ult_quote_lbl.text = "「" + str(caster.get("ult_quote", "")) + "」"

	var band_style: StyleBoxFlat = _ult_band.get_theme_stylebox("panel") as StyleBoxFlat
	var fx_primary: Color = Color(1.0, 0.80, 0.30, 1.0)
	var fx_secondary: Color = Color(1.0, 0.96, 0.78, 1.0)
	if uid == "kain":
		fx_primary = Color(1.0, 0.24, 0.30, 1.0)
		fx_secondary = Color(1.0, 0.68, 0.74, 1.0)
		_ult_tag_lbl.text = "★  王 庭 猎 星 奥 义  ★"
		_ult_tag_lbl.add_theme_color_override("font_color", Color(1.0, 0.56, 0.50, 0.98))
		_ult_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.36, 0.32, 1.0))
		_ult_band.rotation_degrees = -5.5
		if band_style != null:
			band_style.bg_color = Color(0.14, 0.03, 0.06, 0.92)
			band_style.border_color = Color(1.0, 0.34, 0.28, 0.98)
	elif uid == "lyra":
		fx_primary = Color(0.36, 0.86, 1.0, 1.0)
		fx_secondary = Color(0.86, 0.98, 1.0, 1.0)
		_ult_tag_lbl.text = "★  星 穹 雷 域 奥 义  ★"
		_ult_tag_lbl.add_theme_color_override("font_color", Color(0.60, 0.92, 1.0, 0.98))
		_ult_title_lbl.add_theme_color_override("font_color", Color(0.76, 0.95, 1.0, 1.0))
		_ult_band.rotation_degrees = -4.5
		if band_style != null:
			band_style.bg_color = Color(0.04, 0.08, 0.18, 0.92)
			band_style.border_color = Color(0.46, 0.90, 1.0, 0.98)
	elif uid == "mia":
		fx_primary = Color(0.44, 1.0, 0.72, 1.0)
		fx_secondary = Color(1.0, 0.94, 0.62, 1.0)
		_ult_tag_lbl.text = "★  星 光 圣 域 奥 义  ★"
		_ult_tag_lbl.add_theme_color_override("font_color", Color(0.68, 1.0, 0.84, 0.98))
		_ult_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.58, 1.0))
		_ult_band.rotation_degrees = -4.0
		if band_style != null:
			band_style.bg_color = Color(0.04, 0.13, 0.11, 0.92)
			band_style.border_color = Color(0.56, 1.0, 0.78, 0.98)
	else:
		_ult_tag_lbl.text = "★  碎 星 终 极 奥 义  ★"
		_ult_tag_lbl.add_theme_color_override("font_color", Color(0.76, 0.88, 1.0, 0.95))
		_ult_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.48, 1.0))
		_ult_band.rotation_degrees = -4.5
		if band_style != null:
			band_style.bg_color = Color(0.08, 0.06, 0.14, 0.92)
			band_style.border_color = Color(1.0, 0.84, 0.42, 0.98)

	if _ult_fx_canvas != null:
		_ult_fx_canvas.set_theme_colors(fx_primary, fx_secondary)

	_ult_overlay.visible = true
	await get_tree().process_frame
	_ult_band.pivot_offset = _ult_band.size * 0.5
	_ult_backdrop.color.a = 0.0
	_ult_band.modulate.a = 0.0
	_ult_band.scale = Vector2(1.12, 0.08)
	_ult_portrait.modulate.a = 0.0
	_ult_portrait.position.x = -140.0
	_ult_portrait.rotation_degrees = -7.0

	_sfx.play_ultimate_cutin()
	_flash_screen(Color(fx_secondary.r, fx_secondary.g, fx_secondary.b, 0.28), 0.22)

	var intro: Tween = create_tween().set_parallel(true)
	intro.tween_property(_ult_backdrop, "color:a", 0.56, 0.14)
	intro.tween_property(_ult_band, "modulate:a", 1.0, 0.14)
	intro.tween_property(_ult_band, "scale", Vector2(1.0, 1.0), 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	intro.tween_property(_ult_portrait, "modulate:a", 1.0, 0.18)
	intro.tween_property(_ult_portrait, "position:x", 0.0, 0.24).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	intro.tween_property(_ult_portrait, "rotation_degrees", -2.0, 0.24).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	await intro.finished

	await get_tree().create_timer(0.50).timeout

	var outro: Tween = create_tween().set_parallel(true)
	outro.tween_property(_ult_backdrop, "color:a", 0.0, 0.16)
	outro.tween_property(_ult_band, "modulate:a", 0.0, 0.16)
	outro.tween_property(_ult_band, "scale", Vector2(1.08, 0.12), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	outro.tween_property(_ult_portrait, "position:x", 72.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await outro.finished
	_ult_overlay.visible = false
	_ult_portrait.rotation_degrees = 0.0

func _execute_ultimate(caster: Dictionary, primary_target: Dictionary) -> void:
	caster["sp"] = maxi(0, int(caster["sp"]) - 3)
	_refresh_unit_card()

	var uid: String = str(caster["id"])
	var actor: Node3D = caster["node"]
	var origin: Vector3 = actor.global_position
	var animator: TacticsSpriteAnimator = caster["animator"]
	var sprite_node: Sprite3D = actor.get_node_or_null("Sprite3D") as Sprite3D

	# --- BEAT 1: Dramatic Stage Dimming + Low-Angle 3D Hero Charge Close-Up ---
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

	_enter_ultimate_stage(stage_tint)
	_sfx.play_ult_charge()
	if _camera_rig != null:
		_camera_rig.focus_cinematic_action(origin + Vector3.UP * 0.95, 22.0 if uid != "lyra" else -20.0, 15.0, 0.42, 32.0, 3.2)
	_vfx.play_ult_charge_aura(origin, charge_primary, charge_accent, 0.72)
	if animator != null:
		animator.play_action(Vector3.LEFT, uid != "ash")
		animator.set_action_frame(1)

	# Subtle hero energy rise during charge
	var charge_tw: Tween = create_tween()
	charge_tw.tween_property(actor, "global_position", origin + Vector3.UP * (0.48 if uid != "ash" else 0.16), 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await charge_tw.finished

	# --- BEAT 2: Snappy Speed-Line Cut-In Flash ---
	await _play_ultimate_cutin(caster)

	# --- BEAT 3: Bespoke 3D Impact Choreography ---
	if uid == "ash" and not primary_target.is_empty():
		var victim: Node3D = primary_target["node"]
		var hit_pos: Vector3 = victim.global_position
		var direction: Vector3 = origin.direction_to(hit_pos)
		if _camera_rig != null:
			_camera_rig.focus_cinematic_action(hit_pos + Vector3.UP * 0.95, -18.0, 22.0, 0.54, 34.0, 3.4)

		# 3a. Ash leaps skyward above the target leaving golden afterimages
		var apex_pos: Vector3 = hit_pos + Vector3(0.9, 3.3, 0.0)
		var leap_tw: Tween = create_tween()
		leap_tw.tween_property(actor, "global_position", apex_pos, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		for g_idx: int in range(3):
			var g_delay: float = float(g_idx) * 0.06
			var gtw: Tween = create_tween()
			gtw.tween_interval(g_delay)
			gtw.tween_callback(func() -> void: _vfx.spawn_afterimage(sprite_node, actor.global_position, Color(1.0, 0.86, 0.34), 0.34))
		await leap_tw.finished

		# 3b. Meteor Plunge straight onto the target cell!
		_sfx.play_meteor_plunge()
		if animator != null:
			animator.set_action_frame(CONTACT_FRAME)
		var strike_pos: Vector3 = hit_pos - direction * 0.65
		var plunge_tw: Tween = create_tween()
		plunge_tw.tween_property(actor, "global_position", strike_pos, 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		_vfx.spawn_afterimage(sprite_node, apex_pos, Color(1.0, 0.94, 0.56), 0.36)
		await plunge_tw.finished

		_sfx.play_slash()
		_vfx.play_ultimate_ash(hit_pos)
		_flash_screen(Color(1.0, 0.90, 0.52, 0.38), 0.34)
		if _camera_rig != null:
			_camera_rig.punch_fov(-5.5, 0.32)
			_camera_rig.shake(0.68, 0.44)

		# Primary target hit immediately + Hitstop freeze
		var center_cell: Vector2i = primary_target["cell"]
		var splash_targets: Array[Dictionary] = []
		for u: Dictionary in _units:
			if bool(u["alive"]) and str(u["team"]) == "enemy":
				var d: int = absi(u["cell"].x - center_cell.x) + absi(u["cell"].y - center_cell.y)
				if d == 0:
					_deal_ultimate_damage(caster, u, direction, 42, true)
				elif d == 1:
					splash_targets.append(u)

		_prior_time_scale = Engine.time_scale
		_holding_impact = true
		Engine.time_scale = 0.0
		await get_tree().create_timer(ULT_HITSTOP_SECONDS * 1.15, true, false, true).timeout
		_release_hitstop()

		# Staggered secondary shockwave hits adjacent enemies
		if not splash_targets.is_empty():
			await get_tree().create_timer(0.14).timeout
			for su: Dictionary in splash_targets:
				if bool(su["alive"]):
					_deal_ultimate_damage(caster, su, direction, 28, false)
			if _camera_rig != null:
				_camera_rig.shake(0.40, 0.24)

		await get_tree().create_timer(0.22).timeout
		var recovery: Tween = create_tween()
		recovery.tween_property(actor, "global_position", origin, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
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
				_camera_rig.focus_cinematic_action(avg_pos + Vector3.UP * 1.2, -20.0, 24.0, 0.72, 36.0, 2.8)
		if animator != null:
			animator.play_action_auto(Vector3.LEFT, true, TacticsSpriteAnimator.CAST_FPS)
		await get_tree().create_timer(0.24).timeout

		_sfx.play_thunder()
		_vfx.play_ultimate_lyra(origin, target_positions)
		_flash_screen(Color(0.56, 0.92, 1.0, 0.34), 0.38)
		if _camera_rig != null:
			_camera_rig.punch_fov(-4.8, 0.36)
			_camera_rig.shake(0.58, 0.50)

		# Staggered damage pop synced to each descending 3D lightning bolt
		for idx: int in range(enemies.size()):
			var u: Dictionary = enemies[idx]
			if idx > 0:
				await get_tree().create_timer(0.11).timeout
			if bool(u["alive"]):
				var unode: Node3D = u["node"]
				_deal_ultimate_damage(caster, u, origin.direction_to(unode.global_position), 34, false)
				if idx == 0:
					_prior_time_scale = Engine.time_scale
					_holding_impact = true
					Engine.time_scale = 0.0
					await get_tree().create_timer(ULT_HITSTOP_SECONDS, true, false, true).timeout
					_release_hitstop()

		await get_tree().create_timer(0.42).timeout
		var land_tw: Tween = create_tween()
		land_tw.tween_property(actor, "global_position", origin, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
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
		if animator != null:
			animator.play_action_auto(Vector3.LEFT, true, TacticsSpriteAnimator.CAST_FPS)
		await get_tree().create_timer(0.22).timeout

		_sfx.play_heal()
		_sfx.play_ember_pulse()
		_vfx.play_ultimate_mia(ally_positions)
		_flash_screen(Color(0.68, 1.0, 0.84, 0.28), 0.42)
		if _camera_rig != null:
			_camera_rig.punch_fov(-3.2, 0.40)

		for u: Dictionary in _units:
			if bool(u["alive"]) and str(u["team"]) == "player":
				var anode: Node3D = u["node"]
				u["hp"] = mini(int(u["max_hp"]), int(u["hp"]) + 45)
				u["sp"] = mini(int(u["max_sp"]), int(u["sp"]) + 1)
				_update_hp_bar(u)
				_spawn_floating_text(anode.global_position + Vector3.UP * 1.72, "+45 HP  +1 SP", Color(0.50, 1.0, 0.72))
		_refresh_unit_card()
		await get_tree().create_timer(0.68).timeout
		var desc_tw: Tween = create_tween()
		desc_tw.tween_property(actor, "global_position", origin, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await desc_tw.finished

	if animator != null:
		animator.play_idle()
	if _camera_rig != null:
		_camera_rig.clear_action_focus()
	_exit_ultimate_stage()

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
	elif knockback and uid != "kain":
		var offset: Vector2i = target["cell"] - attacker["cell"]
		var dest: Vector2i = target["cell"] + offset.sign()
		if _is_in_bounds(dest) and dest != ESCAPE_CELL and _get_unit_at(dest).is_empty():
			target["cell"] = dest
			var push: Tween = create_tween()
			push.tween_property(victim, "global_position", _grid_to_world(dest), 0.18).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)

	if uid.begins_with("heavy_") and not _breach_open and (next_hp == 0 or target["cell"] != old_cell):
		_breach_open = true
		_escape_label.visible = true
		_set_tile_mat(ESCAPE_CELL, _mat_tile_heal)
		_refresh_turn_bar()
		_spawn_floating_text(_grid_to_world(ESCAPE_CELL) + Vector3.UP, "缺口已打开", Color(0.60, 1.0, 0.78))

func _deal_ultimate_damage(attacker: Dictionary, target: Dictionary, direction: Vector3, power: int, knockback: bool) -> void:
	var victim: Node3D = target["node"]
	var hit_pos: Vector3 = victim.global_position
	_vfx.play_hit_impact(hit_pos)
	_flash_hit(victim, direction)
	_apply_unit_damage(attacker, target, direction, power, true, knockback, true)

func _execute_kain_ultimate(caster: Dictionary, scripted_finish: bool) -> void:
	caster["sp"] = 0
	_refresh_unit_card()

	var actor: Node3D = caster["node"]
	var origin: Vector3 = actor.global_position
	var animator: TacticsSpriteAnimator = caster["animator"]
	var sprite_node: Sprite3D = actor.get_node_or_null("Sprite3D") as Sprite3D

	# Beat 1: Crimson Eclipse Dimming + Boss Charge Close-Up
	_enter_ultimate_stage(Color(0.08, 0.01, 0.03))
	_sfx.play_ult_charge()
	if _camera_rig != null:
		_camera_rig.focus_cinematic_action(origin + Vector3.UP * 1.0, -24.0, 15.0, 0.44, 32.0, 3.0)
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
		_exit_ultimate_stage()
		return
	avg_pos /= float(heroes.size())
	var charge_dir: Vector3 = origin.direction_to(avg_pos)
	if _camera_rig != null:
		_camera_rig.focus_cinematic_action(avg_pos + Vector3.UP * 0.90, 20.0, 22.0, 0.56, 33.0, 3.4)

	var dash_pos: Vector3 = avg_pos - charge_dir * 1.35
	if animator != null:
		animator.play_action(charge_dir, false)
	_sfx.play_blade_flurry()
	var dash_tw: Tween = create_tween()
	dash_tw.tween_property(actor, "global_position", dash_pos, 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	for g_idx: int in range(4):
		var gtw: Tween = create_tween()
		gtw.tween_interval(float(g_idx) * 0.045)
		gtw.tween_callback(func() -> void: _vfx.spawn_afterimage(sprite_node, actor.global_position, Color(1.0, 0.24, 0.30), 0.38))
	await dash_tw.finished

	if animator != null:
		animator.set_action_frame(3)
	_sfx.play_slash()
	_sfx.play_boom()

	_flash_screen(Color(0.95, 0.14, 0.20, 0.40), 0.56)
	if _camera_rig != null:
		_camera_rig.punch_fov(-6.0, 0.42)
		_camera_rig.shake(0.88, 0.62)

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

	var back_tw: Tween = create_tween()
	back_tw.tween_property(actor, "global_position", origin, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await back_tw.finished
	if animator != null:
		animator.play_idle()
	if _camera_rig != null:
		_camera_rig.clear_action_focus()
	_exit_ultimate_stage()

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
			var sk_yaw: float = -12.0 if str(attacker["team"]) == "player" else 12.0
			_camera_rig.focus_cinematic_action(victim.global_position + Vector3.UP * 0.85, sk_yaw, 24.0, 0.66, 36.0, 2.4)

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
	_start_next_turn()

func _complete_bridge_escort() -> void:
	_kain_forced_ult_done = true
	_active_indicator.visible = false
	_forecast_panel.visible = false
	_sfx.play_victory()
	_show_banner("护送成功 · 米娅已穿过缺口", 1.4)
	# Take one more step off the tactical board into the open lane on the west side.
	var mia_pos := _hero_mia.global_position
	var retreat := create_tween()
	var mia_animator: TacticsSpriteAnimator = _active_unit["animator"]
	if mia_animator != null:
		mia_animator.play_walk(Vector3.LEFT)
	retreat.tween_property(_hero_mia, "global_position", mia_pos + Vector3(-CELL_SIZE * 1.5, 0.0, CELL_SIZE * 0.45), 0.65)
	await retreat.finished
	if mia_animator != null:
		mia_animator.play_idle()
	await get_tree().create_timer(0.85).timeout
	for unit: Dictionary in _units:
		if unit["id"] == "kain":
			_active_unit = unit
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

func _restart_bridge_battle(fallen_name: String) -> void:
	state = BattleState.ANIMATING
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
	_start_next_turn()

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

func _attach_hp_bar(node: Node3D, is_player: bool, tier: String = "normal") -> Node3D:
	if node == null:
		return null
	var is_boss: bool = (tier == "boss")
	var is_elite: bool = (tier == "elite")
	var is_heavy: bool = (tier == "heavy")
	var bar_root: Node3D = Node3D.new()
	var bar_y: float = 2.24 if is_boss else (1.96 if is_elite else (1.78 if is_heavy else 1.58))
	bar_root.position = Vector3(0.0, bar_y, 0.0)
	node.add_child(bar_root)
	var bw: float = 1.40 if is_boss else (1.06 if is_elite else (0.98 if is_heavy else 0.90))
	var bh: float = 0.175 if is_boss else (0.14 if is_elite else 0.125)
	var fw: float = bw - (0.09 if is_boss else 0.075)
	var fh: float = bh - (0.065 if is_boss else 0.05)
	var bg: MeshInstance3D = MeshInstance3D.new()
	var bg_m: QuadMesh = QuadMesh.new()
	bg_m.size = Vector2(bw, bh)
	var bg_mat: StandardMaterial3D = StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bg_mat.albedo_texture = _get_hp_frame_tex(is_boss)
	bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bg_mat.render_priority = 2
	bg_m.material = bg_mat
	bg.mesh = bg_m
	bar_root.add_child(bg)
	var fill: MeshInstance3D = MeshInstance3D.new()
	fill.name = "Fill"
	var f_m: QuadMesh = QuadMesh.new()
	f_m.size = Vector2(fw, fh)
	var f_mat: StandardMaterial3D = StandardMaterial3D.new()
	f_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	f_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	f_mat.albedo_texture = _get_hp_fill_tex()
	f_mat.albedo_color = Color(0.28, 0.92, 0.56, 1.0) if is_player else (Color(0.98, 0.22, 0.26, 1.0) if is_boss else Color(0.95, 0.30, 0.28, 1.0))
	f_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	f_mat.render_priority = 3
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
		var hw: float = float(hb.get_meta("half_w", 0.41))
		fill.scale.x = maxf(0.001, ratio)
		fill.position.x = -hw * (1.0 - ratio)

func _transition_to_red_iron_town() -> void:
	if ResourceLoader.exists("res://scenes/world/act1_red_iron_town.tscn"):
		get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_town.tscn")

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

func _show_banner(txt: String, duration: float, skill: bool = false) -> void:
	if _banner_tween != null:
		_banner_tween.kill()
	if skill:
		_banner_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_banner_panel.offset_left = -260
		_banner_panel.offset_right = 260
		_banner_panel.offset_top = 102.0
		_banner_panel.offset_bottom = 148.0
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
