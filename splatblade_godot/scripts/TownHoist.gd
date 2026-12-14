extends "res://scripts/LandscapeDetail.gd"

## The cage grille, winding drum and counterweights share one travel distance.
## All pieces on the same moving part use the same pivot.
var _iron := _surface("", "283242")
var _ruby := _surface("", "9d3329")
var _patina := _surface("", "327978")
var _ash := _surface("stone_wall", "42414b", .45)
var _hot := _glow("ffac53", 1.8)
var _cold := _glow("56dedc", .69)
var _gate := Node3D.new()
var _drum := Node3D.new()
var _weights := Node3D.new()
var _tag := Node3D.new()
var _brake := Node3D.new()
var _cart: Vector3
var _lift: Vector3
var travel := 0.0
var _markers: Array[Node3D] = []
var _motion: Tween

func _mount(part: Node3D, label: String, at: Vector3) -> void:
	part.name = label
	part.position = at
	add_child(part)

func install(cart: Vector3, lift: Vector3) -> void:
	name = "ShiftBell"
	_cart = cart
	_lift = lift
	bronze.metallic = .61
	gold.metallic = .48
	_iron.metallic = .74
	_mount(_gate, "Grille", lift + Vector3(0, .19, .54))
	_mount(_drum, "WindingDrum", lift + Vector3(0, 3.36, .43))
	_mount(_weights, "Ballast", lift + Vector3(0, 2.15, .17))
	_mount(_brake, "CourtSeal", cart + Vector3(0, .59, .526))
	_mount(_tag, "ShiftTag", cart + Vector3(0, .74, .47))
	_build_hoist()
	_build_cart()
	if GameState.flags.get("tenth_lamp","")=="lift":
		preload("res://scripts/RedIronRooms.gd").hang_lamp(self,lift+Vector3(-1.92,2.16,1.31))
	_brake.visible = not GameState.flags.get("mine_cleared", false)
	_tag.visible = not _brake.visible
	set_face(GameState.shift_tag())

func _wheel(center: Vector3, radius: float, teeth: int, trim: Material) -> void:
	_arc(center, radius, radius * .117, _iron, 0., TAU, false, 36)
	_arc(center + Vector3.BACK * .062, radius * .93, .041, trim, 0., TAU, false, 36)
	for i in teeth:
		var t := TAU * i / teeth
		var d := Vector3(cos(t), sin(t), 0)
		_add(bronze, Transform3D(Basis(Vector3.BACK,t).scaled_local(Vector3(radius*.2,radius*.146,.112)), center+d*radius*1.09))
		if i % 3 == 0:
			_beam(center + d*.041, center + d*radius*.96, radius*.12, trim)
			_block(center + d*radius*.83 + Vector3.BACK*.052, Vector3.ONE*.049, _hot)
	_arc(center + Vector3.BACK*.059, radius*.31, .061, gold, 0., TAU, false, 16)
	_block(center,Vector3(radius*.33,radius*.33,.26),_iron)

func _build_hoist() -> void:
	_wheel(Vector3.ZERO, .549, 24, gold)
	_block(Vector3(.28, .15, .094), Vector3(.144,.093,.041),_ruby)
	_flush(_drum)
	for i in range(-4,5):
		var x := i * .199
		_block(Vector3(x,.81,0),Vector3(.037,1.62,.038),_iron)
		for y: float in [.16,1.46]:
			_block(Vector3(x,y,.045),Vector3.ONE*.047,gold)
	for y: float in [.063,1.55]:
		_block(Vector3(0,y,0),Vector3(1.87,.146,.073),_iron)
		_block(Vector3(0,y,.044),Vector3(1.88,.035,.026),bronze)
	for side: float in [-1.,1.]:
		_beam(Vector3(side*.86,.12,0),Vector3(-side*.86,1.52,0),.082,bronze)
	for k in 3:
		var size := .516 - .108*k
		_add([gold,_ruby,_iron][k], Transform3D(Basis(Vector3.BACK,PI*.25).scaled_local(Vector3(size,size,.04)),Vector3(0,.82,.074+k*.033)))
	_beam(Vector3(0,.652,.172),Vector3(0,.987,.172),.053,_hot)
	_beam(Vector3(-.117,.82,.172),Vector3(.117,.82,.172),.053,_hot)
	_flush(_gate)
	for side: float in [-1.,1.]:
		var p := Vector3(side*1.363,0.,0.)
		_block(p,Vector3(.251,.83,.339),_ash)
		for y: float in [-.35,.0,.35]:
			_block(p + Vector3.UP*y,Vector3(.285,.081,.37),bronze)
	_flush(_weights)
	for side: float in [-1.,1.]:
		var p := _lift + Vector3(side*1.365,0,.17)
		_block(p+Vector3(0,1.57,-.105), Vector3(.123,3.14,.14),_iron)
		_beam(p+Vector3.UP*2.96,_drum.position+Vector3(side*.31,.388,-.22),.047,bronze)
		_wheel(p+Vector3(0,2.94,.046),.192,12,bronze)
		for i in 19:
			_block(p+Vector3(0,.38+i*.134,.045),Vector3(.041 if i%2 else .081,.091,.041),gold if i%4==0 else _iron)
		_block(_lift+Vector3(side*.95,1.35,.546),Vector3(.098,2.47,.076),_patina)
		_block(_lift+Vector3(side*.96,2.91,.02),Vector3(.117,1.25,.114),bronze)
		_pennant(_lift+Vector3(side*1.493,3.06,-.15),.465,1.39,"872a20")
	_block(_lift+Vector3(0,.175,.777),Vector3(2.05,.061,.255),bronze)
	for i in 9:
		_block(_lift+Vector3(.2*(i-4),.209,.78),Vector3(.12,.016,.112),_iron)
	_flush(self)
	_plume(_lift+Vector3(1.4,.27,-.18),1.03,2.97,Color(.82,.91,.96,.27))

