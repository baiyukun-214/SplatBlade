extends "res://scripts/LandscapeDetail.gd"
## Remains of the old ferry road. The western arches are broken above the
## ice. The last three signal lanterns still conduct light to the north tower.
const SITE := Vector3(2.43,0,-3.76)
const INITIAL := [1,2,3]
const POSTS := [Vector3(3.51,0,-7.96),Vector3(5.22,0,-11.75),Vector3(6.35,0,-15.61)]
var needles: Array[Node3D] = []
var lenses: Array[StandardMaterial3D] = []
var windows: Array[StandardMaterial3D] = []
var _spins: Array[Tween] = []
var _stone := _surface("stone_wall","606884",.38)
var _cap := _surface("","d2ecff")
var _rim := _glow("78bdd6",.46)
var _frost := _surface("","80b8ce")
var _slate := _surface("","192e48")
var _sea: ShaderMaterial
var _blade: Node3D
var _pulse: Tween

func install(sea: ShaderMaterial) -> void:
	name = "SunkenCauseway"
	_sea = sea
	_rng.seed = 3085
	_stone.emission_enabled=true
	_stone.emission=Color("273b54")
	_stone.emission_energy_multiplier=.61
	_archway()
	_station()
	for i in 3:
		_marker(POSTS[i],i)
	_flush(self)
	_sight()
	restore()

func _archway() -> void:
	# The sunken landings step down into the lake. Each vault has two
	# exposed archivolts, a snow course and a broken parapet.
	for side: float in [-1.,1.]:
		var anchor := Vector3(6.35+side*4.7,0,-23.12)
		var run := Vector3(side*.93,0,.37).normalized()
		for i in 6:
			var foot := anchor + run*i*4.14
			var h := 3.22 - i*.46 + .22*sin(i*2.51+side)
			var top := foot + Vector3.UP*h
			var ruined := (i==3 if side<0 else i==2)
			if ruined: top.y=.13
			_disc(foot+Vector3.UP*(top.y*.5-.32),.73,top.y+.76,_stone,8,.77)
			_disc(foot-Vector3.UP*.31,.94,.52,_frost,8,.85)
			_disc(top,.78,.32,metal,8)
			_disc(top+Vector3.UP*.22,.84,.19,_cap,8)
			if not ruined:
				_disc(foot+Vector3.UP*.027,.718,.168,metal,8)
				_disc(foot+Vector3.UP*.11,.727,.062,bronze,8)
				_disc(top-Vector3.UP*.37,.669,.072,_rim,8)
				for j in 6:
					var angle:=TAU*j/6.
					var base:=foot+Vector3(cos(angle),0,sin(angle))*.689
					_beam(base,base.lerp(top,.09)+Vector3.UP*maxf(.18,h-.58),.088,_frost)
				if i%2==0 and h>1.4:
					_lantern(top+Vector3(0,-.81,.8),1.1,amber)
			if i==0 or i==4:
				_disc(top+Vector3.UP*.81,.36,1.29,_stone,8,.74)
				_disc(top+Vector3.UP*1.54,.53,.41,_slate,8,.23)
				_disc(top+Vector3.UP*1.69,.33,.32,_cap,8,.03)
				_pennant(top+Vector3(0,1.22,.56),.43,1.23,"234376")
			if i==5: continue
			var broken := ruined or (i==2 if side<0 else i==1)
			for j in 16:
				if broken and j in range(4,12): continue
				var ends: Array[Vector3] = []
				for k in 2:
					var u := (j+k)/16.
					ends.append(foot + run*(2.07+2.07*cos(PI*u)) + Vector3.UP*(h-1.96+.235*(u*2.-1.)+1.57*sin(PI*u)))
				var p := ends[0]
				var q := ends[1]
				_beam(p,q,.49,_stone)
				_beam(p+Vector3.BACK*.235,q+Vector3.BACK*.235,.075,bronze)
				_beam(p+Vector3.UP*.253,q+Vector3.UP*.253,.082,_cap)
				if j%3==1: _disc(p-Vector3.UP*.42,.014,.79,_frost,5,5.3)
			if not broken:
				for offset:float in [-.16,.19]:
					var a := top+Vector3.UP*offset
					_beam(a,a+run*4.14-Vector3.UP*.46,.27,_stone if offset<0 else _cap)
			for j in 5:
				var origin := foot+Vector3(_rng.randf_range(-1.2,1.2),-.24,_rng.randf_range(.33,1.57))
				_disc(origin,_rng.randf_range(.1,.45),_rng.randf_range(.43,1.28),_frost,5,.12)

