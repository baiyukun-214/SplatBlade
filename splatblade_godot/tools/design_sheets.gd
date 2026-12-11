extends Node

# Renders the phone UI design mockups as PNGs at the iPhone's own resolution: a 2532x1170 window at
# the project's 1.32 mobile canvas scale gives the same ~1773x818 logical canvas as the device.
# The exploration sheet is the live HUD. The menu sheets are a proposed phone layout drawn with the
# game's font, portraits, icons and gloss styles, so each one shows what the UI would really look
# like. tools/compose_design_sheets.py then adds the phone frame and the callouts.
#
#   Godot --path . res://tools/design_sheets.tscn --rendering-method mobile --rendering-driver metal \
#     --resolution 2532x1170 --audio-driver Dummy

const MENU_SCRIPT = preload("res://scripts/PartyMenuOverlay.gd")

const OUT_DIR: String = "/Users/baiyk/Desktop/workspace/个人项目/SplatBlade/screenshots_verify/design/screens"
const PHONE_SCALE: float = 1.32
const HERO_ORDER: Array[String] = ["ash", "lyra", "mia"]

const GOLD: Color = Color(1.0, 0.90, 0.58)
const CREAM: Color = Color(0.98, 0.96, 0.90)
const SUB: Color = Color(0.80, 0.84, 0.92)
const MINT: Color = Color(0.52, 0.94, 0.78)
const GAIN: Color = Color(0.42, 0.98, 0.58)
const LOSS: Color = Color(1.0, 0.62, 0.52)
const NAVY: Color = Color(0.035, 0.050, 0.088, 0.94)

const FOOTER: Dictionary = {
	"equip": "点选右侧装备，左侧属性会实时显示增减；「一键最强」自动配装，「熔炉强化」提升武器等级。",
	"skills": "用 ◀ ▶ 切换角色，查看每名队员的战技与奥义；战技消耗 2 SP，奥义消耗 3 SP。",
	"party": "全队状态一览；点角色卡下方的按钮，直接进入该角色的装备或强化。",
	"bag": "点左侧格子查看详情；可用的物品在右侧「使用」，多余的素材可以「出售」换星币。",
}

var _scene: Node
var _hero: Hd2dHeroController
var _story: StoryDialogueManager
var _cam_rig: Hd2dCameraRig
var _touch_ui: Node
var _pm: Node
var _font: Font
var _layer: CanvasLayer
var _root: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	get_window().content_scale_factor = PHONE_SCALE
	_font = load("res://assets/fonts/classical_serif.tres") as Font
	_pm = get_node("/root/PartyMenuOverlay")
	_touch_ui = get_node("/root/MobileTouchOverlay")
	_layer = CanvasLayer.new()
	_layer.layer = 31
	add_child(_layer)

	GameState.reset_new_game(false)
	GameState.flags["prologue_won"] = true
	var packed: PackedScene = load("res://scenes/world/act1_red_iron_town.tscn") as PackedScene
	_scene = packed.instantiate()
	# The root is still setting up its children during _ready; wait for it before mounting the town.
	await get_tree().process_frame
	get_tree().root.add_child(_scene)
	get_tree().current_scene = _scene
	await _sleep(0.3)
	_hero = _scene.get_node("Party/HeroAsh") as Hd2dHeroController
	_story = _scene.get_node("StoryDialogueManager") as StoryDialogueManager
	_cam_rig = _scene.get_node("CameraRig") as Hd2dCameraRig
	_touch_ui.set("mobile_active", true)

	var arrival_wait: float = 0.0
	while arrival_wait < 4.0 and int(_story.get("_phase")) == 0:
		await _sleep(0.05)
		arrival_wait += 0.05
	_story.call("_finish_all")
	await _sleep(1.8)
	_cam_rig.set_mode(Hd2dCameraRig.Mode.EXPLORE)
	await _sleep(1.6)

	var town: Node = _scene.get_node_or_null("TownNpcController")
	var mini: Node = town.get("_minimap") if town != null else null
	if mini != null:
		GameState.flags["red_iron_map_unlocked"] = true
		mini.set("_map_unlocked", true)
		(mini.get("_mini_root") as CanvasItem).show()

	# --- 1. Exploration: the live HUD, with the map unlocked, a townsfolk in reach and a thumb on the stick.
	var npcs: Array = town.get("_npcs")
	if not npcs.is_empty():
		var near: Node3D = (npcs[0] as Dictionary)["node"] as Node3D
		_hero.global_position = near.global_position + Vector3(0.6, 0.0, 1.9)
		_hero.call("reseed_follower_trail")
	await _sleep(1.3)
	var vp: Vector2 = get_viewport().get_visible_rect().size
	print("[design] viewport ", vp)
	_touch_ui.set("_joy_origin", Vector2(320.0, vp.y - 250.0))
	_touch_ui.set("_joy_knob", Vector2(46.0, -40.0))
	_touch_ui.set("joystick_touch_idx", 0)
	(_touch_ui.get("_joy_canvas") as CanvasItem).queue_redraw()
	await _sleep(0.5)
	await _shot("explore.png")
	_touch_ui.set("joystick_touch_idx", -1)

	# --- 2. Menus: the exploration HUD steps aside while a menu is open.
	_hero.input_enabled = false
	_pm.set("_is_open", true)
	if mini != null:
		(mini.get("_mini_root") as CanvasItem).hide()
	await _sleep(0.4)
	for entry: Array in [["equip", "equip.png"], ["skills", "skills.png"], ["party", "party.png"], ["bag", "bag.png"]]:
		_clear_root()
		_root = Control.new()
		_root.set_anchors_preset(Control.PRESET_FULL_RECT)
		_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_layer.add_child(_root)
		_build_tab(str(entry[0]))
		await _sleep(0.6)
		await _shot(str(entry[1]))

	# --- 3. What the equip page looks like today, for a like-for-like comparison.
	_clear_root()
	_pm.set("_is_open", false)
	_pm.call("open_tab", "equip")
	await _sleep(1.0)
	await _shot("current_equip.png")
	_pm.call("toggle_menu")
	print("DESIGN_SCREENS_COMPLETE")
	get_tree().quit()


func _sleep(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(filename: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.save_png(OUT_DIR + "/" + filename)
	print("[design] saved ", filename, " ", img.get_size())


func _clear_root() -> void:
	if _root != null:
		_layer.remove_child(_root)
		_root.queue_free()
		_root = null


# ---------------------------------------------------------------------------
# Shared pieces
# ---------------------------------------------------------------------------

func _lbl(text: String, px: int, col: Color, wrap: bool = false) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.70))
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.add_theme_font_size_override("font_size", px)
	if _font != null:
		l.add_theme_font_override("font", _font)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _flat(bg: Color, border: Color, border_width: int, radius: int, pad_h: int, pad_v: int) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	return s


