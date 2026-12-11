extends CanvasLayer

# Commercial HD-2D Expedition Menu — Aligned 1:1 to the Confirmed Concept Mockup:
# - Full-screen atmospheric twilight overlay + Top Header Bar + Bottom Keycap Footer
# - Left Hero Pillar: Crown Portrait Switcher + Starry Constellation Card + Large Bust Portrait
#   + Glowing Golden Rune Stone Pedestal + Pixel Sprite + Nameplate + EXP Bar + Dragon Pact Pill
# - Right Folder-Tabbed Main Panel:
#   * Tab 1 ("equip"):  3 Horizontal Slot Cards w/ Compass Watermark + 2 Glossy Action Pills
#                       + Ornate "角色属性" Live Before -> After Diff Card + Bottom Horizontal Armory Card Shelf
#   * Tab 2 ("skills"): Selected Hero Active Skill & Ultimate Showcase (keeps Left Hero Pillar)
#   * Tab 3 ("party"):  Full-Width 3-Column Hero Showcase Cards + Party Power Summary Banner
#   * Tab 4 ("bag"):    Full-Width Expedition Backpack w/ Category Filters & Centered Astrolabe Relic Inspector

# --- Ornate Double-Line Gold Frame with Corner 8-Point Stars ---
class OrnateStarFrame extends Control:
	var gold_color: Color = Color(0.94, 0.80, 0.48, 0.90)
	var draw_stars: bool = true
	var draw_flourish: bool = true
	var inset: float = 5.0

	func _init(stars: bool = true, ins: float = 5.0, flourish: bool = true) -> void:
		draw_stars = stars
		inset = ins
		draw_flourish = flourish
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw_eight_star(c: Vector2, r_outer: float, r_inner: float, col: Color) -> void:
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in range(16):
			var ang: float = float(i) * (TAU / 16.0)
			var r: float = r_outer if (i % 2 == 0) else r_inner
			pts.append(c + Vector2(cos(ang), sin(ang)) * r)
		draw_colored_polygon(pts, col)

	func _draw_corner_flourish(origin: Vector2, sx: float, sy: float, col: Color) -> void:
		var c_bright: Color = Color(1.0, 0.93, 0.68, minf(1.0, col.a + 0.14))
		var c_soft: Color = Color(col.r, col.g, col.b, col.a * 0.62)
		# Stepped ornate filigree L-bracket with subtle beveled corner & inner scroll diamond
		var outer_pts: PackedVector2Array = PackedVector2Array([
			origin + Vector2(sx * 0.0, sy * 24.0),
			origin + Vector2(sx * 0.0, sy * 6.0),
			origin + Vector2(sx * 6.0, sy * 0.0),
			origin + Vector2(sx * 24.0, sy * 0.0),
		])
		draw_polyline(outer_pts, c_bright, 1.8, true)
		var inner_pts: PackedVector2Array = PackedVector2Array([
			origin + Vector2(sx * 5.0, sy * 19.0),
			origin + Vector2(sx * 5.0, sy * 5.0),
			origin + Vector2(sx * 19.0, sy * 5.0),
		])
		draw_polyline(inner_pts, c_soft, 1.1, true)
		# Delicate filigree scroll curls hugging the corner
		draw_arc(origin + Vector2(sx * 12.0, sy * 12.0), 5.5, 0.0, TAU, 16, Color(col.r, col.g, col.b, col.a * 0.38), 1.0, true)
		var d_c: Vector2 = origin + Vector2(sx * 12.0, sy * 12.0)
		var d: PackedVector2Array = PackedVector2Array([
			d_c + Vector2(0.0, -3.2), d_c + Vector2(3.2, 0.0), d_c + Vector2(0.0, 3.2), d_c + Vector2(-3.2, 0.0)
		])
		draw_colored_polygon(d, c_bright)
		# Tiny accent dots along arms
		draw_circle(origin + Vector2(sx * 28.0, sy * 0.0), 1.7, c_soft)
		draw_circle(origin + Vector2(sx * 0.0, sy * 28.0), 1.7, c_soft)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 30.0 or h < 30.0:
			return
		var i: float = inset
		# Outer delicate hairline + inner inset double hairline
		draw_rect(Rect2(i, i, w - i * 2.0, h - i * 2.0), Color(gold_color.r, gold_color.g, gold_color.b, 0.44), false, 1.2)
		draw_rect(Rect2(i + 4.0, i + 4.0, w - (i + 4.0) * 2.0, h - (i + 4.0) * 2.0), Color(gold_color.r, gold_color.g, gold_color.b, 0.16), false, 1.0)
		# Top & bottom subtle center highlight sheen
		draw_line(Vector2(w * 0.28, i), Vector2(w * 0.72, i), Color(1.0, 0.95, 0.78, 0.48), 1.4, true)
		draw_line(Vector2(w * 0.34, h - i), Vector2(w * 0.66, h - i), Color(1.0, 0.92, 0.70, 0.28), 1.1, true)
		if draw_flourish:
			_draw_corner_flourish(Vector2(i, i), 1.0, 1.0, gold_color)
			_draw_corner_flourish(Vector2(w - i, i), -1.0, 1.0, gold_color)
			_draw_corner_flourish(Vector2(i, h - i), 1.0, -1.0, gold_color)
			_draw_corner_flourish(Vector2(w - i, h - i), -1.0, -1.0, gold_color)
		if draw_stars:
			for pt: Vector2 in [
				Vector2(i + 12.0, i + 12.0),
				Vector2(w - i - 12.0, i + 12.0),
				Vector2(i + 12.0, h - i - 12.0),
				Vector2(w - i - 12.0, h - i - 12.0),
			]:
				_draw_eight_star(pt, 7.2, 2.2, Color(1.0, 0.93, 0.66, 0.94))

# --- Radiant Golden Uplight Column & Rising Stardust over the Rune Stone Pedestal ---
class PedestalAuraColumn extends Control:
	var accent_color: Color = Color(1.0, 0.86, 0.44, 1.0)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw_ellipse_fill(c: Vector2, rx: float, ry: float, col: Color, segs: int = 44) -> void:
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in range(segs):
			var ang: float = float(i) * (TAU / float(segs))
			pts.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
		draw_colored_polygon(pts, col)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 40.0 or h < 40.0:
			return
		var cx: float = w * 0.5
		var base_y: float = h * 0.648
		var rx: float = w * 0.27
		var ry: float = rx * 0.28

		# Warm golden glow pooling across the stone rune surface
		_draw_ellipse_fill(Vector2(cx, base_y), rx * 1.25, ry * 1.25, Color(1.0, 0.82, 0.36, 0.14))
		_draw_ellipse_fill(Vector2(cx, base_y - 2.0), rx * 0.90, ry * 0.88, Color(1.0, 0.90, 0.54, 0.24))
		_draw_ellipse_fill(Vector2(cx, base_y - 3.0), rx * 0.54, ry * 0.52, Color(1.0, 0.96, 0.78, 0.30))

		# Layered upward-tapering warm holy light beam cradling the pixel sprite
		for step_i: int in range(6):
			var f: float = float(step_i) / 5.0
			var y0: float = base_y - f * (h * 0.21)
			var y1: float = y0 - (h * 0.045)
			var hw0: float = rx * (0.86 - f * 0.22)
			var hw1: float = rx * (0.80 - f * 0.24)
			var alpha: float = 0.11 * (1.0 - f * 0.72)
			var poly: PackedVector2Array = PackedVector2Array([
				Vector2(cx - hw0, y0), Vector2(cx + hw0, y0),
				Vector2(cx + hw1, y1), Vector2(cx - hw1, y1),
			])
			draw_colored_polygon(poly, Color(accent_color.r, accent_color.g, accent_color.b, alpha))

		# Crisp floating golden rune motes ascending around the pixel hero
		var motes: Array = [
			Vector2(-0.62, -0.05), Vector2(0.58, -0.08), Vector2(-0.38, -0.15),
			Vector2(0.42, -0.17), Vector2(-0.18, -0.22), Vector2(0.24, -0.25),
			Vector2(-0.52, -0.11), Vector2(0.66, -0.03), Vector2(0.05, -0.28),
		]
		for mp: Vector2 in motes:
			var pos: Vector2 = Vector2(cx + mp.x * rx * 1.15, base_y + mp.y * h)
			draw_circle(pos, 3.6, Color(1.0, 0.86, 0.44, 0.20))
			draw_circle(pos, 1.6, Color(1.0, 0.96, 0.76, 0.85))

# --- Top-Left Starburst Crest Emblem beside "碎星远征" ---
class CrestEmblemIcon extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(32, 32)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.44
		draw_circle(c, r + 2.0, Color(1.0, 0.84, 0.42, 0.14))
		draw_circle(c, r * 0.82, Color(0.09, 0.13, 0.22, 0.95))
		draw_arc(c, r, 0.0, TAU, 32, Color(0.98, 0.84, 0.48, 0.94), 1.6, true)
		draw_arc(c, r * 0.72, 0.0, TAU, 24, Color(0.96, 0.82, 0.48, 0.42), 1.0, true)
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in range(16):
			var ang: float = float(i) * (TAU / 16.0)
			var rad: float = r * (0.96 if i % 2 == 0 else 0.34)
			pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
		draw_colored_polygon(pts, Color(1.0, 0.92, 0.62, 0.98))
		draw_circle(c, r * 0.22, Color(0.18, 0.30, 0.48, 0.95))
		draw_circle(c, r * 0.12, Color(1.0, 0.96, 0.80, 1.0))

# --- Gilded Diamond Wing Arrow for Hero Switcher ---
class GildedWingArrow extends Control:
	var dir: float = -1.0

	func _init(direction: float = -1.0) -> void:
		dir = direction
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var pts: PackedVector2Array = PackedVector2Array([
			c + Vector2(dir * 9.0, 0.0),
			c + Vector2(-dir * 4.0, -8.5),
			c + Vector2(-dir * 1.0, 0.0),
			c + Vector2(-dir * 4.0, 8.5),
		])
		draw_colored_polygon(pts, Color(0.96, 0.82, 0.46, 0.95))
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(1.0, 0.95, 0.76, 0.95), 1.1, true)

# --- Glowing Golden Rune Stone Pedestal (matches Hero Pillar mockup) ---
class RunePedestalStage extends Control:
	var accent_color: Color = Color(0.98, 0.82, 0.44, 1.0)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw_ellipse_fill(c: Vector2, rx: float, ry: float, col: Color, segs: int = 48) -> void:
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in range(segs):
			var ang: float = float(i) * (TAU / float(segs))
			pts.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
		draw_colored_polygon(pts, col)

	func _draw_ellipse_ring(c: Vector2, rx: float, ry: float, col: Color, width: float = 1.6, segs: int = 48) -> void:
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in range(segs + 1):
			var ang: float = float(i) * (TAU / float(segs))
			pts.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
		draw_polyline(pts, col, width, true)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 40.0 or h < 20.0:
			return
		var cx: float = w * 0.5
		var cy: float = h * 0.54
		var rx: float = minf(w * 0.46, 132.0)
		var ry: float = rx * 0.29

		# Soft upward golden light aura column behind the pixel sprite
		for layer_i: int in range(4):
			var f: float = float(layer_i) / 3.0
			var aura_col: Color = Color(accent_color.r, accent_color.g, accent_color.b, 0.09 * (1.0 - f * 0.6))
			_draw_ellipse_fill(Vector2(cx, cy - 8.0 - f * 18.0), rx * (0.76 - f * 0.12), ry * (0.95 + f * 0.35), aura_col)

		# Ground drop shadow under stone plinth
		_draw_ellipse_fill(Vector2(cx, cy + 16.0), rx * 1.08, ry * 1.05, Color(0.01, 0.02, 0.04, 0.72))

		# Stepped carved stone pedestal cylinder
		_draw_ellipse_fill(Vector2(cx, cy + 11.0), rx * 1.02, ry * 1.0, Color(0.16, 0.19, 0.24, 0.96))
		draw_rect(Rect2(cx - rx * 1.02, cy + 3.0, rx * 2.04, 9.0), Color(0.20, 0.23, 0.29, 0.96), true)
		_draw_ellipse_fill(Vector2(cx, cy + 3.0), rx * 1.02, ry * 0.96, Color(0.28, 0.30, 0.34, 0.98))
		_draw_ellipse_ring(Vector2(cx, cy + 3.0), rx * 1.02, ry * 0.96, Color(0.58, 0.56, 0.48, 0.65), 1.4)

		# Upper glowing rune platform
		_draw_ellipse_fill(Vector2(cx, cy - 1.0), rx * 0.88, ry * 0.82, Color(0.24, 0.24, 0.26, 0.98))
		_draw_ellipse_fill(Vector2(cx, cy - 1.0), rx * 0.82, ry * 0.74, Color(accent_color.r, accent_color.g, accent_color.b, 0.22))
		_draw_ellipse_fill(Vector2(cx, cy - 1.0), rx * 0.56, ry * 0.50, Color(1.0, 0.94, 0.68, 0.24))

		# Concentric glowing golden rune rings + radial ticks
		_draw_ellipse_ring(Vector2(cx, cy - 1.0), rx * 0.85, ry * 0.78, Color(1.0, 0.88, 0.52, 0.92), 2.0)
		_draw_ellipse_ring(Vector2(cx, cy - 1.0), rx * 0.64, ry * 0.58, Color(1.0, 0.92, 0.64, 0.76), 1.4)
		_draw_ellipse_ring(Vector2(cx, cy - 1.0), rx * 0.42, ry * 0.38, Color(1.0, 0.95, 0.76, 0.56), 1.0)
		for k: int in range(12):
			var ang: float = float(k) * (TAU / 12.0)
			var p0: Vector2 = Vector2(cx + cos(ang) * rx * 0.64, cy - 1.0 + sin(ang) * ry * 0.58)
			var p1: Vector2 = Vector2(cx + cos(ang) * rx * 0.85, cy - 1.0 + sin(ang) * ry * 0.78)
			draw_line(p0, p1, Color(1.0, 0.90, 0.56, 0.72), 1.3, true)

# --- Subtle Compass Rose Watermark on the Right Side of Equipment Slot Cards ---
class SlotCompassWatermark extends Control:
	var active: bool = false

	func _init(is_active: bool = false) -> void:
		active = is_active
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 80.0 or h < 40.0:
			return
		var c: Vector2 = Vector2(w - 50.0, h * 0.5)
		var r: float = minf(h * 0.44, 34.0)
		var col: Color = Color(1.0, 0.88, 0.50, 0.32) if active else Color(0.76, 0.82, 0.92, 0.10)
		var col_hi: Color = Color(1.0, 0.95, 0.72, 0.68) if active else Color(0.82, 0.86, 0.94, 0.18)
		if active:
			draw_circle(c, r * 1.45, Color(1.0, 0.82, 0.36, 0.09))
			draw_circle(c, r * 0.92, Color(1.0, 0.88, 0.50, 0.14))
			draw_circle(c, r * 0.44, Color(1.0, 0.96, 0.78, 0.24))
		draw_arc(c, r, 0.0, TAU, 36, col, 1.1, true)
		draw_arc(c, r * 0.64, 0.0, TAU, 28, Color(col.r, col.g, col.b, col.a * 0.72), 0.9, true)
		for k: int in range(8):
			var ang: float = float(k) * (TAU / 8.0)
			var len_r: float = r * (1.26 if k % 2 == 0 else 0.82)
			draw_line(c, c + Vector2(cos(ang), sin(ang)) * len_r, col_hi if k % 2 == 0 else col, 1.3 if k % 2 == 0 else 0.8, true)
		draw_circle(c, 3.2, col_hi)
		# Radiant 4-point star diamond indicator on the left edge when active
		if active:
			var lp: Vector2 = Vector2(2.0, h * 0.5)
			draw_circle(lp, 9.0, Color(1.0, 0.86, 0.44, 0.22))
			var d: PackedVector2Array = PackedVector2Array([
				lp + Vector2(0.0, -7.5), lp + Vector2(7.5, 0.0), lp + Vector2(0.0, 7.5), lp + Vector2(-7.5, 0.0)
			])
			draw_colored_polygon(d, Color(1.0, 0.94, 0.66, 1.0))

