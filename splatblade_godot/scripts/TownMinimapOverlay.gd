extends CanvasLayer
class_name TownMinimapOverlay

# Route A HD-2D Cartographic Minimap + Illustrated Parchment Full Map & Discovery Toast
# Unified Obsidian-Gold JRPG UI aesthetic synced to 6-District Red Iron Town

const WORLD_MIN_X: float = -30.0
const WORLD_MAX_X: float = 30.0
const WORLD_MIN_Z: float = -14.0
const WORLD_MAX_Z: float = 22.0
const MINI_SIZE: float = 196.0
const MINI_ZOOM: float = 2.2
const MAP_TEX_PATH: String = "res://assets/ui/map_red_iron_town.jpg"

const COL_BG_DARK: Color = Color(0.055, 0.065, 0.095, 0.96)
const COL_BG_CARD: Color = Color(0.08, 0.095, 0.14, 0.96)
const COL_GOLD_BRIGHT: Color = Color(0.95, 0.80, 0.44, 1.0)
const COL_GOLD_DIM: Color = Color(0.68, 0.54, 0.28, 0.90)
const COL_IVORY: Color = Color(0.96, 0.93, 0.84, 1.0)
const COL_SUBTEXT: Color = Color(0.78, 0.75, 0.68, 0.92)

var _hero: Hd2dHeroController
var _npcs: Array[Dictionary] = []
var _pickups: Array[Dictionary] = []
var _chests: Array[Dictionary] = []
var _doors: Array[Dictionary] = []
var _font: Font
var _map_tex: Texture2D

var _mini_root: Control
var _mini_map_tex_rect: TextureRect
var _mini_map_mat: ShaderMaterial
var _mini_canvas: Control
var _expand_btn: Button
var _district_pill: Label
const MINI_UV_SPAN: float = 0.42

var _full_root: Control
var _scroll_frame: Control
var _full_canvas: Control
var _map_rect: TextureRect
var _modal_layer: CanvasLayer
var _scroll_tween: Tween
var _sfx: SfxManager

var _is_expanded: bool = false
var _map_unlocked: bool = false
var _pulse: float = 0.0
var _last_hero_pos: Vector3 = Vector3.ZERO
var _hero_heading: Vector2 = Vector2(1.0, 0.0)

func setup(hero: Hd2dHeroController, npcs: Array[Dictionary], pickups: Array[Dictionary], chests: Array[Dictionary], doors: Array[Dictionary], font_res: Font) -> void:
	_hero = hero
	_npcs = npcs
	_pickups = pickups
	_chests = chests
	_doors = doors
	_font = font_res
	if _hero != null:
		_last_hero_pos = _hero.global_position

func _ready() -> void:
	layer = 16
	_sfx = SfxManager.new()
	add_child(_sfx)
	_modal_layer = CanvasLayer.new()
	_modal_layer.layer = 32
	add_child(_modal_layer)
	if _font == null and ResourceLoader.exists("res://assets/fonts/classical_serif.tres"):
		_font = load("res://assets/fonts/classical_serif.tres") as Font
	if ResourceLoader.exists(MAP_TEX_PATH):
		_map_tex = load(MAP_TEX_PATH) as Texture2D
	_map_unlocked = bool(GameState.flags.get("red_iron_map_unlocked", false)) or bool(GameState.flags.get("baldo_met", false))
	_build_minimap_ui()
	_build_fullmap_ui()
	_update_safe_layout()
	get_viewport().size_changed.connect(_update_safe_layout)
	_mini_root.visible = _map_unlocked

