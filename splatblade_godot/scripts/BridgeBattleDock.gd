extends Control
## Shared tactical dock. The bridge uses direct tile actions; the mine has explicit commands.

const ART := preload("res://assets/ui/bridge_battle_dock.png")
const Art := preload("res://scripts/TacticsArt.gd")
const Header := preload("res://scripts/BridgeTurnHeader.gd")
const WAIT_ICON := Rect2(766,440,83,70)
const BRIGHT := Color("fff1d5")
const KEYS := ["move","attack","skill","wait","ultimate"]
const BRIDGE_KEYS := ["skill","wait","undo","fast","ultimate"]
const WIDTH := {"move":164., "attack":164., "skill":204., "wait":164., "undo":164., "fast":164., "ultimate":260.}

static var _glyph_cache: Dictionary = {}

var actor_card := Control.new()
var commands := Control.new()
var result_slot := Control.new()
var buttons: Dictionary = {}
var explicit_commands := false
var cancel_target := false
var _images: Dictionary = {}
var _unit: Dictionary
var _face: Texture2D
var _crop := Rect2()
var _skill := ""
var _ultimate := ""
var _active := ""
var _fast := false
var _folded := false
var _enemy := false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	actor_card.name = "ActiveUnit"
	actor_card.size = Vector2(458,138)
	add_child(actor_card)
	actor_card.draw.connect(func() -> void:
		if not _unit.is_empty(): Art.status(actor_card,_unit,_face,_crop,_unit.role))
	commands.name = "Commands"
	commands.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(commands)
	_images = {"move":preload("res://assets/icons/skill_silas_step.webp"),
		"attack":preload("res://assets/icons/warden_emberblade.webp"), "wait":_piece(WAIT_ICON)}
	if not explicit_commands:
		_images.undo = _glyph("undo")
		_images.fast = _glyph("fast")
	var keys := KEYS if explicit_commands else BRIDGE_KEYS
	for i in keys.size():
		var key: String = keys[i]
		var btn := Button.new()
		btn.name = key
		btn.size = Vector2(WIDTH[key],116)
		Art.clear_button(btn)
		btn.draw.connect(_paint.bind(btn,key,"R" if key=="ultimate" and not explicit_commands else str(i+1)))
		btn.mouse_entered.connect(btn.queue_redraw)
		btn.mouse_exited.connect(btn.queue_redraw)
		btn.button_down.connect(btn.queue_redraw)
		btn.button_up.connect(btn.queue_redraw)
		buttons[key] = btn
		commands.add_child(btn)
	result_slot.name = "ImpactResult"
	result_slot.mouse_filter = MOUSE_FILTER_IGNORE
	result_slot.size = Vector2(551,138)
	result_slot.draw.connect(func() -> void: Art.plate(result_slot,Rect2(Vector2.ZERO,result_slot.size)))
	result_slot.hide()
	add_child(result_slot)
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	var width := 0.
	for key in buttons:
		var btn: Button = buttons[key]
		btn.visible = not _enemy or key=="fast"
		if not btn.visible: continue
		btn.position.x = width
		width += btn.size.x + 10.
	commands.size = Vector2(maxf(width-10.,0.),116.)
	var left := MobileTouchOverlay._pad_left
	var right := size.x-MobileTouchOverlay._pad_right
	var floor_y := size.y-MobileTouchOverlay._pad_bottom
	var k := clampf((right-left)/1500.,.1,1.)
	for item: Control in [actor_card,commands,result_slot]: item.scale = Vector2.ONE*k
	actor_card.position = Vector2(left,floor_y-138.*k)
	commands.position = Vector2(right-commands.size.x*k,floor_y-120.*k)
	if result_slot.visible:
		actor_card.position.x = (left+right-1025.*k)*.5
		result_slot.position = actor_card.position+Vector2(474.,0.)*k

func _paint(btn: Button, key: String, hotkey: String) -> void:
	if _unit.is_empty(): return
	var title := ""
	var detail := ""
	match key:
		"move":
			title="移动"
			detail="已移动" if btn.disabled else "步数 %d"%_unit.move
		"attack":
			title="普攻"
			detail="射程 %d"%_unit.atk_range
		"skill":
			title=_skill
			detail="2 SP · %d 格"%_unit.skill_range
		"wait":
			title="待机"
			detail="结束行动"
		"undo":
			title="取消" if cancel_target else "撤销"
			detail="退出选择" if cancel_target else "撤回移动"
		"fast":
			title="加速"
			detail="敌方 ×1.7" if _fast else "敌方 ×1"
		"ultimate":
			title=_ultimate
			detail="奥义 · 3 SP" if _unit.sp>=3 else "还需 %d SP"%(3-_unit.sp)
	var chosen := key==_active
	if chosen and key!="move": detail="再次点击取消"
	Art.command(btn,_images.get(key),title,detail,hotkey,chosen or (key=="fast" and _fast),key=="ultimate" and _unit.sp>=3)