func _station() -> void:
	for side:float in [-1.,1.]:
		var leg := SITE+Vector3(side*1.19,0,0)
		_block(leg+Vector3.UP*.72,Vector3(.167,1.78,.23),timber)
		for h:float in [.33,1.35,1.61]:
			_block(leg+Vector3.UP*h,Vector3(.221,.082,.288),bronze)
		_beam(leg+Vector3.UP*.46,leg+Vector3(-side*.49,1.,0),.096,metal)
		_lantern(leg+Vector3.UP*1.88,.71,amber)
	_block(SITE+Vector3.UP*1.23,Vector3(2.39,.74,.205),_slate)
	for y:float in [.84,1.64]:
		_block(SITE+Vector3.UP*y,Vector3(2.56,.082,.24),bronze)
	_block(SITE+Vector3.UP*1.69,Vector3(2.61,.062,.25),_cap)
	_flush(self)
	for j in 3:
		var center := SITE+Vector3((j-1)*.776,1.24,.127)
		var glass := _glow("ffc668",.4)
		lenses.append(glass)
		_arc(center,.318,.032,gold)
		_arc(center,.263,.013,bronze)
		for tick in 12:
			var unit := Vector3(cos(tick*PI/6.),sin(tick*PI/6.),0)
			_beam(center+unit*.267,center+unit*(.19 if tick%3==0 else .232),.022,opal if tick==3 else gold)
		_block(center+Vector3.UP*.323,Vector3(.085,.097,.117),opal)
		_flush(self)
		var hand := Node3D.new()
		hand.position = center+Vector3.BACK*.047
		add_child(hand)
		needles.append(hand)
		_spins.append(null)
		_beam(Vector3.DOWN*.122,Vector3.UP*.249,.046,glass)
		for side:float in [-1.,1.]:
			_beam(Vector3.UP*.249,Vector3(side*.081,.117,0),.049,glass)
		_block(Vector3.BACK*.036,Vector3.ONE*.085,gold)
		_flush(hand)

func _marker(p:Vector3,i:int) -> void:
	var glass := _glow("ffc875",.0)
	windows.append(glass)
	var level := p + Vector3.UP*(.42+i*.155)
	# A submerged, octagonal base just under the water line.
	for j in 2:
		_arc(p-Vector3.UP*.49,.98+j*.08,.028,_rim,0,TAU,true,16)
	_disc(p,.63,1.,_stone,8,.7)
	_disc(level,.62,.16,bronze,8)
	_disc(level+Vector3.UP*.11,.65,.11,_cap,8)
	_disc(level+Vector3.UP*.54,.29,.73,glass,8,.88)
	_disc(level+Vector3.UP*.97,.542,.37,metal,8,.13)
	_disc(level+Vector3.UP*1.08,.41,.31,_cap,8,.03)
	_disc(level+Vector3.UP*1.28,.072,.334,gold,6,.11)
	for k in 6:
		var leg := Vector3(cos(k*PI/3.),0,sin(k*PI/3.))*.29
		_beam(level+leg,level+leg+Vector3.UP*.91,.044,metal)
	for k in 10:
		var edge := Vector3(cos(k*PI*.2),0,sin(k*PI*.2))*.82
		_disc(p+edge-Vector3.UP*.41,.142,_rng.randf_range(.34,.92),_frost,5,.0)

func _sight() -> void:
	_blade=Node3D.new()
	_blade.name="Polaris"
	_blade.position=Vector3(6.35,7.16,-24.)
	add_child(_blade)
	for j in 2:
		var r:=2.22+j*.24
		_arc(Vector3.ZERO,r,.047,gold if j else bronze,0.,TAU,false,80)
	for j in 64:
		var axis:=Vector3(cos(TAU*j/64.),sin(TAU*j/64.),0)
		_beam(axis*2.22,axis*(2.72 if j%8==0 else 2.39),.053,opal if j%8==0 else gold)
		if j%8==0:
			var across:=Vector3(-axis.y,axis.x,0)
			for s:float in [-1.,1.]:
				_beam(axis*2.97,axis*2.43+across*s*.21,.059,gold)
	_flush(_blade)

func set_angles(indices: Array, instant:=false) -> void:
	for i in 3:
		var dest:float = -indices[i]*PI*.5
		var hand := needles[i]
		var target := 0. if indices[i]%4==0 else 1.
		var tint := Color("7cfff0") if target==0. else Color("ffd687")
		lenses[i].emission = tint
		lenses[i].albedo_color = tint
		lenses[i].emission_energy_multiplier=2.1 if target==0. else .67
		if _spins[i]:_spins[i].kill()
		if instant: hand.rotation.z=dest
		else:
			_spins[i]=create_tween()
			_spins[i].tween_property(hand,"rotation:z",dest,.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func restore() -> void:
	var solved:=bool(GameState.flags.get("causeway_lit",false))
	set_angles([0,0,0] if solved else INITIAL,true)
	for light in windows:
		light.emission_energy_multiplier=3.7 if solved else .0
		light.albedo_color=Color("ffe19f" if solved else "325270")
	_sea.set_shader_parameter("passage",1. if solved else 0.)
	_blade.rotation.z=0. if solved else PI*.125

func ignite() -> void:
	if _pulse: _pulse.kill()
	_pulse=create_tween()
	_pulse.tween_method(func(v:float): _sea.set_shader_parameter("passage",v),.0,1.,1.86)
	_pulse.parallel().tween_property(_blade,"rotation:z",TAU,1.89).set_trans(Tween.TRANS_SINE)
	for i in 3:
		_pulse.parallel().tween_property(windows[i],"emission_energy_multiplier",3.7,.23).set_delay(.29+i*.47)
		_pulse.parallel().tween_property(windows[i],"albedo_color",Color("ffe19f"),.23).set_delay(.29+i*.47)