func _update_safe_layout() -> void:
	if _mini_root != null:
		var pr: float = maxf(24.0, MobileTouchOverlay._pad_right)
		var pb: float = maxf(16.0, MobileTouchOverlay._pad_bottom)
		_mini_root.offset_right = -pr
		_mini_root.offset_left = -(pr + MINI_SIZE + 4.0)
		_mini_root.offset_bottom = -pb
		_mini_root.offset_top = -(pb + MINI_SIZE + 38.0)
	if _scroll_frame != null:
		if MobileTouchOverlay.mobile_active:
			_scroll_frame.anchor_left = 0.05
			_scroll_frame.anchor_right = 0.95
			_scroll_frame.anchor_top = 0.05
			_scroll_frame.anchor_bottom = 0.95
		else:
			_scroll_frame.anchor_left = 0.11
			_scroll_frame.anchor_right = 0.89
			_scroll_frame.anchor_top = 0.08
			_scroll_frame.anchor_bottom = 0.92

func grant_map() -> void:
	_map_unlocked = true
	GameState.flags["red_iron_map_unlocked"] = true
	if GameState.get_item_count("red_iron_map") <= 0:
		GameState.set_item_count("red_iron_map", 1)
	# TownNpcController checkpoints the map and Baldo's story flag together.
	_mini_root.visible = true

func _process(delta: float) -> void:
	_pulse += delta
	var exploring := _hero != null and _hero.input_enabled and not GameState.exploration_blocked()
	_mini_root.visible = _map_unlocked and exploring
	_update_safe_layout()
	if _hero != null:
		var delta_pos: Vector3 = _hero.global_position - _last_hero_pos
		if Vector2(delta_pos.x, delta_pos.z).length_squared() > 0.0004:
			_hero_heading = Vector2(delta_pos.x, delta_pos.z).normalized()
		_last_hero_pos = _hero.global_position
		if _district_pill != null:
			_district_pill.text = _get_district_name(_hero.global_position)
	if _mini_canvas != null and _mini_root.visible:
		_mini_canvas.queue_redraw()
	if _full_canvas != null and _is_expanded:
		_full_canvas.queue_redraw()

func _get_district_name(p: Vector3) -> String:
	if p.z > 14.5:
		return "河畔 · 老码头与星莓园"
	if p.z > 5.8:
		return "南岸 · 枫林运河步道"
	if p.z < -7.2:
		return "北区 · 自由同盟高台"
	if p.x < -9.0:
		return "西区 · 矿石集市"
	if p.x > 9.0:
		return "东区 · 旅店与工坊"
	return "中央 · 大熔炉广场"

func _unhandled_input(event: InputEvent) -> void:
	if not _map_unlocked:
		return
	if _is_expanded and event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			toggle_full_map()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_M:
				toggle_full_map()
				get_viewport().set_input_as_handled()
			elif _is_expanded and ke.physical_keycode == KEY_ESCAPE:
				toggle_full_map()
				get_viewport().set_input_as_handled()

