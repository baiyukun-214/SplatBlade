extends "res://scripts/LandscapeDetail.gd"

var powder := _surface("","d9e7f2")
var ice := _surface("","8ad1e9")

func shore() -> void:
	_rng.seed = 9186
	for pos: Vector3 in [Vector3(-5.71,5.13,-3.74),Vector3(-12.13,6.51,-4.57),Vector3(16.27,5.98,-2.75)]:
		_plume(pos,1.48,4.2,Color(.79,.85,.92,.34))
	# Lanterns and the two old mooring posts mark the landward end of the pier.
	for x: float in [9.18,13.82]:
		_block(Vector3(x,1.47,-.06),Vector3(.17,3.07,.19),timber)
		_block(Vector3(x,3.04,-.06),Vector3(.31,.13,.33),powder)
		_pennant(Vector3(x,2.88,.09),.56,1.21,"9b3827")
		for i in 6:
			var top := Vector3(x,.57,-.05-i*1.232)
			_swag(top,top-Vector3.BACK*1.232,.242,bronze,.035)
	_swag(Vector3(9.18,2.94,-.06),Vector3(13.82,2.94,-.06),.48,metal,.025,10)
	for x: float in [-10.66,-4.48]:
		var tall := x < -7.
		var z := -1.67 if tall else -.85
		var y := 3.35 if tall else 2.76
		_swag(Vector3(x-2.02,y,z),Vector3(x+2.02,y,z),.43,bronze,.021,10)
	# Marks of the runners and boots of a sled arriving from the village.
	for i in 82:
		var x := -15.2+i*.322
		var z := 1.87+.39*sin(x*.61)
		var foot := Vector3(x,-.005,z+.094*(i%2))
		_add(ice,Transform3D(Basis(Vector3.UP,.11*sin(x)).scaled_local(Vector3(.134,.009,.072)),foot))
		for d: float in [-.46,.46]:
			var f := Vector3(x,-.007,z+d)
			_beam(f,f+Vector3(.32,0,.078*cos(x*.61)),.012,powder)
	_flush(self)

func shoals() -> void:
	_rng.seed = 1671
	for side: float in [-1.,1.]:
		# Tilted ribs of a wreck stranded beyond the combat footprint.
		var keel := Vector3(side*5.42,-.46,-6.93)
		for i in 11:
			var t := i*.1
			var o := (t-.5)*2.
			var p := keel+Vector3((t-.5)*4.24,.28*o*o,t*.83)
			for d: float in [-1.,1.]:
				var top := p+Vector3(-d*.27,.76+.51*o*o,d*(.85-.57*o*o))
				_beam(p,top,.113,timber)
				_block(top,Vector3(.17,.11,.2),powder)
				if i<10:
					var u := o+.2
					var q := top+Vector3(.424,.79*(u*u-o*o),.083-d*.57*(u*u-o*o))
					_beam(top,q,.15,timber)
					_beam(top+Vector3.UP*.091,q+Vector3.UP*.091,.104,powder)
		var mast := keel+Vector3(-.26,3.68,.32)
		_beam(keel,mast,.136,timber)
		_pennant(mast,.67,1.68,"ab4333")
		_swag(mast,keel+Vector3(2.1,.98,.8),.26,metal)
		_swag(mast,keel+Vector3(-2.1,.98,0),.25,metal)
		for j in 19:
			var p := Vector3(side*_rng.randf_range(3.77,8.87),-.56,_rng.randf_range(5.27,6.81))
			_disc(p,.25,_rng.randf_range(.54,1.49),ice,5,.1)
	_flush(self)
