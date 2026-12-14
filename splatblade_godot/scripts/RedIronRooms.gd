extends "res://scripts/LandscapeDetail.gd"

func dress(room_id: String) -> void:
	var tones := {"tavern":"963428","smithy":"723623","workshop":"22716b","guild_hall":"21446d","miner_hall":"a56032"}
	var tint := str(tones.get(room_id,"873525"))
	_rng.seed = room_id.hash()
	var rug := ShaderMaterial.new()
	rug.shader = preload("res://shaders/guild_runner.gdshader")
	rug.set_shader_parameter("wool",Color(tint))
	var stone := room_id in ["guild_hall","smithy"]
	if not stone:
		# Stagger the boards and darken their ends below the carpet.
		var boards := [_surface("wood_plank","976c52",.46),_surface("wood_plank","87634e",.46),_surface("wood_plank","a47c5e",.46)]
		for z in 22:
			for x in 6:
				var p := Vector3(-7.35+x*2.84+(z%2)*1.42,.003,-4.41+z*.42)
				_block(p,Vector3(2.824,.009,.412),boards[_rng.randi_range(0,2)])
				_block(p+Vector3(1.31,.005,0),Vector3(.037,.004,.037),metal)
	if room_id != "smithy":
		var runner := PlaneMesh.new()
		runner.size = Vector2(2.55,5.3)
		runner.material = rug
		_add(runner,Transform3D(Basis.IDENTITY,Vector3(0,.013,1.06)))
		for i in 68:
			_block(Vector3(-1.26+i*.0375,.012,3.72),Vector3(.024,.011,_rng.randf_range(.09,.17)),gold)
	# The downstage cutaway has a recessed threshold and a dark row of joists.
	_block(Vector3(0,-.29,4.71),Vector3(15.,.57,.33),_nocturne)
	_block(Vector3(0,-.074,4.89),Vector3(15.,.068,.092),bronze)
	for side: float in [-1.,1.]:
		_block(Vector3(4.32*side,.16,4.48),Vector3(5.65,.32,.39),timber)
		_block(Vector3(4.32*side,.34,4.48),Vector3(5.74,.077,.47),_nocturne)
		for i in 6:
			var x:=side*(1.56+i*1.08)
			_block(Vector3(x,.09,4.49),Vector3(.18,.712,.56),metal)
			_block(Vector3(x,.44,4.49),Vector3(.25,.05,.59),bronze)
			_block(Vector3(x,.474,4.49),Vector3(.158,.023,.46),metal)
			_disc(Vector3(x,.501,4.59),.035,.037,gold,6)
		_lantern(Vector3(side*1.56,.708,4.49),1.1,amber)
	for j in 4:
		_block(Vector3(0,-.09-j*.14,4.74+j*.382),Vector3(2.94,.165,.45),timber)
	var azure := _glow("285469",.39)
	var panes := _glow("58909f",.31)
	for side: float in [-1.,1.]:
		var p := Vector3(side*2.44,1.93,-3.96)
		_block(p,Vector3(1.56,1.84,.13),metal)
		for j in 5:
			for i in 3:
				var at := p+Vector3((i-1)*.446,(j-2)*.315,.085)
				_block(at,Vector3(.397,.278,.05),azure if j<3 else panes)
		_arc(p+Vector3.BACK*.135,.656,.033,bronze)
		_block(p+Vector3.BACK*.15,Vector3(.059,1.74,.06),timber)
		_block(p+Vector3.BACK*.15,Vector3(1.51,.053,.06),timber)
		_block(p+Vector3(0,-.95,.13),Vector3(1.88,.14,.43),timber)
		_pennant(p+Vector3(side*1.28,1.11,.12),.78,1.59,tint)
		_bulb(p+Vector3.BACK*.51,Color("78baff"),.64,4.6)
		for j in 3:
			var pillar := Vector3(side*6.62,1.66,j*3.34-3.48)
			_block(pillar,Vector3(.29,3.32,.32),timber)
			for y: float in [-1.29,1.2,1.49]:
				_block(pillar+Vector3.UP*y,Vector3(.335,.11,.36),bronze)
		var hook := Vector3(4.9*side,2.63,-1.28)
		_beam(hook,hook+Vector3.UP*.98,.042,metal)
		_lantern(hook,1.47,amber)
		_bulb(hook,Color("ffb054"),1.49,3.92)
	if room_id=="tavern":
		_swag(Vector3(-6.46,3.18,-3.22),Vector3(-1.44,3.18,-3.22),.52,metal,.028,10)
		for i in 3:
			var p := Vector3(6.21,.38,-2.61+i*.75)
			_disc(p,.37,.76,timber,12)
			for y: float in [-.26,.25]:
				_disc(p+Vector3.UP*y,.38,.048,metal,12)
	elif room_id in ["workshop","smithy"]:
		for i in 4:
			var p := Vector3(-5.78+(i%2)*1.07,1.67+(i/2)*1.09,-3.72)
			_arc(p,.49,.104,bronze)
			for n in 12:
				var axis := Vector3(cos(n*PI/6.),sin(n*PI/6.),0)
				_beam(p+axis*.45,p+axis*.58,.109,metal)
				if n%2==0:_beam(p,p+axis*.47,.095,bronze)
	else:
		for side: float in [-1.,1.]:
			_pennant(Vector3(side*5.26,3.11,-3.69),1.27,2.41,tint)
	_flush(self)
	match room_id:
		"miner_hall": _miner()
		"guild_hall": _library()
		"workshop": _boiler()
		"smithy": _foundry()
		"tavern": _inn()
	_flush(self)
	set_process(_wheel!=null or _pendulum!=null)