func toggle_full_map() -> void:
	if not _map_unlocked:
		return
	if not _is_expanded and (GameState.exploration_blocked() or _hero == null or not _hero.input_enabled):
		return
	if _scroll_tween != null:
		_scroll_tween.kill()
	_is_expanded = not _is_expanded
	if _sfx != null:
		if _is_expanded:
			_sfx.play_menu_open()
		else:
			_sfx.play_ui_move()
	if _is_expanded:
		_update_safe_layout()
		_mini_root.visible = false
		_full_root.visible = true
		_scroll_frame.pivot_offset = _scroll_frame.size * 0.5
		_scroll_frame.scale = Vector2(0.92, 0.92)
		_scroll_frame.modulate.a = 0.0
		_scroll_tween = create_tween().set_parallel(true)
		_scroll_tween.tween_property(_scroll_frame, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_scroll_tween.tween_property(_scroll_frame, "modulate:a", 1.0, 0.20)
	else:
		_scroll_frame.pivot_offset = _scroll_frame.size * 0.5
		_scroll_tween = create_tween().set_parallel(true)
		_scroll_tween.tween_property(_scroll_frame, "scale", Vector2(0.94, 0.94), 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_scroll_tween.tween_property(_scroll_frame, "modulate:a", 0.0, 0.18)
		_scroll_tween.chain().tween_callback(func() -> void:
			_full_root.visible = false
			_mini_root.visible = _map_unlocked
		)

func _build_minimap_ui() -> void:
	_mini_root = Control.new()
	_mini_root.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_mini_root.offset_left = -(MINI_SIZE + 28.0)
	_mini_root.offset_right = -24.0
	_mini_root.offset_top = -(MINI_SIZE + 54.0)
	_mini_root.offset_bottom = -16.0
	_mini_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_mini_root)

	# Illustrated hand-drawn parchment map clipped & zoomed dynamically inside circular compass
	_mini_map_tex_rect = TextureRect.new()
	_mini_map_tex_rect.position = Vector2(5.0, 5.0)
	_mini_map_tex_rect.size = Vector2(MINI_SIZE - 10.0, MINI_SIZE - 10.0)
	_mini_map_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mini_map_tex_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_mini_map_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _map_tex != null:
		_mini_map_tex_rect.texture = _map_tex
	var mini_sh: Shader = Shader.new()
	mini_sh.code = """
shader_type canvas_item;
uniform vec2 hero_uv = vec2(0.5, 0.5);
uniform float uv_span = 0.42;
void fragment() {
	vec2 d = UV - vec2(0.5);
	float dist = length(d);
	if (dist > 0.495) discard;
	vec2 sample_uv = hero_uv + d * uv_span;
	vec4 col = texture(TEXTURE, clamp(sample_uv, vec2(0.01), vec2(0.99)));
	float vig = smoothstep(0.32, 0.495, dist);
	col.rgb = mix(col.rgb * vec3(0.92, 0.90, 0.86), vec3(0.06, 0.055, 0.07), vig * 0.52);
	col.a = 1.0 - smoothstep(0.478, 0.495, dist);
	COLOR = col;
}
"""
	_mini_map_mat = ShaderMaterial.new()
	_mini_map_mat.shader = mini_sh
	_mini_map_mat.set_shader_parameter("hero_uv", Vector2(0.5, 0.45))
	_mini_map_mat.set_shader_parameter("uv_span", MINI_UV_SPAN)
	_mini_map_tex_rect.material = _mini_map_mat
	_mini_root.add_child(_mini_map_tex_rect)

	_mini_canvas = Control.new()
	_mini_canvas.position = Vector2(0.0, 0.0)
	_mini_canvas.size = Vector2(MINI_SIZE, MINI_SIZE)
	_mini_canvas.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_mini_canvas.draw.connect(_draw_circular_minimap)
	_mini_canvas.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				toggle_full_map()
	)
	_mini_root.add_child(_mini_canvas)

	_expand_btn = Button.new()
	_expand_btn.position = Vector2(MINI_SIZE - 44.0, -4.0)
	_expand_btn.size = Vector2(52.0, 52.0)
	var exp_icon_path: String = "res://assets/ui/hud_icon_map_expand.png"
	if ResourceLoader.exists(exp_icon_path):
		_expand_btn.text = ""
		_expand_btn.flat = true
		var tr_exp: TextureRect = TextureRect.new()
		tr_exp.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr_exp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr_exp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr_exp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr_exp.texture = load(exp_icon_path) as Texture2D
		var clip_sh: Shader = Shader.new()
		clip_sh.code = "shader_type canvas_item; void fragment() { float d = length(UV - vec2(0.5)); float a = 1.0 - smoothstep(0.445, 0.465, d); if (a <= 0.01) discard; vec4 c = texture(TEXTURE, UV); c.a *= a; COLOR = c; }"
		var clip_mat: ShaderMaterial = ShaderMaterial.new()
		clip_mat.shader = clip_sh
		tr_exp.material = clip_mat
		_expand_btn.add_child(tr_exp)
	else:
		_expand_btn.text = "⤢"
		_expand_btn.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
		_expand_btn.add_theme_font_size_override("font_size", 21)
		var ex_st: StyleBoxFlat = _make_style(COL_BG_DARK, COL_GOLD_BRIGHT, 2, 24)
		ex_st.set_content_margin_all(0)
		_expand_btn.add_theme_stylebox_override("normal", ex_st)
		_expand_btn.add_theme_stylebox_override("hover", ex_st)
		_expand_btn.add_theme_stylebox_override("pressed", ex_st)
	_expand_btn.pressed.connect(toggle_full_map)
	_mini_root.add_child(_expand_btn)

	var pill_bg: PanelContainer = PanelContainer.new()
	pill_bg.position = Vector2(-18.0, MINI_SIZE + 6.0)
	pill_bg.size = Vector2(MINI_SIZE + 36.0, 30.0)
	var p_st: StyleBoxFlat = _make_style(Color(0.05, 0.06, 0.09, 0.88), COL_GOLD_DIM, 1, 12)
	p_st.content_margin_left = 8
	p_st.content_margin_right = 8
	p_st.content_margin_top = 2
	p_st.content_margin_bottom = 2
	pill_bg.add_theme_stylebox_override("panel", p_st)
	_mini_root.add_child(pill_bg)

	_district_pill = _make_lbl("中央 · 大熔炉广场", 18, COL_IVORY)
	_district_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_district_pill.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pill_bg.add_child(_district_pill)

