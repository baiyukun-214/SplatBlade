extends "res://scripts/RiftGeometry.gd"

# Reuse the combat elevation map and picking coordinates, never the mine scenery.
const Grid := preload("res://scripts/RedIronMineBuilder.gd")

var bells: Array[Node3D] = []
var _rims: Array[StandardMaterial3D] = []
var _swing := Vector3.ZERO
var _falls := ShaderMaterial.new()
var _copper := ShaderMaterial.new()
var _aether := _glow("60deef",.91)
var _dial_stone := _surface("stone_wall","495975",.38)
var _warm := 0.
var _fury := false
var lit := 0
var _last_round := -1
var _sun: Node3D
var _wings: Array[Node3D] = []
var _roof := _surface("stone_wall","25506a",.49)

# Cast all sixty deck stones from a single chamfered mesh. The walk plane is y = 0.
func _flagstone() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for level: Vector3 in [Vector3(.668,0,.063),Vector3(.714,-.042,.09),Vector3(.714,-.197,.09),Vector3(.679,-.234,.067)]:
		var r := level.x
		var t := r-level.z
		var ring := PackedVector3Array()
		for v: Vector2 in [Vector2(-t,-r),Vector2(t,-r),Vector2(r,-t),Vector2(r,t),Vector2(t,r),Vector2(-t,r),Vector2(-r,t),Vector2(-r,-t)]:
			ring.append(Vector3(v.x,level.y,v.y))
		rings.append(ring)
	for i in 8:
		var j := (i+1)%8
		for point: Vector3 in [Vector3.ZERO,rings[0][i],rings[0][j]]:
			st.add_vertex(point)
		for tier in 3:
			var a := rings[tier]
			var b := rings[tier+1]
			for point: Vector3 in [a[i],b[i],b[j],a[i],b[j],a[j]]:
				st.add_vertex(point)
	st.generate_normals()
	st.index()
	st.set_material(paving)
	return st.commit()