# --- Centered Astrolabe Halo for Relic Inspector & Party Cards ---
class AstrolabeStageBackdrop extends Control:
	var center_ratio: Vector2 = Vector2(0.5, 0.5)
	var radius_scale: float = 0.44
	var accent_color: Color = Color(0.96, 0.82, 0.46, 1.0)
	var draw_horizon: bool = true

	func _init(c_ratio: Vector2 = Vector2(0.5, 0.5), r_scale: float = 0.44, accent: Color = Color(0.96, 0.82, 0.46, 1.0), horizon: bool = true) -> void:
		center_ratio = c_ratio
		radius_scale = r_scale
		accent_color = accent
		draw_horizon = horizon
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var c: Vector2 = Vector2(size.x * center_ratio.x, size.y * center_ratio.y)
		var r: float = minf(size.x, size.y) * radius_scale
		if r < 14.0:
			return
		draw_circle(c, r + 12.0, Color(accent_color.r, accent_color.g, accent_color.b, 0.06))
		draw_circle(c, r + 3.0, Color(0.04, 0.06, 0.11, 0.84))
		draw_arc(c, r, 0.0, TAU, 56, Color(accent_color.r, accent_color.g, accent_color.b, 0.78), 1.6, true)
		draw_arc(c, r - 6.0, 0.0, TAU, 56, Color(accent_color.r, accent_color.g, accent_color.b, 0.28), 1.0, true)
		for k: int in range(12):
			var ang: float = float(k) * (TAU / 12.0)
			var major: bool = (k % 3 == 0)
			var p0: Vector2 = c + Vector2(cos(ang), sin(ang)) * (r - (6.0 if major else 3.5))
			var p1: Vector2 = c + Vector2(cos(ang), sin(ang)) * (r + (5.0 if major else 2.0))
			draw_line(p0, p1, Color(1.0, 0.92, 0.62, 0.85 if major else 0.36), 1.5 if major else 1.0, true)
		if draw_horizon:
			var gy: float = size.y - 6.0
			draw_line(Vector2(14.0, gy), Vector2(size.x - 14.0, gy), Color(accent_color.r, accent_color.g, accent_color.b, 0.30), 1.2, true)

# --- Golden Crown Badge drawn atop the active Hero Portrait Tab ---
class CrownBadge extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(26, 14)

	func _draw() -> void:
		var cx: float = size.x * 0.5
		var by: float = size.y - 1.0
		var pts: PackedVector2Array = PackedVector2Array([
			Vector2(cx - 10.0, by),
			Vector2(cx - 12.0, by - 9.0),
			Vector2(cx - 5.0, by - 5.0),
			Vector2(cx, by - 12.0),
			Vector2(cx + 5.0, by - 5.0),
			Vector2(cx + 12.0, by - 9.0),
			Vector2(cx + 10.0, by),
		])
		draw_colored_polygon(pts, Color(1.0, 0.88, 0.44, 1.0))
		draw_polyline(pts, Color(0.55, 0.36, 0.10, 0.90), 1.0, true)

# --- Gloss Highlight for Progress Bars ---
class GlossBarOverlay extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 12.0 or h < 4.0:
			return
		draw_rect(Rect2(2.0, 1.0, w - 4.0, h * 0.44), Color(1.0, 1.0, 1.0, 0.24), true)

var _root: Control
var _gold_pill_lbl: Label
var _iron_pill_lbl: Label
var _status_lbl: Label

# Master 2-Column Layout
var _left_pillar: VBoxContainer
var _right_col: VBoxContainer
var _tab_equip_btn: Button
var _tab_skills_btn: Button
var _tab_party_btn: Button
var _tab_bag_btn: Button

# Left Hero Pillar Nodes
var _equip_hero_bar: HBoxContainer
var _equip_hero_portrait: TextureRect
var _equip_hero_sprite: TextureRect
var _equip_hero_name_lbl: Label
var _equip_hero_lv_lbl: Label
var _equip_exp_bar: ProgressBar
var _equip_exp_lbl: Label
var _dragon_pact_lbl: Label

# Right Panel Views
var _equip_panel: VBoxContainer
var _skills_panel: VBoxContainer
var _party_panel: VBoxContainer
var _bag_panel: VBoxContainer

# Equipment Tab Nodes
var _equip_hero_id: String = "ash"
var _equip_slot: String = "weapon" # "weapon" | "armor" | "relic"
var _equip_page: int = 0
var _hovered_equip_id: String = ""
var _equip_slots_box: VBoxContainer
var _equip_auto_btn: Button
var _equip_forge_btn: Button
var _stat_cur_lbls: Dictionary = {}
var _stat_arrow_lbls: Dictionary = {}
var _stat_new_lbls: Dictionary = {}
var _equip_list_title: Label
var _equip_page_lbl: Label
var _equip_prev_page_btn: Button
var _equip_next_page_btn: Button
var _equip_list_box: HBoxContainer
var _gloss_shader: Shader
var _feather_shader: Shader
var _gloss_style_cache: Dictionary = {}

# Skills Tab Nodes
var _skills_header_lbl: Label
var _skills_cards_box: VBoxContainer

# Party Tab Nodes
var _party_cards_row: HBoxContainer
var _party_summary_lbl: Label

# Backpack Tab Nodes
var _bag_grid: GridContainer
var _bag_filter_btns: Dictionary = {}
var _bag_category: String = "all"
var _bag_summary_lbl: Label
var _selected_item_id: String = "star_iron"
var _detail_icon: TextureRect
var _detail_name: Label
var _detail_epithet: Label
var _detail_rarity_lbl: Label
var _detail_qty_lbl: Label
var _detail_price_lbl: Label
var _detail_desc: Label
var _detail_banter_card: PanelContainer
var _detail_banter_avatar: TextureRect
var _detail_banter_quote: Label
var _detail_banter_speaker: Label
var _detail_usage_lbl: Label
var _detail_obtain_lbl: Label
var _btn_use_item: Button
var _btn_sell_item: Button

var _font: Font
var _portraits: Dictionary = {}
var _hero_sprites: Dictionary = {}
var _icon_cache: Dictionary = {}
var _sfx: SfxManager
var _is_open: bool = false
var _active_tab: String = "equip" # "equip" | "skills" | "party" | "bag"
# Phones lay the canvas out on about 818 rows (display/window/stretch/scale.mobile, 1080 on
# desktop). The desktop frame leaves the equipment shelf too little room there, so it is tightened.
var _short_canvas: bool = false
var _touch: bool = false

func _ready() -> void:
	layer = 30
	_sfx = SfxManager.new()
	add_child(_sfx)
	if ResourceLoader.exists("res://assets/fonts/classical_serif.tres"):
		_font = load("res://assets/fonts/classical_serif.tres") as Font
	if ResourceLoader.exists("res://shaders/hd2d_ui_gloss_panel.gdshader"):
		_gloss_shader = load("res://shaders/hd2d_ui_gloss_panel.gdshader") as Shader
	if ResourceLoader.exists("res://shaders/hd2d_ui_portrait_feather.gdshader"):
		_feather_shader = load("res://shaders/hd2d_ui_portrait_feather.gdshader") as Shader
	for id: String in ["ash", "lyra", "mia", "baldo", "luna"]:
		var p: String = "res://assets/portraits/portrait_" + id + ".png"
		if ResourceLoader.exists(p):
			_portraits[id] = load(p) as Texture2D
		var sp: String = "res://assets/sprites/hero_" + id + ".png"
		if ResourceLoader.exists(sp):
			_hero_sprites[id] = load(sp) as Texture2D
	_sync_layout_mode()
	_root.visible = false

## The frame depends on the canvas and on whether there is a keyboard. Both are settled once the
## window exists, so re-check when opening in case either changed after startup (touch preview
## toggled with F10, window resized) and rebuild for the new mode.
func _sync_layout_mode() -> void:
	var short: bool = get_viewport().get_visible_rect().size.y < 940.0
	var touch: bool = _touch_layout()
	if _root != null and short == _short_canvas and touch == _touch:
		return
	_short_canvas = short
	_touch = touch
	if _root != null:
		remove_child(_root)
		_root.queue_free()
	_build_ui()

## True where there is no keyboard to hint at: phones, and the desktop touch preview (F10).
func _touch_layout() -> bool:
	if OS.has_feature("mobile") or DisplayServer.is_touchscreen_available():
		return true
	var touch_ui: Node = get_node_or_null("/root/MobileTouchOverlay")
	return touch_ui != null and bool(touch_ui.get("mobile_active"))

func _get_recruited_ids() -> Array[String]:
	var ids: Array[String] = []
	for hid: String in ["ash", "lyra", "mia", "baldo", "luna"]:
		if GameState.party.has(hid) and bool(GameState.party[hid]["recruited"]):
			ids.append(hid)
	return ids

func _cycle_hero(dir: int) -> void:
	var ids: Array[String] = _get_recruited_ids()
	if ids.size() <= 1:
		return
	var idx: int = ids.find(_equip_hero_id)
	if idx < 0:
		idx = 0
	_equip_hero_id = ids[(idx + dir + ids.size()) % ids.size()]
	_hovered_equip_id = ""
	_refresh_ui()

func _unhandled_input(event: InputEvent) -> void:
	var cur: Node = get_tree().current_scene
	if cur != null and cur.scene_file_path.ends_with("title_screen.tscn"):
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_TAB:
				if _is_open and _active_tab == "party":
					toggle_menu()
				else:
					open_tab("party")
				get_viewport().set_input_as_handled()
			elif ke.physical_keycode == KEY_C:
				if _is_open and _active_tab == "equip":
					toggle_menu()
				else:
					open_tab("equip")
				get_viewport().set_input_as_handled()
			elif ke.physical_keycode == KEY_B or ke.physical_keycode == KEY_I:
				if _is_open and _active_tab == "bag":
					toggle_menu()
				else:
					open_tab("bag")
				get_viewport().set_input_as_handled()
			elif _is_open and ke.physical_keycode == KEY_Q:
				_cycle_hero(-1)
				get_viewport().set_input_as_handled()
			elif _is_open and ke.physical_keycode == KEY_E:
				_cycle_hero(1)
				get_viewport().set_input_as_handled()
			elif _is_open and _active_tab == "equip" and ke.physical_keycode == KEY_F:
				_do_forge_upgrade()
				get_viewport().set_input_as_handled()
			elif _is_open and ke.physical_keycode == KEY_ESCAPE:
				toggle_menu()
				get_viewport().set_input_as_handled()

