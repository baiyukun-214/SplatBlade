extends "res://scripts/LandscapeDetail.gd"
## West is a mining escapement. East suspends a shard of lake ice in a gimbal.
## Permanent current and the replenishable material are separate meshes.
const WEST := Vector3(-15.2,0,-1.8)
const EAST := Vector3(14.8,0,-2.5)
const HUB := Vector3(0,0,1.2)
var stone := _surface("stone_wall","465573",.35)
var blue := _surface("stone_wall","19747e",.36)
var porcelain := _surface("stone_wall","dad5bc",.38)
var _wheel := Node3D.new()
var _current := Node3D.new()
var _cache := Node3D.new()
var _beacon := Node3D.new()
var _west := false
var _hub := false
var _pulse := 0.
var _notes: Array[Node3D]=[]

func build(index: int) -> void:
	_hub=index==2
	_west=index==0
	position=[WEST,EAST,HUB][index]
	name=["FoundryBell","LakePrism","EchoPlate"][index]
	bronze.metallic=.54
	gold.metallic=.48
	gold.roughness=.29
	add_child(_wheel)
	add_child(_current)
	add_child(_cache)
	add_child(_beacon)
	if _hub:
		_hub_plate()
		return
	var light := amber if _west else opal
	_disc(Vector3.UP*.071,1.29,.14,stone,12,.91)
	_disc(Vector3.UP*.16,1.16,.075,bronze,12,.94)
	_disc(Vector3.UP*.245,1.045,.12,metal if _west else blue,12,.88)
	for i in 12:
		var v := Vector3(cos(i*PI/6.),0,sin(i*PI/6.))
		_disc(v*1.1+Vector3.UP*.21,.058,.08,gold,6)
		_beam(v*1.33+Vector3.UP*.023,v*(1.75 if i%3==0 else 1.51)+Vector3.UP*.023,.046,bronze)
	_arc(Vector3.UP*.022,1.54,.04,bronze,0.,TAU,true)
	if _west: _foundry()
	else: _prism()
	# Inlaid double rails merge at the inner end of each bridge.
	var bend := Vector3(4.4 if _west else -4.4,0,HUB.z-position.z)
	var end := Vector3(-position.x + (-1.76 if _west else 1.76),0,bend.z)
	for side: float in [-1.,1.]:
		var offset := Vector3(0,.025,side*.094)
		_beam(offset,bend+offset,.054,metal)
		_beam(bend+offset,end+offset,.054,metal)
		for i in 9:
			_disc(bend.lerp(end,i/9.)+offset,.075,.041,bronze,6)
	_flush(self)
	var lift := Vector3.UP*.035
	_beam(lift,bend+lift,.071,light)
	_beam(bend+lift,end+lift,.071,light)
	_arc(lift,1.38,.044,light,0,TAU,true)
	_arc(HUB-position+lift,1.73,.047,light,PI*.5 if _west else -PI*.5,PI,true,36)
	_flush(_current)
	for i in 3:
		_disc(Vector3((i-1)*.24,.45,.76),.133,.42 if i==1 else .29,light,5,.045)
	_flush(_cache)
	# After the pact, a string of ship lights answers across the cloud bank.
	for i in 6:
		var p := Vector3((-1 if _west else 1)*(i*2.1+1.8),1.35+sin(i*1.6)*.68,-4.-i*1.65)
		_disc(p-Vector3.UP*2.6,.68,5.,stone,8,.36)
		_disc(p-Vector3.UP*.2,.48,.24,gold,8)
		_lantern(p+Vector3.UP*.39,2.2,light)
		_arc(p+Vector3.UP*.37,.91,.042,light,0.,TAU,false,24)
		if i>0:
			var prev := Vector3((-1 if _west else 1)*((i-1)*2.1+1.8),1.35+sin((i-1)*1.6)*.68,-4.-(i-1)*1.65)
			_swag(prev,p,.6,bronze,.038,4)
	_flush(_beacon)

func _foundry() -> void:
	_wheel.position=Vector3(0,1.87,0)
	for side: float in [-1.,1.]:
		var top := Vector3(side*.96,2.54,-.39)
		_block(top-Vector3.UP*1.12,Vector3(.28,2.36,.32),timber)
		_beam(top-Vector3.UP*.57,Vector3(side*.81,.24,.6),.166,bronze)
		for y: float in [.52,1.84,2.45]:
			_block(Vector3(top.x,y,top.z),Vector3(.37,.13,.4),metal)
		_lantern(top+Vector3.UP*.31,.93,amber)
	_block(Vector3(0,2.51,-.39),Vector3(2.42,.22,.32),timber)
	_block(Vector3(0,1.87,-.39),Vector3(2.17,.26,.35),bronze)
	_disc(Vector3(0,1.87,.05),.223,.54,metal,8)
	_flush(self)
	_arc(Vector3.ZERO,1.12,.155,metal)
	_arc(Vector3.BACK*.084,1.12,.062,gold)
	_arc(Vector3.ZERO,.86,.127,bronze)
	_arc(Vector3.ZERO,.68,.046,amber)
	for i in 28:
		var v := Vector3(cos(TAU*i/28.),sin(TAU*i/28.),0)
		_beam(v*1.15,v*1.33,.136,bronze)
		if i%4==0:
			_beam(v*.18,v*1.07,.118,bronze)
			_beam(v*.29+Vector3.BACK*.062,v*.63+Vector3.BACK*.062,.029,gold)
	_arc(Vector3.BACK*.116,.258,.154,gold,0.,TAU,false,12)
	_arc(Vector3.BACK*.18,.14,.156,amber,0.,TAU,false,8)
	_flush(_wheel)