func _build_fullmap_ui() -> void:
	_full_root = Control.new()
	_full_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_full_root.visible = false
	_modal_layer.add_child(_full_root)
	GameState.register_exploration_modal(_full_root)

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.02, 0.035, 0.82)
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			toggle_full_map()
	)
	_full_root.add_child(dim)

	_scroll_frame = Control.new()
	_scroll_frame.anchor_left = 0.11
	_scroll_frame.anchor_right = 0.89
	_scroll_frame.anchor_top = 0.08
	_scroll_frame.anchor_bottom = 0.92
	_scroll_frame.offset_left = 0
	_scroll_frame.offset_right = 0
	_scroll_frame.offset_top = 0
	_scroll_frame.offset_bottom = 0
	_full_root.add_child(_scroll_frame)

	var frame: PanelContainer = PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	var frame_st: StyleBoxFlat = _make_style(COL_BG_DARK, COL_GOLD_BRIGHT, 2, 12)
	frame_st.content_margin_left = 20
	frame_st.content_margin_right = 20
	frame_st.content_margin_top = 14
	frame_st.content_margin_bottom = 14
	frame_st.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	frame_st.shadow_size = 18
	frame.add_theme_stylebox_override("panel", frame_st)
	_scroll_frame.add_child(frame)

	var mv: VBoxContainer = VBoxContainer.new()
	mv.add_theme_constant_override("separation", 10)
	frame.add_child(mv)

	# Clean Gilded Header Row
	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 12)
	mv.add_child(title_row)

	var title: Label = _make_lbl("✦  红铁镇手绘舆图", 28, COL_GOLD_BRIGHT)
	title_row.add_child(title)

	var sub: Label = _make_lbl("矿工公会藏本  ·  ◆ 宝箱  ! 支线  ◎ 三号井升降机", 20, COL_SUBTEXT)
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_row.add_child(sub)

	var btn_close: Button = _make_btn("收起舆图", false)
	btn_close.custom_minimum_size = Vector2(160, 56)
	btn_close.pressed.connect(toggle_full_map)
	title_row.add_child(btn_close)

	# Map Viewport Bezel (hosts illustrated parchment map + dynamic pins)
	var full_bezel: PanelContainer = PanelContainer.new()
	full_bezel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var fb_style: StyleBoxFlat = _make_style(Color(0.11, 0.09, 0.07, 1.0), COL_GOLD_DIM, 2, 8)
	fb_style.set_content_margin_all(3)
	full_bezel.add_theme_stylebox_override("panel", fb_style)
	mv.add_child(full_bezel)

	var map_holder: Control = Control.new()
	map_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_holder.clip_contents = true
	full_bezel.add_child(map_holder)

	_map_rect = TextureRect.new()
	_map_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if _map_tex != null:
		_map_rect.texture = _map_tex
	map_holder.add_child(_map_rect)

	_full_canvas = Control.new()
	_full_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_full_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_full_canvas.draw.connect(func() -> void: _draw_full_map_overlay(_full_canvas))
	map_holder.add_child(_full_canvas)

	# Bottom Fast-Travel Dock (town landmarks)
	var ft_row: HBoxContainer = HBoxContainer.new()
	ft_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ft_row.add_theme_constant_override("separation", 10)
	mv.add_child(ft_row)

	var ft_lbl: Label = _make_lbl("路标", 22, COL_GOLD_BRIGHT)
	ft_row.add_child(ft_lbl)

	var landmarks: Array = [
		["大熔炉广场", Vector3(0.0, 0.0, 2.0)],
		["三号井升降机", RedIronTownBuilder.LIFT_LANDING],
		["北区高台", Vector3(0.0, 1.95, -9.2)],
		["西区集市", Vector3(-16.0, 0.0, 1.0)],
		["东区工坊", Vector3(16.0, 0.0, 1.0)],
		["南岸步道", Vector3(0.0, 0.0, 8.2)],
		["星莓老码头", Vector3(-6.8, 0.0, 18.0)],
	]
	for lm: Array in landmarks:
		var b: Button = _make_btn(str(lm[0]), true)
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(110, 60)
		var dest: Vector3 = lm[1] as Vector3
		b.pressed.connect(func() -> void:
			if _sfx != null:
				_sfx.play_ui_confirm()
			if _hero != null:
				_hero.travel_to_landmark(dest)
			toggle_full_map()
		)
		ft_row.add_child(b)