func _piece(region: Rect2) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = ART
	atlas.region = region
	atlas.filter_clip = true
	return atlas

## The atlas has no undo or fast-forward emblem, so both are rasterised from a
## signed distance function in the same cream-on-dark icon style.
static func _glyph(kind: String) -> Texture2D:
	if _glyph_cache.has(kind):
		return _glyph_cache[kind]
	var w := 83
	var h := 70
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for py: int in h:
		for px: int in w:
			var d: float = _glyph_distance(kind, Vector2(px + 0.5 - w * 0.5, py + 0.5 - h * 0.5))
			var color := Color(0.0, 0.0, 0.0, 0.0)
			if d < -2.6:
				color = BRIGHT
			elif d < 0.0:
				color = Color("2b2519")
			elif d < 1.4:
				color = Color(0.04, 0.04, 0.05, 0.55 * (1.0 - d / 1.4))
			img.set_pixel(px, py, color)
	var texture := ImageTexture.create_from_image(img)
	_glyph_cache[kind] = texture
	return texture

static func _glyph_distance(kind: String, p: Vector2) -> float:
	if kind == "fast":
		return minf(
			_sd_triangle(p, Vector2(-27, -23), Vector2(-27, 23), Vector2(-2, 0)),
			_sd_triangle(p, Vector2(1, -23), Vector2(1, 23), Vector2(26, 0))
		)
	# Undo: an open ring whose upper end carries an arrowhead pointing left. The gap faces up-right.
	var q: Vector2 = (p - Vector2(0.0, 2.0)).rotated(deg_to_rad(45.0))
	var aperture: float = deg_to_rad(55.0)
	var arc: float = _sd_arc(q, Vector2(sin(aperture), cos(aperture)), 18.0, 4.6)
	return minf(arc, _sd_triangle(p, Vector2(-23.0, -15.5), Vector2(4.0, -27.5), Vector2(4.0, -3.5)))

static func _sd_arc(p: Vector2, sc: Vector2, ra: float, rb: float) -> float:
	p.x = absf(p.x)
	var inner: float = (p - sc * ra).length() if sc.y * p.x > sc.x * p.y else absf(p.length() - ra)
	return inner - rb

static func _sd_triangle(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> float:
	var e0 := b - a
	var e1 := c - b
	var e2 := a - c
	var v0 := p - a
	var v1 := p - b
	var v2 := p - c
	var pq0 := v0 - e0 * clampf(v0.dot(e0) / e0.dot(e0), 0.0, 1.0)
	var pq1 := v1 - e1 * clampf(v1.dot(e1) / e1.dot(e1), 0.0, 1.0)
	var pq2 := v2 - e2 * clampf(v2.dot(e2) / e2.dot(e2), 0.0, 1.0)
	var s := signf(e0.x * e2.y - e0.y * e2.x)
	# Positive while the point is on the inner side of every edge.
	var inside := minf(minf(s * (v0.x * e0.y - v0.y * e0.x), s * (v1.x * e1.y - v1.y * e1.x)), s * (v2.x * e2.y - v2.y * e2.x))
	return -sqrt(minf(minf(pq0.dot(pq0), pq1.dot(pq1)), pq2.dot(pq2))) * signf(inside)

func show_unit(unit: Dictionary, portraits: Dictionary, icons: Dictionary, skill_name: String, ult_name: String) -> void:
	_unit = unit
	_skill = skill_name
	_ultimate = ult_name
	var id := str(unit.id)
	var stem := str(unit.get("sprite_stem",""))
	var hero := portraits.has(id+"_determined")
	_face = portraits.get(id+"_determined",portraits.get(stem)) as Texture2D
	_crop = Header.CROPS.get(id if hero else stem,Rect2())
	actor_card.tooltip_text = "%s · %s  移动 %d  射程 %d  攻击 %d" % [unit.name,unit.role,unit.move,unit.atk_range,unit.atk_dmg]
	actor_card.queue_redraw()
	_images.skill = unit.get("path_icon", _piece(Rect2(679,440,83,70)) if id=="ash" else icons.get(id+"_skill"))
	_images.ultimate = icons.get(id+"_ult")
	buttons.skill.tooltip_text = "%s · 2 SP"%unit.skill_name
	buttons.ultimate.tooltip_text = "%s · 3 SP"%ult_name
	for btn: Button in buttons.values(): btn.queue_redraw()

func select_action(mode: String) -> void:
	if _active==mode: return
	_active=mode
	for btn: Button in buttons.values(): btn.queue_redraw()

func set_fast_forward(on: bool) -> void:
	_fast=on
	buttons.fast.queue_redraw()

func show_mode(can_command: bool, is_result: bool) -> void:
	_enemy = not can_command and not is_result
	commands.visible = not is_result and (can_command or not explicit_commands)
	result_slot.visible = is_result
	visible = is_result or not _folded
	_layout()

func fold(value: bool) -> void:
	_folded = value
	visible = result_slot.visible or not value
