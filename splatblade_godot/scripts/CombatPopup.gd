extends CanvasLayer
class_name CombatPopup

## Screen-space pixel-snapped combat floating text system shared by all five battlefields.
## - Crisp dark hard-edge outline + short pixel drop shadow (no perspective blur)
## - Strict semantic color & symbol coding:
##     * Damage  : bold crimson-red numbers (crit / heavy scaled & brighter)
##     * Trigger : luminous gold short tags with a hand-drawn pixel 4-point star
##     * Notice  : crisp pure-white hints (weakness / block / evade / debuff)
##     * Heal    : bright emerald-green +numbers
## - Smart slot de-confliction places tags to the upper-right of the target's head and
##   HP bar, stacking multi-hit or simultaneous trigger+damage readouts without overlap.

const FONT_COMBAT: Font = preload("res://assets/fonts/pixel_combat.tres")
const FONT_UI: Font = preload("res://assets/fonts/pixel_ui.tres")

const COL_OUTLINE := Color("120816")
const COL_SHADOW := Color("09040d")
const COL_DAMAGE := Color("ff3258")
const COL_DAMAGE_CRIT := Color("ff473a")
const COL_DAMAGE_TOP := Color("ff7c94")
const COL_TRIGGER := Color("ffe678")
const COL_NOTICE := Color("f7fbff")
const COL_HEAL := Color("6bffb3")
const COL_ICE := Color("94f6ff")
const COL_BURN := Color("ff8e47")

const DURATION := 1.08
const HOLD_UNTIL := 0.78

enum Kind { DAMAGE, CRIT_DAMAGE, TRIGGER, NOTICE, HEAL, SPLIT_DAMAGE }

var _canvas: _PopupCanvas
var _entries: Array[Dictionary] = []

func _ready() -> void:
	layer = 19
	_canvas = _PopupCanvas.new()
	_canvas.name = "CombatPopupCanvas"
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.entries = _entries
	add_child(_canvas)

func _process(delta: float) -> void:
	if _entries.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	var vp := get_viewport().get_visible_rect().size
	var alive: Array[Dictionary] = []
	for e: Dictionary in _entries:
		e.age = float(e.age) + delta
		if e.age < float(e.duration):
			if cam != null and not cam.is_position_behind(e.world_pos):
				e.screen_anchor = cam.unproject_position(e.world_pos)
			e.vp_size = vp
			alive.append(e)
	_entries.assign(alive)
	_canvas.queue_redraw()

## Primary explicit spawn API for semantic combat popups.
func spawn_semantic(world_pos: Vector3, text: String, kind: Kind, accent: Color = Color.TRANSPARENT, split_value: String = "", prefer_left := false) -> void:
	var normalized := text.replace("−", "-")
	var val_norm := split_value.replace("−", "-")
	var cam := get_viewport().get_camera_3d()
	var vp := get_viewport().get_visible_rect().size
	var anchor := Vector2(vp.x * 0.5, vp.y * 0.45)
	if cam != null and not cam.is_position_behind(world_pos):
		anchor = cam.unproject_position(world_pos)

	var place_left := anchor.x > vp.x - 240.0 or (prefer_left and anchor.x > 240.)
	var base_dx := -42.0 if place_left else 40.0
	# Triggers/notices sit above the primary damage slot (matching rift-pixel-study layout)
	var preferred_slot := 0
	match kind:
		Kind.DAMAGE, Kind.CRIT_DAMAGE:
			preferred_slot = 0
		Kind.TRIGGER, Kind.SPLIT_DAMAGE:
			preferred_slot = -1
		Kind.NOTICE:
			preferred_slot = -2
		Kind.HEAL:
			preferred_slot = 0

	var chosen_slot := _claim_slot(anchor, preferred_slot)
	var color := accent
	var font_px := 36
	var has_star := false

	match kind:
		Kind.DAMAGE:
			if color.a < 0.01:
				color = COL_DAMAGE
			font_px = 38
		Kind.CRIT_DAMAGE:
			if color.a < 0.01:
				color = COL_DAMAGE_CRIT
			font_px = 44
		Kind.TRIGGER:
			if color.a < 0.01:
				color = COL_TRIGGER
			font_px = 30 if normalized.length() <= 6 else 24
			has_star = true
		Kind.NOTICE:
			if color.a < 0.01:
				color = COL_NOTICE
			font_px = 26 if normalized.length() <= 8 else 22
		Kind.HEAL:
			if color.a < 0.01:
				color = COL_HEAL
			font_px = 34 if normalized.length() <= 6 else 26
		Kind.SPLIT_DAMAGE:
			if color.a < 0.01:
				color = COL_TRIGGER
			font_px = 28
			has_star = true

	var entry := {
		"world_pos": world_pos,
		"screen_anchor": anchor,
		"vp_size": vp,
		"text": normalized,
		"split_value": val_norm,
		"kind": kind,
		"color": color,
		"font_px": font_px,
		"has_star": has_star,
		"base_dx": base_dx,
		"align_right": place_left,
		"slot": chosen_slot,
		"age": 0.0,
		"duration": DURATION if kind != Kind.NOTICE or normalized.length() <= 10 else 1.45,
	}
	_entries.append(entry)
	_canvas.queue_redraw()