func _world_to_uv(wpos: Vector3) -> Vector2:
	var nx: float = clampf((wpos.x - WORLD_MIN_X) / (WORLD_MAX_X - WORLD_MIN_X), 0.07, 0.93)
	var nz: float = clampf((wpos.z - WORLD_MIN_Z) / (WORLD_MAX_Z - WORLD_MIN_Z), 0.12, 0.88)
	return Vector2(nx, nz)

func _get_mini_center_uv() -> Vector2:
	var hero_uv: Vector2 = _world_to_uv(_hero.global_position if _hero != null else Vector3.ZERO)
	var half_s: float = MINI_UV_SPAN * 0.5
	return Vector2(clampf(hero_uv.x, half_s, 1.0 - half_s), clampf(hero_uv.y, half_s, 1.0 - half_s))

func _world_to_mini(wpos: Vector3, center_px: Vector2) -> Vector2:
	var c_uv: Vector2 = _get_mini_center_uv()
	var p_uv: Vector2 = _world_to_uv(wpos)
	var map_px: float = MINI_SIZE - 10.0
	return center_px + ((p_uv - c_uv) / MINI_UV_SPAN) * map_px

func _world_to_full(wpos: Vector3, sz: Vector2) -> Vector2:
	var uv: Vector2 = _world_to_uv(wpos)
	return Vector2(uv.x * sz.x, uv.y * sz.y)