## The menu's own baked glossy box, so the mockups share the game's material.
func _gloss(top: Color, bottom: Color, border: Color, radius: int, border_width: float, pad_h: int, pad_v: int) -> StyleBox:
	return _pm.call("_make_gloss_box_style", top, bottom, border, radius, border_width, pad_h, pad_v, top, 0.0, 0.44) as StyleBox


func _vbox(sep: int) -> VBoxContainer:
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


func _hbox(sep: int) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h


func _spacer() -> Control:
	var c: Control = Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _gap(height: float) -> Control:
	var c: Control = Control.new()
	c.custom_minimum_size = Vector2(0, height)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## A child pinned to fractions of its parent.
func _anchored(parent: Control, left: float, top: float, right: float, bottom: float) -> Control:
	var c: Control = Control.new()
	c.anchor_left = left
	c.anchor_top = top
	c.anchor_right = right
	c.anchor_bottom = bottom
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


func _accent(hid: String) -> Color:
	match hid:
		"ash":
			return Color(0.98, 0.82, 0.44)
		"lyra":
			return Color(0.56, 0.84, 1.0)
		"mia":
			return Color(0.52, 0.94, 0.72)
	return Color(0.76, 0.88, 1.0)


func _pill(text: String, px: int, fg: Color, bg: Color, border: Color) -> Control:
	var pill: PanelContainer = PanelContainer.new()
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", _gloss(bg, bg.darkened(0.45), border, 14, 1.5, 18, 6))
	pill.add_child(_lbl(text, px, fg))
	return pill


func _btn(text: String, min_size: Vector2, px: int, bg: Color, border: Color, enabled: bool = true) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = not enabled
	b.add_theme_color_override("font_color", CREAM)
	b.add_theme_color_override("font_disabled_color", Color(0.68, 0.70, 0.76, 0.82))
	b.add_theme_font_size_override("font_size", px)
	if _font != null:
		b.add_theme_font_override("font", _font)
	var st_on: StyleBox = _gloss(bg.lightened(0.16), bg.darkened(0.38), border, 20, 2.0, 16, 8)
	var st_off: StyleBox = _gloss(Color(0.10, 0.11, 0.16, 0.86), Color(0.05, 0.06, 0.10, 0.90), Color(0.46, 0.48, 0.54, 0.62), 20, 1.2, 16, 8)
	for state_name: String in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(state_name, st_on)
	b.add_theme_stylebox_override("disabled", st_off)
	return b


func _ghost_btn(text: String, min_size: Vector2, px: int, col: Color) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_color_override("font_color", col)
	b.add_theme_font_size_override("font_size", px)
	if _font != null:
		b.add_theme_font_override("font", _font)
	var st: StyleBoxFlat = _flat(Color(0.09, 0.12, 0.20, 0.94), Color(0.80, 0.68, 0.40, 0.70), 1, 8, 12, 4)
	for state_name: String in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(state_name, st)
	return b


func _icon_box(path: String, side: float, border: Color) -> PanelContainer:
	var box: PanelContainer = PanelContainer.new()
	box.custom_minimum_size = Vector2(side, side)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", _gloss(Color(0.30, 0.22, 0.10, 0.98), Color(0.10, 0.08, 0.04, 0.98), border, 10, 1.8, 7, 7))
	var ic: TextureRect = TextureRect.new()
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.texture = _pm.call("_load_icon", path) as Texture2D
	box.add_child(ic)
	return box


func _hairline() -> Control:
	var line: ColorRect = ColorRect.new()
	line.custom_minimum_size = Vector2(0, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.color = Color(0.90, 0.76, 0.46, 0.40)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


func _bar(fill: Color, height: int, max_value: int, value: int) -> ProgressBar:
	var pb: ProgressBar = _pm.call("_make_progress_bar", fill, height) as ProgressBar
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pb.max_value = max_value
	pb.value = value
	return pb


# ---------------------------------------------------------------------------
# Menu frame: page tabs, purse and a way out on top; a one-line guide underneath
# ---------------------------------------------------------------------------

func _build_tab(tab: String) -> void:
	var veil: ColorRect = ColorRect.new()
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.022, 0.032, 0.056, 0.66)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(veil)

	var column: VBoxContainer = _vbox(0)
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(column)

	var top: PanelContainer = PanelContainer.new()
	var top_st: StyleBoxFlat = _flat(NAVY, Color(0.92, 0.78, 0.44, 0.52), 0, 0, 24, 10)
	top_st.border_width_bottom = 1
	top.add_theme_stylebox_override("panel", top_st)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(top)

	var top_row: HBoxContainer = _hbox(10)
	top.add_child(top_row)
	var crest: Control = MENU_SCRIPT.CrestEmblemIcon.new()
	crest.custom_minimum_size = Vector2(54, 54)
	top_row.add_child(crest)
	for def: Array in [["equip", "装备配置"], ["skills", "技能奥义"], ["party", "编队总览"], ["bag", "远征背包"]]:
		top_row.add_child(_tab_btn(str(def[1]), str(def[0]) == tab))
	top_row.add_child(_spacer())
	top_row.add_child(_pill("● 星币 " + str(GameState.gold) + " G", 24, Color(1.0, 0.91, 0.56), Color(0.11, 0.13, 0.20, 0.96), Color(0.94, 0.78, 0.40, 0.86)))
	top_row.add_child(_pill("✦ 星陨铁 ×" + str(GameState.get_item_count("star_iron")), 24, Color(0.86, 0.95, 1.0), Color(0.09, 0.13, 0.22, 0.96), Color(0.60, 0.78, 0.98, 0.80)))
	top_row.add_child(_btn("◂  返回", Vector2(136, 60), 26, Color(0.20, 0.16, 0.10, 0.96), GOLD))

	var body_margin: MarginContainer = MarginContainer.new()
	body_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_margin.add_theme_constant_override("margin_left", 24)
	body_margin.add_theme_constant_override("margin_right", 24)
	body_margin.add_theme_constant_override("margin_top", 18)
	body_margin.add_theme_constant_override("margin_bottom", 18)
	body_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(body_margin)
	var body: Control = Control.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_margin.add_child(body)
	match tab:
		"equip":
			_tab_equip(body)
		"skills":
			_tab_skills(body)
		"party":
			_tab_party(body)
		"bag":
			_tab_bag(body)

	var foot: PanelContainer = PanelContainer.new()
	var foot_st: StyleBoxFlat = _flat(NAVY, Color(0.86, 0.72, 0.40, 0.28), 0, 0, 24, 8)
	foot_st.border_width_top = 1
	foot.add_theme_stylebox_override("panel", foot_st)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(foot)
	foot.add_child(_lbl(str(FOOTER.get(tab, "")), 24, Color(0.82, 0.87, 0.94, 0.92)))


