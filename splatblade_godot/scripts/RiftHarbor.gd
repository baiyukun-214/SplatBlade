extends "res://scripts/LandscapeDetail.gd"

## A crossing is staged in the bay outside one machine. No invisible fleet on
## the other shore. All geometry is local, including the two mooring positions.
var ships: Array[Node3D]=[]
var lamps: Array[Node3D]=[]
var watch := Node3D.new()
var west := false
var landed := false
var _side := 1.
var _travel := 0.
var _phase := 0
var _clock := 0.
var _light: Material

func build(flare: bool) -> void:
	name="CloudFerry"
	west=flare
	_side=-1. if west else 1.
	_light=amber if west else opal
	_rng.seed=246
	var cliff := _surface("stone_wall","38435f",.22)
	var slate := _surface("stone_wall","687385",.21)
	for i in 5: _rock_meshes.append(shale_mesh(_rng,cliff if i%2 else slate))
	var glow:=Gradient.new()
	glow.offsets=PackedFloat32Array([0.,.19,.45,1.])
	glow.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.57),Color(1,1,1,.205),Color(1,1,1,0)])
	var falloff:=GradientTexture2D.new()
	falloff.gradient=glow
	falloff.fill=GradientTexture2D.FILL_RADIAL
	falloff.fill_from=Vector2(.5,.5)
	falloff.fill_to=Vector2(.5,1.)
	var last := Vector3.ZERO
	# The far watch goes dark as the civilian beacons take over.
	for i in 7:
		var p:=Vector3(_side*(3.3+i*1.56),.19+absf(i-2.7)*.29,-4.8-i*.57)
		if i==6:p.y+=.7
		for j in 5:
			var angle := j*TAU/5.
			_rock(p+Vector3(.47*cos(angle),-.55,.47*sin(angle)),Vector3(.45,-_rng.randf_range(2.,4.9),.46))
		_disc(p-Vector3.UP*.34,.75,.43,slate,7,1.14)
		_disc(p-Vector3.UP*.12,.88,.095,bronze,7)
		_disc(p+Vector3.UP*.22,.39,.64,cliff,7,.73)
		_disc(p+Vector3.UP*.56,.51,.16,metal,8,.87)
		if i>0:_swag(last,p,.44,bronze,.037)
		last=p
	_flush(self)
	for i in 7:
		var post:=watch if i==6 else Node3D.new()
		add_child(post)
		if i!=6: lamps.append(post)
		post.position=Vector3(_side*(3.3+i*1.56),1.21+absf(i-2.7)*.29,-4.8-i*.57)
		if i==6:post.position.y+=.85
		_lantern(Vector3.ZERO,2.1 if i==6 else 1.53,_light)
		_arc(Vector3.ZERO,.73 if i==6 else .52,.026,_light,PI*.09,PI*.82,false,16)
		_flush(post)
		var halo:=Sprite3D.new()
		halo.texture=falloff
		halo.modulate=Color("ffa53a") if west else Color("38eaf5")
		halo.pixel_size=.049 if i!=6 else .075
		halo.position.z=.27
		halo.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		halo.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		post.add_child(halo)
	for i in (2 if west else 1):
		var ship:=Node3D.new()
		ships.append(ship)
		add_child(ship)
		_build_ship(ship,i)
		ship.scale=Vector3.ONE*(.76 if i>0 else (1. if west else 1.12))
	_pose()

