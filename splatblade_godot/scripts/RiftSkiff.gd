extends "res://scripts/LandscapeDetail.gd"
## Luna's little iron boat. A folded hull, stitched sail and a turning weather vane.
const MOORING:=Vector3(2.77,0.,6.83)
const REST:=Vector3(0,1.13,0)
var boat:Node3D
var owl:=preload("res://scripts/SnowOwl.gd").new()
var _lamp:OmniLight3D
var _time:=0.
var _sailing:=false
var _wake:Array[MeshInstance3D]=[]

func _ready() -> void:
	name="MoonSkiff"
	position=MOORING
	_disc(Vector3.UP*.14,.59,.28,metal,8,.82)
	_disc(Vector3.UP*.3,.49,.08,bronze,8)
	_disc(Vector3.UP*.48,.31,.33,metal,8,1.24)
	_disc(Vector3.UP*.63,.41,.06,gold,8)
	_disc(Vector3.UP*.72,.54,.12,metal,12)
	_disc(Vector3.UP*.79,.49,.032,opal,16)
	_arc(Vector3.UP*.86,.53,.024,bronze,0.,TAU,true)
	_arc(Vector3(0,1.28,-.49),.95,.042,gold)
	_arc(Vector3(0,1.28,-.49),1.04,.024,bronze,.15,PI-.3)
	for i in 13:
		var a:=PI*i/12.
		var ray:=Vector3(cos(a),sin(a),0.)
		var origin:=Vector3(0,1.28,-.49)
		_beam(origin+ray*.94,origin+ray*(1.17 if i%3==0 else 1.04),.036,opal if i%3==0 else bronze)
	_beam(Vector3(-.93,1.24,-.5),Vector3(-.93,1.24,.24),.11,bronze)
	_flush(self)
	add_child(owl)
	owl.position=Vector3(-.93,1.29,-.085)
	owl.rotation.y=.36
	if GameState.flags.has("rift_skiff"):
		owl.hide()
		_lantern(Vector3.UP*1.05,.72,opal if GameState.flags.rift_skiff=="veil" else amber)
		_flush(self)
		set_process(false)
		return
	_build_boat()

func _build_boat() -> void:
	boat=Node3D.new()
	_lamp=OmniLight3D.new()
	add_child(boat)
	boat.position=REST
	var hull:=_surface("","245471")
	hull.cull_mode=BaseMaterial3D.CULL_DISABLED
	hull.metallic=.65
	hull.roughness=.32
	var cloth:=_surface("","faebc2")
	cloth.cull_mode=BaseMaterial3D.CULL_DISABLED
	var stripe:=_surface("","387e82")
	stripe.cull_mode=BaseMaterial3D.CULL_DISABLED
	for side:float in [-1.,1.]:
		for i in 12:
			var a:=_rib(i,side)
			var b:=_rib(i+1,side)
			_beam(a,b,.037,gold)
			var l:=a*Vector3(.72,0,0)-Vector3.UP*.125
			var r:=b*Vector3(.72,0,0)-Vector3.UP*.125
			_quad(a,b,r,l,hull)
			if i%2==0:_beam(a,l,.021,bronze)
	_beam(Vector3(-.12,0,0),Vector3(-.12,1.,0),.044,timber)
	_beam(Vector3(-.16,.91,0),Vector3(.44,.86,0),.03,gold)
	for j in 6:
		var a:=_sail(j)
		var b:=_sail(j+1)
		_quad(a[0],a[1],b[1],b[0],stripe if j in [0,4] else cloth)
		_beam(a[1],b[1],.012,gold)
	_quad(Vector3(-.14,.81,0),Vector3(-.14,.72,0),Vector3(-.2,.22,0),Vector3(-.57,.2,0),cloth)
	_disc(Vector3(-.12,1,0),.067,.14,opal,6,.08)
	_lantern(Vector3(-.41,.15,.014),.51,amber)
	_flush(boat)
	_lamp.position=Vector3(-.35,.37,.22)
	_lamp.light_color=Color("ffb864")
	_lamp.light_energy=.81
	_lamp.omni_range=1.65
	boat.add_child(_lamp)

func _rib(i:int,side:float) -> Vector3:
	var t:=i/6.-1.
	return Vector3(t*.827,.065+.158*pow(t,4),side*.273*(1.-t*t))

func _sail(i:int) -> Array[Vector3]:
	var t:=i/6.
	var p:=Vector3(-.08,.882-.67*t,.124*sin(t*PI))
	return [p,p+Vector3(.49+.171*t,-.056,.012)]

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,mat:Material) -> void:
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_material(mat)
	for point:Vector3 in [a,b,c,a,c,d]:mesh.add_vertex(point)
	mesh.generate_normals()
	var part:=MeshInstance3D.new()
	part.mesh=mesh.commit()
	boat.add_child(part)

func _process(delta:float) -> void:
	_time+=delta
	if not _sailing:
		boat.position.y=REST.y+.04*sin(_time*2.37)
		boat.rotation.z=.072*sin(_time*2.)
		boat.rotation.y=-.24+.1*sin(_time*.73)

func launch(veil:bool) -> void:
	_sailing=true
	owl.flutter(4.2)
	_lamp.light_color=Color("77ffef") if veil else Color("ffa35d")
	var mesh:=SphereMesh.new()
	mesh.radius=.046
	mesh.height=.092
	mesh.radial_segments=6
	mesh.rings=3
	mesh.material=opal if veil else amber
	for i in 44:
		var spark:=MeshInstance3D.new()
		spark.mesh=mesh
		spark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(spark)
		_wake.append(spark)

func _course(t:float) -> Vector3:
	return REST+Vector3(1.7*sin(t*TAU)-2.73*t,3.13*sin(t*PI)+1.92*t,-14.1*t*t)

func sail(t:float) -> void:
	boat.position=_course(t)
	boat.rotation=Vector3(.13*sin(9.*t),lerpf(-.24,1.39,smoothstep(0.,.55,t))-.89*smoothstep(.68,1.,t),.27*cos(7.*t))
	owl.position=boat.position+Vector3(-.93-.87*sin(t*PI)-.96*t,.16+.65*sin(PI*t)+.43*t,-.085-.9*sin(PI*t))
	owl.rotation.y=.36+2.61*smoothstep(.03,.42,t)
	for i in _wake.size():
		var phase:float=fmod(t*3.+i*.385,1.)
		var p:=_course(maxf(0.,t-phase*.19))
		_wake[i].position=p+Vector3(sin(i*3.),-phase*1.64,cos(i*5.))*.46
		_wake[i].scale=Vector3.ONE*(1.-phase)*smoothstep(0.,.15,t)*1.7

func dock() -> void:
	owl.rotation.y=.6
	owl.flutter(4.)
	for s in _wake:s.queue_free()
	_wake.clear()

func berth() -> void:
	boat.hide()
	owl.hide()
	_lantern(Vector3.UP*1.05,.72,opal if GameState.flags.rift_skiff=="veil" else amber)
	_flush(self)
	set_process(false)