func _draw_circular_minimap() -> void:
	var sz: Vector2 = _mini_canvas.size
	var c: Vector2 = sz * 0.5
	var rad: float = minf(sz.x, sz.y) * 0.5 - 5.0
	var clip_r: float = rad - 7.0

	# Sync illustrated parchment map shader UV to live hero position
	if _mini_map_mat != null:
		_mini_map_mat.set_shader_parameter("hero_uv", _get_mini_center_uv())
		_mini_map_mat.set_shader_parameter("uv_span", MINI_UV_SPAN)

	# Fallback parchment fill only if illustrated map texture is missing
	if _map_tex == null:
		_mini_canvas.draw_circle(c, rad, Color(0.22, 0.19, 0.14, 0.96))

	# Subtle compass degree ticks around inner rim
	for ti: int in range(16):
		var ang: float = float(ti) * (TAU / 16.0)
		var dir_t: Vector2 = Vector2(cos(ang), sin(ang))
		var t_len: float = 6.0 if ti % 4 == 0 else 3.5
		_mini_canvas.draw_line(c + dir_t * (rad - t_len), c + dir_t * (rad - 1.0), Color(0.95, 0.80, 0.44, 0.65), 1.4)

	# Great Forge live pulsing ember marker
	var fp: Vector2 = _world_to_mini(Vector3(-1.8, 0.0, -4.6), c)
	if fp.distance_to(c) < clip_r - 4.0:
		_mini_canvas.draw_circle(fp, 8.5 + sin(_pulse * 4.0) * 1.6, Color(1.0, 0.44, 0.12, 0.38))
		_mini_canvas.draw_circle(fp, 4.5, Color(1.0, 0.62, 0.20, 0.96))

	# Unopened Exploration Chests (crisp golden diamond)
	for ch: Dictionary in _chests:
		if bool(ch.get("opened", false)):
			continue
		var cp: Vector2 = _world_to_mini((ch["node"] as Node3D).global_position, c)
		if cp.distance_to(c) < clip_r - 4.0:
			var dia: PackedVector2Array = PackedVector2Array([
				cp + Vector2(0, -5.5), cp + Vector2(4.8, 0), cp + Vector2(0, 5.5), cp + Vector2(-4.8, 0)
			])
			_mini_canvas.draw_colored_polygon(dia, Color(0.08, 0.06, 0.03, 0.95))
			var dia_i: PackedVector2Array = PackedVector2Array([
				cp + Vector2(0, -3.5), cp + Vector2(3.0, 0), cp + Vector2(0, 3.5), cp + Vector2(-3.0, 0)
			])
			_mini_canvas.draw_colored_polygon(dia_i, Color(1.0, 0.86, 0.30, 1.0))

	# Quest NPC markers (bold obsidian-rimmed badges)
	for npc: Dictionary in _npcs:
		var qid: String = str(npc.get("quest_id", ""))
		if qid == "" or qid == "mq_mine":
			continue
		var st: String = GameState.get_quest_status(qid)
		if st == "completed":
			continue
		var np: Vector2 = _world_to_mini((npc["node"] as Node3D).global_position, c)
		if np.distance_to(c) < clip_r - 5.0:
			var col := Color(0.32, 0.86, 1.0) if st == "available" else Color(1.0, 0.88, 0.30)
			_mini_canvas.draw_circle(np, 6.2, Color(0.05, 0.06, 0.09, 0.94))
			_mini_canvas.draw_arc(np, 6.2, 0.0, TAU, 18, col, 1.6)
			_mini_canvas.draw_circle(np, 3.0, col)

	var lift := _world_to_mini(RedIronTownBuilder.LIFT_POS, c)
	if lift.distance_to(c) < clip_r - 9.0:
		_mini_canvas.draw_circle(lift, 9.0, COL_BG_DARK)
		_mini_canvas.draw_arc(lift, 8.0, 0, TAU, 16, COL_GOLD_BRIGHT, 2.0)
		_mini_canvas.draw_line(lift + Vector2(-4, -2), lift + Vector2(0, 3), COL_IVORY, 2.0)
		_mini_canvas.draw_line(lift + Vector2(4, -2), lift + Vector2(0, 3), COL_IVORY, 2.0)

	# Player Live Position Cone + Golden Arrow (exact world-synced position)
	var hp: Vector2 = _world_to_mini(_hero.global_position if _hero != null else Vector3.ZERO, c)
	var fwd: Vector2 = _hero_heading.normalized()
	var side: Vector2 = Vector2(-fwd.y, fwd.x)
	var cone: PackedVector2Array = PackedVector2Array([
		hp,
		hp + fwd * 28.0 + side * 14.0,
		hp + fwd * 28.0 - side * 14.0,
	])
	_mini_canvas.draw_colored_polygon(cone, Color(1.0, 0.84, 0.36, 0.28))

	var arrow: PackedVector2Array = PackedVector2Array([
		hp + fwd * 9.5,
		hp - fwd * 5.2 + side * 5.6,
		hp - fwd * 2.2,
		hp - fwd * 5.2 - side * 5.6,
	])
	_mini_canvas.draw_circle(hp, 6.6, Color(0.06, 0.05, 0.04, 0.94))
	_mini_canvas.draw_colored_polygon(arrow, Color(1.0, 0.94, 0.48, 1.0))

	# Double Antique-Gold Brass Compass Bezel
	_mini_canvas.draw_arc(c, rad + 2.5, 0.0, TAU, 64, Color(0.05, 0.045, 0.06, 0.92), 4.0)
	_mini_canvas.draw_arc(c, rad, 0.0, TAU, 64, Color(0.46, 0.34, 0.16, 0.98), 3.2)
	_mini_canvas.draw_arc(c, rad + 1.8, 0.0, TAU, 64, COL_GOLD_BRIGHT, 2.0)
	var n_pos: Vector2 = Vector2(c.x, c.y - rad)
	_mini_canvas.draw_circle(n_pos, 11.5, COL_BG_DARK)
	_mini_canvas.draw_arc(n_pos, 11.5, 0.0, TAU, 20, COL_GOLD_BRIGHT, 1.8)
	if _font != null:
		_mini_canvas.draw_string(_font, n_pos + Vector2(-5.5, 5.5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, COL_GOLD_BRIGHT)

func _draw_pill_tag(canvas: Control, center: Vector2, text: String, font_sz: int, text_col: Color, border_col: Color) -> void:
	if _font == null:
		return
	var text_sz: Vector2 = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz)
	var pad_x: float = 12.0
	var pad_y: float = 5.0
	var r: Rect2 = Rect2(center - Vector2(text_sz.x * 0.5 + pad_x, text_sz.y * 0.5 + pad_y), Vector2(text_sz.x + pad_x * 2.0, text_sz.y + pad_y * 2.0))
	canvas.draw_rect(r, Color(0.05, 0.06, 0.09, 0.86), true)
	canvas.draw_rect(r, border_col, false, 1.5)
	canvas.draw_string(_font, Vector2(r.position.x + pad_x, r.position.y + r.size.y - pad_y - 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, text_col)

func _draw_full_map_overlay(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	if sz.x < 10.0 or sz.y < 10.0:
		return

	# If illustrated map texture is not yet present on disk, draw warm parchment backing
	if _map_tex == null:
		canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.84, 0.76, 0.60, 1.0), true)

	# Subtle warm dark vignette frame so pins & district tags pop crisply
	canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.06, 0.04, 0.02, 0.14), true)

	# 5 Non-Overlapping Gilded District Plaques aligned cleanly to illustrated landmarks
	var plaques: Array = [
		[Vector2(0.50, 0.09), "北区 · 自由同盟高台"],
		[Vector2(0.17, 0.34), "西区 · 矿石集市"],
		[Vector2(0.50, 0.52), "中央 · 大熔炉广场"],
		[Vector2(0.84, 0.45), "东区 · 旅店与工坊"],
		[Vector2(0.50, 0.89), "河畔 · 星莓园与老码头"],
	]
	for pl: Array in plaques:
		var uv: Vector2 = pl[0] as Vector2
		_draw_pill_tag(canvas, Vector2(uv.x * sz.x, uv.y * sz.y), str(pl[1]), 17, COL_IVORY, COL_GOLD_DIM)

	# Unopened Exploration Chests (golden diamond markers)
	for ch: Dictionary in _chests:
		if bool(ch.get("opened", false)):
			continue
		var cp: Vector2 = _world_to_full((ch["node"] as Node3D).global_position, sz)
		var dia: PackedVector2Array = PackedVector2Array([
			cp + Vector2(0, -7.5), cp + Vector2(6.5, 0), cp + Vector2(0, 7.5), cp + Vector2(-6.5, 0)
		])
		canvas.draw_colored_polygon(dia, Color(0.12, 0.08, 0.03, 0.92))
		var dia_in: PackedVector2Array = PackedVector2Array([
			cp + Vector2(0, -5.0), cp + Vector2(4.2, 0), cp + Vector2(0, 5.0), cp + Vector2(-4.2, 0)
		])
		canvas.draw_colored_polygon(dia_in, Color(1.0, 0.86, 0.30, 1.0))

	# Active Quest NPCs (crisp badge icon only — zero text overlap!)
	for npc: Dictionary in _npcs:
		var qid: String = str(npc.get("quest_id", ""))
		if qid == "" or qid == "mq_mine":
			continue
		var st: String = GameState.get_quest_status(qid)
		if st == "completed":
			continue
		var np: Vector2 = _world_to_full((npc["node"] as Node3D).global_position, sz)
		var badge_col := Color(0.32, 0.84, 1.0) if st == "available" else Color(1.0, 0.88, 0.32)
		var sym: String = "！" if st == "available" else "？"
		canvas.draw_circle(np, 12.0, Color(0.05, 0.06, 0.09, 0.94))
		canvas.draw_arc(np, 12.0, 0.0, TAU, 24, badge_col, 2.0)
		if _font != null:
			canvas.draw_string(_font, np + Vector2(-6.0, 6.0), sym, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, badge_col)

	var lift := _world_to_full(RedIronTownBuilder.LIFT_POS, sz)
	var label_pos := lift + Vector2(92, -54)
	canvas.draw_line(lift, label_pos, COL_BG_DARK, 5.0)
	canvas.draw_line(lift, label_pos, COL_GOLD_BRIGHT, 2.0)
	canvas.draw_circle(lift, 9.0, COL_BG_DARK)
	canvas.draw_circle(lift, 5.0, COL_GOLD_BRIGHT)
	_draw_pill_tag(canvas, label_pos, "三号井升降机", 19, COL_GOLD_BRIGHT, COL_GOLD_BRIGHT)

	# Player Live Position Marker (pulsing gilded beacon)
	if _hero != null:
		var hp: Vector2 = _world_to_full(_hero.global_position, sz)
		var ring_r: float = 13.0 + sin(_pulse * 4.5) * 3.0
		canvas.draw_arc(hp, ring_r, 0.0, TAU, 28, Color(1.0, 0.84, 0.36, 0.90), 2.5)
		canvas.draw_circle(hp, 8.5, Color(0.08, 0.05, 0.03, 0.96))
		canvas.draw_circle(hp, 5.8, Color(1.0, 0.92, 0.42, 1.0))