## Drop-in smart adapter for legacy _spawn_floating_text(world_pos, txt, col) calls.
func spawn(world_pos: Vector3, txt: String, col: Color = Color.WHITE) -> void:
	var s := txt.strip_edges().replace("−", "-")
	if s.is_empty():
		return

	# Pure heal / recovery (+36, +20 HP, +10 HP +1 SP)
	if s.begins_with("+"):
		spawn_semantic(world_pos, s, Kind.HEAL, COL_HEAL)
		return

	# Pure damage (-39, -58!)
	if s.begins_with("-"):
		var heavy := s.ends_with("!") or (col.g > 0.75 and col.r > 0.85)
		spawn_semantic(world_pos, s, Kind.CRIT_DAMAGE if heavy else Kind.DAMAGE)
		return

	# Compound mechanism + damage (e.g., "碎冰 -10", "灼烧 -10", "击退 -12!", "冰裂追击 +8")
	var parts := s.split(" ", false)
	if parts.size() == 2 and (parts[1].begins_with("-") or parts[1].begins_with("+")):
		var tag := parts[0]
		var val := parts[1]
		var tag_col := COL_TRIGGER
		if "碎冰" in tag or "冰滑" in tag:
			tag_col = COL_ICE
		elif "灼烧" in tag:
			tag_col = COL_BURN
		spawn_semantic(world_pos, tag, Kind.SPLIT_DAMAGE, tag_col, val)
		return

	# Crisp white defensive / evade / status notices
	if s.begins_with("格挡") or s.begins_with("避开") or s.begins_with("护航") or s.begins_with("攻-") or s.begins_with("弱点"):
		spawn_semantic(world_pos, s, Kind.NOTICE, COL_NOTICE)
		return

	# Dialogue bark over unit (e.g. Kain's quote on bridge)
	if s.begins_with("「"):
		spawn_semantic(world_pos, s, Kind.NOTICE, Color("ffd9cc"))
		return

	# All remaining short combat triggers ("断线", "暴击", "破印", "三响 · 破息", "鸣星 +1 响", etc.)
	spawn_semantic(world_pos, s, Kind.TRIGGER, COL_TRIGGER)

func _claim_slot(anchor: Vector2, preferred: int) -> int:
	var used: Array[int] = []
	for e: Dictionary in _entries:
		if float(e.age) < 0.72 and (e.screen_anchor as Vector2).distance_to(anchor) < 105.0:
			used.append(int(e.slot))
	if preferred not in used:
		return preferred
	# Fan upward first so numbers never drop over the unit's face/HP bar
	for delta_slot: int in [-1, 1, -2, 2, -3, 3]:
		var cand := preferred + delta_slot
		if cand not in used:
			return cand
	return preferred - 3