func _ready() -> void:
	_heavens()
	cloud_layer.set_shader_parameter("sanctuary",1.)
	_falls.shader=preload("res://shaders/rift_cascade.gdshader")
	_copper.shader=preload("res://shaders/rift_copper.gdshader")
	_copper.set_shader_parameter("grain",preload("res://assets/textures/stone_wall_albedo.png"))
	gold.metallic=.49
	gold.roughness=.32
	bronze.metallic=.31
	bronze.roughness=.48
	paving.shader=preload("res://shaders/astral_paving.gdshader")
	for mat: ShaderMaterial in [paving,cloud_layer,_falls]: mat.set_shader_parameter("ember",0.)
	paving.set_shader_parameter("grit",preload("res://assets/textures/rift_breccia.png"))
	var tile := _flagstone()
	for x in Grid.GRID_W:
		for z in Grid.GRID_H:
			var cell := Vector2i(x,z)
			var p := Grid.grid_to_world(cell)
			var size := Grid.CELL_SIZE
			_add(tile,Transform3D(Basis.IDENTITY,p))
			_block(p-Vector3.UP*.30,Vector3(size-.027,.12,size-.027),bronze)
			var h := p.y+_rng.randf_range(2.8,4.95)
			_block(p-Vector3.UP*(h*.5+.349),Vector3(size-.084,h,size-.084),slate)
			if z==Grid.GRID_H-1:
				_rock(p-Vector3.UP*(h-.27),Vector3(.997,-1.77,.895))
			for dir: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var q := cell+dir
				if Rect2i(0,0,Grid.GRID_W,Grid.GRID_H).has_point(q) and Grid.get_cell_elevation(q)>=Grid.get_cell_elevation(cell):
					continue
				var v := Vector3(dir.x,0,dir.y)
				var t := v.cross(Vector3.UP)
				var lip := p+v*size*.484-Vector3.UP*.122
				_beam(lip-t*.59,lip+t*.59,.046,bronze)
				var center := lip + v*.014 - Vector3.UP*.46
				# Recessed turquoise glass and a copper keystone beneath the overhang.
				_beam(center-t*.53,center+t*.53,.06,dark)
				_beam(center-t*.43,center+t*.43,.026,verdigris)
				for sign_x: float in [-1.,1.]:
					var spur := center + t * .20 * sign_x
					_beam(spur,center-Vector3.UP*.18,.047,bronze)
					_beam(spur,center+Vector3.UP*.18,.047,bronze)
					var clamp_point := center+t*.545*sign_x
					_beam(clamp_point+Vector3.UP*.17,clamp_point-Vector3.UP*.22,.093,dark)
					_beam(clamp_point+Vector3.UP*.14,clamp_point-Vector3.UP*.11,.057,bronze)
				_block(center,Vector3(.093,.106,.093),opal)
	for side: float in [-1.,1.]:
		for z: float in [-6.,-.8,4.2]:
			var base := Vector3(side*9.63,-1.5,z)
			_island(base,1.6)
			_veins(base,opal if side>0 else amber,.87)
		_swag(Vector3(side*7.,-.9,4.),Vector3(side*9.,-1.41,4.2),.58,bronze,.07)
	_flush(self)
	_facade()
	_meridian(Vector3(0,.65,-8.63),5.01)
	_orrery()
	_towers()
	for side: float in [-1.,1.]:
		for j in 3:
			_pillar(Vector3(side*(5.5+j*1.62),-3.,-6.42),.59,6.9-j*.75,j==1)
	for side:float in [-1.,1.]:
		var anchor:=Vector3(side*7.13,2.81,-6.36)
		var jewel:=amber if side<0. else opal
		_arc(anchor,1.14,.082,gold)
		_arc(anchor,1.32,.042,jewel,.48,PI-.96)
		_disc(anchor,.32,1.92,jewel,5,.08)
		_swag(anchor,Vector3(side*3.,4.13,-8.7),1.87,bronze,.047,6)
		_pennant(anchor+Vector3(0,-.35,.43),.83,2.71,"802d39" if side<0. else "19707f")
		_bulb(Vector3(side*7.,2.73,-4.81),Color("ff9358") if side<0 else Color("57e7ff"),1.97,6.)
	_flush(_back)

# Five vaulted bays alternate between descending streams and playable chimes.
func _facade() -> void:
	for i in 5:
		var p := Vector3((i-2)*2.9,.92 if i==2 else 0.,4.4)
		_block(p+Vector3(0,-1.98,0),Vector3(2.84,3.24,.22),dark)
		_block(p+Vector3(0,-.35,.12),Vector3(2.88,.23,.51),_dial_stone)
		_block(p+Vector3(0,-.29,.42),Vector3(2.88,.064,.12),bronze)
		var center := p+Vector3(0,-1.86,.26)
		for j in 14:
			var a := (j+.5)*PI/14.
			var wedge := center+Vector3(cos(a),sin(a),0)*1.206
			_add(_dial_stone if j%2 else slate,Transform3D(Basis(Vector3.BACK,a).scaled_local(Vector3(.38,.265,.42)),wedge))
		_arc(center+Vector3.BACK*.238,1.073,.055,gold,0.,PI,false,24)
		for side: float in [-1.,1.]:
			var base := center+Vector3(side*1.245,-.81,.1)
			_disc(base,.18,1.71,marble,8)
			for dy: float in [-.78,.74]:
				_disc(base+Vector3.UP*dy,.224,.19,bronze,8)
			_beam(base+Vector3.UP*.92,base+Vector3(-side*.97,-1.66,0),.105,bronze)
		if i%2:
			_block(p+Vector3(0,-.67,.54),Vector3(1.77,.32,.78),_dial_stone)
			_block(p+Vector3(0,-.57,.94),Vector3(1.65,.068,.068),opal)
			_cascade(p+Vector3(0,-.58,.96),1.64,8.4)
	_flush(self)
	for i in 3:
		var anchor := Vector3((i-1)*5.8,.28 if i==1 else -.64,5.04)
		_make_bell(anchor,i)

