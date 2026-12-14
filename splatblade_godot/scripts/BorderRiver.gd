extends "res://scripts/LandscapeDetail.gd"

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