func _tab_btn(text: String, active: bool) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(196, 64)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_color_override("font_color", Color(1.0, 0.98, 0.84) if active else SUB)
	b.add_theme_font_size_override("font_size", 28)
	if _font != null:
		b.add_theme_font_override("font", _font)
	var st: StyleBox = _gloss(
		Color(0.52, 0.39, 0.18, 0.98) if active else Color(0.13, 0.17, 0.26, 0.94),
		Color(0.24, 0.18, 0.09, 0.98) if active else Color(0.06, 0.09, 0.16, 0.96),
		GOLD if active else Color(0.60, 0.56, 0.44, 0.66),
		14, 2.0 if active else 1.2, 12, 8)
	for state_name: String in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(state_name, st)
	return b


# ---------------------------------------------------------------------------
# Hero column shared by 装备配置 and 技能奥义
# ---------------------------------------------------------------------------

func _hero_switcher(active_id: String) -> Control:
	var row: HBoxContainer = _hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.custom_minimum_size = Vector2(0, 84)
	for hid: String in HERO_ORDER:
		if hid == HERO_ORDER[0]:
			row.add_child(_ghost_btn("◀", Vector2(64, 64), 26, GOLD))
		row.add_child(_hero_tab(hid, hid == active_id))
		if hid == HERO_ORDER[HERO_ORDER.size() - 1]:
			row.add_child(_ghost_btn("▶", Vector2(64, 64), 26, GOLD))
	return row


func _hero_tab(hid: String, active: bool) -> Control:
	var box: Control = Control.new()
	box.custom_minimum_size = Vector2(84, 84)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card: PanelContainer = PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.offset_bottom = -10.0
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _gloss(
		Color(0.40, 0.30, 0.14, 0.98) if active else Color(0.11, 0.15, 0.24, 0.96),
		Color(0.18, 0.13, 0.06, 0.98) if active else Color(0.05, 0.07, 0.12, 0.98),
		GOLD if active else Color(0.66, 0.72, 0.86, 0.74),
		12, 2.2 if active else 1.2, 4, 4))
	var pic: TextureRect = TextureRect.new()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.texture = load("res://assets/portraits/portrait_" + hid + ".png") as Texture2D
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(pic)
	box.add_child(card)
	if active:
		var crown: Control = MENU_SCRIPT.CrownBadge.new()
		crown.anchor_left = 0.5
		crown.anchor_right = 0.5
		crown.anchor_top = 1.0
		crown.anchor_bottom = 1.0
		crown.offset_left = -15.0
		crown.offset_right = 15.0
		crown.offset_top = -16.0
		crown.offset_bottom = -1.0
		box.add_child(crown)
	return box


func _hero_card(hid: String) -> Control:
	var h: Dictionary = GameState.party[hid]
	var stage: Control = Control.new()
	stage.custom_minimum_size = Vector2(0, 368)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.clip_contents = true
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.06, 0.09, 0.16, 0.96)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://shaders/hd2d_ui_hero_card_bg.gdshader"):
		var bg_mat: ShaderMaterial = ShaderMaterial.new()
		bg_mat.shader = load("res://shaders/hd2d_ui_hero_card_bg.gdshader") as Shader
		bg.material = bg_mat
	stage.add_child(bg)

	var bust: TextureRect = TextureRect.new()
	bust.anchor_left = 0.03
	bust.anchor_right = 0.97
	bust.anchor_top = 0.02
	bust.anchor_bottom = 0.56
	bust.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bust.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bust.texture = load("res://assets/portraits/portrait_" + hid + ".png") as Texture2D
	bust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://shaders/hd2d_ui_portrait_feather.gdshader"):
		var feather: ShaderMaterial = ShaderMaterial.new()
		feather.shader = load("res://shaders/hd2d_ui_portrait_feather.gdshader") as Shader
		feather.set_shader_parameter(&"fade_start", 0.58)
		feather.set_shader_parameter(&"fade_end", 0.95)
		feather.set_shader_parameter(&"warm_rim", 0.12)
		bust.material = feather
	stage.add_child(bust)

	var pedestal: TextureRect = TextureRect.new()
	pedestal.anchor_left = 0.14
	pedestal.anchor_right = 0.86
	pedestal.anchor_top = 0.415
	pedestal.anchor_bottom = 0.575
	pedestal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pedestal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pedestal.texture = _pm.call("_load_icon", "res://assets/ui/ui_rune_pedestal.png") as Texture2D
	pedestal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(pedestal)

	var aura: Control = _anchored(stage, 0.0, 0.0, 1.0, 0.76)
	aura.add_child(MENU_SCRIPT.PedestalAuraColumn.new())

	var sprite: TextureRect = TextureRect.new()
	sprite.anchor_left = 0.36
	sprite.anchor_right = 0.64
	sprite.anchor_top = 0.205
	sprite.anchor_bottom = 0.46
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture = load("res://assets/sprites/hero_" + hid + ".png") as Texture2D
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(sprite)

	var plaque: Control = _anchored(stage, 0.07, 0.600, 0.93, 0.805)
	var plaque_bg: TextureRect = TextureRect.new()
	plaque_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	plaque_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plaque_bg.stretch_mode = TextureRect.STRETCH_SCALE
	plaque_bg.texture = _pm.call("_load_icon", "res://assets/ui/ui_nameplate_gold.png") as Texture2D
	plaque_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque.add_child(plaque_bg)
	var plaque_text: VBoxContainer = _vbox(0)
	plaque_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	plaque_text.alignment = BoxContainer.ALIGNMENT_CENTER
	plaque.add_child(plaque_text)
	var name_lbl: Label = _lbl(str(h["name"]) + " · " + str(h["role"]), 28, Color(1.0, 0.97, 0.80))
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plaque_text.add_child(name_lbl)
	var lv_lbl: Label = _lbl("Lv." + str(h["level"]) + " · 战力 " + str(GameState.get_hero_power(hid)), 22, Color(0.90, 0.93, 0.98))
	lv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plaque_text.add_child(lv_lbl)

	var exp_row: HBoxContainer = _hbox(10)
	exp_row.anchor_left = 0.14
	exp_row.anchor_right = 0.86
	exp_row.anchor_top = 0.825
	exp_row.anchor_bottom = 0.882
	stage.add_child(exp_row)
	exp_row.add_child(_lbl("EXP", 22, Color(0.94, 0.86, 0.64)))
	var next_exp: int = maxi(1, int(h["level"]) * 120)
	exp_row.add_child(_bar(Color(0.96, 0.78, 0.34), 16, next_exp, int(h["exp"])))
	exp_row.add_child(_lbl(str(h["exp"]) + "/" + str(next_exp), 22, Color(0.86, 0.89, 0.94)))

	var pact: PanelContainer = PanelContainer.new()
	pact.anchor_left = 0.22
	pact.anchor_right = 0.78
	pact.anchor_top = 0.905
	pact.anchor_bottom = 0.995
	pact.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pact.add_theme_stylebox_override("panel", _gloss(Color(0.14, 0.44, 0.56, 0.96), Color(0.06, 0.20, 0.30, 0.96), Color(0.48, 0.88, 0.98, 0.90), 16, 1.5, 12, 2))
	var pact_lbl: Label = _lbl("✦ 龙契未觉醒", 22, Color(0.90, 0.98, 1.0))
	pact_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pact_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pact.add_child(pact_lbl)
	stage.add_child(pact)

	stage.add_child(_pm.call("_make_filigree_ninepatch", true) as Control)
	return stage