var _verdigris := _surface("stone_wall","306062",.63)
var _red := _surface("wood_plank","954338",.7)
var _vellum := _surface("wood_plank","efd598",.48)
var _nocturne := _surface("wood_plank","2c3744",.66)
var _ice := _glow("5797bf",.48)
var _copper := _surface("", "b66c41")
var _wheel: Node3D
var _pendulum: Node3D
var _elapsed := 0.

func _process(delta: float) -> void:
	_elapsed+=delta
	if _wheel: _wheel.rotation.z+=delta*.35
	if _pendulum: _pendulum.rotation.z=sin(_elapsed*2.25)*.065-.09

static func hang_lamp(host: Node3D, p: Vector3) -> void:
	var lamp := preload("res://scripts/LandscapeDetail.gd").new()
	lamp.name="TomsLamp"
	host.add_child(lamp)
	lamp.position=p
	lamp._beam(Vector3(0,1.,-.85),Vector3(0,1.,.08),.088,lamp.bronze)
	lamp._beam(Vector3(0,.82,0),Vector3(0,1.04,0),.055,lamp.metal)
	lamp._flush(lamp)
	var pivot := Node3D.new()
	pivot.name="Hook"
	lamp.add_child(pivot)
	pivot.position.y=.82
	lamp._beam(Vector3.ZERO,Vector3.DOWN*.26,.028,lamp.gold)
	lamp._lantern(Vector3.DOWN*.82,1.6,lamp._glow("ffae47",2.1))
	lamp._flush(pivot)
	lamp._bulb(Vector3.ZERO,Color("ff9746"),2.65,3.35)

func reveal_lamp() -> void:
	if GameState.flags.get("tenth_lamp","")!="hall" or has_node("TomsLamp"): return
	hang_lamp(self,Vector3(3.27,1.94,1.25))
	_pendulum=get_node("TomsLamp/Hook")
	set_process(true)

