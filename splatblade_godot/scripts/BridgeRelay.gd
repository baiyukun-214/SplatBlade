extends "res://scripts/LandscapeDetail.gd"
## A riveted bell and a shutter lamp, shared by the stone bridge and the mill.
var bell := Node3D.new()
var lantern := Node3D.new()
var gleam := OmniLight3D.new()
var _signs: Array[Node3D]=[]
var _time := 0.
var _signal := ""
var _swing := 0.
var _stone := _surface("stone_wall","343d49",.4)
var _copper := _surface("","915035")
var _jade := _surface("","176165")
var _light := _glow("ffcb67",1.9)

func build(crossing: bool, signal_id: String) -> void:
	name="RiverRelay"
	bronze.metallic=.52
	gold.metallic=.35
	gold.roughness=.33
	_copper.metallic=.48
	for side: float in [-1.,1.]:
		var foot := Vector3(.765*side,0.,0.)
		_block(foot+Vector3.UP*.37,Vector3(.26,.74,.34),_stone)
		_block(foot+Vector3.UP*1.42,Vector3(.14,1.87,.18),timber)
		for y:float in [.59,.78,1.92,2.26]:
			_block(foot+Vector3.UP*y,Vector3(.215,.092,.223),bronze)
			_beam(foot+Vector3(0,y,.108),foot+Vector3(0,y,.139),.045,gold)
		_beam(foot+Vector3.UP*1.63,foot+Vector3(-side*.46,2.08,0),.081,timber)
		_disc(foot+Vector3.UP*2.42,.121,.23,gold,6,.08)
		_beam(Vector3(side*1.04,2.23,0),Vector3(0,2.58,0),.16,_jade)
		_beam(Vector3(side*1.04,2.29,.083),Vector3(0,2.64,.083),.042,gold)
	_block(Vector3(0,2.145,0),Vector3(2.09,.19,.22),timber)
	_block(Vector3(0,.68,0),Vector3(1.48,.12,.19),metal)
	_block(Vector3(0,2.048,.117),Vector3(2.09,.042,.066),gold)
	_arc(Vector3(0,2.335,.13),.147,.045,gold,0,TAU,false,4)
	_disc(Vector3(0,2.335,.13),.058,.105,opal,6)
	_block(Vector3(-.294,1.132,0),Vector3(.104,.87,.098),metal)
	_pennant(Vector3(.86,1.97,.034),.26,1.02,"812a24")
	_lantern(Vector3(-.294,1.48,.068),1.56,_copper)
	_flush(self)
	add_child(lantern)
	lantern.position=Vector3(-.294,1.48,.068)
	_disc(Vector3.ZERO,.232,.564,_light,8)
	for i in 8:
		var v:=Vector3(cos(PI*i*.25),0,sin(PI*i*.25))
		_beam(v*.238-Vector3.UP*.308,v*.238+Vector3.UP*.308,.033,metal)
	_flush(lantern)
	add_child(bell)
	bell.position=Vector3(.305,2.037,.084)
	_disc(Vector3.DOWN*.1,.038,.22,gold,8)
	_disc(Vector3.DOWN*.258,.181,.14,_copper,12,.32)
	_disc(Vector3.DOWN*.48,.22,.32,bronze,12,.81)
	_disc(Vector3.DOWN*.686,.308,.11,_copper,12,.67)
	for h: float in [.356,.56,.748]:
		_disc(Vector3.DOWN*h,.315 if h>.7 else .223,.035,gold,12)
	_disc(Vector3.DOWN*.807,.066,.144,metal,6)
	_disc(Vector3.DOWN*.898,.088,.08,bronze,8,.71)
	_beam(Vector3.DOWN*.936,Vector3.DOWN*1.214,.033,gold)
	_disc(Vector3.DOWN*1.24,.063,.13,_jade,8,.4)
	_flush(bell)
	add_child(gleam)
	gleam.omni_range=3.32
	gleam.shadow_enabled=false
	if crossing: _guide_rail()
	set_reply(signal_id)

func _guide_rail() -> void:
	# The river ferry's guide wire runs below the bridge lamps, clear of the cells.
	for i in 7:
		var p:=Vector3(-1.12-i*.965,.57,-.031)
		_disc(p,.067,.42,metal,8,.9)
		_disc(p+Vector3.UP*.22,.088,.056,gold,8)
		if i>0: _swag(p+Vector3.UP*.14,p+Vector3(.965,.14,0),.099,bronze,.032)
	_flush(self)
	for i in 7:
		var pin:=Node3D.new()
		pin.position=Vector3(-1.12-i*.965,.86,-.031)
		add_child(pin)
		_signs.append(pin)
		_disc(Vector3.ZERO,.068,.12,_light,6)
		_flush(pin)

func set_reply(value: String) -> void:
	_signal=value
	_time=0.
	_swing=1. if value=="bell" else 0.
	lantern.visible=value=="lamp"
	gleam.position=Vector3(-.294 if lantern.visible else .305,1.47,.39)
	gleam.light_color=Color("ffb450") if lantern.visible else Color("64d9ed")
	for pin in _signs: pin.hide()

func _process(delta: float) -> void:
	_time+=delta
	_swing=maxf(0.,_swing-delta*.24)
	bell.rotation.z=sin(_time*7.3)*_swing*.68+sin(_time*1.94)*.03
	if _signal=="lamp":
		gleam.light_energy=2.55+sin(_time*4.16)*.24
		for i in _signs.size(): _signs[i].visible=_time>.1+i*.113
	elif _signal=="bell":
		gleam.light_energy=.84+_swing*2.7*absf(cos(_time*7.3))
	else:
		gleam.light_energy=.43+sin(_time*2.86)*.21