# ---------------------------------------------------------------------------
# 装备配置
# ---------------------------------------------------------------------------

func _tab_equip(body: Control) -> void:
	var cols: HBoxContainer = _hbox(24)
	cols.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.add_child(cols)

	var left: VBoxContainer = _vbox(12)
	left.custom_minimum_size = Vector2(470, 0)
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(left)
	left.add_child(_hero_switcher("ash"))
	left.add_child(_hero_card("ash"))
	left.add_child(_stat_panel("ash", "wpn_red_iron_blade"))

	var right: VBoxContainer = _vbox(0)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(right)

	var slots: VBoxContainer = _vbox(10)
	right.add_child(slots)
	slots.add_child(_slot_row("weapon", true))
	slots.add_child(_slot_row("armor", false))
	slots.add_child(_slot_row("relic", false))

	right.add_child(_gap(12))
	var actions: HBoxContainer = _hbox(16)
	actions.custom_minimum_size = Vector2(0, 64)
	right.add_child(actions)
	var auto_btn: Button = _btn("✦  一键最强", Vector2(0, 64), 28, Color(0.14, 0.44, 0.56, 0.98), Color(0.52, 0.90, 0.98, 0.96))
	auto_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(auto_btn)
	var forge_btn: Button = _btn("★  熔炉强化 100G", Vector2(0, 64), 28, Color(0.52, 0.34, 0.12, 0.98), Color(1.0, 0.86, 0.46, 0.98))
	forge_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(forge_btn)

	var items: Array[String] = _slot_items("weapon")
	var pages: int = maxi(1, int(ceil(float(items.size()) / 2.0)))
	right.add_child(_gap(14))
	var shelf_head: HBoxContainer = _hbox(12)
	shelf_head.custom_minimum_size = Vector2(0, 40)
	right.add_child(shelf_head)
	shelf_head.add_child(_lbl("✦  可选主手武器", 26, GOLD))
	shelf_head.add_child(_hairline())
	shelf_head.add_child(_ghost_btn("◀", Vector2(64, 40), 22, SUB))
	shelf_head.add_child(_lbl("1 / " + str(pages), 24, SUB))
	shelf_head.add_child(_ghost_btn("▶", Vector2(64, 40), 22, SUB))

	right.add_child(_gap(12))
	var shelf: HBoxContainer = _hbox(16)
	shelf.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(shelf)
	for i: int in range(mini(2, items.size())):
		shelf.add_child(_shelf_card(items[i], "ash", items[i] == "wpn_red_iron_blade"))
	for _pad_i: int in range(2 - mini(2, items.size())):
		var pad: Control = _spacer()
		pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
		shelf.add_child(pad)


func _slot_items(slot: String) -> Array[String]:
	var out: Array[String] = []
	for eid: String in GameState.owned_equipment:
		var meta: Dictionary = GameState.EQUIPMENT_CATALOG.get(eid, {}) as Dictionary
		if not meta.is_empty() and str(meta.get("slot", "")) == slot:
			out.append(eid)
	return out


func _slot_row(slot: String, selected: bool) -> Control:
	var eid: String = GameState.get_hero_equipped_id("ash", slot)
	var meta: Dictionary = GameState.EQUIPMENT_CATALOG.get(eid, {}) as Dictionary
	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 92)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _gloss(
		Color(0.36, 0.27, 0.13, 0.96) if selected else Color(0.13, 0.17, 0.26, 0.92),
		Color(0.16, 0.12, 0.06, 0.96) if selected else Color(0.07, 0.095, 0.16, 0.94),
		Color(1.0, 0.88, 0.48, 1.0) if selected else Color(0.56, 0.64, 0.78, 0.66),
		12, 2.2 if selected else 1.2, 18, 8))
	card.add_child(MENU_SCRIPT.SlotCompassWatermark.new(selected))
	var row: HBoxContainer = _hbox(16)
	card.add_child(row)
	row.add_child(_icon_box(str(meta.get("icon", "")), 64.0, Color(1.0, 0.88, 0.48, 0.98) if selected else Color(0.68, 0.74, 0.86, 0.70)))
	var text: VBoxContainer = _vbox(2)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	var tag: Label = _lbl(str(_pm.call("_slot_label", slot)), 22, Color(0.96, 0.90, 0.70) if selected else Color(0.78, 0.83, 0.90))
	text.add_child(tag)
	text.add_child(_lbl(str(meta.get("name", "未装备")), 30, Color(1.0, 0.97, 0.80) if selected else Color(0.95, 0.96, 1.0)))
	row.add_child(text)
	row.add_child(_spacer())
	var stats: Label = _lbl(str(_pm.call("_format_equip_stats", meta)), 24, Color(1.0, 0.90, 0.50) if selected else Color(0.86, 0.89, 0.95))
	stats.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(stats)
	return card


## 属性: current values, and what the previewed weapon would change.
func _stat_panel(hid: String, preview_id: String) -> Control:
	var now: Dictionary = GameState.EQUIPMENT_CATALOG.get(GameState.get_hero_equipped_id(hid, "weapon"), {}) as Dictionary
	var next: Dictionary = GameState.EQUIPMENT_CATALOG.get(preview_id, {}) as Dictionary
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _gloss(Color(0.082, 0.116, 0.192, 0.94), Color(0.044, 0.062, 0.112, 0.96), Color(0.86, 0.74, 0.44, 0.70), 12, 1.5, 12, 10))
	var row: HBoxContainer = _hbox(8)
	card.add_child(row)
	var defs: Array = [
		["♥", "最大HP", GameState.get_hero_max_hp(hid), int(next.get("hp", 0)) - int(now.get("hp", 0)), ""],
		["⚔", "攻击力", GameState.get_hero_atk(hid), int(next.get("atk", 0)) - int(now.get("atk", 0)), ""],
		["🛡", "防御力", GameState.get_hero_def(hid), int(next.get("def", 0)) - int(now.get("def", 0)), ""],
		["⚡", "行动力", GameState.get_hero_spd(hid), int(next.get("spd", 0)) - int(now.get("spd", 0)), ""],
		["✴", "暴击", GameState.get_hero_crit(hid), int(next.get("crit", 0)) - int(now.get("crit", 0)), "%"],
	]
	for sd: Array in defs:
		var chip: PanelContainer = PanelContainer.new()
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_stylebox_override("panel", _flat(Color(0.040, 0.056, 0.104, 0.94), Color(0.62, 0.54, 0.36, 0.46), 1, 8, 4, 8))
		var chip_v: VBoxContainer = _vbox(0)
		chip_v.alignment = BoxContainer.ALIGNMENT_CENTER
		chip.add_child(chip_v)
		var glyph: Label = _lbl(str(sd[0]), 26, Color(0.98, 0.84, 0.50))
		glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip_v.add_child(glyph)
		var caption: Label = _lbl(str(sd[1]), 22, SUB)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip_v.add_child(caption)
		var value_row: HBoxContainer = _hbox(8)
		value_row.alignment = BoxContainer.ALIGNMENT_CENTER
		chip_v.add_child(value_row)
		value_row.add_child(_lbl(str(sd[2]) + str(sd[4]), 30, CREAM))
		var delta: int = int(sd[3])
		if delta != 0:
			value_row.add_child(_lbl(("▲ +" if delta > 0 else "▼ ") + str(delta) + str(sd[4]), 24, GAIN if delta > 0 else LOSS))
		row.add_child(chip)
	return card