func _prism() -> void:
	_wheel.position=Vector3(0,1.91,0)
	_disc(Vector3.UP*.53,.73,.47,porcelain,8,.52)
	_disc(Vector3.UP*.8,.49,.115,gold,8)
	for i in 6:
		var v := Vector3(cos(i*PI/3.),0,sin(i*PI/3.))
		_disc(v*.79+Vector3.UP*.69,.14,.89,blue,5,.04)
		_disc(v*.79+Vector3.UP*1.07,.071,.34,opal,5,.04)
	var p := _wheel.position
	_disc(p-Vector3.UP*.4,.04,.83,blue,6,11.)
	_disc(p+Vector3.UP*.57,.45,1.13,blue,6,.02)
	_disc(p,.465,.065,opal,6)
	for i in 6:
		var v := Vector3(cos(i*PI/3.),0,sin(i*PI/3.))
		_beam(p+v*.44,p+Vector3.UP*1.13,.041,opal)
		_beam(p+v*.44,p-Vector3.UP*.81,.041,gold)
	_arc(p,1.39,.078,porcelain,PI*.06,PI*.88)
	for j: float in [-1.,1.]:
		_pennant(p+Vector3(j*1.34,.21,0),.396,1.52,"198c98")
	_flush(self)
	_arc(Vector3.ZERO,1.22,.066,gold)
	_arc(Vector3.ZERO,1.14,.022,opal)
	_arc(Vector3.ZERO,.97,.032,bronze,0,TAU,true)
	for i in 12:
		var v := Vector3(cos(i*PI/6.),sin(i*PI/6.),0)
		_beam(v*1.06,v*1.31,.061,opal if i%3==0 else bronze)
	_flush(_wheel)
	_wheel.rotation.z=.37

func _hub_plate() -> void:
	_disc(Vector3.UP*.027,1.31,.05,stone,24)
	_disc(Vector3.UP*.057,1.21,.02,metal,24)
	_arc(Vector3.UP*.075,1.15,.033,gold,0.,TAU,true)
	for i in 8:
		var v := Vector3(cos(i*PI/4.),0,sin(i*PI/4.))
		var u := v.cross(Vector3.UP)
		var tip := v*(1.07 if i%2==0 else .68)
		for side: float in [-1.,1.]:
			_beam(v*.28+u*.14*side+Vector3.UP*.084,tip+Vector3.UP*.084,.04,bronze)
	_flush(self)
	_arc(Vector3.UP*.086,.36,.053,opal,0.,TAU,true)
	_disc(Vector3.UP*.099,.245,.046,amber,8)
	for i in 16:
		var a := i*PI/8.
		var v := Vector3(cos(a),0,sin(a))
		_beam(v*1.25+Vector3.UP*.058,v*1.53+Vector3.UP*.058,.063,opal if i%2 else amber)
	_flush(_current)
	for i in 3:
		var p := Vector3((i-1)*.57,1.18+(.29 if i==1 else 0.),-.86)
		_arc(p,.231,.043,gold,0.,TAU,false,4)
		_arc(p,.121,.09,opal if i==1 else amber,0.,TAU,false,4)
	_flush(_wheel)
	# Visual echo travels along the corresponding half of the inlaid track.
	for i in 2:
		var pulse_root := Node3D.new()
		add_child(pulse_root)
		_notes.append(pulse_root)
		_arc(Vector3.UP*.11,1.048,.066,amber if i==0 else opal,PI*.53 if i==0 else -PI*.47,PI*.94,true,24)
		_flush(pulse_root)
		pulse_root.hide()

func begin_notes() -> void:
	_wheel.show()
	pulse()

func note(index: int) -> void:
	for i in 2: _notes[i].visible=i==index
	pulse()

func end_notes() -> void:
	for mark in _notes: mark.hide()
	_wheel.hide()

func refresh(powered: bool, full := false, beacon := false) -> void:
	_current.visible=powered
	_cache.visible=full
	_beacon.visible=beacon
	if _hub: _wheel.visible=powered

func pulse() -> void:
	_pulse=1.

func _process(delta: float) -> void:
	_pulse=maxf(0.,_pulse-delta*.66)
	if _hub:
		_wheel.position.y=sin(Time.get_ticks_msec()*.002)*.082+_pulse*.36
	elif _west:
		_wheel.rotate_z(delta*(.12 + _pulse*4. if _current.visible else .024))
	else:
		_wheel.rotate_y(delta*(.43 + _pulse*4. if _current.visible else .12))