class _PopupCanvas extends Control:
	var entries: Array[Dictionary] = []
	var _areas: Array[Rect2] = []

	func _draw() -> void:
		_areas.clear()
		if entries.is_empty():
			return
		for e: Dictionary in entries:
			_draw_entry(e)

	func _draw_entry(e: Dictionary) -> void:
		var age: float = float(e.age)
		var dur: float = float(e.duration)
		var alpha := 1.0
		if age > HOLD_UNTIL:
			alpha = clampf(1.0 - (age - HOLD_UNTIL) / maxf(0.12, dur - HOLD_UNTIL), 0.0, 1.0)
		if alpha <= 0.01:
			return

		# Crisp integer-pixel pop-in bounce (no continuous blurry fractional scaling!)
		var pop_y := 0.0
		if age < 0.09:
			var t := age / 0.09
			pop_y = lerpf(12.0, -4.0, sin(t * PI * 0.5))
		elif age < 0.16:
			var t := (age - 0.09) / 0.07
			pop_y = lerpf(-4.0, 0.0, t)
		var float_up := -minf(20.0, age * 22.0)

		var px: int = int(e.font_px)
		var kind: int = int(e.kind)
		var font: Font = FONT_COMBAT if kind in [Kind.DAMAGE, Kind.CRIT_DAMAGE, Kind.TRIGGER, Kind.SPLIT_DAMAGE] else FONT_UI
		var text: String = str(e.text)
		var split_val: String = str(e.split_value)
		var has_star: bool = bool(e.has_star)

		var star_w := (float(px) * 0.78 + 6.0) if has_star else 0.0
		var main_sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
		var val_sz := Vector2.ZERO
		var gap := 0.0
		var val_px := px + 4
		if not split_val.is_empty():
			gap = 8.0
			val_sz = FONT_COMBAT.get_string_size(split_val, HORIZONTAL_ALIGNMENT_LEFT, -1, val_px)
		var total_w := star_w + main_sz.x + gap + val_sz.x

		var anchor: Vector2 = e.screen_anchor
		var vp: Vector2 = e.vp_size
		var slot_y := float(e.slot) * 42.0 - 22.0
		var x := anchor.x + float(e.base_dx)
		if bool(e.align_right):
			x -= total_w
		var y := anchor.y + slot_y + pop_y + float_up

		# Clamp cleanly inside viewport safe margins (never hidden behind top/bottom HUD)
		x = roundf(clampf(x, 22.0, maxf(22.0, vp.x - total_w - 22.0)))
		y = roundf(clampf(y, 92.0, maxf(92.0, vp.y - 144.0)))

		# Distinct 3D anchors can land on the same screen row after a
		# staggered area hit. Keep the chosen offset as the text drifts.
		var size_px := Vector2(total_w+8.,px+6.)
		var chosen := float(e.get("spread",0.))
		var best_overlap := INF
		for shift: float in [chosen,0.,-52.,52.,-104.,104.,-156.,156.]:
			var top := clampf(y+shift,92.,maxf(92.,vp.y-144.))
			var box := Rect2(Vector2(x-4.,top-3.),size_px)
			var overlap := 0.
			for used in _areas:
				overlap += used.intersection(box).get_area()
			if overlap<best_overlap:
				best_overlap=overlap
				chosen=shift
			if overlap==0.:break
		e.spread=chosen
		y=clampf(y+chosen,92.,maxf(92.,vp.y-144.))
		_areas.append(Rect2(Vector2(x-4.,y-3.),size_px))
		var asc := font.get_ascent(px)
		var base_y := roundf(y + asc)
		var cursor_x := x

		# 1. Hand-drawn pixel 4-point gold star burst for mechanism triggers
		if has_star:
			var star_r := roundf(float(px) * 0.34)
			var star_c := Vector2(roundf(cursor_x + star_r + 3.0), roundf(base_y - asc * 0.42))
			_draw_pixel_star(star_c, star_r, e.color, alpha)
			cursor_x = roundf(cursor_x + star_w)

		# 2. Primary text with crisp 8-way dark hard outline + short pixel drop shadow
		var outline_d := 3 if px >= 32 else 2
		_draw_pixel_string(font, Vector2(cursor_x, base_y), text, px, e.color, outline_d, alpha)
		cursor_x = roundf(cursor_x + main_sz.x + gap)

		# 3. Optional secondary damage/bonus number in crimson-red or bright gold
		if not split_val.is_empty():
			var val_col := COL_DAMAGE if split_val.begins_with("-") else COL_TRIGGER
			_draw_pixel_string(FONT_COMBAT, Vector2(cursor_x, base_y + 1.0), split_val, val_px, val_col, 3, alpha)

	func _draw_pixel_string(font: Font, pos: Vector2, text: String, px: int, fill: Color, d: int, alpha: float) -> void:
		var shadow_col := Color(COL_SHADOW, alpha * 0.92)
		var edge_col := Color(COL_OUTLINE, alpha)
		var body_col := Color(fill, alpha)
		# Short crisp hard pixel drop-shadow (bottom & bottom-right)
		draw_string(font, pos + Vector2(d, d + 2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, shadow_col)
		draw_string(font, pos + Vector2(0, d + 2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, shadow_col)
		# 8-direction hard pixel outline (square pixel border, matching rift-pixel-study.png)
		for ox: int in [-d, 0, d]:
			for oy: int in [-d, 0, d]:
				if ox == 0 and oy == 0:
					continue
				draw_string(font, pos + Vector2(ox, oy), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, edge_col)
		# Crisp foreground pixel glyph
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, body_col)

	func _draw_pixel_star(center: Vector2, r: float, tint: Color, alpha: float) -> void:
		var p := maxf(2.0, roundf(r * 0.28))
		var out_c := Color(COL_OUTLINE, alpha)
		var sh_c := Color(COL_SHADOW, alpha * 0.9)
		var gold_c := Color(tint, alpha)
		var core_c := Color(1.0, 0.99, 0.92, alpha)
		# Pixel-stepped 4-point star silhouette (drop shadow + dark outline + gold fill + white core)
		var rects_out := [
			Rect2(center.x - p * 1.5, center.y - r - p, p * 3.0, (r + p) * 2.0),
			Rect2(center.x - r - p, center.y - p * 1.5, (r + p) * 2.0, p * 3.0),
			Rect2(center.x - p * 2.5, center.y - p * 2.5, p * 5.0, p * 5.0),
		]
		for rc: Rect2 in rects_out:
			draw_rect(Rect2(rc.position + Vector2(2.0, 3.0), rc.size), sh_c)
		for rc: Rect2 in rects_out:
			draw_rect(rc, out_c)
		draw_rect(Rect2(center.x - p * 0.5, center.y - r, p, r * 2.0), gold_c)
		draw_rect(Rect2(center.x - r, center.y - p * 0.5, r * 2.0, p), gold_c)
		draw_rect(Rect2(center.x - p * 1.5, center.y - p * 1.5, p * 3.0, p * 3.0), gold_c)
		draw_rect(Rect2(center.x - p * 0.5, center.y - p * 0.5, p, p), core_c)
