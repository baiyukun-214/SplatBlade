extends Control
## An inspection is read-only. Its marker follows the current camera in canvas coordinates.
const Art := preload("res://scripts/TacticsArt.gd")
signal opened
var effective_range: Callable
var viewing := ""
var _units := {}
var _spent: Array[String] = []
var _pin: Tween
var _marker := Control.new()

func _ready() -> void:
	name = "UnitReadout"
	size = Vector2(542,86)
	mouse_filter = MOUSE_FILTER_IGNORE
	_marker.name = "Locator"
	_marker.mouse_filter = MOUSE_FILTER_IGNORE
	_marker.draw.connect(_paint_marker)
	add_child(_marker)
	close()

func set_units(ordered: Array[Dictionary], spent: Array[String] = []) -> void:
	close()
	_units.clear()
	_spent=spent
	for u in ordered: _units[u.id]=u

func update_health(u: Dictionary) -> void:
	if not _units.has(u.id):return
	_units[u.id]=u
	if viewing==u.id:
		if u.hp<=0: close()
		else: queue_redraw()

func bind_card(b: Button, id: String) -> void:
	b.mouse_entered.connect(_hover.bind(id))
	b.mouse_exited.connect(_leave.bind(id))
	b.pressed.connect(pin.bind(id))

func _hover(id: String) -> void:
	if not MobileTouchOverlay.mobile_active and not _pin: _show_details(id)

func _leave(id: String) -> void:
	if viewing==id and not _pin: close()

func pin(id: String) -> void:
	var dismiss := _pin!=null and id==viewing
	close()
	if dismiss: return
	_show_details(id)
	_pin = create_tween()
	_pin.tween_interval(3.)
	_pin.tween_callback(close)

func _show_details(id: String) -> void:
	if not _units.has(id) or _units[id].hp<=0: return
	opened.emit()
	viewing=id
	show()
	set_process(true)
	queue_redraw()
	_marker.queue_redraw()
	_process(0.)

func close() -> void:
	if _pin: _pin.kill()
	_pin=null
	viewing=""
	set_process(false)
	hide()

func _process(_delta: float) -> void:
	if not is_visible_in_tree() or not _units.has(viewing): return
	var u: Dictionary = _units[viewing]
	var actor := u.get("node") as Node3D
	var cam := get_viewport().get_camera_3d()
	if not is_instance_valid(actor) or not cam or not actor.is_visible_in_tree() or cam.is_position_behind(actor.global_position):
		_marker.hide()
		return
	_marker.show()
	var ground := cam.unproject_position(actor.global_position)
	var height := 3.2 if u.get("is_dragon",false) else (2.45 if viewing=="warden" else 1.77)
	var top := cam.unproject_position(actor.global_position+Vector3.UP*height)
	var half := maxf(35.,ground.distance_to(top)*.56)
	_marker.global_position=top.lerp(ground,.5)
	_marker.scale=Vector2.ONE*half/(50.*scale.x)

func _paint_marker() -> void:
	if not _units.has(viewing): return
	var tint := Art.MINT if _units[viewing].team=="player" else Art.CORAL
	var width := 77. if _units[viewing].get("is_dragon",false) else 43.
	for x in [-1,1]:
		for y in [-1,1]:
			var p:=Vector2(width*x,50*y)
			var path:=PackedVector2Array([p-Vector2(16*x,0),p,p-Vector2(0,16*y)])
			_marker.draw_polyline(path,Art.SHADOW,6.,true)
			_marker.draw_polyline(path,tint,3.,true)
	Art.diamond(_marker,Vector2(0,-55),10.,Art.SHADOW)
	Art.diamond(_marker,Vector2(0,-55),7.,Art.GOLD)

func _draw() -> void:
	if not _units.has(viewing): return
	var u: Dictionary = _units[viewing]
	var tint := Art.MINT if u.team=="player" else Art.CORAL
	Art.plate(self,Rect2(Vector2.ZERO,size),Art.SHADOW,tint)
	Art.caption(self,u.name,Rect2(18,5,272,38),26,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	Art.caption(self,"HP  %d / %d"%[u.hp,u.max_hp],Rect2(295,5,225,38),24,tint,HORIZONTAL_ALIGNMENT_RIGHT)
	var role := "已行动" if viewing in _spent else str(u.role)
	var reach := int(effective_range.call(u,u.atk_range)) if effective_range.is_valid() else int(u.atk_range)
	if u.has("focus"):
		role = "减伤 %d   ·   专注 %d + %d" % [u.armor,u.focus,u.focus_gain]
		Art.caption(self,role,Rect2(18,42,215,36),20,Art.GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	else:
		Art.caption(self,role,Rect2(18,42,173,36),21,Art.GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	Art.caption(self,"移动 %d    ·    攻击 %d    ·    射程 %d"%[u.move,u.atk_dmg,reach],Rect2(236,42,284,36),21,Art.IVORY,HORIZONTAL_ALIGNMENT_RIGHT)