func _shelf_card(eid: String, hid: String, highlighted: bool) -> Control:
	var meta: Dictionary = GameState.EQUIPMENT_CATALOG.get(eid, {}) as Dictionary
	var is_mine: bool = eid == GameState.get_hero_equipped_id(hid, "weapon")
	var rarity: String = str(meta.get("rarity", "common"))
	var r_col: Color = _pm.call("_rarity_color", rarity) as Color
	var owner_id: String = GameState.get_equipment_owner(eid)

	var top_bg: Color = Color(0.30, 0.23, 0.12, 0.96) if is_mine else (Color(0.18, 0.14, 0.30, 0.95) if rarity == "epic" else Color(0.12, 0.18, 0.29, 0.95))
	var bot_bg: Color = Color(0.14, 0.11, 0.06, 0.98) if is_mine else (Color(0.08, 0.07, 0.15, 0.98) if rarity == "epic" else Color(0.06, 0.09, 0.16, 0.98))
	var border: Color = Color(0.98, 0.84, 0.46, 0.98) if is_mine else r_col
	if highlighted:
		top_bg = top_bg.lightened(0.09)
		bot_bg = bot_bg.lightened(0.06)
		border = Color(0.56, 0.96, 1.0, 1.0)
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _gloss(top_bg, bot_bg, border, 14, 2.4 if highlighted else 2.0, 14, 10))
	var v: VBoxContainer = _vbox(6)
	card.add_child(v)

	var row: HBoxContainer = _hbox(16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)
	row.add_child(_icon_box(str(meta.get("icon", "")), 88.0, border))
	var text: VBoxContainer = _vbox(4)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_child(_lbl(str(meta.get("name", eid)), 28, Color(1.0, 0.96, 0.80) if is_mine else Color(0.96, 0.97, 1.0)))
	var tags: HBoxContainer = _hbox(8)
	if is_mine:
		tags.add_child(_pill("✦ 当前佩剑", 22, Color(1.0, 0.90, 0.54), Color(0.20, 0.15, 0.07, 0.96), Color(0.98, 0.82, 0.42, 0.90)))
	else:
		tags.add_child(_pill(str(_pm.call("_rarity_label", rarity)), 22, Color(0.95, 0.97, 1.0), _rarity_pill_bg(rarity), r_col))
		if owner_id != "" and GameState.party.has(owner_id):
			tags.add_child(_pill(str(GameState.party[owner_id]["name"]) + "持有", 22, SUB, Color(0.10, 0.13, 0.20, 0.94), Color(0.62, 0.68, 0.80, 0.70)))
	text.add_child(tags)
	row.add_child(text)

	var equip_btn: Button
	if is_mine:
		equip_btn = _btn("已装备", Vector2(176, 64), 26, Color(0.10, 0.11, 0.16, 0.86), Color(0.46, 0.48, 0.54, 0.62), false)
	else:
		equip_btn = _btn("装  备", Vector2(176, 64), 26, Color(0.64, 0.45, 0.14, 0.98), Color(1.0, 0.90, 0.52, 1.0))
	equip_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(equip_btn)

	v.add_child(_lbl(str(_pm.call("_format_equip_stats", meta)), 24, Color(0.90, 0.92, 0.98), true))
	return card


func _rarity_pill_bg(rarity: String) -> Color:
	return _pm.call("_rarity_pill_bg", rarity) as Color


# ---------------------------------------------------------------------------
# 技能奥义
# ---------------------------------------------------------------------------

func _tab_skills(body: Control) -> void:
	var cols: HBoxContainer = _hbox(24)
	cols.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.add_child(cols)

	var left: VBoxContainer = _vbox(12)
	left.custom_minimum_size = Vector2(470, 0)
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(left)
	left.add_child(_hero_switcher("ash"))
	left.add_child(_hero_card("ash"))
	left.add_child(_skills_note("ash"))

	var right: VBoxContainer = _vbox(14)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	right.add_child(_lbl("✦  艾什 · 战技与终极奥义", 30, GOLD))
	var skills: Array[Dictionary] = GameState.get_hero_skills("ash")
	for i: int in range(skills.size()):
		var card: Control = _skill_card(skills[i], i == skills.size() - 1)
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		right.add_child(card)


func _skills_note(hid: String) -> Control:
	var h: Dictionary = GameState.party[hid]
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _gloss(Color(0.082, 0.116, 0.192, 0.94), Color(0.044, 0.062, 0.112, 0.96), Color(0.62, 0.72, 0.86, 0.56), 12, 1.5, 16, 12))
	var text: VBoxContainer = _vbox(6)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(text)
	text.add_child(_lbl("◆ 战斗定位与武器共鸣", 24, Color(0.96, 0.86, 0.56)))
	text.add_child(_lbl("当前武器锻造等级：+" + str(int(h.get("weapon_level", 0))) + "。在「装备配置」中可随时强化兵器。", 24, Color(0.82, 0.86, 0.93), true))
	return card