# A broad keel, three courses of clinker planking and a fan of silk
# pulled out by the wind. Every seam shares vertices with its batten.
func _build_ship(root: Node3D, index: int) -> void:
	var lacquer:=_surface("wood_plank","583446" if west else "285068",.67)
	for side: float in [-1.,1.]:
		var prev:=Vector3.ZERO
		for i in 13:
			var t:=i/6.-1.
			var bow:=t*t
			var p:=Vector3(t*2.,bow*bow*.51,.54*side*(1.-bow))
			if i>0:
				_beam(prev,p,.092,gold)
				for j in 3:
					var shift:=Vector3(0,-.114-j*.147,0)
					var curve:=Vector3(1.-j*.075,1.,1.-j*.22)
					_beam(prev*curve+shift,p*curve+shift,.165,lacquer if j!=1 else timber)
				_beam(prev*Vector3(.80,1.,.45)+Vector3.DOWN*.5,p*Vector3(.80,1.,.45)+Vector3.DOWN*.5,.081,bronze)
			if i%2==0:
				_beam(p,p*Vector3(.80,1.,.45)+Vector3.DOWN*.5,.055,bronze)
				_disc(p+Vector3.UP*.062,.044,.11,amber,5)
			prev=p
		_beam(Vector3(side*1.83,.26,0),Vector3(side*2.3,.85,0),.112,bronze)
		_swag(Vector3(side*1.95,.5,0),Vector3(-.32,2.85,0),.29,metal,.023)
		_lantern(Vector3(side*2.12,.42,0),.88,_light)
	_block(Vector3(0,-.18,0),Vector3(2.59,.21,.69),timber)
	_block(Vector3(-.57,-.47,0),Vector3(1.74,.19,.41),metal)
	_beam(Vector3(-.32,0,0),Vector3(-.32,3.11,0),.105,timber)
	_disc(Vector3(-.32,3.12,0),.092,.23,_light,6,.08)
	_lantern(Vector3(-1.18,.37,.04),1.18,amber)
	_swag(Vector3(-1.86,.41,.04),Vector3(-.32,1.3,0),.31,bronze,.029,5)
	var silk:=ShaderMaterial.new()
	silk.shader=preload("res://shaders/ferry_silk.gdshader")
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dye:=Color("d14722") if west else Color("1592aa")
	var edge:=Color("ffcf7a") if west else Color("b4fff0")
	if index>0:dye=Color("ac3956")
	silk.set_shader_parameter("dye",dye)
	silk.set_shader_parameter("trim",edge)
	silk.set_shader_parameter("offset",float(index)*2.6)
	for j in 7:
		for k in 6:
			_beam(_sail(k/6.,j/6.),_sail((k+1)/6.,j/6.),.026,bronze)
		if j==6:break
		for k in 12:
			for uv: Vector2 in [Vector2.ZERO,Vector2.DOWN,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.RIGHT]:
				var x:float=(k+uv.x)/12.
				var y:float=(j+uv.y)/6.
				surface.set_uv(Vector2(x,y))
				surface.add_vertex(_sail(x,y))
	surface.generate_normals()
	surface.set_material(silk)
	_add(surface.commit(),Transform3D.IDENTITY)
	_flush(root)
	for child in root.get_children():
		child.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _sail(u: float,v: float) -> Vector3:
	return Vector3(-.76+.32*v+u*(1.77+sin(PI*v)*.53-.76*v),.52+v*2.4-u*(.19+v*.32),.09+sin(u*PI)*(.27+.09*sin(v*6.*PI)))

func cue(id: String,_speaker: String) -> void:
	if id=="harbor_sail":_phase=1
	elif id=="harbor_land":_phase=2

func dock() -> void:
	_phase=2
	_travel=1.
	_pose()

func _process(delta: float) -> void:
	_clock+=delta
	if not landed:
		var limit:=1. if _phase==2 else (.66 if _phase==1 else 0.)
		_travel=move_toward(_travel,limit,delta*(.91 if _phase==2 else .54))
	_pose()

func _pose() -> void:
	landed=_travel>=1.
	watch.visible=west and _travel<.48
	for i in lamps.size():
		var threshold:=.5+.081*i if west else .16+.31*floorf(i*.5)
		lamps[i].visible=_travel>=threshold
		if lamps[i].visible:lamps[i].scale=Vector3.ONE*(1.+.33*maxf(0.,1.-(_travel-threshold)*9.))
	for i in ships.size():
		var t:=smoothstep(0.,1.,_travel)
		var a:=Vector3(_side*(9.25+i*3.44),-.19+i*.39,-1.35-i*2.42)
		var b:=Vector3(_side*(5.14+i*3.51),-.31+i*.31,.08-i*1.89)
		var ship:=ships[i]
		ship.position=a.lerp(b,t)+Vector3(0,.105*sin(1.75*_clock+i)+.34*sin(t*PI),sin(t*PI)*.71)
		ship.rotation=Vector3(.035*cos(_clock+i),(.18-.37*sin(PI*t))+(PI if not west else 0.),.04*sin(1.75*_clock+i))
