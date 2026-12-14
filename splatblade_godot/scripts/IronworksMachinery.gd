extends "res://scripts/LandscapeDetail.gd"

var _drives: Array[Node3D] = []

func _wheel(p: Vector3, radius: float, teeth: int) -> void:
	var wheel := Node3D.new()
	wheel.position = p
	_drives.append(wheel)
	add_child(wheel)
	_arc(Vector3.ZERO,radius,.176,metal)
	_arc(Vector3.BACK*.08,radius*.94,.085,bronze)
	_arc(Vector3.ZERO,.21,.149,bronze,0,TAU,false,12)
	for j in teeth:
		var axis := Vector3(cos(TAU*j/teeth),sin(TAU*j/teeth),0)
		_beam(axis*radius,axis*(radius+.174),.155,bronze)
		if j%3==0:
			_beam(Vector3.ZERO,axis*radius,.115,metal)
			_beam(axis*.22+Vector3.BACK*.071,axis*radius+Vector3.BACK*.071,.036,bronze)
	_flush(wheel)

func install(furnace: bool) -> void:
	var z := -6.48 if furnace else -5.88
	for side: float in [-1.,1.]:
		var hub := Vector3(side*5.97,3.12,z)
		_swag(hub,Vector3(side*1.54,4.4,z),.96,metal,.069)
		_swag(hub+Vector3.UP*.43,Vector3(side*9.57,4.5,z),.87,metal,.052,0 if furnace else 9)
		_beam(hub-Vector3.BACK*1.1,hub+Vector3.BACK*.24,.26,metal)
		_block(hub+Vector3.BACK*.23,Vector3(.235,.235,.22),gold)
		if furnace:
			_plume(Vector3(side*4.96,-.1,-5.62),1.38,5.,Color(.99,.36,.12,.23))
			for j in 5:
				var x := side*(6.48+j*.41)
				var h := 4.11+sin(j*.8)
				_disc(Vector3(x,.6,z-.21),.165,h*1.79,bronze)
				_disc(Vector3(x,.61+h*.88,z-.21),.219,.156,metal)
		else:
			_pennant(Vector3(side*3.27,3.58,z),.65,1.95,"8f3a27")
			_plume(Vector3(side*7.41,.38,-4.32),1.32,3.42,Color(.66,.69,.7,.22))
			for i in 3:
				_block(Vector3(side*(7.82+i*.295),.8,-5.91),Vector3(.19,4.9,.18),timber)
			_lantern(Vector3(side*7.42,2.61,-5.39),1.49,amber)
		_flush(self)
		_wheel(hub,1.31 if furnace else 1.12,24)

func _process(delta: float) -> void:
	for drive in _drives:
		drive.rotate_z(signf(drive.position.x)*delta*.21)