func open_tab(tab_name: String) -> void:
	_sync_layout_mode()
	var was_open: bool = _is_open
	_active_tab = tab_name
	_hovered_equip_id = ""
	_is_open = true
	_root.visible = true
	_refresh_ui()
	if not was_open:
		_root.modulate.a = 0.0
		var tw: Tween = create_tween()
		tw.tween_property(_root, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func toggle_menu() -> void:
	_sync_layout_mode()
	_is_open = not _is_open
	_root.visible = _is_open
	if _sfx != null:
		if _is_open:
			_sfx.play_menu_open()
		else:
			_sfx.play_ui_move()
	if _is_open:
		_hovered_equip_id = ""
		_refresh_ui()
		_root.modulate.a = 0.0
		var tw: Tween = create_tween()
		tw.tween_property(_root, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _load_icon(path: String) -> Texture2D:
	if path == "":
		return null
	if _icon_cache.has(path):
		return _icon_cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path) as Texture2D
		_icon_cache[path] = tex
		return tex
	return null

func _make_filigree_ninepatch(large: bool = true) -> Control:
	var tex_path: String = "res://assets/ui/ui_frame_gold_filigree.png" if large else "res://assets/ui/ui_frame_gold_filigree_sm.png"
	var tex: Texture2D = _load_icon(tex_path)
	if tex == null:
		return OrnateStarFrame.new(large, 6.0)
	var np: NinePatchRect = NinePatchRect.new()
	np.texture = tex
	np.draw_center = false
	np.mouse_filter = Control.MOUSE_FILTER_IGNORE
	np.set_anchors_preset(Control.PRESET_FULL_RECT)
	var pm: int = 132 if large else 83
	np.patch_margin_left = pm
	np.patch_margin_right = pm
	np.patch_margin_top = pm
	np.patch_margin_bottom = pm
	np.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
	np.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
	return np

func _hero_accent(hid: String) -> Color:
	if hid == "ash":
		return Color(0.98, 0.82, 0.44, 1.0)
	if hid == "lyra":
		return Color(0.56, 0.84, 1.0, 1.0)
	if hid == "mia":
		return Color(0.52, 0.94, 0.72, 1.0)
	if hid == "baldo":
		return Color(1.0, 0.64, 0.36, 1.0)
	return Color(0.76, 0.88, 1.0, 1.0)

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_root)

	# Full-screen translucent twilight atmosphere veil over the live 3D scene (lets bridge lights bleed through clearly like mockup)
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.022, 0.032, 0.056, 0.62)
	_root.add_child(bg)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_v.add_theme_constant_override("separation", 0)
	_root.add_child(root_v)

	# =========================================================
	# 1. FULL-WIDTH TOP HEADER BAR (matches mockup top bar)
	# =========================================================
	var top_bar: PanelContainer = PanelContainer.new()
	top_bar.custom_minimum_size = Vector2(0, 56)
	var tb_st: StyleBoxFlat = StyleBoxFlat.new()
	tb_st.bg_color = Color(0.035, 0.050, 0.088, 0.86)
	tb_st.border_color = Color(0.92, 0.78, 0.44, 0.52)
	tb_st.border_width_bottom = 1
	tb_st.content_margin_left = 48
	tb_st.content_margin_right = 48
	tb_st.content_margin_top = 8
	tb_st.content_margin_bottom = 8
	top_bar.add_theme_stylebox_override("panel", tb_st)
	root_v.add_child(top_bar)

	var tb_h: HBoxContainer = HBoxContainer.new()
	tb_h.add_theme_constant_override("separation", 12)
	top_bar.add_child(tb_h)

	tb_h.add_child(CrestEmblemIcon.new())
	tb_h.add_child(_make_lbl("碎星远征", 26, Color(0.99, 0.90, 0.58, 1.0)))

	var top_sp: Control = Control.new()
	top_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tb_h.add_child(top_sp)

	var gold_pill: PanelContainer = PanelContainer.new()
	gold_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gold_pill.add_theme_stylebox_override("panel", _make_gloss_box_style(
		Color(0.11, 0.13, 0.20, 0.94), Color(0.05, 0.06, 0.11, 0.96),
		Color(0.94, 0.78, 0.40, 0.82), 16, 1.5, 14, 5, Color(0.11, 0.13, 0.20, 0.94), 0.0, 0.22
	))
	_gold_pill_lbl = _make_lbl("● 星币 240 G", 17, Color(1.0, 0.91, 0.56, 1.0))
	gold_pill.add_child(_gold_pill_lbl)
	tb_h.add_child(gold_pill)

	var iron_pill: PanelContainer = PanelContainer.new()
	iron_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	iron_pill.add_theme_stylebox_override("panel", _make_gloss_box_style(
		Color(0.09, 0.13, 0.22, 0.94), Color(0.04, 0.06, 0.12, 0.96),
		Color(0.60, 0.78, 0.98, 0.76), 16, 1.5, 14, 5, Color(0.09, 0.13, 0.22, 0.94), 0.0, 0.22
	))
	_iron_pill_lbl = _make_lbl("✦ 星陨铁 ×2", 17, Color(0.86, 0.95, 1.0, 1.0))
	iron_pill.add_child(_iron_pill_lbl)
	tb_h.add_child(iron_pill)

	# Without a keyboard the header carries a full-size way out instead of the footer key hints.
	if _touch:
		var back_btn: Button = _make_btn("◂  返回", 148, 48, 20)
		back_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		back_btn.pressed.connect(toggle_menu)
		tb_h.add_child(back_btn)

	# =========================================================
	# 2. MAIN WORKSPACE AREA (Balanced breathing margins around center stage)
	# =========================================================
	var work_margin: MarginContainer = MarginContainer.new()
	work_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	work_margin.add_theme_constant_override("margin_left", 44 if _short_canvas else 74)
	work_margin.add_theme_constant_override("margin_right", 44 if _short_canvas else 74)
	work_margin.add_theme_constant_override("margin_top", 10 if _short_canvas else 22)
	work_margin.add_theme_constant_override("margin_bottom", 12 if _short_canvas else 26)
	root_v.add_child(work_margin)

	var master_h: HBoxContainer = HBoxContainer.new()
	master_h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	master_h.add_theme_constant_override("separation", 24)
	work_margin.add_child(master_h)

	# --- LEFT COLUMN: HERO PILLAR (~34.5% width) ---
	_left_pillar = VBoxContainer.new()
	_left_pillar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_pillar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_left_pillar.size_flags_stretch_ratio = 0.345
	_left_pillar.add_theme_constant_override("separation", 0)
	master_h.add_child(_left_pillar)

	# Top Hero Portrait Switcher nestled directly atop Left Hero Card (< [Ash👑] [Lyra] [Mia] >)
	var hero_nav: HBoxContainer = HBoxContainer.new()
	hero_nav.alignment = BoxContainer.ALIGNMENT_CENTER
	hero_nav.custom_minimum_size = Vector2(0, 60 if _short_canvas else 88)
	hero_nav.add_theme_constant_override("separation", 10)
	_left_pillar.add_child(hero_nav)

	var prev_btn: Button = _make_arrow_btn("◀")
	prev_btn.pressed.connect(func() -> void: _cycle_hero(-1))
	hero_nav.add_child(prev_btn)

	_equip_hero_bar = HBoxContainer.new()
	_equip_hero_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_equip_hero_bar.add_theme_constant_override("separation", 10)
	hero_nav.add_child(_equip_hero_bar)

	var next_btn: Button = _make_arrow_btn("▶")
	next_btn.pressed.connect(func() -> void: _cycle_hero(1))
	hero_nav.add_child(next_btn)

	# Ornate Starry Hero Showcase Card (ONLY card using heavy 9-slice filigree frame)
	var hero_card: PanelContainer = PanelContainer.new()
	hero_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var hc_st: StyleBoxFlat = _make_style(Color(0.055, 0.080, 0.145, 0.94), Color(0.0, 0.0, 0.0, 0.0), 0)
	hc_st.set_corner_radius_all(3)
	hc_st.content_margin_left = 0
	hc_st.content_margin_right = 0
	hc_st.content_margin_top = 0
	hc_st.content_margin_bottom = 0
	hc_st.shadow_color = Color(0.0, 0.0, 0.0, 0.64)
	hc_st.shadow_size = 26
	hero_card.add_theme_stylebox_override("panel", hc_st)
	_left_pillar.add_child(hero_card)

	var hero_stage: Control = Control.new()
	hero_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero_stage.clip_contents = true
	hero_card.add_child(hero_stage)

	var hero_bg: ColorRect = ColorRect.new()
	hero_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	hero_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_bg.color = Color(0.06, 0.09, 0.16, 0.96)
	if ResourceLoader.exists("res://shaders/hd2d_ui_hero_card_bg.gdshader"):
		var hm: ShaderMaterial = ShaderMaterial.new()
		hm.shader = load("res://shaders/hd2d_ui_hero_card_bg.gdshader") as Shader
		hero_bg.material = hm
	hero_stage.add_child(hero_bg)

	# 1) Large Centered Bust Portrait with smooth bottom edge feathering shader (no hard horizontal cut!)
	_equip_hero_portrait = TextureRect.new()
	_equip_hero_portrait.anchor_left = 0.04
	_equip_hero_portrait.anchor_right = 0.96
	_equip_hero_portrait.anchor_top = 0.03
	_equip_hero_portrait.anchor_bottom = 0.72
	_equip_hero_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_equip_hero_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if _feather_shader != null:
		var fmat: ShaderMaterial = ShaderMaterial.new()
		fmat.shader = _feather_shader
		fmat.set_shader_parameter(&"fade_start", 0.64)
		fmat.set_shader_parameter(&"fade_end", 0.96)
		fmat.set_shader_parameter(&"warm_rim", 0.12)
		_equip_hero_portrait.material = fmat
	hero_stage.add_child(_equip_hero_portrait)

	# 2) Compact Glowing Golden Rune Stone Pedestal
	var ped_tex: Texture2D = _load_icon("res://assets/ui/ui_rune_pedestal.png")
	if ped_tex != null:
		var pedestal_img: TextureRect = TextureRect.new()
		pedestal_img.texture = ped_tex
		pedestal_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pedestal_img.anchor_left = 0.13
		pedestal_img.anchor_right = 0.87
		pedestal_img.anchor_top = 0.545
		pedestal_img.anchor_bottom = 0.765
		pedestal_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pedestal_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hero_stage.add_child(pedestal_img)
	else:
		var pedestal: RunePedestalStage = RunePedestalStage.new()
		pedestal.anchor_left = 0.13
		pedestal.anchor_right = 0.87
		pedestal.anchor_top = 0.545
		pedestal.anchor_bottom = 0.765
		hero_stage.add_child(pedestal)

	# 2.5) Luminous Golden Uplight Beam & Floating Stardust cradling the sprite
	hero_stage.add_child(PedestalAuraColumn.new())

	# 3) Crisp Pixel Sprite standing atop the glowing rune pedestal
	_equip_hero_sprite = TextureRect.new()
	_equip_hero_sprite.anchor_left = 0.34
	_equip_hero_sprite.anchor_right = 0.66
	_equip_hero_sprite.anchor_top = 0.445
	_equip_hero_sprite.anchor_bottom = 0.680
	_equip_hero_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_equip_hero_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_equip_hero_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero_stage.add_child(_equip_hero_sprite)

	# 4) Compact Bevelled Diamond-Tipped Nameplate Plaque
	var name_plaque: Control = Control.new()
	name_plaque.anchor_left = 0.09
	name_plaque.anchor_right = 0.91
	name_plaque.anchor_top = 0.728
	name_plaque.anchor_bottom = 0.840
	hero_stage.add_child(name_plaque)

	var np_tex: Texture2D = _load_icon("res://assets/ui/ui_nameplate_gold.png")
	if np_tex != null:
		var np_bg: TextureRect = TextureRect.new()
		np_bg.texture = np_tex
		np_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		np_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		np_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		np_bg.stretch_mode = TextureRect.STRETCH_SCALE
		name_plaque.add_child(np_bg)
	else:
		var np_fb: PanelContainer = PanelContainer.new()
		np_fb.set_anchors_preset(Control.PRESET_FULL_RECT)
		np_fb.add_theme_stylebox_override("panel", _make_style(Color(0.095, 0.130, 0.210, 0.96), Color(0.95, 0.82, 0.46, 0.95), 2))
		name_plaque.add_child(np_fb)

	var np_v: VBoxContainer = VBoxContainer.new()
	np_v.set_anchors_preset(Control.PRESET_FULL_RECT)
	np_v.alignment = BoxContainer.ALIGNMENT_CENTER
	np_v.add_theme_constant_override("separation", 0)
	name_plaque.add_child(np_v)
	_equip_hero_name_lbl = _make_lbl("艾什 · 碎星剑士", 21, Color(1.0, 0.95, 0.74, 1.0))
	_equip_hero_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_equip_hero_lv_lbl = _make_lbl("Lv.1", 15, Color(0.88, 0.92, 0.98, 0.96))
	_equip_hero_lv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	np_v.add_child(_equip_hero_name_lbl)
	np_v.add_child(_equip_hero_lv_lbl)

	# 5) Compact Centered Golden EXP Progress Row
	var exp_row: HBoxContainer = HBoxContainer.new()
	exp_row.anchor_left = 0.20
	exp_row.anchor_right = 0.80
	exp_row.anchor_top = 0.854
	exp_row.anchor_bottom = 0.892
	exp_row.add_theme_constant_override("separation", 8)
	hero_stage.add_child(exp_row)
	exp_row.add_child(_make_lbl("EXP", 14, Color(0.94, 0.86, 0.64, 0.96)))

	var exp_wrap: Control = Control.new()
	exp_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exp_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	exp_wrap.custom_minimum_size = Vector2(0, 16)
	exp_row.add_child(exp_wrap)

	_equip_exp_bar = _make_progress_bar(Color(0.98, 0.76, 0.28, 1.0), 16)
	_equip_exp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	exp_wrap.add_child(_equip_exp_bar)

	_equip_exp_lbl = _make_lbl("0/120", 12, Color(1.0, 0.98, 0.92, 0.98))
	_equip_exp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_equip_exp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_equip_exp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	exp_wrap.add_child(_equip_exp_lbl)

	# 6) Glossy Teal Dragon Pact Badge Pill
	var dp_center: CenterContainer = CenterContainer.new()
	dp_center.anchor_left = 0.16
	dp_center.anchor_right = 0.84
	dp_center.anchor_top = 0.902
	dp_center.anchor_bottom = 0.962
	hero_stage.add_child(dp_center)
	var dp_pill: PanelContainer = PanelContainer.new()
	dp_pill.add_theme_stylebox_override("panel", _make_gloss_box_style(
		Color(0.14, 0.44, 0.56, 0.96), Color(0.06, 0.20, 0.30, 0.96),
		Color(0.48, 0.88, 0.98, 0.90), 14, 1.5, 16, 4, Color(0.14, 0.44, 0.56, 0.96), 0.0, 0.34
	))
	_dragon_pact_lbl = _make_lbl("✦ 龙契未觉醒", 14, Color(0.88, 0.98, 1.0, 1.0))
	dp_pill.add_child(_dragon_pact_lbl)
	dp_center.add_child(dp_pill)

	# Overlay hand-painted 9-slice Art Nouveau gold filigree frame ONLY on hero card
	hero_stage.add_child(_make_filigree_ninepatch(true))

	# --- RIGHT COLUMN: 4 ATTACHED COMPACT FOLDER TABS + ORNATE DOUBLE-GOLD PANEL (~65.5% width) ---
	_right_col = VBoxContainer.new()
	_right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_col.size_flags_stretch_ratio = 0.655
	_right_col.add_theme_constant_override("separation", 0)
	master_h.add_child(_right_col)

	# Compact Folder Tab Strip nestled flush on top of the Right Panel
	var tab_margin: MarginContainer = MarginContainer.new()
	tab_margin.add_theme_constant_override("margin_top", 10 if _short_canvas else 44)
	tab_margin.add_theme_constant_override("margin_left", 16 if _short_canvas else 32)
	tab_margin.add_theme_constant_override("margin_right", 16 if _short_canvas else 32)
	_right_col.add_child(tab_margin)

	var tab_row: HBoxContainer = HBoxContainer.new()
	tab_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_row.add_theme_constant_override("separation", 10)
	tab_margin.add_child(tab_row)

	_tab_equip_btn = _make_folder_tab_btn("装备配置")
	_tab_skills_btn = _make_folder_tab_btn("技能奥义")
	_tab_party_btn = _make_folder_tab_btn("编队总览")
	_tab_bag_btn = _make_folder_tab_btn("远征背包")
	_tab_equip_btn.pressed.connect(func() -> void: open_tab("equip"))
	_tab_skills_btn.pressed.connect(func() -> void: open_tab("skills"))
	_tab_party_btn.pressed.connect(func() -> void: open_tab("party"))
	_tab_bag_btn.pressed.connect(func() -> void: open_tab("bag"))
	tab_row.add_child(_tab_equip_btn)
	tab_row.add_child(_tab_skills_btn)
	tab_row.add_child(_tab_party_btn)
	tab_row.add_child(_tab_bag_btn)

	# Main Right Panel Container (Ornate Filigree-Corner Double-Gold Frame matching Mockup!)
	var right_card: PanelContainer = PanelContainer.new()
	right_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rc_st: StyleBoxFlat = _make_style(Color(0.056, 0.080, 0.138, 0.90), Color(0.90, 0.76, 0.44, 0.72), 2)
	rc_st.set_corner_radius_all(6)
	rc_st.content_margin_left = 0
	rc_st.content_margin_right = 0
	rc_st.content_margin_top = 0
	rc_st.content_margin_bottom = 0
	rc_st.shadow_color = Color(0.0, 0.0, 0.0, 0.60)
	rc_st.shadow_size = 26
	right_card.add_theme_stylebox_override("panel", rc_st)
	_right_col.add_child(right_card)

	var right_inner: Control = Control.new()
	right_inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_inner.clip_contents = true
	right_card.add_child(right_inner)

	# Subtle astrolabe ambient texture inside the right panel
	var r_shader_bg: ColorRect = ColorRect.new()
	r_shader_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	r_shader_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r_shader_bg.color = Color(0.056, 0.080, 0.138, 0.92)
	if ResourceLoader.exists("res://shaders/hd2d_ui_astrolabe_bg.gdshader"):
		var rmat: ShaderMaterial = ShaderMaterial.new()
		rmat.shader = load("res://shaders/hd2d_ui_astrolabe_bg.gdshader") as Shader
		r_shader_bg.material = rmat
	right_inner.add_child(r_shader_bg)

	var body_pad: MarginContainer = MarginContainer.new()
	body_pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	body_pad.add_theme_constant_override("margin_left", 20 if _short_canvas else 28)
	body_pad.add_theme_constant_override("margin_right", 20 if _short_canvas else 28)
	body_pad.add_theme_constant_override("margin_top", 12 if _short_canvas else 24)
	body_pad.add_theme_constant_override("margin_bottom", 12 if _short_canvas else 24)
	right_inner.add_child(body_pad)

	# Ornate Filigree Corner Frame over Right Panel edges
	var right_frame: OrnateStarFrame = OrnateStarFrame.new(false, 7.0, true)
	right_frame.gold_color = Color(0.94, 0.80, 0.48, 0.84)
	right_inner.add_child(right_frame)

	var body_host: Control = Control.new()
	body_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_pad.add_child(body_host)

	# =========================================================
	# TAB 1: EQUIPMENT CONFIGURATION (Strict 60:40 Mockup Proportions!)
	# =========================================================
	_equip_panel = VBoxContainer.new()
	_equip_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_equip_panel.add_theme_constant_override("separation", 18)
	body_host.add_child(_equip_panel)

	var eq_top: HBoxContainer = HBoxContainer.new()
	eq_top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	eq_top.size_flags_stretch_ratio = 1.2 if _short_canvas else 1.36
	eq_top.add_theme_constant_override("separation", 20)
	_equip_panel.add_child(eq_top)

	# Upper-Left: 3 Compact Glossy Equipment Slot Cards + 2 Rounded Glossy Pill Buttons
	var slots_col: VBoxContainer = VBoxContainer.new()
	slots_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slots_col.size_flags_stretch_ratio = 1.16
	slots_col.add_theme_constant_override("separation", 12)
	eq_top.add_child(slots_col)

	_equip_slots_box = VBoxContainer.new()
	_equip_slots_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_equip_slots_box.add_theme_constant_override("separation", 10)
	slots_col.add_child(_equip_slots_box)

	var pill_act_row: HBoxContainer = HBoxContainer.new()
	pill_act_row.alignment = BoxContainer.ALIGNMENT_CENTER
	pill_act_row.add_theme_constant_override("separation", 16)
	slots_col.add_child(pill_act_row)

	_equip_auto_btn = _make_glossy_pill_btn("✦ 一键最强", Color(0.14, 0.44, 0.56, 0.98), Color(0.52, 0.90, 0.98, 0.96))
	_equip_auto_btn.custom_minimum_size = Vector2(180, 44)
	_equip_auto_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_equip_auto_btn.pressed.connect(func() -> void:
		_status_lbl.text = GameState.auto_equip_best(_equip_hero_id)
		_hovered_equip_id = ""
		_refresh_ui()
	)
	pill_act_row.add_child(_equip_auto_btn)

	_equip_forge_btn = _make_glossy_pill_btn("★ 熔炉强化 100G", Color(0.52, 0.34, 0.12, 0.98), Color(1.0, 0.86, 0.46, 0.98))
	_equip_forge_btn.custom_minimum_size = Vector2(198, 44)
	_equip_forge_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_equip_forge_btn.pressed.connect(_do_forge_upgrade)
	pill_act_row.add_child(_equip_forge_btn)

	# Upper-Right: Ornate Scroll-Corner "角色属性" Card (flush height with slots + buttons, ZERO dead void!)
	var stats_card: PanelContainer = PanelContainer.new()
	stats_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_card.size_flags_stretch_ratio = 0.84
	stats_card.add_theme_stylebox_override("panel", _make_gloss_box_style(
		Color(0.082, 0.116, 0.192, 0.92), Color(0.044, 0.062, 0.112, 0.95),
		Color(0.86, 0.74, 0.44, 0.62), 6, 1.5, 22, 16, Color(0.082, 0.116, 0.192, 0.92), 0.0, 0.16
	))
	eq_top.add_child(stats_card)
	var stats_frame: OrnateStarFrame = OrnateStarFrame.new(false, 6.0, true)
	stats_frame.gold_color = Color(0.92, 0.78, 0.46, 0.74)
	stats_card.add_child(stats_frame)

	var stats_v: VBoxContainer = VBoxContainer.new()
	stats_v.add_theme_constant_override("separation", 12)
	stats_card.add_child(stats_v)

	# Elegant Header matching Mockup (no boxy rectangle)
	var sh_wrap: VBoxContainer = VBoxContainer.new()
	sh_wrap.add_theme_constant_override("separation", 8)
	stats_v.add_child(sh_wrap)
	var sh_lbl: Label = _make_lbl("角色属性", 22, Color(0.99, 0.92, 0.68, 1.0))
	sh_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sh_wrap.add_child(sh_lbl)
	var sh_div: ColorRect = ColorRect.new()
	sh_div.custom_minimum_size = Vector2(0, 1)
	sh_div.color = Color(0.90, 0.76, 0.46, 0.42)
	sh_wrap.add_child(sh_div)

	var stat_rows_v: VBoxContainer = VBoxContainer.new()
	stat_rows_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stat_rows_v.alignment = BoxContainer.ALIGNMENT_CENTER
	stat_rows_v.add_theme_constant_override("separation", 22)
	stats_v.add_child(stat_rows_v)

	var stat_defs: Array = [
		["hp", "♥", "最大HP", Color(0.96, 0.82, 0.56, 1.0)],
		["atk", "⚔", "攻击力", Color(0.98, 0.84, 0.50, 1.0)],
		["def", "🛡", "防御力", Color(0.88, 0.84, 0.68, 1.0)],
		["spd", "⚡", "行动力", Color(0.90, 0.86, 0.70, 1.0)],
		["crit", "✴", "暴击", Color(0.98, 0.84, 0.56, 1.0)],
	]
	for sd: Array in stat_defs:
		var sk: String = str(sd[0])
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		stat_rows_v.add_child(row)

		var ic_l: Label = _make_lbl(str(sd[1]), 20, sd[3] as Color)
		ic_l.custom_minimum_size = Vector2(26, 0)
		row.add_child(ic_l)

		var nm_l: Label = _make_lbl(str(sd[2]), 20, Color(0.90, 0.91, 0.95, 0.96))
		nm_l.custom_minimum_size = Vector2(78, 0)
		row.add_child(nm_l)

		var cur_l: Label = _make_lbl("0", 22, Color(1.0, 0.99, 0.96, 1.0))
		cur_l.custom_minimum_size = Vector2(46, 0)
		cur_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(cur_l)

		var arr_l: Label = _make_lbl("", 20, Color(0.86, 0.88, 0.94, 0.92))
		arr_l.custom_minimum_size = Vector2(26, 0)
		arr_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(arr_l)

		var new_l: Label = _make_lbl("", 21, Color(0.42, 0.98, 0.58, 1.0))
		new_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(new_l)

		_stat_cur_lbls[sk] = cur_l
		_stat_arrow_lbls[sk] = arr_l
		_stat_new_lbls[sk] = new_l

	# Bottom Section: Exact 3-Card Full-Width Armory Shelf (NO ugly grey scrollbar, NO half-clipped 4th card!)
	var shelf_v: VBoxContainer = VBoxContainer.new()
	shelf_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shelf_v.size_flags_stretch_ratio = 0.8 if _short_canvas else 0.68
	shelf_v.add_theme_constant_override("separation", 10)
	_equip_panel.add_child(shelf_v)

	var shelf_head: HBoxContainer = HBoxContainer.new()
	shelf_head.add_theme_constant_override("separation", 10)
	shelf_v.add_child(shelf_head)
	_equip_list_title = _make_lbl("✦  可选主手武器", 20, Color(0.99, 0.90, 0.58, 1.0))
	shelf_head.add_child(_equip_list_title)
	var shelf_line: ColorRect = ColorRect.new()
	shelf_line.custom_minimum_size = Vector2(0, 1)
	shelf_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shelf_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	shelf_line.color = Color(0.88, 0.74, 0.42, 0.36)
	shelf_head.add_child(shelf_line)

	_equip_prev_page_btn = _make_btn("◀", 34, 28, 13)
	_equip_prev_page_btn.pressed.connect(func() -> void:
		_equip_page = maxi(0, _equip_page - 1)
		_refresh_equip_view()
	)
	shelf_head.add_child(_equip_prev_page_btn)
	_equip_page_lbl = _make_lbl("1/1", 14, Color(0.88, 0.86, 0.76, 0.90))
	shelf_head.add_child(_equip_page_lbl)
	_equip_next_page_btn = _make_btn("▶", 34, 28, 13)
	_equip_next_page_btn.pressed.connect(func() -> void:
		_equip_page += 1
		_refresh_equip_view()
	)
	shelf_head.add_child(_equip_next_page_btn)

	_equip_list_box = HBoxContainer.new()
	_equip_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_equip_list_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_equip_list_box.add_theme_constant_override("separation", 16)
	shelf_v.add_child(_equip_list_box)

	# =========================================================
	# TAB 2: SKILLS & ULTIMATE SHOWCASE ("技能奥义")
	# =========================================================
	_skills_panel = VBoxContainer.new()
	_skills_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_skills_panel.add_theme_constant_override("separation", 14)
	body_host.add_child(_skills_panel)

	_skills_header_lbl = _make_lbl("✦ 战技与终极奥义", 21, Color(1.0, 0.90, 0.58, 1.0))
	_skills_panel.add_child(_skills_header_lbl)

	_skills_cards_box = VBoxContainer.new()
	_skills_cards_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_skills_cards_box.add_theme_constant_override("separation", 14)
	_skills_panel.add_child(_skills_cards_box)

	# =========================================================
	# TAB 3: PARTY OVERVIEW ("编队总览" — Full-Width 3-Column Showcase)
	# =========================================================
	_party_panel = VBoxContainer.new()
	_party_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_party_panel.add_theme_constant_override("separation", 12)
	body_host.add_child(_party_panel)

	var party_scroll: ScrollContainer = ScrollContainer.new()
	party_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	party_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_party_panel.add_child(party_scroll)

	_party_cards_row = HBoxContainer.new()
	_party_cards_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_party_cards_row.add_theme_constant_override("separation", 14)
	party_scroll.add_child(_party_cards_row)

	var party_banner: PanelContainer = PanelContainer.new()
	var pb_st: StyleBoxFlat = _make_style(Color(0.052, 0.072, 0.130, 0.92), Color(0.88, 0.74, 0.42, 0.62), 1)
	pb_st.border_width_left = 4
	pb_st.content_margin_left = 18
	pb_st.content_margin_right = 18
	pb_st.content_margin_top = 10
	pb_st.content_margin_bottom = 10
	party_banner.add_theme_stylebox_override("panel", pb_st)
	_party_panel.add_child(party_banner)
	_party_summary_lbl = _make_lbl("", 16, Color(0.96, 0.88, 0.66, 0.96))
	party_banner.add_child(_party_summary_lbl)

	# =========================================================
	# TAB 4: EXPEDITION BACKPACK ("远征背包" — Jewel-Box Pixel Grid + Field Journal)
	# =========================================================
	_bag_panel = VBoxContainer.new()
	_bag_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bag_panel.add_theme_constant_override("separation", 12)
	body_host.add_child(_bag_panel)

	var f_row: HBoxContainer = HBoxContainer.new()
	f_row.add_theme_constant_override("separation", 10)
	_bag_panel.add_child(f_row)
	var filter_defs: Array = [
		["all", "✦ 全部物品"],
		["material", "锻造素材"],
		["consumable", "补给消耗"],
		["key", "贵重珍品"],
	]
	for fd: Array in filter_defs:
		var cat_id: String = str(fd[0])
		var fb: Button = _make_btn(str(fd[1]), 132, 36, 15)
		fb.pressed.connect(func() -> void:
			_bag_category = cat_id
			_refresh_bag_view()
		)
		_bag_filter_btns[cat_id] = fb
		f_row.add_child(fb)

	var f_spacer: Control = Control.new()
	f_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f_row.add_child(f_spacer)
	var bag_sum_pill: PanelContainer = PanelContainer.new()
	bag_sum_pill.add_theme_stylebox_override("panel", _make_pill_style(Color(0.055, 0.082, 0.138, 0.92), Color(0.84, 0.72, 0.44, 0.50)))
	_bag_summary_lbl = _make_lbl("收录 0 / 10 种 · 合计 0 件", 14, Color(0.88, 0.84, 0.72, 0.94))
	bag_sum_pill.add_child(_bag_summary_lbl)
	f_row.add_child(bag_sum_pill)

	var bag_split: HBoxContainer = HBoxContainer.new()
	bag_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bag_split.add_theme_constant_override("separation", 18)
	_bag_panel.add_child(bag_split)

	# Left Jewel-Box Grid Host
	var grid_panel: PanelContainer = PanelContainer.new()
	grid_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_panel.size_flags_stretch_ratio = 1.24
	var gp_st: StyleBoxFlat = _make_style(Color(0.048, 0.072, 0.122, 0.76), Color(0.82, 0.70, 0.42, 0.44), 1)
	gp_st.content_margin_left = 14
	gp_st.content_margin_right = 14
	gp_st.content_margin_top = 14
	gp_st.content_margin_bottom = 14
	grid_panel.add_theme_stylebox_override("panel", gp_st)
	bag_split.add_child(grid_panel)

	var grid_scroll: ScrollContainer = ScrollContainer.new()
	grid_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_panel.add_child(grid_scroll)

	_bag_grid = GridContainer.new()
	_bag_grid.columns = 4
	_bag_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bag_grid.add_theme_constant_override("h_separation", 12)
	_bag_grid.add_theme_constant_override("v_separation", 12)
	grid_scroll.add_child(_bag_grid)

	# Right Field Journal Detail Showcase ("远征随笔 · 博物手札")
	var detail_card: PanelContainer = PanelContainer.new()
	detail_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_card.size_flags_stretch_ratio = 1.0
	var dc_st: StyleBoxFlat = _make_style(Color(0.055, 0.078, 0.134, 0.94), Color(0.88, 0.74, 0.44, 0.74), 1)
	dc_st.content_margin_left = 20
	dc_st.content_margin_right = 20
	dc_st.content_margin_top = 14
	dc_st.content_margin_bottom = 16
	detail_card.add_theme_stylebox_override("panel", dc_st)
	bag_split.add_child(detail_card)
	var d_frame: OrnateStarFrame = OrnateStarFrame.new(false, 5.0)
	d_frame.gold_color = Color(0.92, 0.78, 0.46, 0.72)
	detail_card.add_child(d_frame)

	var dv: VBoxContainer = VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	detail_card.add_child(dv)

	var journal_hdr: Label = _make_lbl("✦  远征随笔 · 博物手札  ✦", 13, Color(0.88, 0.78, 0.52, 0.86))
	journal_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dv.add_child(journal_hdr)

	var relic_stage: Control = Control.new()
	relic_stage.custom_minimum_size = Vector2(0, 128)
	dv.add_child(relic_stage)
	relic_stage.add_child(AstrolabeStageBackdrop.new(Vector2(0.5, 0.5), 0.46, Color(0.96, 0.82, 0.46, 1.0), true))

	var icon_center: CenterContainer = CenterContainer.new()
	icon_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	relic_stage.add_child(icon_center)
	_detail_icon = TextureRect.new()
	_detail_icon.custom_minimum_size = Vector2(88, 88)
	_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon_center.add_child(_detail_icon)

	_detail_name = _make_lbl("", 23, Color(1.0, 0.92, 0.58, 1.0))
	_detail_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dv.add_child(_detail_name)

	_detail_epithet = _make_lbl("", 14, Color(0.82, 0.76, 0.62, 0.90))
	_detail_epithet.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dv.add_child(_detail_epithet)

	# 3-Column Stat Strip (Rarity | Quantity | Value)
	var stat_strip: PanelContainer = PanelContainer.new()
	var ss_st: StyleBoxFlat = _make_style(Color(0.042, 0.062, 0.112, 0.92), Color(0.76, 0.66, 0.42, 0.48), 1)
	ss_st.content_margin_left = 12
	ss_st.content_margin_right = 12
	ss_st.content_margin_top = 6
	ss_st.content_margin_bottom = 6
	stat_strip.add_theme_stylebox_override("panel", ss_st)
	dv.add_child(stat_strip)
	var sh: HBoxContainer = HBoxContainer.new()
	sh.alignment = BoxContainer.ALIGNMENT_CENTER
	sh.add_theme_constant_override("separation", 14)
	stat_strip.add_child(sh)
	_detail_rarity_lbl = _make_lbl("稀有 ★★★", 14, Color(0.96, 0.84, 0.48, 1.0))
	_detail_qty_lbl = _make_lbl("持有 ×0", 14, Color(0.86, 0.94, 1.0, 0.95))
	_detail_price_lbl = _make_lbl("估值 35 G", 14, Color(1.0, 0.88, 0.54, 0.96))
	sh.add_child(_detail_rarity_lbl)
	sh.add_child(_make_lbl("｜", 13, Color(0.62, 0.58, 0.46, 0.52)))
	sh.add_child(_detail_qty_lbl)
	sh.add_child(_make_lbl("｜", 13, Color(0.62, 0.58, 0.46, 0.52)))
	sh.add_child(_detail_price_lbl)

	# Flavor Lore Box
	var lore_box: PanelContainer = PanelContainer.new()
	var lb_st: StyleBoxFlat = _make_style(Color(0.042, 0.056, 0.102, 0.92), Color(0.78, 0.66, 0.40, 0.46), 1)
	lb_st.border_width_left = 3
	lb_st.content_margin_left = 14
	lb_st.content_margin_right = 12
	lb_st.content_margin_top = 8
	lb_st.content_margin_bottom = 8
	lore_box.add_theme_stylebox_override("panel", lb_st)
	dv.add_child(lore_box)
	_detail_desc = _make_lbl("", 15, Color(0.92, 0.90, 0.85, 0.95))
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lore_box.add_child(_detail_desc)

	# Warm Parchment Party Camp Banter Card ("旅团随行吐槽")
	_detail_banter_card = PanelContainer.new()
	var bc_st: StyleBoxFlat = StyleBoxFlat.new()
	bc_st.bg_color = Color(0.93, 0.88, 0.77, 0.95)
	bc_st.border_color = Color(0.70, 0.55, 0.32, 0.92)
	bc_st.set_border_width_all(2)
	bc_st.set_corner_radius_all(8)
	bc_st.content_margin_left = 10
	bc_st.content_margin_right = 12
	bc_st.content_margin_top = 8
	bc_st.content_margin_bottom = 8
	_detail_banter_card.add_theme_stylebox_override("panel", bc_st)
	dv.add_child(_detail_banter_card)

	var bh: HBoxContainer = HBoxContainer.new()
	bh.add_theme_constant_override("separation", 10)
	_detail_banter_card.add_child(bh)
	var av_frame: PanelContainer = PanelContainer.new()
	av_frame.custom_minimum_size = Vector2(54, 54)
	av_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var av_st: StyleBoxFlat = StyleBoxFlat.new()
	av_st.bg_color = Color(0.14, 0.16, 0.22, 0.96)
	av_st.border_color = Color(0.68, 0.52, 0.26, 0.95)
	av_st.set_border_width_all(2)
	av_st.set_corner_radius_all(6)
	av_st.content_margin_left = 2
	av_st.content_margin_right = 2
	av_st.content_margin_top = 2
	av_st.content_margin_bottom = 2
	av_frame.add_theme_stylebox_override("panel", av_st)
	_detail_banter_avatar = TextureRect.new()
	_detail_banter_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_banter_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	av_frame.add_child(_detail_banter_avatar)
	bh.add_child(av_frame)

	var bv: VBoxContainer = VBoxContainer.new()
	bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bv.alignment = BoxContainer.ALIGNMENT_CENTER
	bv.add_theme_constant_override("separation", 2)
	bh.add_child(bv)
	_detail_banter_quote = _make_lbl("", 14, Color(0.20, 0.15, 0.10, 0.98))
	_detail_banter_quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_banter_quote.remove_theme_color_override("font_shadow_color")
	_detail_banter_speaker = _make_lbl("", 13, Color(0.46, 0.33, 0.16, 0.96))
	_detail_banter_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_detail_banter_speaker.remove_theme_color_override("font_shadow_color")
	bv.add_child(_detail_banter_quote)
	bv.add_child(_detail_banter_speaker)

	# Compact Structured Usage & Obtain Index
	var usage_box: PanelContainer = PanelContainer.new()
	usage_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var ub_st: StyleBoxFlat = _make_style(Color(0.044, 0.062, 0.112, 0.88), Color(0.56, 0.72, 0.88, 0.38), 1)
	ub_st.content_margin_left = 12
	ub_st.content_margin_right = 12
	ub_st.content_margin_top = 8
	ub_st.content_margin_bottom = 8
	usage_box.add_theme_stylebox_override("panel", ub_st)
	dv.add_child(usage_box)
	var uv: VBoxContainer = VBoxContainer.new()
	uv.alignment = BoxContainer.ALIGNMENT_CENTER
	uv.add_theme_constant_override("separation", 5)
	usage_box.add_child(uv)
	var row_use: HBoxContainer = HBoxContainer.new()
	row_use.add_theme_constant_override("separation", 8)
	var use_tag: Label = _make_lbl("✦ 用途", 14, Color(0.96, 0.84, 0.52, 0.96))
	use_tag.custom_minimum_size = Vector2(56, 0)
	_detail_usage_lbl = _make_lbl("", 14, Color(0.86, 0.89, 0.94, 0.92))
	_detail_usage_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_usage_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row_use.add_child(use_tag)
	row_use.add_child(_detail_usage_lbl)
	uv.add_child(row_use)

	var row_obt: HBoxContainer = HBoxContainer.new()
	row_obt.add_theme_constant_override("separation", 8)
	var obt_tag: Label = _make_lbl("✦ 获取", 14, Color(0.58, 0.86, 0.98, 0.96))
	obt_tag.custom_minimum_size = Vector2(56, 0)
	_detail_obtain_lbl = _make_lbl("", 14, Color(0.78, 0.84, 0.92, 0.88))
	_detail_obtain_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_obtain_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row_obt.add_child(obt_tag)
	row_obt.add_child(_detail_obtain_lbl)
	uv.add_child(row_obt)

	var act_row: HBoxContainer = HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 10)
	dv.add_child(act_row)
	_btn_use_item = _make_btn("使用物品", 140, 42, 16)
	_btn_use_item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_use_item.pressed.connect(func() -> void:
		if _sfx != null:
			_sfx.play_heal()
		_status_lbl.text = GameState.use_bag_item(_selected_item_id)
		_refresh_ui()
	)
	_btn_sell_item = _make_btn("出售换星币", 140, 42, 16)
	_btn_sell_item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_sell_item.pressed.connect(func() -> void:
		if _sfx != null:
			_sfx.play_coin_clink()
		_status_lbl.text = GameState.sell_bag_item(_selected_item_id)
		_refresh_ui()
	)
	act_row.add_child(_btn_use_item)
	act_row.add_child(_btn_sell_item)

	# =========================================================
	# 3. FULL-WIDTH BOTTOM KEYCAP FOOTER BAR (clean mockup layout)
	# =========================================================
	var bot_bar: PanelContainer = PanelContainer.new()
	bot_bar.custom_minimum_size = Vector2(0, 38)
	var bb_st: StyleBoxFlat = StyleBoxFlat.new()
	bb_st.bg_color = Color(0.025, 0.036, 0.062, 0.88)
	bb_st.border_color = Color(0.86, 0.72, 0.40, 0.28)
	bb_st.border_width_top = 1
	bb_st.content_margin_left = 48
	bb_st.content_margin_right = 48
	bb_st.content_margin_top = 4
	bb_st.content_margin_bottom = 4
	bot_bar.add_theme_stylebox_override("panel", bb_st)
	root_v.add_child(bot_bar)

	var foot: HBoxContainer = HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	bot_bar.add_child(foot)

	_status_lbl = _make_lbl("悬停或点选下方装备可实时预览属性增减", 18 if _short_canvas else 14, Color(0.76, 0.84, 0.94, 0.84))
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_status_lbl)

	if not _touch:
		# Crisp Keycap Hints matching mockup bottom-right
		var hints: HBoxContainer = HBoxContainer.new()
		hints.add_theme_constant_override("separation", 18)
		foot.add_child(hints)
		hints.add_child(_make_key_hint("Q / E", "切换角色"))
		hints.add_child(_make_key_hint("F", "熔炉强化"))
		var esc_btn: Button = Button.new()
		esc_btn.flat = true
		esc_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		esc_btn.pressed.connect(toggle_menu)
		var esc_hint: HBoxContainer = _make_key_hint("Esc", "返回")
		esc_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		esc_btn.add_child(esc_hint)
		esc_btn.custom_minimum_size = Vector2(88, 28)
		hints.add_child(esc_btn)

