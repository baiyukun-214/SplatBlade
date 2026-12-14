extends "res://scripts/LandscapeDetail.gd"

var brick := _surface("stone_wall","895145",.28)
var lacquer := _surface("wood_plank","6a2f22",.34)
var copper := _surface("", "38706e")
var window := _glow("ffbc6b",1.54)
var _skiffs: Array[Node3D] = []

func _ready() -> void:
	_rng.seed = 8061
	_clock_house()
	# The two lines start at the stair lamps. No cross street wire at eye height.
	for side: float in [-1.,1.]:
		var a := Vector3(2.8*side,3.22,-4.1)
		var b := Vector3(10.4*side,4.45,-3.6)
		_swag(a,b,.68,metal,.028,11)
		_swag(b,Vector3(17.3*side,3.76,-3.42),.76,metal,.028,10)
		_swag(Vector3(17.3*side,3.76,-3.42),Vector3(25.2*side,3.2,-3.51),.58,metal,.028,11)
		for x: float in [10.4,17.3,25.2]:
			var h := 4.45 if x==10.4 else (3.76 if x==17.3 else 3.2)
			_block(Vector3(x*side,h*.5,-3.54),Vector3(.115,h,.16),timber)
			_block(Vector3(x*side,h,-3.53),Vector3(.12,.12,.74),bronze)
		_pennant(Vector3(10.4*side,4.4,-3.17),.71,1.72,"913428" if side<0 else "21656f")
		for i in 8:
			var foot := Vector3(side*(2.58+.28*(i%2)),i*.24,-4.6-i*.43)
			_block(foot,Vector3(.12,.19,.34),bronze)
			_block(foot+Vector3.UP*.084,Vector3(.128,.04,.28),window)
		# Ferns and copper leaves break the hard pavement edge at the canal.
		var foliage := [_surface("grass_moss","b58642",.43),_surface("grass_moss","778450",.5),_surface("grass_moss","b6582d",.45)]
		for i in 38:
			var x := _rng.randf_range(2.,26.)
			if absf(x-14.)<2.: continue
			var p := Vector3(side*x,0.,9.99)
			for j in 5:
				var end := p+Vector3(_rng.randf_range(-.31,.31),_rng.randf_range(.1,.42),_rng.randf_range(-.2,.17))
				_beam(p,end,.062,foliage[_rng.randi_range(0,2)])
	for x: float in [-18.6,-11.8,11.8,18.6]:
		for side: float in [-1.,1.]:
			_lantern(Vector3(x+side*1.15,2.52,-3.33),1.05,amber)
	_plume(Vector3(-6.8,4.12,-4.4),1.72,5.4,Color(.56,.5,.49,.33))
	_plume(Vector3(4.62,.29,-4.33),.84,2.25,Color(.82,.88,1.,.23))
	_flush(self)
	for x: float in [-21.,-6.,8.,19.9]:
		_barge(x)

func _clock_house() -> void:
	var base := Vector3(0.,1.15,-19.4)
	_block(base+Vector3.UP*4.1,Vector3(4.32,8.2,4.1),brick)
	for y: float in [2.81,5.25,8.2,10.18]:
		_block(base+Vector3.UP*y,Vector3(4.72,.29,4.59),metal)
		_block(base+Vector3.UP*(y+.16),Vector3(4.64,.066,4.56),bronze)
	for s: float in [-1.,1.]:
		for x: float in [1.7,2.03]:
			_block(base+Vector3(s*x,5.,2.08),Vector3(.19,9.98,.32),timber)
		for i in 3:
			_block(base+Vector3(s*(.34+i*.49),9.11,1.95),Vector3(.32,1.28,.28),window)
		_pennant(base+Vector3(s*1.01,5.09,2.19),.91,2.5,"8e2f23")
	var face := base+Vector3(0,6.74,2.17)
	_arc(face,1.23,.19,metal)
	_arc(face,1.13,.066,gold)
	for i in 12:
		var v := Vector3(cos(TAU*i/12.),sin(TAU*i/12.),0)
		_beam(face+v,face+v*.84,.085,window)
	_beam(face,face+Vector3(-.56,.38,0),.115,gold)
	_beam(face,face+Vector3(.35,.71,0),.088,gold)
	_disc(base+Vector3.UP*11.72,3.01,3.15,copper,8,.105)
	_disc(base+Vector3.UP*13.69,.19,1.32,bronze,8,.025)
	for x: float in [-6.9,-5.5,6.2]:
		var h := 6.2+_rng.randf_range(-1.,2.6)
		var p := base+Vector3(x,0,-3.4)
		_disc(p+Vector3.UP*h*.5,.57,h,brick,12,.74)
		_disc(p+Vector3.UP*h,.53,.33,metal)
		_plume(p+Vector3.UP*h,2.3,6.,Color(.43,.38,.39,.38))

func _barge(x: float) -> void:
	var boat := Node3D.new()
	boat.position = Vector3(x,-.24,12.72+_rng.randf_range(-1.,1.))
	boat.rotation.y = _rng.randf_range(-.15,.15)
	add_child(boat)
	_skiffs.append(boat)
	_block(Vector3.ZERO,Vector3(3.38,.16,1.02),timber)
	for s: float in [-1.,1.]:
		_block(Vector3(0,.14,s*.56),Vector3(3.4,.4,.13),lacquer)
		_block(Vector3(0,.35,s*.56),Vector3(3.51,.044,.14),bronze)
		for t: float in [-1.,1.]:
			_beam(Vector3(t*1.66,.16,s*.56),Vector3(t*2.32,.27,0),.27,lacquer)
		_block(Vector3(s*1.17,.26,0),Vector3(.38,.111,1.04),timber)
		_disc(Vector3(s*.42,.29,.05),.315,.44,timber,10)
		_disc(Vector3(s*.42,.45,.05),.326,.065,metal,10)
	_block(Vector3(-1.64,.73,0),Vector3(.074,1.46,.074),metal)
	_lantern(Vector3(-1.64,1.36,0),1.21,amber)
	_flush(boat)

func _process(_delta: float) -> void:
	for boat in _skiffs:
		boat.rotation.x = sin(Time.get_ticks_msec()*.0014+boat.position.x)*.049
		boat.position.y = -.24+sin(Time.get_ticks_msec()*.0019+boat.position.x)*.043
