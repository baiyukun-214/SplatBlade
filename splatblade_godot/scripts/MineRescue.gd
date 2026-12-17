extends "res://scripts/LandscapeDetail.gd"

## Two independent crews. The rescue machines stand outside playable cells and
## the corresponding pressure plates sit above the move/attack overlays.
const Grid := preload("res://scripts/RedIronMineBuilder.gd")
const PLATES := [Vector2i(5,1),Vector2i(4,5)]
const POSITIONS := [Vector3(-8.47,1.71,-2.79),Vector3(-8.47,-.08,2.39)]
const WORKERS := [preload("res://assets/sprites/npc_atie.png"),preload("res://assets/sprites/npc_mechanic.png")]
var _iron := _surface("","414658")
var _copper := _surface("","a46642")
var _ring := _glow("ffc160",2.12)
var _safe := _glow("66e9bd",1.48)
var _cages: Array[Node3D]=[]
var _wheels: Array[Node3D]=[]
var _switches: Array[Node3D]=[]
var _lamps: Array[OmniLight3D]=[]
var _ropes: Array[Node3D]=[]
var _frames: Array[Node3D]=[]
var _signals: Array[Node3D]=[]
var _ticks := 0.
var freed := 0
var first_lift := ""
# Exploration shares the battle hoists, without plates or battle input.
var lookout := false
var evacuated := false
const LOOKOUT_POSITIONS := [Vector3(-7.8, 1.16, -2.22), Vector3(-7.8, 0.16, 2.04)]

func _ready() -> void:
	_iron.metallic=.49
	_copper.metallic=.4
	for i in 2:
		_mine_car(i)
		if lookout:
			_frames[i].rotation.y = 0.62
			if evacuated:
				_cages[i].hide()
				_lamps[i].visible = false
				_ropes[i].scale.y = 0.14
		else:
			_plate(i)
		_flush(self)

	if not lookout and GameState.ensure_depths_state().fitter_safe:
		_build_footbridge()

func _build_footbridge() -> void:
	# The repaired access runs along the outer lip. Its landing is next to plate II.
	var span := _part(Grid.grid_to_world(Vector2i(5,5)),self)
	span.name = "FitterBridge"
	for i in 19:
		var x := 0.26*i
		_block(Vector3(x,-0.04,1.05),Vector3(0.248,0.14,0.88),timber)
		if i%3 == 0:
			_disc(Vector3(x,0.05,1.35),0.052,0.04,opal,6)
	for z in [0.73,1.41]:
		_block(Vector3(2.3,-0.19,z),Vector3(5.16,0.23,0.14),metal)
	for x in [0.,2.34,4.62]:
		var base := Vector3(x,-1.21,1.40)
		_beam(base,base+Vector3.UP*1.7,0.12,bronze)
		_lantern(base+Vector3.UP*1.84,0.66,opal)
	_flush(span)

func _part(at: Vector3,parent: Node3D) -> Node3D:
	var item := Node3D.new()
	parent.add_child(item)
	item.position=at
	return item

func _mine_car(i: int) -> void:
	var frame := _part(LOOKOUT_POSITIONS[i] if lookout else POSITIONS[i], self)
	_frames.append(frame)
	frame.name="NorthHoist" if i==0 else "SouthHoist"
	# Twin guide posts, pulley, and counterweight cables.
	for side: float in [-1.,1.]:
		var p:=Vector3(.86*side,0.,-.36)
		_block(p,Vector3(.18,6.3,.24),timber)
		_block(p+Vector3.BACK*.156,Vector3(.085,6.35,.078),_iron)
		for j in 7:
			var clip:=p+Vector3.UP*(j-.1-3)
			_block(clip,Vector3(.228,.103,.285),_copper)
			_disc(clip+Vector3.UP*.06,.12,.044,bronze,6)
		_beam(p+Vector3.UP*2.36,p+Vector3(-side*.63,2.98,0),.145,_iron)
		_block(Vector3(0,-.21,side*.426),Vector3(2.19,.18,.174),timber)
	_block(Vector3(0,3.13,-.33),Vector3(2.3,.3,.37),_iron)
	_block(Vector3(0,3.22,-.116),Vector3(2.35,.074,.05),gold)
	_pennant(Vector3(-.94,2.91,.04),.3,1.56,"a33124")
	_flush(frame)
	var wheel := _part(Vector3(0,3.12,-.05),frame)
	_wheels.append(wheel)
	_arc(Vector3.ZERO,.43,.089,bronze,0.,TAU,false,22)
	_arc(Vector3.ZERO,.337,.059,_iron,0.,TAU,false,20)
	for j in 4:
		var v:=Vector3(cos(j*PI*.25),sin(j*PI*.25),0)*.374
		_beam(-v,v,.068,_copper)
	_block(Vector3.ZERO,Vector3(.162,.16,.235),gold)
	_flush(wheel)
	var ropes:=_part(wheel.position,frame)
	for side:float in [-1.,1.]:
		_beam(Vector3(side*.43,0,0),Vector3(side*.43,-1.36,.05),.04,bronze)
	_ropes.append(ropes)
	_flush(ropes)
	var car:=_part(Vector3.ZERO,frame)
	_cages.append(car)
	for j in 7:
		_block(Vector3((j-3)*.212,0.,0),Vector3(.205,.122,1.15),timber)
	for y:float in [.11,1.72]:
		_block(Vector3(0,y,-.55),Vector3(1.65,.153,.12),_copper)
		_block(Vector3(0,y,.56),Vector3(1.65,.148,.13),_iron)
		_block(Vector3(0,y+.05,.632),Vector3(1.65,.043,.035),bronze)
		for side:float in [-1.,1.]:
			_block(Vector3(side*.739,y,0),Vector3(.128,.14,1.225),_copper)
	for side:float in [-1.,1.]:
		for depth:float in [-.52,.52]:
			_block(Vector3(side*.695,.896,depth),Vector3(.083,1.62,.085),_iron)
		_block(Vector3(side*.35,.312,.57),Vector3(.675,.128,.105),timber)
		_beam(Vector3(side*.67,.18,-.48),Vector3(side*.67,1.65,.48),.071,bronze)
		var worker:=Sprite3D.new()
		worker.texture=WORKERS[(i+int(side>0))%2]
		worker.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
		worker.billboard=BaseMaterial3D.BILLBOARD_FIXED_Y
		worker.alpha_cut=SpriteBase3D.ALPHA_CUT_DISCARD
		worker.pixel_size=1.33/worker.texture.get_height()
		worker.flip_h=side>0
		worker.position=Vector3(side*.312,.78,side*.098)
		car.add_child(worker)
	_lantern(Vector3(.64,1.64,.63),.69,amber)
	_flush(car)
	var lamp:=OmniLight3D.new()
	lamp.position=Vector3(.08,1.39,.88)
	lamp.omni_range=2.9
	lamp.light_color=Color("ffb86d")
	lamp.light_energy=2.
	car.add_child(lamp)
	_lamps.append(lamp)
	for j in i+1:
		_block(Vector3((j-i*.5)*.194,1.73,.68),Vector3(.09,.27,.056),_ring)
	_flush(car)