func _do_forge_upgrade() -> void:
	if GameState.forge_upgrade_weapon(_equip_hero_id):
		if _sfx != null:
			_sfx.play_anvil_forge()
		var hname: String = str(GameState.party[_equip_hero_id]["name"])
		_status_lbl.text = "★ 熔炉锻造成功！" + hname + " 武器强化至 +" + str(GameState.party[_equip_hero_id]["weapon_level"]) + "（攻击 +4、HP +8）"
		_refresh_ui()

func _refresh_ui() -> void:
	var iron_cnt: int = GameState.get_item_count("star_iron")
	_gold_pill_lbl.text = "● 星币 " + str(GameState.gold) + " G"
	_iron_pill_lbl.text = "✦ 星陨铁 ×" + str(iron_cnt)

	var show_pillar: bool = (_active_tab == "equip" or _active_tab == "skills")
	_left_pillar.visible = show_pillar

	_equip_panel.visible = (_active_tab == "equip")
	_skills_panel.visible = (_active_tab == "skills")
	_party_panel.visible = (_active_tab == "party")
	_bag_panel.visible = (_active_tab == "bag")

	_style_folder_tab(_tab_equip_btn, _active_tab == "equip")
	_style_folder_tab(_tab_skills_btn, _active_tab == "skills")
	_style_folder_tab(_tab_party_btn, _active_tab == "party")
	_style_folder_tab(_tab_bag_btn, _active_tab == "bag")

	if show_pillar:
		_refresh_hero_pillar()
	if _active_tab == "equip":
		_status_lbl.text = "悬停或点选下方装备可实时预览属性增减"
		_refresh_equip_view()
	elif _active_tab == "skills":
		_status_lbl.text = "✦ 查看角色战技与 3◆ SP 终极奥义详情"
		_refresh_skills_view()
	elif _active_tab == "party":
		_status_lbl.text = "✦ 碎星旅团当前出战阵容与全员战力总览"
		_refresh_party_view()
	else:
		_status_lbl.text = "✦ 点击左侧物品可查看详情、使用补给或出售换取星币"
		_refresh_bag_view()