func _skill_card(sk: Dictionary, is_ult: bool) -> Control:
	var border: Color = GOLD if is_ult else Color(0.90, 0.76, 0.44, 0.72)
	var top: Color = (Color(0.24, 0.17, 0.08, 0.97) if is_ult else Color(0.07, 0.10, 0.17, 0.95))
	var bottom: Color = (Color(0.11, 0.08, 0.04, 0.98) if is_ult else Color(0.04, 0.055, 0.10, 0.97))
	var card: PanelContainer = PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _gloss(top, bottom, border, 16, 2.6 if is_ult else 1.6, 20, 16))
	card.add_child(MENU_SCRIPT.OrnateStarFrame.new(false, 6.0, true) if is_ult else MENU_SCRIPT.SlotCompassWatermark.new(false))
	var row: HBoxContainer = _hbox(24)
	card.add_child(row)

	var stage: Control = Control.new()
	stage.custom_minimum_size = Vector2(260, 0)
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(MENU_SCRIPT.AstrolabeStageBackdrop.new(Vector2(0.5, 0.5), 0.42, border if is_ult else Color(0.96, 0.82, 0.46)))
	row.add_child(stage)
	var socket: PanelContainer = PanelContainer.new()
	socket.set_anchors_preset(Control.PRESET_CENTER)
	socket.custom_minimum_size = Vector2(176, 176)
	socket.offset_left = -88.0
	socket.offset_right = 88.0
	socket.offset_top = -88.0
	socket.offset_bottom = 88.0
	socket.mouse_filter = Control.MOUSE_FILTER_IGNORE
	socket.add_theme_stylebox_override("panel", _flat(Color(0.05, 0.07, 0.12, 0.96), Color(0.96, 0.82, 0.44, 0.92), 2, 14, 10, 10))
	stage.add_child(socket)
	var ic: TextureRect = TextureRect.new()
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture = _pm.call("_load_icon", str(sk.get("icon", ""))) as Texture2D
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	socket.add_child(ic)

	var text: VBoxContainer = _vbox(10)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(text)
	var head: HBoxContainer = _hbox(14)
	text.add_child(head)
	head.add_child(_pill("终极奥义" if is_ult else "战技", 22, Color(0.10, 0.08, 0.04), GOLD if is_ult else Color(0.60, 0.78, 0.98), GOLD if is_ult else Color(0.60, 0.78, 0.98)))
	head.add_child(_lbl(str(sk.get("name", "")), 38, Color(1.0, 0.94, 0.68) if is_ult else Color(0.98, 0.96, 0.90)))
	head.add_child(_pill("消耗 " + str(sk.get("cost", "")), 24, Color(0.70, 0.94, 1.0), Color(0.08, 0.16, 0.28, 0.96), Color(0.46, 0.86, 1.0, 0.86)))
	text.add_child(_lbl(str(sk.get("desc", "")), 28, Color(0.90, 0.92, 0.97), true))
	text.add_child(_lbl("战斗中：选中角色 → 点「技能」→ 点选目标", 24, Color(0.76, 0.81, 0.90)))
	return card


# ---------------------------------------------------------------------------
# 编队总览
# ---------------------------------------------------------------------------

func _tab_party(body: Control) -> void:
	var column: VBoxContainer = _vbox(14)
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.add_child(column)
	var cards: HBoxContainer = _hbox(14)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(cards)
	var total_power: int = 0
	var roles: Array[String] = []
	for hid: String in HERO_ORDER:
		total_power += GameState.get_hero_power(hid)
		roles.append(str(GameState.party[hid]["role"]))
		var card: Control = _party_card(hid)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cards.add_child(card)
	var pact: String = ("龙契 Lv." + str(GameState.dragon_pact_level)) if GameState.dragon_pact_level > 0 else "龙契待觉醒"
	column.add_child(_pill("❖ 碎星旅团总战力：" + str(total_power) + "   ·   当前出战 " + str(HERO_ORDER.size()) + " 人（" + " / ".join(roles) + "）   ·   " + pact, 26, Color(0.96, 0.88, 0.66), Color(0.052, 0.072, 0.130, 0.94), Color(0.88, 0.74, 0.42, 0.70)))


func _party_card(hid: String) -> Control:
	var h: Dictionary = GameState.party[hid]
	var accent: Color = _accent(hid)
	var wlv: int = int(h.get("weapon_level", 0))
	var hp_val: int = GameState.get_hero_max_hp(hid)
	var next_exp: int = maxi(1, int(h["level"]) * 120)

	var card: PanelContainer = PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st: StyleBoxFlat = _flat(Color(0.062, 0.086, 0.148, 0.95), accent, 1, 10, 18, 16)
	st.border_width_top = 3
	card.add_theme_stylebox_override("panel", st)
	var frame: Control = MENU_SCRIPT.OrnateStarFrame.new(false, 5.0, false)
	frame.gold_color = Color(accent.r, accent.g, accent.b, 0.55)
	card.add_child(frame)
	var v: VBoxContainer = _vbox(12)
	card.add_child(v)

	var top: HBoxContainer = _hbox(16)
	v.add_child(top)
	var stage: Control = Control.new()
	stage.custom_minimum_size = Vector2(196, 322)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(stage)
	stage.add_child(MENU_SCRIPT.AstrolabeStageBackdrop.new(Vector2(0.5, 0.44), 0.40, accent, false))
	var pic: TextureRect = TextureRect.new()
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.offset_left = 12.0
	pic.offset_right = -12.0
	pic.offset_top = 6.0
	pic.offset_bottom = -22.0
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture = load("res://assets/portraits/portrait_" + hid + ".png") as Texture2D
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(pic)
	var mini_sprite: TextureRect = TextureRect.new()
	mini_sprite.anchor_left = 1.0
	mini_sprite.anchor_right = 1.0
	mini_sprite.anchor_top = 1.0
	mini_sprite.anchor_bottom = 1.0
	mini_sprite.offset_left = -82.0
	mini_sprite.offset_right = -8.0
	mini_sprite.offset_top = -90.0
	mini_sprite.offset_bottom = -6.0
	mini_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mini_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mini_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mini_sprite.texture = load("res://assets/sprites/hero_" + hid + ".png") as Texture2D
	mini_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(mini_sprite)

	var facts: VBoxContainer = _vbox(8)
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	facts.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(facts)
	var name_row: HBoxContainer = _hbox(10)
	name_row.add_child(_lbl(str(h["name"]), 36, Color(1.0, 0.94, 0.66)))
	name_row.add_child(_lbl("Lv." + str(h["level"]), 24, SUB))
	facts.add_child(name_row)
	facts.add_child(_lbl(str(h["role"]), 26, accent))
	facts.add_child(_pill("战力 " + str(GameState.get_hero_power(hid)), 24, Color(1.0, 0.92, 0.56), Color(0.20, 0.15, 0.07, 0.96), Color(0.98, 0.82, 0.42, 0.90)))
	var hp_row: HBoxContainer = _hbox(8)
	hp_row.add_child(_lbl("HP", 24, MINT))
	hp_row.add_child(_bar(Color(0.24, 0.88, 0.54), 14, hp_val, hp_val))
	hp_row.add_child(_lbl(str(hp_val) + "/" + str(hp_val), 24, Color(0.80, 0.96, 0.86)))
	facts.add_child(hp_row)
	var exp_row: HBoxContainer = _hbox(8)
	exp_row.add_child(_lbl("EXP", 22, Color(0.94, 0.84, 0.56)))
	exp_row.add_child(_bar(Color(0.96, 0.78, 0.34), 10, next_exp, int(h["exp"])))
	exp_row.add_child(_lbl(str(h["exp"]) + "/" + str(next_exp), 22, Color(0.84, 0.88, 0.94)))
	facts.add_child(exp_row)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	facts.add_child(grid)
	for ms: Array in [
		["攻击", str(GameState.get_hero_atk(hid)), Color(1.0, 0.84, 0.46)],
		["防御", str(GameState.get_hero_def(hid)), Color(0.66, 0.86, 1.0)],
		["速度", str(GameState.get_hero_spd(hid)), Color(0.76, 0.96, 0.94)],
		["暴击", str(GameState.get_hero_crit(hid)) + "%", Color(1.0, 0.68, 0.56)],
	]:
		var cell: PanelContainer = PanelContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_theme_stylebox_override("panel", _flat(Color(0.045, 0.060, 0.112, 0.94), Color(0.62, 0.54, 0.36, 0.46), 1, 8, 6, 6))
		var cell_v: VBoxContainer = _vbox(0)
		cell.add_child(cell_v)
		var cl: Label = _lbl(str(ms[0]), 22, Color(0.80, 0.82, 0.90))
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell_v.add_child(cl)
		var cv: Label = _lbl(str(ms[1]), 30, ms[2] as Color)
		cv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell_v.add_child(cv)
		grid.add_child(cell)

	var loadout: PanelContainer = PanelContainer.new()
	loadout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	loadout.add_theme_stylebox_override("panel", _flat(Color(0.045, 0.060, 0.110, 0.92), Color(0.70, 0.60, 0.38, 0.50), 1, 8, 14, 8))
	v.add_child(loadout)
	var load_v: VBoxContainer = _vbox(2)
	loadout.add_child(load_v)
	load_v.add_child(_lbl("✦ 武器：" + str(h["weapon_name"]) + ((" +" + str(wlv)) if wlv > 0 else ""), 24, Color(1.0, 0.88, 0.52)))
	load_v.add_child(_lbl("✦ 饰品：" + str(h["relic_name"]), 24, Color(0.78, 0.88, 1.0)))
	load_v.add_child(_lbl("◆ " + str(h["skill_desc"]), 24, Color(0.82, 0.86, 0.92)))

	var btns: HBoxContainer = _hbox(12)
	btns.custom_minimum_size = Vector2(0, 64)
	v.add_child(btns)
	var to_equip: Button = _btn("❖  更换装备", Vector2(0, 64), 26, Color(0.11, 0.32, 0.42, 0.96), Color(0.46, 0.84, 0.94, 0.90))
	to_equip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btns.add_child(to_equip)
	var cost: int = GameState.get_forge_cost(hid)
	var forge: Button = _btn("★  强化 " + str(cost) + "G", Vector2(0, 64), 26, Color(0.42, 0.28, 0.11, 0.96), Color(0.98, 0.82, 0.42, 0.94))
	forge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btns.add_child(forge)
	return card


