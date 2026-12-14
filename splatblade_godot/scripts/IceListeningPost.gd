extends "res://scripts/LandscapeDetail.gd"
## A brass resonator built over the rail. Its three chimes read left to right.
const SITE:=Vector3(6.68,0.,-3.72)
var owl:=preload("res://scripts/SnowOwl.gd").new()
var _hand:=Node3D.new()
var _chimes:Array[Node3D]=[]
var _flight: Tween
var _beat:=0.
var _tones:=SfxManager.new()

func _ready() -> void:
	name="IceListeningPost"
	position=SITE
	add_child(_tones)
	var hub:=Vector3(0,1.59,0)
	var chalk:=_surface("","daedff")
	for s:float in [-1.,1.]:
		var foot:=Vector3(s*.74,0,.13)
		_block(foot+Vector3.UP*.65,Vector3(.194,1.56,.2),timber)
		for y:float in [.13,.67,1.28]:
			_block(foot+Vector3.UP*y,Vector3(.23,.092,.226),gold)
		_beam(foot+Vector3.UP*1.32,hub,.092,bronze)
		_block(Vector3(s*.743,1.41,.115),Vector3(.3,.09,.33),chalk)
	_block(Vector3(0,.79,.194),Vector3(1.96,.13,.372),timber)
	_arc(hub,.845,.105,metal)
	_arc(hub+Vector3.BACK*.058,.847,.044,gold)
	_arc(hub,.719,.044,bronze)
	_arc(hub,.56,.038,opal,0.,PI)
	for j in 32:
		var d:=Vector3(cos(j*TAU/32),sin(j*TAU/32),0)
		_beam(hub+d*.8,hub+d*(.653 if j%4==0 else .736),.028,gold)
	_arc(hub+Vector3.UP*.049,.869,.08,chalk,.25*PI,.55*PI)
	_pennant(Vector3(-.893,.665,.295),.27,.615,"254975")
	_lantern(Vector3(.893,.59,.32),.69,amber)
	_bulb(Vector3(.72,1.04,.69),Color("ffb964"),1.34,2.56)
	_bulb(hub+Vector3(0,.43,.03),Color("83faff"),1.14,1.87)
	_flush(self)
	for j in 3:
		var tube:=Node3D.new()
		tube.position=hub+Vector3((j-1)*.333,-.031,.21)
		var length:=.58-.092*j
		add_child(tube)
		_chimes.append(tube)
		_disc(Vector3(0,-.057,0),.016,.14,metal,6)
		_disc(Vector3(0,-length*.5-.088,0),.061,length,bronze,10)
		_disc(Vector3(0,-length-.069,0),.079,.093,opal,10)
		for k in j+1:_disc(Vector3(0,-.129-.061*k,0),.064,.031,gold,10)
		_flush(tube)
	_block(Vector3(0,1.59,.205),Vector3(1.48,.059,.127),gold)
	_flush(self)
	_hand.position=hub+Vector3.BACK*.174
	add_child(_hand)
	_beam(Vector3.ZERO,Vector3.UP*.588,.046,bronze)
	for s:float in [-1.,1.]:
		_beam(Vector3.UP*.623,Vector3(s*.067,.427,0),.044,gold)
		_beam(Vector3(s*.067,.427,0),Vector3.UP*.333,.043,gold)
	_disc(Vector3.ZERO,.1,.122,amber,8)
	_flush(_hand)
	owl.position=Vector3(0,2.538,0)
	add_child(owl)
	tune(str(GameState.flags.get("lake_tone","")))

func perch(ranger:Node3D) -> void:
	if _flight:_flight.kill()
	owl.global_position=ranger.global_position+Vector3(-.31,1.035,.13)
	owl.scale=Vector3.ONE*.53
	owl.rotation=Vector3(0,.29,0)

func fly_home(instant:=false) -> void:
	var first:=owl.position
	var last:=Vector3(0,2.538,0)
	if _flight:_flight.kill()
	if instant or first.distance_to(last)<.02:
		owl.position=last
		owl.scale=Vector3.ONE
		owl.rotation=Vector3.ZERO
		return
	owl.flutter(.97)
	_flight=create_tween()
	_flight.tween_method(func(t:float):
		var f:=smoothstep(0.,1.,t)
		owl.position=first.lerp(last,f)+Vector3(.21*sin(t*PI*2.),.68*sin(t*PI),-.14*sin(t*PI))
		owl.scale=Vector3.ONE*lerpf(.53,1.,f)
		owl.rotation=Vector3(.21*sin(TAU*t),lerpf(.29,0.,t)+1.11*sin(PI*t),-.19*sin(TAU*t))
	,0.,1.,1.21)

func tune(value:String) -> void:
	var target:=.84 if value=="harbor" else (-.84 if value=="echo" else .0)
	create_tween().tween_property(_hand,"rotation:z",target,.46).set_trans(Tween.TRANS_SINE)

func listen() -> void:
	owl.flutter(.94)
	for j in 3:
		var tube:=_chimes[j]
		var t:=tube.create_tween()
		t.tween_property(tube,"rotation:z",.48,.12)
		t.tween_property(tube,"rotation:z",-.21,.22)
		t.tween_property(tube,"rotation:z",0.,.39)
		_tones.play_lake_note(j)
		await get_tree().create_timer(.34).timeout