func _refresh_hero_pillar() -> void:
	if not GameState.party.has(_equip_hero_id) or not bool(GameState.party[_equip_hero_id]["recruited"]):
		_equip_hero_id = "ash"

	# 1. Top Hero Portrait Tabs with Golden Crown on Active Hero
	for c: Node in _equip_hero_bar.get_children():
		c.queue_free()
	for hid: String in _get_recruited_ids():
		var h: Dictionary = GameState.party[hid]
		var is_cur: bool = (hid == _equip_hero_id)

		var tile_v: VBoxContainer = VBoxContainer.new()
		tile_v.alignment = BoxContainer.ALIGNMENT_END
		tile_v.add_theme_constant_override("separation", 0)
		_equip_hero_bar.add_child(tile_v)

		if is_cur:
			var cw: CenterContainer = CenterContainer.new()
			cw.add_child(CrownBadge.new())
			tile_v.add_child(cw)
		else:
			var sp: Control = Control.new()
			sp.custom_minimum_size = Vector2(0, 14)
			tile_v.add_child(sp)

		var card: PanelContainer = PanelContainer.new()
		card.custom_minimum_size = Vector2(78, 74)
		var st: StyleBox = _make_gloss_box_style(
			Color(0.28, 0.21, 0.11, 0.98) if is_cur else Color(0.11, 0.14, 0.22, 0.94),
			Color(0.12, 0.09, 0.05, 0.98) if is_cur else Color(0.05, 0.07, 0.13, 0.96),
			Color(1.0, 0.88, 0.46, 1.0) if is_cur else Color(0.58, 0.54, 0.40, 0.68),
			7, 2.0 if is_cur else 1.2, 4, 3, Color(0.28, 0.21, 0.11, 0.98), 0.0, 0.28 if is_cur else 0.14
		)
		card.add_theme_stylebox_override("panel", st)
		tile_v.add_child(card)

		var btn: Button = Button.new()
		btn.flat = true
		btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.pressed.connect(func() -> void:
			_equip_hero_id = hid
			_hovered_equip_id = ""
			_refresh_ui()
		)
		card.add_child(btn)

		var inner_v: VBoxContainer = VBoxContainer.new()
		inner_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner_v.add_theme_constant_override("separation", 0)
		card.add_child(inner_v)

		var av: TextureRect = TextureRect.new()
		av.mouse_filter = Control.MOUSE_FILTER_IGNORE
		av.size_flags_vertical = Control.SIZE_EXPAND_FILL
		av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		av.texture = _portraits.get(hid, null) as Texture2D
		inner_v.add_child(av)

		var nm: Label = _make_lbl(str(h["name"]), 12, Color(1.0, 0.94, 0.64, 1.0) if is_cur else Color(0.84, 0.86, 0.92, 0.88))
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inner_v.add_child(nm)

	# 2. Hero Card Content
	var cur_h: Dictionary = GameState.party[_equip_hero_id]
	_equip_hero_portrait.texture = _portraits.get(_equip_hero_id, null) as Texture2D
	_equip_hero_sprite.texture = _hero_sprites.get(_equip_hero_id, null) as Texture2D
	_equip_hero_name_lbl.text = str(cur_h["name"]) + " · " + str(cur_h["role"])
	_equip_hero_lv_lbl.text = "Lv." + str(cur_h["level"])
	var next_exp: int = maxi(1, int(cur_h["level"]) * 120)
	_equip_exp_bar.max_value = next_exp
	_equip_exp_bar.value = int(cur_h["exp"])
	_equip_exp_lbl.text = str(cur_h["exp"]) + "/" + str(next_exp)

	var pact_lv: int = GameState.dragon_pact_level
	_dragon_pact_lbl.text = ("✦ 龙契 Lv." + str(pact_lv)) if pact_lv > 0 else "✦ 龙契未觉醒"

func _slot_label(slot: String) -> String:
	if slot == "weapon":
		return "主手武器"
	if slot == "armor":
		return "护甲防具"
	return "星辉饰品"

func _rarity_label(rarity: String) -> String:
	if rarity == "epic":
		return "史诗"
	if rarity == "rare":
		return "稀有"
	return "普通"

func _rarity_color(rarity: String) -> Color:
	if rarity == "epic":
		return Color(0.76, 0.60, 1.0, 0.98)
	if rarity == "rare":
		return Color(0.44, 0.84, 1.0, 0.98)
	return Color(0.94, 0.82, 0.50, 0.94)

func _rarity_pill_bg(rarity: String) -> Color:
	if rarity == "epic":
		return Color(0.28, 0.14, 0.44, 0.95)
	if rarity == "rare":
		return Color(0.10, 0.28, 0.44, 0.95)
	return Color(0.22, 0.18, 0.10, 0.95)

func _format_equip_stats(meta: Dictionary) -> String:
	var parts: Array[String] = []
	var atk_v: int = int(meta.get("atk", 0))
	var hp_v: int = int(meta.get("hp", 0))
	var def_v: int = int(meta.get("def", 0))
	var spd_v: int = int(meta.get("spd", 0))
	var crit_v: int = int(meta.get("crit", 0))
	if atk_v != 0:
		parts.append("攻击力 " + ("+" if atk_v > 0 else "") + str(atk_v))
	if hp_v != 0:
		parts.append("生命 " + ("+" if hp_v > 0 else "") + str(hp_v))
	if def_v != 0:
		parts.append("防御 " + ("+" if def_v > 0 else "") + str(def_v))
	if spd_v != 0:
		parts.append("速度 " + ("+" if spd_v > 0 else "") + str(spd_v))
	if crit_v != 0:
		parts.append("暴击率 " + ("+" if crit_v > 0 else "") + str(crit_v) + "%")
	return " | ".join(parts) if not parts.is_empty() else "无额外加成"

func _update_equip_stat_preview(candidate_id: String) -> void:
	_hovered_equip_id = candidate_id
	var cur_vals: Dictionary = {
		"hp": GameState.get_hero_max_hp(_equip_hero_id),
		"atk": GameState.get_hero_atk(_equip_hero_id),
		"def": GameState.get_hero_def(_equip_hero_id),
		"spd": GameState.get_hero_spd(_equip_hero_id),
		"crit": GameState.get_hero_crit(_equip_hero_id),
	}
	var delta: Dictionary = GameState.preview_equip_delta(_equip_hero_id, candidate_id) if candidate_id != "" else {"hp": 0, "atk": 0, "def": 0, "spd": 0, "crit": 0}

	for sk: String in ["hp", "atk", "def", "spd", "crit"]:
		var cv: int = int(cur_vals[sk])
		var d: int = int(delta.get(sk, 0))
		var sfx: String = "%" if sk == "crit" else ""
		(_stat_cur_lbls[sk] as Label).text = str(cv) + sfx
		var al: Label = _stat_arrow_lbls[sk] as Label
		var nl: Label = _stat_new_lbls[sk] as Label
		if d > 0:
			al.text = "→"
			nl.text = str(cv + d) + sfx + " (+" + str(d) + sfx + ") ↑"
			nl.add_theme_color_override("font_color", Color(0.42, 0.98, 0.58, 1.0))
		elif d < 0:
			al.text = "→"
			nl.text = str(cv + d) + sfx + " (" + str(d) + sfx + ") ↓"
			nl.add_theme_color_override("font_color", Color(1.0, 0.44, 0.42, 1.0))
		else:
			al.text = ""
			nl.text = ""

	if candidate_id != "" and GameState.EQUIPMENT_CATALOG.has(candidate_id):
		var meta: Dictionary = GameState.EQUIPMENT_CATALOG[candidate_id] as Dictionary
		_status_lbl.text = "【" + _rarity_label(str(meta.get("rarity", "common"))) + "】" + str(meta.get("name", "")) + " — " + str(meta.get("desc", ""))

	if _equip_list_box != null:
		for c: Node in _equip_list_box.get_children():
			if c is PanelContainer:
				var pcard: PanelContainer = c as PanelContainer
				var ceid: String = str(pcard.get_meta("equip_id", ""))
				var is_hov: bool = (candidate_id != "" and ceid == candidate_id)
				var st_norm: StyleBox = pcard.get_meta("style_norm", null) as StyleBox
				var st_hov: StyleBox = pcard.get_meta("style_hov", null) as StyleBox
				if is_hov and st_hov != null:
					pcard.add_theme_stylebox_override("panel", st_hov)
				elif st_norm != null:
					pcard.add_theme_stylebox_override("panel", st_norm)

