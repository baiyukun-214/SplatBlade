extends Node3D
## White Feather. Parts pivot around the neck, shoulder and wrist.
const SNOW:=Color("f5f4e9")
const SHADE:=Color("b4cadd")
const SLATE:=Color("516181")
const INK:=Color("172436")
const SUN:=Color("ffb12e")
var _head:=Node3D.new()
var _eyes:=Node3D.new()
var _shoulders:Array[Node3D]=[]
var _wrists:Array[Node3D]=[]
var _surface:=SurfaceTool.new()
var _mat:=StandardMaterial3D.new()
var _time:=0.
var spread:=0.
var _animation:Tween

func _begin() -> void:
	_surface=SurfaceTool.new()
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_material(_mat)

func _end(body:Node3D) -> void:
	var part:=MeshInstance3D.new()
	_surface.generate_normals()
	_surface.index()
	part.mesh=_surface.commit()
	body.add_child(part)
	_begin()

func _triangle(a:Vector3,b:Vector3,c:Vector3,tint:Color) -> void:
	_surface.set_color(tint)
	for p:Vector3 in [a,b,c]:_surface.add_vertex(p)

func _oval(center:Vector3,r:Vector3,col:Color,tilt:=0.,sides:=12) -> void:
	var basis:=Basis(Vector3.BACK,tilt)
	var last:=PackedVector3Array()
	for j in 9:
		var ring:=PackedVector3Array()
		var lat:float=PI*(j/8.-.5)
		for i in sides:
			var angle:=TAU*i/sides
			ring.append(center+basis*(Vector3(cos(angle)*cos(lat),sin(lat),sin(angle)*cos(lat))*r))
		if j:
			for i in sides:
				var k:=(i+1)%sides
				if j>1:_triangle(last[i],last[k],ring[i],col)
				if j<8:_triangle(ring[i],last[k],ring[k],col)
		last=ring

func _feather(a:Vector3,b:Vector3,w:Vector3,col:Color,barred:=false) -> void:
	var mid:=a.lerp(b,.6)
	var keel:=mid+Vector3(0,.023,.012)
	for signum:float in [-1.,1.]:
		var edge:=mid+w*signum
		var tint:=col if signum>0 else col.darkened(.085)
		_triangle(a,edge,keel,tint)
		_triangle(keel,edge,b,tint)
		if barred:
			var up:=Vector3(0,.004,.006)
			_triangle(keel.lerp(b,.43)+up,edge.lerp(b,.29)+up,edge.lerp(b,.61)+up,SLATE)

func _ready() -> void:
	_mat.vertex_color_use_as_albedo=true
	_mat.vertex_color_is_srgb=true
	_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	_mat.roughness=.91
	_begin()
	_oval(Vector3(0,.371,-.023),Vector3(.247,.34,.222),SHADE)
	_oval(Vector3(0,.397,.078),Vector3(.216,.265,.167),SNOW)
	for i in range(-3,4):
		_feather(Vector3(0,.31,-.13),Vector3(.062*i,.117,-.58+.009*i*i),Vector3(.062,0,0),SHADE,true)
	for i in 4:
		for x in range(-2,3):
			var p:=Vector3(.066*x,.52-.073*i,.244-.016*x*x-.009*(i-2)*(i-2))
			_feather(p,p+Vector3(0,-.087,.003),Vector3(.052,0,0),SNOW,(i+x)%3==0)
	for s:float in [-1.,1.]:
		_oval(Vector3(.09*s,.11,0),Vector3(.069,.118,.088),SNOW)
		for i in range(-1,2):
			var toe:=Vector3(s*.089+.033*i,.028,.059)
			_oval(toe,Vector3(.019,.022,.075),SUN)
			_oval(toe+Vector3(0,-.009,.067),Vector3(.013,.016,.033),INK)
	_end(self)
	add_child(_head)
	_head.position=Vector3(0,.69,.074)
	_head.add_child(_eyes)
	_oval(Vector3.ZERO,Vector3(.297,.262,.257),SNOW,0.,18)
	for s:float in [-1.,1.]:
		var disc:=Vector3(s*.109,-.016,.18)
		_oval(disc,Vector3(.156,.169,.065),SHADE,-s*.14)
		_oval(disc+Vector3(0,.01,.026),Vector3(.145,.152,.056),SNOW)
		for i in 4:
			_oval(Vector3(s*(.06+.035*i),.232-.017*i,.073),Vector3(.012,.012,.049),SLATE)
		_oval(Vector3(.116*s,.074,.259),Vector3(.111,.022,.024),SHADE,s*.29)
	_oval(Vector3(0,-.083,.254),Vector3(.038,.072,.046),INK)
	_feather(Vector3(0,-.081,.292),Vector3(0,-.174,.288),Vector3(.031,0,0),INK)
	_end(_head)
	for s:float in [-1.,1.]:
		var p:=Vector3(.11*s,-.008,.251)
		_oval(p,Vector3(.076,.078,.032),INK)
		_oval(p+Vector3(0,0,.019),Vector3(.064,.065,.022),SUN)
		_oval(p+Vector3(0,0,.034),Vector3(.041,.048,.017),INK)
		_oval(p+Vector3(-.015,.022,.049),Vector3.ONE*.014,Color.WHITE)
	_end(_eyes)
	for s:float in [-1.,1.]:
		var shoulder:=Node3D.new()
		shoulder.position=Vector3(s*.17,.52,-.004)
		add_child(shoulder)
		_shoulders.append(shoulder)
		var wrist:=Node3D.new()
		wrist.position=Vector3(s*.374,.026,.034)
		shoulder.add_child(wrist)
		_wrists.append(wrist)
		_oval(Vector3(s*.2,.008,0),Vector3(.258,.092,.15),SHADE)
		for i in 8:
			_feather(Vector3(s*.047*i,.026,.1),Vector3(s*(.078+.052*i),-.043,-.426+.0016*i*i),Vector3(.068*s,0,0),SNOW,i%2==0)
		_end(shoulder)
		for i in 10:
			var t:=i/9.
			var tip:=Vector3(s*(.666-.456*t*t),-.035-.042*t,.12-.535*t)
			_feather(Vector3(0,.017,.018-.14*t),tip,Vector3(.057*s*t,0,.083*(1.-.5*t)),SNOW.lerp(SHADE,t),true)
		_oval(Vector3(.104*s,.012,.04),Vector3(.157,.057,.099),SNOW)
		_end(wrist)
	_pose()

func flutter(seconds:=1.32) -> void:
	if _animation:_animation.kill()
	_animation=create_tween().set_trans(Tween.TRANS_SINE)
	_animation.tween_property(self,"spread",1.,.23)
	_animation.tween_interval(seconds)
	_animation.tween_property(self,"spread",0.,.42)

func _pose() -> void:
	for i in 2:
		var side:float=2.*i-1.
		_shoulders[i].rotation.z=side*lerpf(-1.23,.16+sin(_time*11.)*.44,spread)
		_shoulders[i].rotation.x=lerpf(.15,-.75,spread)
		_wrists[i].rotation.y=side*lerpf(1.22,.14,spread)
		_wrists[i].rotation.z=side*lerpf(.19,.24*sin(_time*13.-1.24),spread)
	_head.rotation.y=.46*sin(_time*1.6)+.072*sin(_time*4.1)
	_head.rotation.z=.132*sin(_time*2.19)
	_head.position.y=.696+.011*sin(_time*3.4)
	_eyes.scale.y=maxf(.065,1.-pow(maxf(0.,cos(_time*1.81)),180.))

func _process(delta:float) -> void:
	_time+=delta
	_pose()
