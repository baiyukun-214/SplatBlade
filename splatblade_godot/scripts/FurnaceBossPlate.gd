extends Control

const FONT := preload("res://assets/fonts/classical_serif.tres")
const GOLD := Color("ecc179")
const IVORY := Color("fff2d7")
const KAIN := preload("res://assets/portraits/portrait_kain_determined.png")
const AWAKE := preload("res://assets/portraits/portrait_kain_angry.png")
var hp := 0
var maximum := 1
var phase := 1
var damage := 0
var broken := false
var trail := 1.0
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _blocked := false
var _lag: Tween

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(queue_redraw)

func refresh(boss: Dictionary, stage: int, center_damage: int, stopped: bool) -> void:
	if hp == boss.hp and maximum == boss.max_hp and phase == stage and damage == center_damage and broken == stopped:
		return
	hp = boss.hp
	maximum = boss.max_hp
	phase = stage
	damage = center_damage
	broken = stopped
	var ratio := float(hp)/maximum
	if _lag: _lag.kill()
	trail = maxf(trail,ratio)
	_lag = create_tween()
	_lag.tween_method(_set_trail, trail, ratio, 0.33).set_delay(0.12)
	queue_redraw()

func _set_trail(value: float) -> void:
	trail = value
	queue_redraw()

func landing(from: Vector2, to: Vector2, blocked: bool) -> void:
	if _from.is_equal_approx(from) and _to.is_equal_approx(to) and _blocked == blocked: return
	_from = from
	_to = to
	_blocked = blocked
	queue_redraw()

func _draw_landing(factor: float) -> void:
	# Projected onto the HUD so a high ledge or a unit cannot hide the result.
	var axis := _from.direction_to(_to)
	var center := _to + axis*14*factor
	var tint := Color("ff776b") if _blocked else Color("82ffe4")
	var rim := Color("0a1423")
	var r := 23*factor
	draw_line(_from,center,rim,7*factor,true)
	draw_dashed_line(_from,center,tint,3*factor,9*factor)
	draw_circle(center,r+2*factor,rim)
	draw_arc(center,r,0,TAU,36,tint,3*factor,true)
	var glyph := PackedVector2Array()
	if _blocked:
		for sign_x in [-1,1]:
			var diagonal := Vector2(sign_x,1)*r*.45
			draw_line(center-diagonal,center+diagonal,tint,4*factor,true)
	else:
		for p: Vector2 in [Vector2(-0.41,-0.6),Vector2(.44,0),Vector2(-.41,.6)]:
			glyph.append(center+p.rotated(axis.angle())*r)
		draw_polyline(glyph,tint,5*factor,true)

func _draw() -> void:
	var factor := minf(size.x/1920.0,1.0)
	if damage > 0 and _to != _from: _draw_landing(factor)
	const W := 476.0
	draw_set_transform(Vector2(size.x - MobileTouchOverlay._pad_right - W*factor, 32*factor),0,Vector2.ONE*factor)
	var points := PackedVector2Array([Vector2(0,51),Vector2(42,0),Vector2(W-15,0),Vector2(W,15),Vector2(W,86),Vector2(W-15,101),Vector2(42,101),Vector2(0,51)])
	draw_colored_polygon(points,Color("121724fa"))
	draw_polyline(points,Color("c19562"),2.0,true)
	var badge := Vector2(57,50)
	draw_circle(badge,53,Color("152031"))
	var circle := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 48:
		var radial := Vector2.from_angle(TAU * i / 48.0)
		circle.append(badge + radial * 52)
		uv.append((Vector2(243,191) + radial * 183) / 512.0)
	draw_polygon(circle, PackedColorArray([Color.WHITE]), uv, KAIN if phase == 1 else AWAKE)
	draw_arc(badge,53,0,TAU,64,GOLD,2.2,true)
	draw_string(FONT,Vector2(121,36),"猎星队长 · 凯恩",HORIZONTAL_ALIGNMENT_LEFT,200,21,IVORY)
	draw_string(FONT,Vector2(321,36),"%d / %d" % [hp,maximum],HORIZONTAL_ALIGNMENT_RIGHT,134,19,IVORY)
	draw_rect(Rect2(121,48,334,12),Color("4d2931"))
	draw_rect(Rect2(121,48,334*trail,12),GOLD)
	draw_rect(Rect2(121,48,334*float(hp)/maximum,12),Color("d64c44") if phase==1 else Color("dd4c93"))
	if phase==1: draw_rect(Rect2(121+167,46,2,16),IVORY)
	draw_string(FONT,Vector2(121,87),"Ⅰ 猎星之刃" if phase==1 else "Ⅱ 星穹解放",HORIZONTAL_ALIGNMENT_LEFT,168,19,GOLD)
	if phase == 1:
		draw_string(FONT,Vector2(275,87),"半血觉醒 +20 HP",HORIZONTAL_ALIGNMENT_RIGHT,180,17,Color("eed4b1"))
	elif broken:
		draw_string(FONT,Vector2(275,87),"破印 · 跳过行动",HORIZONTAL_ALIGNMENT_RIGHT,180,19,Color("9cffe1"))
	elif damage > 0:
		draw_string(FONT,Vector2(275,87),"十字斩蓄力中",HORIZONTAL_ALIGNMENT_RIGHT,180,19,Color("ff99ad"))
		draw_rect(Rect2(43,108,W-43,78),Color("321527f5"))
		draw_line(Vector2(43,108),Vector2(W,108),Color("ff718b"),2.0)
		draw_string(FONT,Vector2(43,139),"下次行动引爆   ·   中心 −%d" % damage,HORIZONTAL_ALIGNMENT_CENTER,W-43,21,IVORY)
		draw_string(FONT,Vector2(43,170),"离开红印   /   击退凯恩可打断",HORIZONTAL_ALIGNMENT_CENTER,W-43,19,Color("ffb7aa"))
	else:
		draw_string(FONT,Vector2(275,87),"即将落印",HORIZONTAL_ALIGNMENT_RIGHT,180,18,Color("e6c4e6"))