func _refresh_equip_view() -> void:
	var cur_h: Dictionary = GameState.party[_equip_hero_id]
	var wlv: int = int(cur_h.get("weapon_level", 0))

	# 1. Three Stacked Horizontal Equipment Slot Cards (with right-side Compass Watermark)
	for c: Node in _equip_slots_box.get_children():
		c.queue_free()

	for slot: String in ["weapon", "armor", "relic"]:
		var eid: String = GameState.get_hero_equipped_id(_equip_hero_id, slot)
		var meta: Dictionary = GameState.EQUIPMENT_CATALOG.get(eid, {}) as Dictionary
		var is_sel: bool = (slot == _equip_slot)

		var card: PanelContainer = PanelContainer.new()
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 88)
		var card_st: StyleBox = _make_gloss_box_style(
			Color(0.36, 0.27, 0.13, 0.96) if is_sel else Color(0.13, 0.17, 0.26, 0.92),
			Color(0.16, 0.12, 0.06, 0.96) if is_sel else Color(0.07, 0.095, 0.16, 0.94),
			Color(1.0, 0.88, 0.48, 1.0) if is_sel else Color(0.56, 0.64, 0.78, 0.62),
			8, 2.2 if is_sel else 1.2, 16, 10,
			Color(0.46, 0.34, 0.15, 0.96) if is_sel else Color(0.10, 0.13, 0.21, 0.94),
			0.65 if is_sel else 0.20,
			0.34 if is_sel else 0.20
		)
		card.add_theme_stylebox_override("panel", card_st)
		card.add_child(SlotCompassWatermark.new(is_sel))

		var click_b: Button = Button.new()
		click_b.flat = true
		click_b.set_anchors_preset(Control.PRESET_FULL_RECT)
		click_b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		click_b.pressed.connect(func() -> void:
			_equip_slot = slot
			_equip_page = 0
			_hovered_equip_id = ""
			_refresh_equip_view()
		)
		card.add_child(click_b)

		var row: HBoxContainer = HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 16)
		card.add_child(row)

		var ic_box: PanelContainer = PanelContainer.new()
		ic_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic_box.custom_minimum_size = Vector2(64, 64)
		ic_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var ib_st: StyleBox = _make_gloss_box_style(
			Color(0.28, 0.21, 0.10, 0.98) if is_sel else Color(0.10, 0.13, 0.22, 0.96),
			Color(0.10, 0.08, 0.04, 0.98) if is_sel else Color(0.05, 0.07, 0.12, 0.98),
			Color(1.0, 0.88, 0.48, 0.98) if is_sel else Color(0.68, 0.74, 0.86, 0.70),
			6, 1.8 if is_sel else 1.2, 5, 5, Color(0.28, 0.21, 0.10, 0.98), 0.0, 0.30
		)
		ic_box.add_theme_stylebox_override("panel", ib_st)
		var ic: TextureRect = TextureRect.new()
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture = _load_icon(str(meta.get("icon", ""))) if not meta.is_empty() else null
		ic_box.add_child(ic)
		row.add_child(ic_box)

		var tv: VBoxContainer = VBoxContainer.new()
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 2)
		row.add_child(tv)

		var tag_l: Label = _make_lbl(_slot_label(slot), 14, Color(0.94, 0.88, 0.68, 0.92) if is_sel else Color(0.74, 0.80, 0.88, 0.86))
		tag_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var eq_name: String = str(meta.get("name", "未装备")) if not meta.is_empty() else "未装备"
		if slot == "weapon" and wlv > 0 and not meta.is_empty():
			eq_name += " +" + str(wlv)
		var nm_l: Label = _make_lbl(eq_name, 22, Color(1.0, 0.96, 0.78, 1.0) if is_sel else Color(0.95, 0.96, 1.0, 0.98))
		nm_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(tag_l)
		tv.add_child(nm_l)

		var sub_txt: String = ""
		if slot == "weapon" and not meta.is_empty():
			var stars: String = ""
			for si: int in range(maxi(1, wlv)):
				stars += "✦ "
			sub_txt = (stars if wlv > 0 else "✦ ") + _format_equip_stats(meta)
		elif not meta.is_empty():
			sub_txt = _format_equip_stats(meta)
		else:
			sub_txt = "点击下方军械库换装"
		var sub_l: Label = _make_lbl(sub_txt, 15, Color(1.0, 0.88, 0.46, 0.98) if is_sel else Color(0.84, 0.88, 0.95, 0.90))
		sub_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(sub_l)

		_equip_slots_box.add_child(card)

	var cost: int = GameState.get_forge_cost(_equip_hero_id)
	_equip_forge_btn.text = ("★ 熔炉强化 " + str(cost) + "G") if wlv < 5 else "★ 武器已满级"
	_equip_forge_btn.disabled = (wlv >= 5 or GameState.gold < cost)

	# 2. Bottom Exact 3-Column Full-Width Armory Cards (matches Mockup 1:1!)
	_equip_list_title.text = "✦  可选" + _slot_label(_equip_slot)
	for c: Node in _equip_list_box.get_children():
		c.queue_free()

	var cur_eq_id: String = GameState.get_hero_equipped_id(_equip_hero_id, _equip_slot)
	var slot_items: Array[String] = []
	for eid: String in GameState.owned_equipment:
		var meta: Dictionary = GameState.EQUIPMENT_CATALOG.get(eid, {}) as Dictionary
		if not meta.is_empty() and str(meta.get("slot", "")) == _equip_slot:
			slot_items.append(eid)

	var page_size: int = 3
	var total_pages: int = maxi(1, int(ceil(float(slot_items.size()) / float(page_size))))
	_equip_page = clampi(_equip_page, 0, total_pages - 1)
	_equip_page_lbl.text = str(_equip_page + 1) + "/" + str(total_pages)
	_equip_prev_page_btn.visible = (total_pages > 1)
	_equip_next_page_btn.visible = (total_pages > 1)
	_equip_page_lbl.visible = (total_pages > 1)
	_equip_prev_page_btn.disabled = (_equip_page <= 0)
	_equip_next_page_btn.disabled = (_equip_page >= total_pages - 1)

	var start_idx: int = _equip_page * page_size
	var end_idx: int = mini(slot_items.size(), start_idx + page_size)

	for idx_i: int in range(start_idx, end_idx):
		var eid: String = slot_items[idx_i]
		var meta: Dictionary = GameState.EQUIPMENT_CATALOG.get(eid, {}) as Dictionary
		var owner_id: String = GameState.get_equipment_owner(eid)
		var is_mine: bool = (eid == cur_eq_id)
		var rarity: String = str(meta.get("rarity", "common"))
		var r_col: Color = _rarity_color(rarity)

		var vcard: PanelContainer = PanelContainer.new()
		vcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vcard.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var top_bg: Color = Color(0.30, 0.23, 0.12, 0.96) if is_mine else (Color(0.18, 0.14, 0.30, 0.95) if rarity == "epic" else Color(0.12, 0.18, 0.29, 0.95))
		var bot_bg: Color = Color(0.14, 0.11, 0.06, 0.98) if is_mine else (Color(0.08, 0.07, 0.15, 0.98) if rarity == "epic" else Color(0.06, 0.09, 0.16, 0.98))
		var brd_c: Color = Color(0.98, 0.84, 0.46, 0.98) if is_mine else r_col
		var vst: StyleBox = _make_gloss_box_style(top_bg, bot_bg, brd_c, 9, 2.0, 14, 12, top_bg, 0.0, 0.26)
		var vst_hov: StyleBox = _make_gloss_box_style(
			top_bg.lightened(0.09), bot_bg.lightened(0.06), Color(0.56, 0.96, 1.0, 1.0),
			9, 2.6, 14, 12, Color(0.18, 0.34, 0.44, 0.96), 0.35, 0.38
		)
		vcard.set_meta("equip_id", eid)
		vcard.set_meta("style_norm", vst)
		vcard.set_meta("style_hov", vst_hov)
		vcard.add_theme_stylebox_override("panel", vst)

		vcard.mouse_entered.connect(func() -> void: _update_equip_stat_preview(eid))
		vcard.mouse_exited.connect(func() -> void:
			if _hovered_equip_id == eid:
				_update_equip_stat_preview("")
		)

		var card_host: Control = Control.new()
		card_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card_host.mouse_filter = Control.MOUSE_FILTER_PASS
		vcard.add_child(card_host)

		var vv: VBoxContainer = VBoxContainer.new()
		vv.set_anchors_preset(Control.PRESET_FULL_RECT)
		vv.add_theme_constant_override("separation", 8)
		card_host.add_child(vv)

		# Top row: Generous 62x62 Metallic Icon Socket + Bold Title + Rarity Pill
		var top_h: HBoxContainer = HBoxContainer.new()
		top_h.add_theme_constant_override("separation", 12)
		vv.add_child(top_h)

		var ic_s: PanelContainer = PanelContainer.new()
		ic_s.custom_minimum_size = Vector2(62, 62)
		ic_s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic_s.add_theme_stylebox_override("panel", _make_gloss_box_style(
			Color(0.24, 0.18, 0.09, 0.96) if is_mine else Color(0.10, 0.14, 0.24, 0.96),
			Color(0.09, 0.07, 0.04, 0.98) if is_mine else Color(0.05, 0.07, 0.13, 0.98),
			brd_c, 6, 1.6, 5, 5, Color(0.10, 0.14, 0.24, 0.96), 0.0, 0.28
		))
		var iic: TextureRect = TextureRect.new()
		iic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		iic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		iic.texture = _load_icon(str(meta.get("icon", "")))
		ic_s.add_child(iic)
		top_h.add_child(ic_s)

		var nv: VBoxContainer = VBoxContainer.new()
		nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nv.alignment = BoxContainer.ALIGNMENT_CENTER
		nv.add_theme_constant_override("separation", 5)
		top_h.add_child(nv)

		var item_title: String = str(meta.get("name", eid))
		if is_mine and _equip_slot == "weapon" and wlv > 0:
			item_title += " +" + str(wlv)
		var nm_lbl: Label = _make_lbl(item_title, 20, Color(1.0, 0.95, 0.78, 1.0) if is_mine else Color(0.96, 0.97, 1.0, 1.0))
		nm_lbl.clip_text = true
		nv.add_child(nm_lbl)

		var tag_h: HBoxContainer = HBoxContainer.new()
		tag_h.add_theme_constant_override("separation", 6)
		nv.add_child(tag_h)
		if not is_mine:
			var r_pill: PanelContainer = PanelContainer.new()
			r_pill.add_theme_stylebox_override("panel", _make_gloss_box_style(
				_rarity_pill_bg(rarity).lightened(0.12), _rarity_pill_bg(rarity).darkened(0.25),
				r_col, 10, 1.2, 11, 2, _rarity_pill_bg(rarity), 0.0, 0.24
			))
			r_pill.add_child(_make_lbl(_rarity_label(rarity), 13, Color(0.95, 0.97, 1.0, 0.98)))
			tag_h.add_child(r_pill)
		else:
			var w_tag: Label = _make_lbl("✦ 当前佩剑" if _equip_slot == "weapon" else "✦ 当前穿戴", 13, Color(1.0, 0.88, 0.52, 0.92))
			tag_h.add_child(w_tag)

		if not is_mine and owner_id != "" and GameState.party.has(owner_id):
			tag_h.add_child(_make_lbl(str(GameState.party[owner_id]["name"]) + "持有", 13, Color(0.78, 0.84, 0.92, 0.88)))

		# Subtle metallic divider
		var dline: ColorRect = ColorRect.new()
		dline.custom_minimum_size = Vector2(0, 1)
		dline.color = Color(brd_c.r, brd_c.g, brd_c.b, 0.34)
		vv.add_child(dline)

		# Bold Centered Stat Summary
		var st_lbl: Label = _make_lbl(_format_equip_stats(meta), 15, Color(0.92, 0.94, 0.98, 0.96))
		st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		st_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		st_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		st_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		vv.add_child(st_lbl)

		# Bottom Full-Bodied Glossy Metallic Gold Action Pill Button
		var eq_btn: Button
		if is_mine:
			eq_btn = _make_glossy_pill_btn("已装备", Color(0.18, 0.16, 0.12, 0.92), Color(0.68, 0.58, 0.36, 0.68))
			eq_btn.custom_minimum_size = Vector2(180, 38)
		else:
			eq_btn = _make_glossy_pill_btn("装 备", Color(0.64, 0.45, 0.14, 0.98), Color(1.0, 0.90, 0.52, 1.0))
			eq_btn.custom_minimum_size = Vector2(180, 38)
		eq_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		eq_btn.mouse_entered.connect(func() -> void: _update_equip_stat_preview(eid))
		eq_btn.pressed.connect(func() -> void:
			if is_mine:
				_status_lbl.text = GameState.unequip_slot(_equip_hero_id, _equip_slot)
			else:
				_status_lbl.text = GameState.equip_item(_equip_hero_id, eid)
			_hovered_equip_id = ""
			_refresh_ui()
		)
		vv.add_child(eq_btn)

		# Corner Ribbon Tag "[已装备]" pinned cleanly to top-right corner of equipped card (exact Mockup match!)
		if is_mine:
			var eq_corner: PanelContainer = PanelContainer.new()
			eq_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
			eq_corner.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			eq_corner.offset_left = -74
			eq_corner.offset_right = 6
			eq_corner.offset_top = -6
			eq_corner.offset_bottom = 20
			eq_corner.add_theme_stylebox_override("panel", _make_gloss_box_style(
				Color(0.84, 0.66, 0.28, 0.98), Color(0.56, 0.40, 0.14, 0.98),
				Color(1.0, 0.94, 0.66, 1.0), 6, 1.2, 8, 2, Color(0.84, 0.66, 0.28, 0.98), 0.0, 0.36
			))
			var ecl: Label = _make_lbl("已装备", 13, Color(1.0, 0.98, 0.88, 1.0))
			ecl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			eq_corner.add_child(ecl)
			card_host.add_child(eq_corner)

		_equip_list_box.add_child(vcard)

	# Pad remaining columns if fewer than 3 cards on the last page so card proportions stay uniform
	for _pad_i: int in range(page_size - (end_idx - start_idx)):
		var spacer: Control = Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_equip_list_box.add_child(spacer)

	_update_equip_stat_preview(_hovered_equip_id)