func _make_style(bg: Color, border: Color, bw: int, rad: int) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(rad)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

func _make_lbl(txt: String, sz: int, col: Color) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", sz)
	if _font != null:
		l.add_theme_font_override("font", _font)
	return l

func _make_btn(txt: String, is_primary: bool) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.add_theme_color_override("font_color", COL_GOLD_BRIGHT if is_primary else COL_IVORY)
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.82, 1.0))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.88, 0.48, 1.0))
	b.add_theme_font_size_override("font_size", 20)
	if _font != null:
		b.add_theme_font_override("font", _font)
	var bg_n: Color = Color(0.14, 0.12, 0.08, 0.96) if is_primary else COL_BG_CARD
	var bg_h: Color = Color(0.24, 0.19, 0.11, 0.98) if is_primary else Color(0.14, 0.16, 0.22, 0.98)
	var brd: Color = COL_GOLD_BRIGHT if is_primary else COL_GOLD_DIM
	b.add_theme_stylebox_override("normal", _make_style(bg_n, brd, 2, 8))
	b.add_theme_stylebox_override("hover", _make_style(bg_h, COL_GOLD_BRIGHT, 2, 8))
	b.add_theme_stylebox_override("pressed", _make_style(bg_h, COL_GOLD_BRIGHT, 2, 8))
	return b