func _cascade(p: Vector3, w: float, height: float, parent: Node3D = self) -> void:
	var flow := QuadMesh.new()
	flow.size=Vector2(w,height)
	flow.subdivide_depth=18
	flow.subdivide_width=8
	flow.material=_falls
	var node:=MeshInstance3D.new()
	node.mesh=flow
	node.name="Starfall"
	node.position=p-Vector3.UP*height*.5
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

func _make_bell(p: Vector3, index: int) -> void:
	var pivot:=Node3D.new()
	pivot.name="Bell%d"%(index+1)
	add_child(pivot)
	bells.append(pivot)
	pivot.position=p
	pivot.scale=Vector3.ONE*(.99 if index==1 else .82)
	var rim:=_glow("487281",.17)
	_rims.append(rim)
	_disc(Vector3(0,-.22,0),.09,.52,bronze,8)
	_disc(Vector3(0,-.42,0),.225,.24,gold,12,.56)
	_disc(Vector3(0,-.68,0),.49,.35,_copper,24,.34)
	_disc(Vector3(0,-1.21,0),.565,.73,_copper,24,.86)
	_disc(Vector3(0,-1.68,0),.765,.24,_copper,24,.73)
	_disc(Vector3(0,-1.82,0),.77,.095,rim,24)
	_disc(Vector3(0,-1.97,0),.135,.31,bronze,10)
	_disc(Vector3(0,-2.17,0),.19,.21,rim,8,.71)
	for y: float in [-.82,-.94,-1.49,-1.57]:
		_disc(Vector3(0,y,0),.53 if y> -1. else .595,.044,gold,24)
	for i in 8:
		var radial := Vector3(sin(i*PI/4.),0,cos(i*PI/4.))
		var d:=radial.cross(Vector3.UP)
		var q:=radial*.558-Vector3.UP*1.24
		for sign_x:float in [-1.,1.]:
			var tip:=q+d*.14*sign_x
			_beam(tip,q+Vector3.UP*.268-radial*.046,.033,gold)
			_beam(tip,q-Vector3.UP*.268,.033,gold)
		_disc(q,.071,.23,rim,5,.04)
	_flush(pivot)

func _orrery() -> void:
	_sun=Node3D.new()
	_sun.name="Astrolabe"
	_sun.position=_dial.position+Vector3.BACK*.34
	_back.add_child(_sun)
	_arc(Vector3.ZERO,1.68,.108,bronze)
	_arc(Vector3.ZERO,1.49,.04,_aether)
	_arc(Vector3.ZERO,1.08,.071,gold)
	for i in 12:
		var d:=Vector3(cos(i*PI/6.),sin(i*PI/6.),0)
		var n:=Vector3(-d.y,d.x,0)
		var length:=2.85 if i%3==0 else 1.94
		for side:float in [-1.,1.]:
			_beam(d*.47,d*1.08+n*side*.19,.082,bronze)
			_beam(d*length,d*1.08+n*side*.19,.068,gold)
		_beam(d*1.67,d*(length-.15),.049,_aether)
	var globe:=SphereMesh.new()
	globe.material=_aether
	_add(globe,Transform3D(Basis.from_scale(Vector3.ONE*.91),Vector3.ZERO))
	_flush(_sun)
	_bulb(_sun.position+Vector3.BACK*1.2,Color("64edff"),2.6,6.)