func _refresh_skills_view() -> void:
	var h: Dictionary = GameState.party[_equip_hero_id]
	_skills_header_lbl.text = "✦  " + str(h["name"]) + " · 战技与终极奥义"
	for c: Node in _skills_cards_box.get_children():
		c.queue_free()

	for sk: Dictionary in GameState.get_hero_skills(_equip_hero_id):
		var sc: PanelContainer = PanelContainer.new()
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var sc_st: StyleBoxFlat = _make_style(Color(0.062, 0.086, 0.148, 0.94), Color(0.90, 0.76, 0.44, 0.72), 1)
		sc_st.border_width_left = 4
		sc_st.content_margin_left = 18
		sc_st.content_margin_right = 18
		sc_st.content_margin_top = 14
		sc_st.content_margin_bottom = 14
		sc.add_theme_stylebox_override("panel", sc_st)
		sc.add_child(SlotCompassWatermark.new(true))

		var sh: HBoxContainer = HBoxContainer.new()
		sh.add_theme_constant_override("separation", 16)
		sc.add_child(sh)

		var ic_box: PanelContainer = PanelContainer.new()
		ic_box.custom_minimum_size = Vector2(76, 76)
		ic_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic_box.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.07, 0.12, 0.96), Color(0.96, 0.82, 0.44, 0.90), 2))
		var sic: TextureRect = TextureRect.new()
		sic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sic.texture = _load_icon(str(sk.get("icon", "")))
		ic_box.add_child(sic)
		sh.add_child(ic_box)

		var sv: VBoxContainer = VBoxContainer.new()
		sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sv.alignment = BoxContainer.ALIGNMENT_CENTER
		sv.add_theme_constant_override("separation", 6)
		sh.add_child(sv)

		var top_r: HBoxContainer = HBoxContainer.new()
		sv.add_child(top_r)
		var sn: Label = _make_lbl(str(sk.get("name", "")), 22, Color(1.0, 0.92, 0.60, 1.0))
		sn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_r.add_child(sn)
		var cpill: PanelContainer = PanelContainer.new()
		cpill.add_theme_stylebox_override("panel", _make_pill_style(Color(0.08, 0.16, 0.28, 0.96), Color(0.46, 0.86, 1.0, 0.86)))
		cpill.add_child(_make_lbl("消耗 " + str(sk.get("cost", "")), 14, Color(0.68, 0.94, 1.0, 1.0)))
		top_r.add_child(cpill)

		var sd: Label = _make_lbl(str(sk.get("desc", "")), 16, Color(0.86, 0.88, 0.94, 0.92))
		sd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sv.add_child(sd)
		_skills_cards_box.add_child(sc)

	# Tactical Role Summary Card at bottom of Skills Tab
	var note_card: PanelContainer = PanelContainer.new()
	note_card.add_theme_stylebox_override("panel", _make_style(Color(0.055, 0.075, 0.130, 0.90), Color(0.62, 0.72, 0.86, 0.45), 1))
	var nv: VBoxContainer = VBoxContainer.new()
	nv.add_theme_constant_override("separation", 4)
	note_card.add_child(nv)
	nv.add_child(_make_lbl("◆ 战斗定位与武器共鸣", 16, Color(0.96, 0.86, 0.56, 0.95)))
	var wlv: int = int(h.get("weapon_level", 0))
	nv.add_child(_make_lbl("当前武器锻造等级：+" + str(wlv) + "（已提供 攻击 +" + str(wlv * 4) + "、最大生命 +" + str(wlv * 8) + "）。在「装备配置」中可随时强化兵器。", 14, Color(0.80, 0.85, 0.92, 0.88)))
	_skills_cards_box.add_child(note_card)

func _refresh_party_view() -> void:
	for c: Node in _party_cards_row.get_children():
		c.queue_free()

	var total_power: int = 0
	var recruited_cnt: int = 0
	var roles: Array[String] = []
	for id: String in _get_recruited_ids():
		var h: Dictionary = GameState.party[id]
		recruited_cnt += 1
		total_power += GameState.get_hero_power(id)
		roles.append(str(h["role"]))
		_party_cards_row.add_child(_build_hero_showcase_card(h))

	var pact_txt: String = ("龙契 Lv." + str(GameState.dragon_pact_level)) if GameState.dragon_pact_level > 0 else "龙契待觉醒"
	_party_summary_lbl.text = "❖ 碎星旅团总战力：" + str(total_power) + "   ·   当前出战 " + str(recruited_cnt) + " 人（" + " / ".join(roles) + "）   ·   " + pact_txt

func _build_hero_showcase_card(h: Dictionary) -> PanelContainer:
	var id: String = str(h["id"])
	var accent: Color = _hero_accent(id)
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(310, 0)
	var card_st: StyleBoxFlat = _make_style(Color(0.062, 0.086, 0.148, 0.94), Color(0.84, 0.70, 0.42, 0.72), 1)
	card_st.border_width_top = 3
	card_st.border_color = accent
	card_st.content_margin_left = 26
	card_st.content_margin_right = 26
	card_st.content_margin_top = 20
	card_st.content_margin_bottom = 18
	card.add_theme_stylebox_override("panel", card_st)
	var card_frame: OrnateStarFrame = OrnateStarFrame.new(false, 5.0)
	card_frame.gold_color = Color(accent.r, accent.g, accent.b, 0.65)
	card.add_child(card_frame)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)

	var wlv: int = int(h.get("weapon_level", 0))
	var hp_val: int = GameState.get_hero_max_hp(id)
	var atk_val: int = GameState.get_hero_atk(id)
	var def_val: int = GameState.get_hero_def(id)
	var spd_val: int = GameState.get_hero_spd(id)
	var crit_val: int = GameState.get_hero_crit(id)
	var pow_val: int = GameState.get_hero_power(id)
	var next_exp: int = maxi(1, int(h["level"]) * 120)

	var head_h: HBoxContainer = HBoxContainer.new()
	v.add_child(head_h)
	var tv: VBoxContainer = VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_h.add_child(tv)
	tv.add_child(_make_lbl(str(h["name"]) + "  Lv." + str(h["level"]), 22, Color(1.0, 0.93, 0.64, 1.0)))
	tv.add_child(_make_lbl(str(h["role"]), 14, accent))
	var pw_pill: PanelContainer = PanelContainer.new()
	pw_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pw_pill.add_theme_stylebox_override("panel", _make_pill_style(Color(0.20, 0.15, 0.07, 0.94), Color(0.98, 0.82, 0.42, 0.88)))
	pw_pill.add_child(_make_lbl("战力 " + str(pow_val), 15, Color(1.0, 0.92, 0.56, 1.0)))
	head_h.add_child(pw_pill)

	# Portrait + Glowing Rune Pedestal + Pixel Sprite mini-stage
	var pstage: Control = Control.new()
	pstage.custom_minimum_size = Vector2(0, 178)
	v.add_child(pstage)
	pstage.add_child(AstrolabeStageBackdrop.new(Vector2(0.50, 0.46), 0.44, accent, false))
	var pic: TextureRect = TextureRect.new()
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.offset_left = 14
	pic.offset_right = -14
	pic.offset_top = 4
	pic.offset_bottom = -14
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture = _portraits.get(id, null) as Texture2D
	pstage.add_child(pic)
	var sp_tr: TextureRect = TextureRect.new()
	sp_tr.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	sp_tr.offset_left = -76
	sp_tr.offset_right = -4
	sp_tr.offset_top = -80
	sp_tr.offset_bottom = -4
	sp_tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sp_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sp_tr.texture = _hero_sprites.get(id, null) as Texture2D
	pstage.add_child(sp_tr)

	var hp_row: HBoxContainer = HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 8)
	v.add_child(hp_row)
	hp_row.add_child(_make_lbl("HP", 14, Color(0.52, 0.96, 0.72, 1.0)))
	var hp_b: ProgressBar = _make_progress_bar(Color(0.24, 0.88, 0.54, 1.0), 11)
	hp_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_b.max_value = hp_val
	hp_b.value = hp_val
	hp_row.add_child(hp_b)
	hp_row.add_child(_make_lbl(str(hp_val) + "/" + str(hp_val), 14, Color(0.76, 0.96, 0.84, 0.94)))

	var exp_row: HBoxContainer = HBoxContainer.new()
	exp_row.add_theme_constant_override("separation", 8)
	v.add_child(exp_row)
	exp_row.add_child(_make_lbl("EXP", 13, Color(0.94, 0.84, 0.56, 0.92)))
	var exp_b: ProgressBar = _make_progress_bar(Color(0.96, 0.78, 0.34, 1.0), 9)
	exp_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exp_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	exp_b.max_value = next_exp
	exp_b.value = int(h["exp"])
	exp_row.add_child(exp_b)
	exp_row.add_child(_make_lbl(str(h["exp"]) + "/" + str(next_exp), 13, Color(0.84, 0.88, 0.94, 0.86)))

	var sgrid: GridContainer = GridContainer.new()
	sgrid.columns = 2
	sgrid.add_theme_constant_override("h_separation", 6)
	sgrid.add_theme_constant_override("v_separation", 5)
	v.add_child(sgrid)
	for ms: Array in [
		["攻击", str(atk_val), Color(1.0, 0.84, 0.46, 1.0)],
		["防御", str(def_val), Color(0.66, 0.86, 1.0, 1.0)],
		["速度", str(spd_val), Color(0.76, 0.96, 0.94, 1.0)],
		["暴击", str(crit_val) + "%", Color(1.0, 0.68, 0.56, 1.0)],
	]:
		var mcell: PanelContainer = PanelContainer.new()
		mcell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var mst: StyleBoxFlat = _make_style(Color(0.045, 0.060, 0.112, 0.92), Color(0.62, 0.54, 0.36, 0.42), 1)
		mst.content_margin_left = 8
		mst.content_margin_right = 8
		mst.content_margin_top = 4
		mst.content_margin_bottom = 4
		mcell.add_theme_stylebox_override("panel", mst)
		var mh: HBoxContainer = HBoxContainer.new()
		mcell.add_child(mh)
		var ml1: Label = _make_lbl(str(ms[0]), 14, Color(0.78, 0.80, 0.88, 0.88))
		ml1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mh.add_child(ml1)
		mh.add_child(_make_lbl(str(ms[1]), 16, ms[2] as Color))
		sgrid.add_child(mcell)

	var load_box: PanelContainer = PanelContainer.new()
	load_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	load_box.add_theme_stylebox_override("panel", _make_style(Color(0.045, 0.060, 0.110, 0.90), Color(0.70, 0.60, 0.38, 0.44), 1))
	v.add_child(load_box)
	var lbv: VBoxContainer = VBoxContainer.new()
	lbv.add_theme_constant_override("separation", 4)
	load_box.add_child(lbv)
	var w_tag: String = str(h["weapon_name"]) + ((" +" + str(wlv)) if wlv > 0 else "")
	lbv.add_child(_make_lbl("✦ 武器：" + w_tag, 14, Color(1.0, 0.88, 0.52, 0.96)))
	lbv.add_child(_make_lbl("✦ 饰品：" + str(h["relic_name"]), 14, Color(0.76, 0.88, 1.0, 0.92)))
	var sk_lbl: Label = _make_lbl("◆ " + str(h["skill_desc"]), 13, Color(0.80, 0.84, 0.90, 0.86))
	sk_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbv.add_child(sk_lbl)

	var btn_h: HBoxContainer = HBoxContainer.new()
	btn_h.add_theme_constant_override("separation", 8)
	v.add_child(btn_h)
	var btn_eq: Button = _make_glossy_pill_btn("❖ 更换装备", Color(0.11, 0.32, 0.42, 0.94), Color(0.46, 0.84, 0.94, 0.88))
	btn_eq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_eq.custom_minimum_size = Vector2(100, 38)
	btn_eq.pressed.connect(func() -> void:
		_equip_hero_id = id
		open_tab("equip")
	)
	btn_h.add_child(btn_eq)

	var cost: int = GameState.get_forge_cost(id)
	var btn_forge: Button = _make_glossy_pill_btn("★ 强化 " + str(cost) + "G" if wlv < 5 else "★ 已满级", Color(0.42, 0.28, 0.11, 0.94), Color(0.98, 0.82, 0.42, 0.92))
	btn_forge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_forge.custom_minimum_size = Vector2(100, 38)
	btn_forge.disabled = (wlv >= 5 or GameState.gold < cost)
	btn_forge.pressed.connect(func() -> void:
		if GameState.forge_upgrade_weapon(id):
			_status_lbl.text = "★ 巴尔多熔炉锻造成功！" + str(h["name"]) + " 武器强化至 +" + str(GameState.party[id]["weapon_level"])
			_refresh_ui()
	)
	btn_h.add_child(btn_forge)
	return card

func _load_bag_item_icon(meta: Dictionary) -> Texture2D:
	var px_path: String = str(meta.get("pixel_icon", ""))
	if px_path != "" and ResourceLoader.exists(px_path):
		return _load_icon(px_path)
	return _load_icon(str(meta.get("icon", "")))

func _rarity_stars(r: String) -> String:
	if r == "epic":
		return "★★★★★"
	if r == "rare":
		return "★★★★"
	return "★★★"

func _refresh_bag_view() -> void:
	for cid: String in _bag_filter_btns.keys():
		var b: Button = _bag_filter_btns[cid] as Button
		_style_filter_btn(b, cid == _bag_category)

	for c: Node in _bag_grid.get_children():
		c.queue_free()

	var ordered_ids: Array[String] = ["star_iron", "dragon_scale", "frost_core", "molten_core", "stardew_vial", "starlight_tea", "forge_roast", "starberry", "astral_compass", "red_iron_map"]
	var owned_kinds: int = 0
	var total_qty: int = 0
	for iid: String in ordered_ids:
		var q: int = GameState.get_item_count(iid)
		if q > 0:
			owned_kinds += 1
			total_qty += q
	if _bag_summary_lbl != null:
		_bag_summary_lbl.text = "收录 " + str(owned_kinds) + " / " + str(ordered_ids.size()) + " 种 · 合计 " + str(total_qty) + " 件"

	var visible_ids: Array[String] = []
	for item_id: String in ordered_ids:
		var meta: Dictionary = GameState.ITEM_CATALOG.get(item_id, {}) as Dictionary
		if meta.is_empty():
			continue
		var cat: String = str(meta.get("category", "material"))
		if _bag_category != "all" and cat != _bag_category:
			continue
		var cnt: int = GameState.get_item_count(item_id)
		if cnt <= 0 and cat != "material":
			continue
		visible_ids.append(item_id)
		_bag_grid.add_child(_build_bag_slot(item_id, meta, cnt))

	if not visible_ids.is_empty() and not (visible_ids.has(_selected_item_id)):
		_selected_item_id = visible_ids[0]
	_refresh_item_detail()

func _category_label(cat: String) -> String:
	if cat == "material":
		return "锻造素材"
	if cat == "consumable":
		return "补给消耗"
	return "贵重珍品"