func _plate(i:int) -> void:
	var p:=Grid.grid_to_world(PLATES[i])
	var top:=_part(p+Vector3.UP*.093,self)
	_switches.append(top)
	_disc(Vector3.ZERO,.525,.042,_iron,12)
	_disc(Vector3.UP*.028,.43,.034,_copper,12)
	_arc(Vector3.UP*.039,.51,.055,_ring,0.,TAU,true,12)
	for j in i+1:
		_block(Vector3((j-i*.5)*.203,.062,0),Vector3(.092,.035,.55),_ring)
	_flush(top)
	var outline:=_part(p+Vector3.UP*.122,self)
	_signals.append(outline)
	for j in 4:
		var v:=Vector3(cos(PI*j*.5),0,sin(PI*j*.5))
		var across:=v.cross(Vector3.UP)
		for side:float in [-1.,1.]:
			_beam(v*.595,v*.7+across*.11*side,.054,_ring)
	_flush(outline)
	# The teal stand remains after the switch has latched.
	_arc(p+Vector3.UP*.069,.44,.057,_safe,0.,TAU,true,12)
	_flush(self)

func available(cell: Vector2i) -> int:
	var index:=PLATES.find(cell)
	if index<0 or (freed & (1<<index))!=0: return -1
	return index

func launch(i:int) -> void:
	if freed & (1<<i): return
	if freed == 0:
		first_lift = "north" if i == 0 else "south"
	freed|=1<<i
	_signals[i].hide()
	_switches[i].hide()
	_lamps[i].light_color=Color("80fff3")
	# Lift the crew to the next gallery, then take the cabin up the shaft.
	var lift:=create_tween()
	lift.tween_method(func(t:float):
		_wheels[i].rotation.z=-t*3.07
		_cages[i].position.y=t*1.31
		_ropes[i].scale.y=1.-t*.965
	,0.,1.,.95).set_trans(Tween.TRANS_SINE)
	lift.tween_interval(.26)
	lift.tween_callback(_ropes[i].hide)
	lift.tween_property(_cages[i],"position:z",-2.7,.56).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	lift.tween_callback(_cages[i].hide)

func count() -> int:
	return int(bool(freed&1))+int(bool(freed&2))

func _process(delta:float) -> void:
	_ticks+=delta
	var cam:=get_viewport().get_camera_3d()
	if lookout:
		for i in _frames.size():
			_frames[i].visible = not cam or cam.global_basis.z.x > -0.68
			if evacuated:
				continue
			var travel := sin(_ticks * 1.8 + i * PI) * 0.055
			_cages[i].position.y = travel
			_ropes[i].scale.y = 1.0 - travel / 1.36
			_wheels[i].rotation.z = -travel / 0.43
		return
	for i in _signals.size():
		var t:=_ticks*3.9+i
		_signals[i].scale=Vector3.ONE*(.97+sin(t)*.07)
		_lamps[i].light_energy=1.91+sin(t)*.33
		if cam: _frames[i].visible=cam.global_basis.z.x>-.59
