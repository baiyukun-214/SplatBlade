extends "res://scripts/LandscapeDetail.gd"

var _berth := Node3D.new()
var _last_reply := ""

func _ready() -> void:
	_rng.seed = 1543
	var rock := _surface("stone_wall","454f62",.21)
	var moss := _surface("grass_moss","668076",.27)
	for i in 5:
		_rock_meshes.append(shale_mesh(_rng,rock))
	# A flooded riverside path leading to the far abutment.
	for i in 29:
		var x := (i-14)*1.73
		var z := -13.5+cos(x*.29)*2.
		var h := _rng.randf_range(.6,2.16)
		_rock(Vector3(x,-2.69,z),Vector3(1.65,h,2.52))
		if i%2==1:
			_rock(Vector3(x,-2.54,z+1.67),Vector3(1.06,.78,1.22))
		for j in 4:
			var t := Vector3(x+_rng.randf_range(-.5,.5),-2.49+h,z)
			_disc(t,.41,_rng.randf_range(.36,.91),moss,7,.4)
		if i%5==3:
			var foot := Vector3(x,-2.3,z+1.76)
			_disc(foot+Vector3.UP*1.52,.143,3.25,timber,8)
			_lantern(foot+Vector3.UP*3.35,1.39,amber)
			_bulb(foot+Vector3.UP*3.,Color("ffb15f"),2.62,5.45)
	for side: float in [-1.,1.]:
		for i in 3:
			var x := side*(3.4+i*4.12)
			var post := Vector3(x,0,-2.49)
			_block(post+Vector3.UP*1.46,Vector3(.11,3.,.11),metal)
			_disc(post+Vector3.UP*3.,.115,.29,bronze,6,.09)
			_pennant(post+Vector3(0,2.77,.1),.704,1.55,"933c32" if side<0 else "205175")
			for y: float in [.83,2.62]:
				_disc(post+Vector3.UP*y,.103,.093,bronze,8)
		for i in 9:
			var p := Vector3(side*(3.19+.192*i),.012,-1.74+_rng.randf_range(-.18,.13))
			_add(bronze,Transform3D(Basis(Vector3.UP,i*.7).scaled_local(Vector3(.063,.014,.129)),p))
		_swag(Vector3(side*3.4,2.63,-2.49),Vector3(side*7.52,2.63,-2.49),.53,metal)
		_swag(Vector3(side*7.52,2.63,-2.49),Vector3(side*11.64,2.63,-2.49),.69,metal)
	_flush(self)
	_river_details()
	_build_ferry_stair()

# The flood landing sits below the last row of tiles. The same seven nails
# as the lamp rail mark the stair, with an answering lamp on the light route.
func _build_ferry_stair() -> void:
	var x := -3.375
	for i in 7:
		var p := Vector3(x-.24*i,-.12-.237*i,2.99+.19*i)
		_block(p,Vector3(1.66,.21,.45),timber)
		_block(p+Vector3(.0,.096,.205),Vector3(1.69,.044,.046),bronze)
		_disc(p+Vector3(-.68,.11,.08),.053,.03,gold,6)
	for side: float in [-1.,1.]:
		_beam(Vector3(x+side*.66,-.31,2.8),Vector3(x+side*.66-1.53,-1.78,4.28),.132,metal)
		var foot := Vector3(x+side*.78-1.5,-1.96,4.3)
		_disc(foot,.109,1.59,timber,7,.86)
		_disc(foot+Vector3.UP*.76,.12,.115,bronze,8)
		_swag(Vector3(x+side*.76,.13,2.84),foot+Vector3.UP*.67,.12,bronze,.043)
	for i in 5:
		_block(Vector3(x-1.54,-1.69,4.29+i*.26),Vector3(2.31,.14,.244),timber)
	_flush(self)
	_berth.position = Vector3(x-2.32,-.92,4.3)
	_berth.name = "FerrySignal"
	add_child(_berth)
	_lantern(Vector3.ZERO,.98,amber)
	_flush(_berth)
	_berth.hide()

func _river_details() -> void:
	var verdigris := _surface("stone_wall","55816e",.85)
	var rust := _surface("stone_wall","ab6738",.72)
	var slate := _surface("stone_wall","69687b",.53)
	# Keep the centre of the deck clear for the characters and the grid.
	for edge: float in [-1.,1.]:
		for x: float in [-9.,-5.88,-1.35,2.18,7.2,10.46]:
			var p := Vector3(x,.012,edge*2.39)
			_block(p,Vector3(.78,.023,.36),metal)
			for j in 7:
				_block(p+Vector3(-.342+.113*j,.016,.0),Vector3(.045,.023,.35),bronze)
			for j in 13:
				var a := _rng.randf_range(-1.,1.)
				var leaf := Vector3(x+a,.026,edge*(2.51+_rng.randf_range(-.32,.16)))
				var rot := Basis(Vector3.UP,_rng.randf_range(-PI,PI))
				var mat := verdigris if j%3 else (rust if j%2 else slate)
				_add(mat,Transform3D(rot.scaled_local(Vector3(.07,.032,.126)),leaf))
	for x: float in [-8.65,-5.87,-1.1,1.42,5.47,8.32]:
		for i in 5:
			var length := _rng.randf_range(.12,.81)
			var p := Vector3(x+i*.113,-.12,2.87)
			_beam(p,p+Vector3(.0,-length,.044),.026,verdigris)
			for j in 4:
				var k := 1. if j%2 else -1.
				var leaf := p+Vector3(k*.036,-length*(j+.78)/4.,.041)
				_add(verdigris,Transform3D(Basis(Vector3.FORWARD,k*.59).scaled_local(Vector3(.093,.143,.047)),leaf))
	_flush(self)

func _process(_delta: float) -> void:
	var signal_id: String = GameState.flags.get("bridge_reply","")
	if signal_id==_last_reply:return
	_last_reply = signal_id
	_berth.visible = signal_id=="lamp"