func _build_bag_slot(item_id: String, meta: Dictionary, cnt: int) -> PanelContainer:
	var is_sel: bool = (item_id == _selected_item_id)
	var rarity: String = str(meta.get("rarity", "common"))
	var r_col: Color = _rarity_color(rarity)
	var slot: PanelContainer = PanelContainer.new()
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot.custom_minimum_size = Vector2(126, 134)

	var bg_col: Color = Color(0.22, 0.17, 0.09, 0.96) if is_sel else (Color(0.068, 0.096, 0.156, 0.94) if cnt > 0 else Color(0.048, 0.064, 0.106, 0.78))
	var bd_col: Color = Color(1.0, 0.89, 0.50, 1.0) if is_sel else Color(r_col.r, r_col.g, r_col.b, 0.68 if cnt > 0 else 0.30)
	var st: StyleBoxFlat = _make_style(bg_col, bd_col, 2 if is_sel else 1)
	st.set_corner_radius_all(8)
	st.content_margin_left = 8
	st.content_margin_right = 8
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	slot.add_theme_stylebox_override("panel", st)

	if is_sel:
		var sel_frame: OrnateStarFrame = OrnateStarFrame.new(false, 3.0)
		sel_frame.gold_color = Color(1.0, 0.90, 0.54, 0.92)
		slot.add_child(sel_frame)

	var btn: Button = Button.new()
	btn.flat = true
	btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.pressed.connect(func() -> void:
		if _sfx != null:
			_sfx.play_ui_move()
		_selected_item_id = item_id
		_refresh_bag_view()
	)
	slot.add_child(btn)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 5)
	slot.add_child(vb)

	# Square pixel icon recess with top-left rarity gem + bottom-right qty badge
	var ic_stage: Control = Control.new()
	ic_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic_stage.custom_minimum_size = Vector2(0, 86)
	ic_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(ic_stage)

	var ic_center: CenterContainer = CenterContainer.new()
	ic_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic_stage.add_child(ic_center)
	var ic: TextureRect = TextureRect.new()
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.custom_minimum_size = Vector2(74, 74)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.texture = _load_bag_item_icon(meta)
	ic.modulate = Color(1.0, 1.0, 1.0, 1.0) if cnt > 0 else Color(0.55, 0.60, 0.68, 0.42)
	ic_center.add_child(ic)

	var gem_lbl: Label = _make_lbl("✦", 12, Color(r_col.r, r_col.g, r_col.b, 0.92 if cnt > 0 else 0.35))
	gem_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gem_lbl.position = Vector2(2, -2)
	ic_stage.add_child(gem_lbl)

	var qty_pill: PanelContainer = PanelContainer.new()
	qty_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qty_pill.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	qty_pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	qty_pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var qp_st: StyleBoxFlat = StyleBoxFlat.new()
	qp_st.bg_color = Color(0.05, 0.08, 0.14, 0.92)
	qp_st.border_color = Color(0.92, 0.78, 0.44, 0.76) if cnt > 0 else Color(0.42, 0.46, 0.54, 0.40)
	qp_st.set_border_width_all(1)
	qp_st.set_corner_radius_all(5)
	qp_st.content_margin_left = 6
	qp_st.content_margin_right = 6
	qp_st.content_margin_top = 1
	qp_st.content_margin_bottom = 1
	qty_pill.add_theme_stylebox_override("panel", qp_st)
	var qty: Label = _make_lbl("×" + str(cnt), 13, Color(1.0, 0.93, 0.64, 0.98) if cnt > 0 else Color(0.52, 0.56, 0.64, 0.68))
	qty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qty_pill.add_child(qty)
	ic_stage.add_child(qty_pill)

	var nm: Label = _make_lbl(str(meta.get("name", item_id)), 14, r_col if cnt > 0 else Color(0.62, 0.66, 0.74, 0.65))
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vb.add_child(nm)
	return slot

func _refresh_item_detail() -> void:
	var meta: Dictionary = GameState.ITEM_CATALOG.get(_selected_item_id, {}) as Dictionary
	if meta.is_empty():
		_detail_name.text = "空行囊"
		_detail_epithet.text = "「行囊空空如也」"
		_detail_rarity_lbl.text = "—"
		_detail_qty_lbl.text = "持有 ×0"
		_detail_price_lbl.text = "—"
		_detail_desc.text = "当前分类下暂无物品。"
		_detail_banter_card.visible = false
		_detail_usage_lbl.text = "探索边境石桥、红铁镇与野外裂谷可获得更多远征物资。"
		_detail_obtain_lbl.text = "各地补给箱、采矿点与战利品"
		_detail_icon.texture = null
		_btn_use_item.disabled = true
		_btn_sell_item.disabled = true
		return

	var cnt: int = GameState.get_item_count(_selected_item_id)
	var cat: String = str(meta.get("category", "material"))
	var rarity: String = str(meta.get("rarity", "common"))
	var price: int = int(meta.get("sell_price", 0))
	var r_col: Color = _rarity_color(rarity)
	_detail_icon.texture = _load_bag_item_icon(meta)
	_detail_name.text = "✦ " + str(meta.get("name", _selected_item_id)) + " ✦"
	_detail_name.add_theme_color_override("font_color", r_col)
	var epithet: String = str(meta.get("epithet", _category_label(cat)))
	_detail_epithet.text = "「" + epithet + "」"
	_detail_rarity_lbl.text = _rarity_label(rarity) + " " + _rarity_stars(rarity)
	_detail_rarity_lbl.add_theme_color_override("font_color", r_col)
	_detail_qty_lbl.text = "持有 ×" + str(cnt)
	_detail_price_lbl.text = ("估值 " + str(price) + " G") if price > 0 else "非卖珍品"
	_detail_desc.text = str(meta.get("desc", ""))

	var banter_q: String = str(meta.get("banter_quote", ""))
	if banter_q != "":
		_detail_banter_card.visible = true
		var spk_id: String = str(meta.get("banter_speaker", "mia"))
		_detail_banter_avatar.texture = _portraits.get(spk_id, _portraits.get("ash", null)) as Texture2D
		_detail_banter_quote.text = "“" + banter_q + "”"
		_detail_banter_speaker.text = "—— " + str(meta.get("banter_name", "旅团成员"))
	else:
		_detail_banter_card.visible = false

	_detail_usage_lbl.text = str(meta.get("usage_short", "用于旅团远征强化与补给。"))
	_detail_obtain_lbl.text = str(meta.get("obtain_short", "边境据点、野外采集与强敌战利品。"))

	if cat == "consumable":
		_btn_use_item.text = "✦ 使用补给"
		_btn_use_item.disabled = (cnt <= 0)
	elif _selected_item_id == "dragon_scale":
		var need: int = maxi(1, GameState.dragon_pact_level) * 2
		_btn_use_item.text = "✦ 强化龙契 (×" + str(need) + ")"
		_btn_use_item.disabled = (cnt < need or not bool(GameState.flags.get("dragon_pact_unlocked", false)) or GameState.dragon_pact_level >= 5)
	else:
		_btn_use_item.text = "熔炉 / 剧情专用"
		_btn_use_item.disabled = true

	_btn_sell_item.text = ("出售 +" + str(price) + " G") if price > 0 else "不可出售"
	_btn_sell_item.disabled = (price <= 0 or cnt <= 0)

# --- STYLING HELPERS ---
func _make_folder_tab_btn(txt: String) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(166, 44)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.78))
	b.add_theme_constant_override("shadow_offset_y", 2)
	if _font != null:
		b.add_theme_font_override("font", _font)
	return b

func _style_folder_tab(b: Button, active: bool) -> void:
	b.add_theme_color_override("font_color", Color(1.0, 0.95, 0.70, 1.0) if active else Color(0.76, 0.80, 0.88, 0.86))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.82, 1.0))
	var st: StyleBox = _make_gloss_box_style(
		Color(0.52, 0.39, 0.18, 0.98) if active else Color(0.13, 0.17, 0.26, 0.92),
		Color(0.24, 0.18, 0.09, 0.98) if active else Color(0.06, 0.09, 0.16, 0.94),
		Color(1.0, 0.88, 0.50, 1.0) if active else Color(0.60, 0.56, 0.44, 0.62),
		9, 2.0 if active else 1.2, 16, 8, Color(0.52, 0.39, 0.18, 0.98), 0.0, 0.36 if active else 0.16, true
	)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", st)

func _style_filter_btn(b: Button, active: bool) -> void:
	b.add_theme_color_override("font_color", Color(1.0, 0.94, 0.60, 1.0) if active else Color(0.76, 0.80, 0.88, 0.86))
	var st: StyleBox = _make_gloss_box_style(
		Color(0.36, 0.27, 0.13, 0.96) if active else Color(0.11, 0.14, 0.22, 0.92),
		Color(0.18, 0.13, 0.06, 0.96) if active else Color(0.06, 0.08, 0.14, 0.94),
		Color(1.0, 0.86, 0.44, 1.0) if active else Color(0.54, 0.52, 0.40, 0.56),
		7, 1.8 if active else 1.2, 12, 5, Color(0.36, 0.27, 0.13, 0.96), 0.0, 0.28 if active else 0.14
	)
	b.add_theme_stylebox_override("normal", st)

func _make_arrow_btn(txt: String) -> Button:
	var b: Button = Button.new()
	b.text = ""
	b.custom_minimum_size = Vector2(30, 40)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.flat = true
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_child(GildedWingArrow.new(-1.0 if txt == "◀" else 1.0))
	return b

func _make_glossy_pill_btn(txt: String, bg_col: Color, border_col: Color) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(148, 42)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90, 1.0))
	b.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.96, 1.0))
	b.add_theme_color_override("font_disabled_color", Color(0.62, 0.62, 0.66, 0.78))
	b.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.78))
	b.add_theme_constant_override("shadow_offset_y", 2)
	b.add_theme_font_size_override("font_size", 18)
	if _font != null:
		b.add_theme_font_override("font", _font)
	var st_n: StyleBox = _make_gloss_box_style(bg_col.lightened(0.16), bg_col.darkened(0.38), border_col, 19, 2.0, 16, 6, bg_col, 0.0, 0.44)
	var st_h: StyleBox = _make_gloss_box_style(bg_col.lightened(0.28), bg_col.darkened(0.24), Color(1.0, 0.95, 0.70, 1.0), 19, 2.2, 16, 6, bg_col, 0.0, 0.54)
	var st_d: StyleBox = _make_gloss_box_style(Color(0.11, 0.12, 0.17, 0.84), Color(0.06, 0.07, 0.11, 0.88), Color(0.42, 0.42, 0.46, 0.58), 19, 1.2, 16, 6, Color(0.11, 0.12, 0.17, 0.84), 0.0, 0.12)
	b.add_theme_stylebox_override("normal", st_n)
	b.add_theme_stylebox_override("hover", st_h)
	b.add_theme_stylebox_override("pressed", st_h)
	b.add_theme_stylebox_override("disabled", st_d)
	return b

func _make_gloss_box_style(top_col: Color, bot_col: Color, border_col: Color, corner_r: int, bw: float, pad_x: int, pad_y: int, right_col: Color, horiz_mix: float, gloss_str: float, flat_bottom: bool = false) -> StyleBoxTexture:
	var key: String = "%s_%s_%s_%d_%.1f_%d_%d_%s_%.2f_%.2f_%s" % [
		top_col.to_html(), bot_col.to_html(), border_col.to_html(),
		corner_r, bw, pad_x, pad_y, right_col.to_html(), horiz_mix, gloss_str, str(flat_bottom)
	]
	if _gloss_style_cache.has(key):
		return _gloss_style_cache[key] as StyleBoxTexture

	var sz: int = 64
	var half: float = float(sz) * 0.5
	var rad: float = clampf(float(corner_r), 2.0, 22.0)
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var b_hi: Color = border_col.lightened(0.24)
	var b_lo: Color = border_col.darkened(0.22)

	for py: int in range(sz):
		var v: float = float(py) / float(sz - 1)
		for px: int in range(sz):
			var u: float = float(px) / float(sz - 1)
			var use_rad: float = 0.0 if (flat_bottom and py > sz - 10) else rad
			var qx: float = absf((float(px) + 0.5) - half) - (half - 1.5 - use_rad)
			var qy: float = absf((float(py) + 0.5) - half) - (half - 1.5 - use_rad)
			var d: float = Vector2(maxf(qx, 0.0), maxf(qy, 0.0)).length() + minf(maxf(qx, qy), 0.0) - use_rad
			if flat_bottom and py >= sz - 2:
				d = minf(d, -bw - 1.0)

			if d > 1.0:
				img.set_pixel(px, py, Color(0.0, 0.0, 0.0, 0.0))
				continue

			var outer_a: float = clampf(0.5 - d, 0.0, 1.0)
			if d > -bw:
				var bcol: Color = b_hi.lerp(b_lo, v)
				bcol.a *= outer_a
				img.set_pixel(px, py, bcol)
			else:
				var c: Color = top_col.lerp(bot_col, smoothstep(0.0, 1.0, v))
				if horiz_mix > 0.001:
					c = c.lerp(right_col, smoothstep(0.18, 1.0, u) * horiz_mix)
				# Glossy top specular sheen & crisp top rim highlight
				var top_sheen: float = exp(-v * 5.8) * gloss_str
				var inner_rim: float = smoothstep(-bw - 3.2, -bw - 0.5, d) * (1.0 - smoothstep(0.25, 0.65, v)) * gloss_str * 0.85
				var bot_shade: float = smoothstep(0.72, 1.0, v) * 0.18
				var r_val: float = clampf(c.r + top_sheen * 0.95 + inner_rim * 1.0 - bot_shade * c.r, 0.0, 1.0)
				var g_val: float = clampf(c.g + top_sheen * 0.90 + inner_rim * 0.95 - bot_shade * c.g, 0.0, 1.0)
				var b_val: float = clampf(c.b + top_sheen * 0.78 + inner_rim * 0.82 - bot_shade * c.b, 0.0, 1.0)
				img.set_pixel(px, py, Color(r_val, g_val, b_val, c.a * outer_a))

	var tex: ImageTexture = ImageTexture.create_from_image(img)
	var sbt: StyleBoxTexture = StyleBoxTexture.new()
	sbt.texture = tex
	var m: float = clampf(rad + bw + 2.0, 10.0, 24.0)
	sbt.texture_margin_left = m
	sbt.texture_margin_right = m
	sbt.texture_margin_top = m
	sbt.texture_margin_bottom = 4.0 if flat_bottom else m
	sbt.content_margin_left = float(pad_x)
	sbt.content_margin_right = float(pad_x)
	sbt.content_margin_top = float(pad_y)
	sbt.content_margin_bottom = float(pad_y)
	_gloss_style_cache[key] = sbt
	return sbt

func _make_key_hint(key_txt: String, desc_txt: String) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var cap: PanelContainer = PanelContainer.new()
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.92, 0.92, 0.94, 0.94)
	st.set_corner_radius_all(4)
	st.content_margin_left = 6
	st.content_margin_right = 6
	st.content_margin_top = 1
	st.content_margin_bottom = 1
	cap.add_theme_stylebox_override("panel", st)
	cap.add_child(_make_lbl(key_txt, 13, Color(0.08, 0.10, 0.16, 1.0)))
	h.add_child(cap)
	h.add_child(_make_lbl(desc_txt, 14, Color(0.86, 0.88, 0.94, 0.90)))
	return h

func _make_style(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(7)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s

func _make_pill_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(12)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s

func _make_progress_bar(fill_col: Color, h: int) -> ProgressBar:
	var pb: ProgressBar = ProgressBar.new()
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(96, h)
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.06, 0.11, 0.96)
	bg.border_color = Color(0.82, 0.68, 0.38, 0.72)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(4)
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.set_corner_radius_all(3)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fill)
	pb.add_child(GlossBarOverlay.new())
	return pb

func _make_lbl(txt: String, sz: int, col: Color) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.76))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_font_size_override("font_size", sz)
	if _font != null:
		l.add_theme_font_override("font", _font)
	return l

func _make_btn(txt: String, min_w: int = 140, min_h: int = 38, font_sz: int = 16) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(min_w, min_h)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_color_override("font_color", Color(0.96, 0.92, 0.76, 1.0))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.97, 0.86, 1.0))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.86, 0.44, 1.0))
	b.add_theme_color_override("font_disabled_color", Color(0.48, 0.50, 0.56, 0.72))
	b.add_theme_font_size_override("font_size", font_sz)
	if _font != null:
		b.add_theme_font_override("font", _font)
	var st_n: StyleBoxFlat = _make_style(Color(0.085, 0.112, 0.180, 0.94), Color(0.76, 0.64, 0.36, 0.78), 1)
	var st_h: StyleBoxFlat = _make_style(Color(0.24, 0.18, 0.09, 0.96), Color(1.0, 0.88, 0.48, 1.0), 2)
	var st_d: StyleBoxFlat = _make_style(Color(0.06, 0.07, 0.11, 0.74), Color(0.32, 0.32, 0.36, 0.52), 1)
	for s: StyleBoxFlat in [st_n, st_h, st_d]:
		s.content_margin_left = 10
		s.content_margin_right = 10
		s.content_margin_top = 4
		s.content_margin_bottom = 4
	b.add_theme_stylebox_override("normal", st_n)
	b.add_theme_stylebox_override("hover", st_h)
	b.add_theme_stylebox_override("pressed", st_h)
	b.add_theme_stylebox_override("disabled", st_d)
	return b