func _build_cart() -> void:
	for side: float in [-1.,1.]:
		var hub := _cart+Vector3(side*.45,.26,.47)
		_arc(hub,.143,.031,_iron,0.,TAU,false,16)
		_block(hub+Vector3.BACK*.047,Vector3(.068,.073,.073),gold)
		_beam(hub+Vector3(-.2,.07,-.104),hub+Vector3(.2,.07,-.104),.062,bronze)
		for y: float in [.443,.868]:
			var length := .61 + (y-.443)*.435
			_block(_cart+Vector3(side*length*.5,y,.391),Vector3(length,.058,.054),bronze)
		for x: float in [.23,.51]:
			_block(_cart+Vector3(side*x,.654,.425),Vector3(.057,.429,.04),_iron)
			for y: float in [.467,.825]:
				_block(_cart+Vector3(side*x,y,.461),Vector3.ONE*.05,gold)
	_flush(self)
	for side: float in [-1.,1.]:
		for i in 9:
			var t := float(i)/8.
			var p := Vector3(side*(.47-.43*t),-.343+.45*t*t,.016)
			var basis := Basis(Vector3.BACK,-side*atan(2.*t))
			for j in 8:
				var a := TAU*j/8.
				var b := TAU*(j+1)/8.
				var r := .027 if i%2==0 else .052
				_beam(p+basis*Vector3(.078*cos(a),r*sin(a),0.),p+basis*Vector3(.078*cos(b),r*sin(b),0.),.022,gold if i%2 else metal)
		_beam(Vector3(0,.086,.06),Vector3(side*.139,-.265,.061),.076,_ruby)
	_arc(Vector3(0,.084,.113),.195,.043,bronze)
	_arc(Vector3(0,.084,.124),.144,.066,_ruby)
	_add(_ruby,Transform3D(Basis(Vector3.BACK,PI*.25).scaled_local(Vector3(.21,.21,.058)),Vector3(0,.084,.114)))
	for i in 4:
		var dir:=Vector3(cos(i*PI*.5),sin(i*PI*.5),0.)
		_beam(Vector3(0,.084,.157)+dir*.032,Vector3(0,.084,.157)+dir*.129,.038,gold)
	_flush(_brake)
	for index in 2:
		var face := Node3D.new()
		_tag.add_child(face)
		_markers.append(face)
		var enamel := _cold if index==0 else _hot
		var backing := _patina if index==0 else _ruby
		for i in 18:
			var a := PI*i/18.
			_beam(Vector3(-.239*cos(a),-.239*sin(a),.009),Vector3(.239*cos(a),.239*sin(a),.009),.051,backing)
		_arc(Vector3.BACK*.041,.216,.016,gold)
		_arc(Vector3.BACK*.034,.191,.019,_iron)
		_arc(Vector3.ZERO,.25,.06,bronze)
		for i in 12:
			var d:=Vector3(cos(i*PI/6.),sin(i*PI/6.),0.)
			_beam(d*.207,d*.295,.021,enamel)
		for y: float in [.128,.0,-.128]:
			var center := Vector3(0,y,.077)
			var v := -.082 if index==0 else .082
			for side: float in [-1.,1.]:
				_beam(center+Vector3.UP*v,center+Vector3(side*(.163-absf(y)*.49),-.009,0.),.034,enamel)
		_flush(face)
	_lantern(Vector3(.606,.575,-.104),.73,_hot)
	_block(Vector3(.606,.333,-.104),Vector3(.056,.568,.056),bronze)
	_flush(_tag)

func set_face(id: String) -> void:
	for i in 2:
		_markers[i].visible = i==int(id=="rel_shift_ember")

func _raise(t: float) -> void:
	travel = t
	_gate.position.y = .19 + t
	_weights.position.y = 2.15 - t*.69
	_drum.rotation.z = -t/.549

func open_gate() -> void:
	if _motion: _motion.kill()
	_motion = create_tween()
	_motion.tween_method(_raise, 0., 1.82, .88).set_trans(Tween.TRANS_SINE)
	_motion.tween_method(_raise, 1.82, 1.77, .11).set_trans(Tween.TRANS_QUAD)
	await _motion.finished