func _towers() -> void:
	# Only the far side of each arc is built. No geometry crosses the grid.
	for side: float in [-1.,1.]:
		var prev:=Vector3.ZERO
		var wing:=Node3D.new()
		wing.name="EastTowers" if side>0. else "WestTowers"
		_wings.append(wing)
		add_child(wing)
		for j in 4:
			var p:=Vector3(side*(12.44+j*3.34),-4.53-j*.56,-4.88-j*2.78)
			if j==2: p.y+=1.71
			_island(p,2.16)
			_disc(p+Vector3.UP*.86,1.9,1.87,dark,12,.86)
			_disc(p+Vector3.UP*1.79,1.72,.21,bronze,12)
			_disc(p+Vector3.UP*1.98,1.78,.29,slate,12)
			if j!=1:
				var h:=2.93+j*.53
				for a in 6:
					var ring:=Vector3(cos(a*PI/3.),0,sin(a*PI/3.))
					_disc(p+ring*1.08+Vector3.UP*(2.+h*.5),.167,h,marble,8,.81)
				_disc(p+Vector3.UP*(h+2.),1.52,.22,bronze,12)
				var cap:=p+Vector3.UP*(h+2.11)
				_disc(cap+Vector3.UP*.35,1.71,.73,_roof,12,.46)
				_disc(cap+Vector3.UP*.76,.89,.12,bronze,12)
				_disc(cap+Vector3.UP*1.31,.88,1.01,_roof,12,.34)
				_disc(cap+Vector3.UP*1.84,.38,.16,gold,8,.85)
				_disc(cap+Vector3.UP*2.31,.25,.89,bronze,8,.039)
				_disc(cap+Vector3.UP*2.83,.103,.21,_aether,8,.16)
				for k in 12:
					var ray:=Vector3(cos(k*PI/6.),0,sin(k*PI/6.))
					var edge:=cap+ray*1.78
					_beam(edge,cap+Vector3.UP*.74+ray*.81,.064,bronze)
					_beam(cap+Vector3.UP*.79+ray*.89,cap+Vector3.UP*1.87+ray*.29,.052,bronze)
					if k%2==0:
						_beam(edge,edge+Vector3.UP*.32+ray*.13,.078,gold)
						_disc(edge-Vector3.UP*.22,.061,.19,amber,6)
				_disc(p+Vector3.UP*(2.+h*.48),.28,1.7,_aether,6,.03)
			if j>0:
				for edge:float in [-.55,.55]:
					var offset:=Vector3(.55*side,0,.83)*edge
					var a:=prev+Vector3.UP*2.+offset
					var b:=p+Vector3.UP*2.+offset
					_swag(a+Vector3.UP*.55,b+Vector3.UP*.55,.41,bronze,.055,5)
					for k in 10:
						if j==2 and k in [4,5]:continue
						_beam(a.lerp(b,k*.1),a.lerp(b,(k+1)*.1-.004),.51,slate)
			prev=p
			if j==0:
				_cascade(p+Vector3(0,2.06,1.75),.92,7.6,wing)
				_pennant(p+Vector3(side*.92,1.84,1.58),.89,3.42,"265076" if side>0. else "7d3934")
		_flush(wing)

func set_resonance(round_number:int, knocks:int, fury:bool) -> void:
	_fury=fury
	if _last_round!=round_number:
		lit=0
		_last_round=round_number
	for i in 3:
		var on:=i<knocks
		if on and (i>=lit or (knocks==3 and lit<3)): _swing[i]=1.
		var color:=Color("ffb54b") if on else Color("477483")
		_rims[i].albedo_color=color
		_rims[i].emission=color
		_rims[i].emission_energy_multiplier=3.2 if on else .17
	lit=knocks

func _process(delta:float) -> void:
	super._process(delta)
	var cam:=get_viewport().get_camera_3d()
	if cam:
		for i in _wings.size():
			# Towers on the near side of an orbit must never hide a playable ledge.
			var dir:=cam.global_basis.z
			_wings[i].visible=dir.dot(Vector3(-1. if i==0 else 1.,0,-.42))<.16
	_sun.rotate_z(delta*(-.32 if _fury else -.096))
	for i in bells.size():
		if _swing[i]<=0.:continue
		_swing[i]=maxf(0.,_swing[i]-delta*.47)
		bells[i].rotation.z=.39*_swing[i]*_swing[i]*sin((1.-_swing[i])*21.)
	var target:=1. if _fury else 0.
	if _warm==target:return
	_warm=move_toward(_warm,target,delta*1.41)
	cloud_layer.set_shader_parameter("ember",_warm)
	_falls.set_shader_parameter("ember",_warm)
	paving.set_shader_parameter("ember",_warm)
	_aether.emission=Color("59e5ff").lerp(Color("ff6543"),_warm)
	_aether.albedo_color=_aether.emission