func _miner() -> void:
	# Nine places, each with its own hook. The tenth lamp hangs by the dining table.
	var wall:=Vector3(0,1.84,-3.72)
	_block(wall,Vector3(3.55,2.48,.22),_nocturne)
	for side: float in [-1.,1.]:
		_block(wall+Vector3(1.74*side,0,.1),Vector3(.13,2.57,.17),timber)
		_block(wall+Vector3(0,1.21*side,.1),Vector3(3.7,.16,.19),bronze)
	for j in 3:
		_block(wall+Vector3(0,.96-j*.76,.22),Vector3(3.38,.046,.06),bronze)
		for i in 3:
			var p:=wall+Vector3((i-1)*1.05,.72-j*.76,.27)
			_arc(p,.077,.025,gold,0.,TAU,false,12)
			_block(p+Vector3.DOWN*.245,Vector3(.42,.42,.068),_red)
			if GameState.flags.get("mine_cleared",false):
				_lantern(p+Vector3(0,-.23,.16),.93,amber)
			else:
				_block(p+Vector3(0,-.235,.055),Vector3(.28,.27,.04),_vellum)
				for n in 3:
					_block(p+Vector3(0,-.16-.055*n,.08),Vector3(.177,.016,.01),metal)
	_bulb(Vector3(0,1.77,-2.72),Color("ffb175"),2.33,4.26)
	# Cluster of cut amethysts emerging from the actual sample chest.
	var ore := [_glow("793cae",.43),_glow("ae7eec",.72),_glow("564cae",.62)]
	var crystal:=Vector3(3.6,.61,-2.4)
	for i in 9:
		var a:=i*TAU/8.
		var axis:=Vector3(sin(a),0.,cos(a))
		var radius:=.165 if i==8 else _rng.randf_range(.08,.125)
		var h:=.91 if i==8 else _rng.randf_range(.33,.64)
		var stem:=crystal if i==8 else crystal+axis*.26
		var basis:=Basis(Vector3.UP.cross(axis),0. if i==8 else .47)
		for top in 2:
			var mesh:=CylinderMesh.new()
			mesh.radial_segments=5
			mesh.bottom_radius=radius
			mesh.top_radius=radius if top==0 else 0.
			mesh.height=h*(.69 if top==0 else .31)
			mesh.material=ore[i%3] if top==0 else ore[1]
			_add(mesh,Transform3D(basis,stem+basis.y*h*(.345 if top==0 else .845)))
	for y: float in [.1,.57]:
		_block(Vector3(3.6,y,-2.4),Vector3(.996,.062,.82),bronze)
	_bulb(crystal+Vector3.UP*.69,Color("aa65ff"),2.07,3.11)
	for i in 5:
		var p:=Vector3(-4.46+i*.5,.87,-1.47)
		_disc(p,.137,.133,_vellum,12,1.36)
		_disc(p+Vector3.UP*.068,.151,.008,_red,12)
		_beam(p,p+Vector3(.19,.18,-.03),.028,gold)
	_plume(Vector3(-3.24,1.,-1.45),.46,.97,Color(.88,.86,.74,.22))
	reveal_lamp()

func _library() -> void:
	var books := [_red,_verdigris,_vellum,bronze,_nocturne]
	for side: float in [-1.,1.]:
		for j in 5:
			var base:=Vector3(side*5.2,.2+.43*j,-3.35)
			_block(base,Vector3(1.94,.07,.37),timber)
			for i in 12:
				var h:=_rng.randf_range(.226,.34)
				var p:=base+Vector3((i-5.5)*.139,h*.5+.04,0)
				_block(p,Vector3(.124,h,.19),books[_rng.randi_range(0,4)])
				_block(p+Vector3(0,h*.28,.105),Vector3(.108,.023,.016),gold)
	var o:=Vector3(0,1.74,-3.64)
	_block(o,Vector3(3.08,3.13,.23),_nocturne)
	for r: float in [1.39,1.21,.82,.44]:
		_arc(o+Vector3.BACK*.147,r,.041,gold)
	for i in 48:
		var ang:=TAU*i/48.
		var d:=Vector3(cos(ang),sin(ang),0.)
		var p:=o+Vector3.BACK*.18
		_beam(p+d*1.24,p+d*1.37,.029,bronze)
		if i%3==0:
			var perp:=Vector3(-d.y,d.x,0.)
			for side: float in [-1.,1.]:
				_beam(p+side*perp*.175,p+d*(1.18 if i%6==0 else .78),.046,_ice)
	_bulb(o+Vector3.BACK*1.3,Color("6392ed"),2.67,6.4)
	var map:=Vector3(0,.915,-.4)
	_block(map,Vector3(2.78,.021,1.38),_verdigris)
	for i in 18:
		var p:=map+Vector3(_rng.randf_range(-1.17,1.17),.087,(-.49 if i%2==0 else .49))
		_disc(p,.124,.18,metal if i%3==0 else timber,5,.24)
	for side: float in [-1.,1.]:
		var p:=map+Vector3(side*.74,.026,0)
		_arc(p,.214,.027,amber,0.,TAU,true,20)
		for a: float in [-.095,.095]:
			_block(p+Vector3(a,.17,0),Vector3(.033,.34,.033),gold)
		_block(p+Vector3.UP*.35,Vector3(.36,.086,.14),_red)
		_beam(p+Vector3.UP*.038,map+Vector3.UP*.04,.045,gold)
	for i in 4:
		var p:=map+Vector3((i%2-.5)*2.97,.176,(floori(i/2.)-.5)*1.45)
		_lantern(p,.68,amber)
	_bulb(map+Vector3.UP*.88,Color("ffc681"),1.16,2.9)