# ---------------------------------------------------------------------------
# 远征背包
# ---------------------------------------------------------------------------

const BAG_ORDER: Array[String] = ["star_iron", "dragon_scale", "frost_core", "molten_core", "stardew_vial", "starlight_tea", "forge_roast", "starberry", "astral_compass", "red_iron_map"]


func _tab_bag(body: Control) -> void:
	var column: VBoxContainer = _vbox(12)
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.add_child(column)

	var filters: HBoxContainer = _hbox(10)
	filters.custom_minimum_size = Vector2(0, 60)
	column.add_child(filters)
	for fd: Array in [["all", "✦ 全部物品", true], ["material", "锻造素材", false], ["consumable", "补给消耗", false], ["key", "贵重珍品", false]]:
		var fb: Button = Button.new()
		fb.text = str(fd[1])
		fb.custom_minimum_size = Vector2(226, 60)
		fb.focus_mode = Control.FOCUS_NONE
		fb.add_theme_font_size_override("font_size", 26)
		if _font != null:
			fb.add_theme_font_override("font", _font)
		var on: bool = bool(fd[2])
		fb.add_theme_color_override("font_color", Color(1.0, 0.96, 0.72) if on else SUB)
		var fst: StyleBox = _gloss(Color(0.36, 0.27, 0.13, 0.96) if on else Color(0.11, 0.14, 0.22, 0.94), Color(0.18, 0.13, 0.06, 0.96) if on else Color(0.06, 0.08, 0.14, 0.96), Color(1.0, 0.86, 0.44, 1.0) if on else Color(0.54, 0.52, 0.40, 0.60), 14, 1.8 if on else 1.2, 12, 6)
		for state_name: String in ["normal", "hover", "pressed", "focus"]:
			fb.add_theme_stylebox_override(state_name, fst)
		filters.add_child(fb)
	filters.add_child(_spacer())
	var owned_kinds: int = 0
	var total_qty: int = 0
	for iid: String in BAG_ORDER:
		var q: int = GameState.get_item_count(iid)
		if q > 0:
			owned_kinds += 1
			total_qty += q
	filters.add_child(_pill("收录 %d / %d 种 · 合计 %d 件" % [owned_kinds, BAG_ORDER.size(), total_qty], 24, Color(0.90, 0.86, 0.74), Color(0.055, 0.082, 0.138, 0.94), Color(0.84, 0.72, 0.44, 0.60)))

	var split: HBoxContainer = _hbox(24)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(split)

	var grid_panel: PanelContainer = PanelContainer.new()
	grid_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_panel.size_flags_stretch_ratio = 1.42
	grid_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid_panel.add_theme_stylebox_override("panel", _flat(Color(0.048, 0.072, 0.122, 0.80), Color(0.82, 0.70, 0.42, 0.50), 1, 10, 14, 14))
	split.add_child(grid_panel)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid_panel.add_child(grid)
	for iid: String in BAG_ORDER:
		var meta: Dictionary = GameState.ITEM_CATALOG.get(iid, {}) as Dictionary
		var cnt: int = GameState.get_item_count(iid)
		if meta.is_empty() or (cnt <= 0 and str(meta.get("category", "material")) != "material"):
			continue
		grid.add_child(_bag_slot(iid, meta, cnt, iid == "star_iron"))

	split.add_child(_item_detail("star_iron"))