func _boiler() -> void:
	var p:=Vector3(0,0,-3.2)
	for y: float in [.29,.48,1.69,1.92]:
		_disc(p+Vector3.UP*y,.8,.092,metal,24)
		for i in 14:
			_block(p+Vector3(cos(i*TAU/14.)*.8,y,sin(i*TAU/14.)*.8),Vector3.ONE*.076,bronze)
	_disc(p+Vector3.UP*2.13,.76,.38,_copper,16,.44)
	_disc(p+Vector3.UP*2.38,.35,.18,metal)
	_plume(p+Vector3.UP*2.44,.74,1.85,Color(.7,.87,1.,.34))
	for side: float in [-1.,1.]:
		for i in 3:
			var x:=side*(.98+i*.24)
			_disc(Vector3(x,1.27,-3.15),.102,2.54,_copper,12)
			for j in 4:
				_disc(Vector3(x,.38+j*.625,-3.15),.123,.095,metal,12)
			_beam(Vector3(0,2.56-i*.18,-3.15),Vector3(x,2.56-i*.18,-3.15),.16,bronze)
		for y: float in [.45,.77]:
			_beam(Vector3(0,y,-3.5),Vector3(side*6.4,y,-3.5),.15,_copper)
	var wheel:=Vector3(0,1.08,-2.33)
	_arc(wheel,.495,.065,metal)
	_arc(wheel,.44,.054,opal)
	_bulb(wheel+Vector3.BACK*.47,Color("61edd5"),2.3,4.6)
	_flush(self)
	_wheel=Node3D.new()
	_wheel.name="Flywheel"
	add_child(_wheel)
	_wheel.position=wheel+Vector3.BACK*.08
	for i in 8:
		_beam(Vector3.ZERO,Vector3(cos(i*PI/4.),sin(i*PI/4.),0)*.44,.074,_verdigris)
	_arc(Vector3.ZERO,.334,.077,bronze)
	_arc(Vector3.ZERO,.098,.066,amber,0.,TAU,false,16)
	_flush(_wheel)

func _inn() -> void:
	# Private rooms on a short landing above the stair.
	_block(Vector3(5.21,2.18,-3.57),Vector3(2.91,.13,1.),timber)
	for y: float in [2.33,3.01]:
		_block(Vector3(5.16,y,-3.09),Vector3(2.88,.078,.078),bronze)
	for i in 10:
		_block(Vector3(3.81+i*.31,2.62,-3.09),Vector3(.075,.8,.077),timber)
	var o:=Vector3(0,2.43,-.81)
	_arc(o,1.067,.084,bronze,0.,TAU,true)
	for i in 8:
		var p:=o+Vector3(sin(i*PI/4.),0,cos(i*PI/4.))*1.067
		_disc(p+Vector3.UP*.14,.064,.28,_vellum,8)
		_disc(p+Vector3.UP*.33,.054,.117,amber,6,.05)
		if i%2==0: _beam(o+Vector3.UP*1.1,p,.033,metal)
	_bulb(o+Vector3.UP*.32,Color("ff9d4a"),1.56,5.2)

func _foundry() -> void:
	var p:=Vector3(0,2.66,-3.13)
	_block(p,Vector3(2.22,.81,.59),metal)
	for i in 11:
		_block(p+Vector3((i-5)*.18,0,.311),Vector3(.088,.51,.026),_copper if i%2 else amber)
	for side: float in [-1.,1.]:
		_disc(Vector3(1.17*side,1.59,-3.39),.193,3.18,_copper)
		for j in 5:
			_disc(Vector3(1.17*side,.21+.62*j,-3.39),.224,.1,metal)
	_bulb(Vector3(0,1.54,-2.21),Color("ff632a"),2.35,4.)