func _bag_slot(item_id: String, meta: Dictionary, cnt: int, selected: bool) -> Control:
	var rarity: String = str(meta.get("rarity", "common"))
	var r_col: Color = _pm.call("_rarity_color", rarity) as Color
	var slot: PanelContainer = PanelContainer.new()
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st: StyleBoxFlat = _flat(
		Color(0.24, 0.18, 0.09, 0.97) if selected else (Color(0.070, 0.098, 0.158, 0.95) if cnt > 0 else Color(0.048, 0.064, 0.106, 0.80)),
		Color(1.0, 0.89, 0.50, 1.0) if selected else Color(r_col.r, r_col.g, r_col.b, 0.70 if cnt > 0 else 0.32),
		2 if selected else 1, 10, 10, 10)
	slot.add_theme_stylebox_override("panel", st)
	if selected:
		var sel_frame: Control = MENU_SCRIPT.OrnateStarFrame.new(false, 3.0, false)
		sel_frame.gold_color = Color(1.0, 0.90, 0.54, 0.92)
		slot.add_child(sel_frame)
	var v: VBoxContainer = _vbox(4)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	slot.add_child(v)
	var ic: TextureRect = TextureRect.new()
	ic.custom_minimum_size = Vector2(96, 96)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.texture = _pm.call("_load_bag_item_icon", meta) as Texture2D
	ic.modulate = Color(1.0, 1.0, 1.0, 1.0) if cnt > 0 else Color(0.55, 0.60, 0.68, 0.42)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(ic)
	var name_row: HBoxContainer = _hbox(8)
	name_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(name_row)
	name_row.add_child(_lbl(str(meta.get("name", item_id)), 26, r_col if cnt > 0 else Color(0.64, 0.68, 0.76, 0.66)))
	name_row.add_child(_pill("×" + str(cnt), 22, Color(1.0, 0.93, 0.64) if cnt > 0 else Color(0.54, 0.58, 0.66, 0.70), Color(0.05, 0.08, 0.14, 0.94), Color(0.92, 0.78, 0.44, 0.80) if cnt > 0 else Color(0.42, 0.46, 0.54, 0.44)))
	return slot


func _item_detail(item_id: String) -> Control:
	var meta: Dictionary = GameState.ITEM_CATALOG.get(item_id, {}) as Dictionary
	var cnt: int = GameState.get_item_count(item_id)
	var rarity: String = str(meta.get("rarity", "common"))
	var r_col: Color = _pm.call("_rarity_color", rarity) as Color
	var price: int = int(meta.get("sell_price", 0))

	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _flat(Color(0.055, 0.078, 0.134, 0.95), Color(0.88, 0.74, 0.44, 0.80), 1, 10, 18, 14))
	var frame: Control = MENU_SCRIPT.OrnateStarFrame.new(false, 5.0, false)
	frame.gold_color = Color(0.92, 0.78, 0.46, 0.72)
	card.add_child(frame)
	var v: VBoxContainer = _vbox(8)
	card.add_child(v)

	var head: HBoxContainer = _hbox(16)
	head.add_child(_icon_box(str(meta.get("pixel_icon", meta.get("icon", ""))), 120.0, r_col))
	var facts: VBoxContainer = _vbox(6)
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	facts.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(facts)
	facts.add_child(_lbl("✦ " + str(meta.get("name", "")) + " ✦", 36, r_col))
	facts.add_child(_lbl("「" + str(meta.get("epithet", "")) + "」", 24, Color(0.84, 0.78, 0.64)))
	facts.add_child(_pill("%s %s ｜ 持有 ×%d ｜ 估值 %d G" % [str(_pm.call("_rarity_label", rarity)), str(_pm.call("_rarity_stars", rarity)), cnt, price], 24, Color(0.92, 0.88, 0.74), Color(0.042, 0.062, 0.112, 0.94), Color(0.76, 0.66, 0.42, 0.56)))
	v.add_child(head)

	var lore: PanelContainer = PanelContainer.new()
	lore.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lore_st: StyleBoxFlat = _flat(Color(0.042, 0.056, 0.102, 0.94), Color(0.78, 0.66, 0.40, 0.52), 1, 8, 14, 8)
	lore_st.border_width_left = 3
	lore.add_theme_stylebox_override("panel", lore_st)
	lore.add_child(_lbl(str(meta.get("desc", "")), 24, Color(0.92, 0.90, 0.85), true))
	v.add_child(lore)

	var banter: PanelContainer = PanelContainer.new()
	banter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banter.add_theme_stylebox_override("panel", _flat(Color(0.93, 0.88, 0.77, 0.96), Color(0.70, 0.55, 0.32, 0.92), 2, 10, 12, 8))
	v.add_child(banter)
	var banter_row: HBoxContainer = _hbox(12)
	banter.add_child(banter_row)
	var avatar: PanelContainer = PanelContainer.new()
	avatar.custom_minimum_size = Vector2(76, 76)
	avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar.add_theme_stylebox_override("panel", _flat(Color(0.14, 0.16, 0.22, 0.96), Color(0.68, 0.52, 0.26, 0.95), 2, 8, 2, 2))
	var avatar_pic: TextureRect = TextureRect.new()
	avatar_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	avatar_pic.texture = load("res://assets/portraits/portrait_" + str(meta.get("banter_speaker", "mia")) + ".png") as Texture2D
	avatar_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar.add_child(avatar_pic)
	banter_row.add_child(avatar)
	var banter_v: VBoxContainer = _vbox(2)
	banter_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	banter_row.add_child(banter_v)
	var quote: Label = _lbl("“" + str(meta.get("banter_quote", "")) + "”", 22, Color(0.16, 0.14, 0.12), true)
	quote.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	banter_v.add_child(quote)
	var speaker: Label = _lbl("—— " + str(meta.get("banter_name", "")), 22, Color(0.36, 0.30, 0.22))
	speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speaker.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	banter_v.add_child(speaker)

	var usage: VBoxContainer = _vbox(2)
	v.add_child(usage)
	var use_line: Label = _lbl("✦ 用途  " + str(meta.get("usage_short", "")), 22, Color(0.96, 0.86, 0.56))
	use_line.add_theme_constant_override("shadow_offset_y", 0)
	usage.add_child(use_line)
	var get_line: Label = _lbl("✦ 获取  " + str(meta.get("obtain_short", "")), 22, Color(0.80, 0.89, 1.0))
	get_line.add_theme_constant_override("shadow_offset_y", 0)
	usage.add_child(get_line)
	v.add_child(_gap(6))

	var btns: HBoxContainer = _hbox(14)
	btns.custom_minimum_size = Vector2(0, 60)
	btns.size_flags_vertical = Control.SIZE_SHRINK_END
	v.add_child(btns)
	var use_btn: Button = _btn("使用 · 熔炉 / 剧情专用", Vector2(0, 60), 26, Color(0.11, 0.32, 0.42, 0.96), Color(0.46, 0.84, 0.94, 0.90), false)
	use_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btns.add_child(use_btn)
	var sell_btn: Button = _btn("出售  +%d G" % price, Vector2(0, 60), 26, Color(0.52, 0.34, 0.12, 0.98), Color(1.0, 0.86, 0.46, 0.98))
	sell_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btns.add_child(sell_btn)
	return card
