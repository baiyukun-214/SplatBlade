extends "res://scripts/RiftGeometry.gd"
class_name WildernessFrontierBuilder

# Free-Roam Wilderness Exploration Zone: Astral Rift Frontier (苍穹裂谷 · 野外荒原)
# Structured HD-2D Causeway & Courtyard layout:
#   - South Entrance & Checkpoint -> Central Grand Dragon Causeway (paved corridor lined with stone curbs, columns & astral braziers)
#   - West Corridor -> West Hunting Courtyard (Raider, Magma Golem & Star Iron Vein)
#   - East Corridor -> East Frost-Rift Courtyard (Frost Wraith & Dragon Scale Vein)
#   - North Stone Steps -> Raised Ancient Dragon Altar Dais (Elder Astral Dragon Valhara)

const ALTAR_CENTER: Vector2 = Vector2(0.0, -9.8)
const ALTAR_TOP_Y: float = 0.525
const ALTAR_INNER_R: float = 5.45
const ALTAR_OUTER_R: float = 6.45

const Device := preload("res://scripts/RiftResonator.gd")

static func safe_landing(pos: Vector3) -> Vector3:
	# Old saves can be inside one of the two machines.
	if not is_walkable(pos):
		var machine := Device.WEST if pos.x<0 else Device.EAST
		if Vector2(pos.x-machine.x,pos.z-machine.z).length()<1.42:
			pos=machine+Vector3.BACK*1.84
		else:
			pos=Vector3(0,0,6.9)
	pos.y=get_ground_y(pos)
	return pos

static func is_walkable(pos: Vector3) -> bool:
	var machine := Device.WEST if pos.x<0 else Device.EAST
	if Vector2(pos.x-machine.x,pos.z-machine.z).length_squared()<1.4*1.4:
		return false
	var x: float = pos.x
	var z: float = pos.z
	# 1. Central North-South Grand Dragon Causeway (Entrance -> Checkpoint -> Crossroads -> Altar Steps)
	if absf(x) <= 2.65 and z >= -5.2 and z <= 8.8:
		return true
	# 2. Northern Ancient Dragon Altar Dais
	if Vector2(x, z).distance_to(ALTAR_CENTER) <= 5.15:
		return true
	# 3. East-West Connecting Stone Corridors
	if absf(x) <= 16.8 and z >= -0.75 and z <= 3.15:
		return true
	# 4. West Hunting Courtyard (Raider + Magma Golem + Star Iron Vein)
	if x >= -16.8 and x <= -8.0 and z >= -5.6 and z <= 4.3:
		return true
	# 5. East Frost-Rift Courtyard (Frost Wraith + Dragon Scale Vein)
	if x >= 8.0 and x <= 16.8 and z >= -4.8 and z <= 4.3:
		return true
	return false

static func get_ground_y(pos: Vector3) -> float:
	var dist: float = Vector2(pos.x, pos.z).distance_to(ALTAR_CENTER)
	if dist <= ALTAR_INNER_R:
		return ALTAR_TOP_Y
	if dist < ALTAR_OUTER_R:
		var t: float = (ALTAR_OUTER_R - dist) / (ALTAR_OUTER_R - ALTAR_INNER_R)
		return ALTAR_TOP_Y * clampf(t, 0.0, 1.0)
	if Vector2(pos.x,pos.z-1.2).length()<1.32: return .084
	return 0.0

var _stonework: Array[ShaderMaterial] = []

func illuminate(west: bool, east: bool, aligned: bool) -> void:
	for mat in _stonework:
		mat.set_shader_parameter("west", west)
		mat.set_shader_parameter("east", east)
		mat.set_shader_parameter("aligned", aligned)

func _viaduct(side: float) -> void:
	var center := Vector3(5.36*side,-2.45,3.41)
	# Two concentric courses of wedge joints around a hanging arch.
	for end: float in [-1.,1.]:
		var anchor := center+Vector3.RIGHT*end*2.06
		_disc(anchor+Vector3.UP*.57,.32,2.3,dark,8)
		_disc(anchor-Vector3.UP*.56,.38,.24,bronze,8,.84)
		_disc(anchor-Vector3.UP*1.05,.08,.81,slate,8,4.3)
		_disc(anchor-Vector3.UP*1.51,.02,.23,amber if side<0 else opal,5,4.)
	for i in 17:
		var a := (i+.04)*PI/17.
		var b := (i+.96)*PI/17.
		var v := Vector3(cos(a)*1.91,sin(a)*1.57,0)
		var u := Vector3(cos(b)*1.91,sin(b)*1.57,0)
		_beam(center+v,center+u,.37,slate if i%3 else _archstone)
		var forward := Vector3.BACK*.175
		_beam(center+v*.91+forward,center+u*.91+forward,.074,bronze)
		if i in [2,5,8,11,14]:
			var mid := center+v.lerp(u,.5)
			_beam(mid+forward, Vector3(mid.x,-.37,mid.z+.17),.088,metal)
			_disc(mid+forward,.125,.19,bronze,6,.86)
			_disc(mid+forward-Vector3.UP*.16,.02,.27,amber if side<0 else opal,6,4.)
	for j in 4:
		var foot := Vector3(side*(3.64+j*1.15),.021,3.47)
		_block(foot-Vector3.UP*.36, Vector3(.89,.43,.12),dark)
		_block(foot-Vector3.UP*.12, Vector3(.95,.11,.15),bronze)
		for dir: float in [-1.,1.]:
			var pin := foot+Vector3(dir*.39,-.31,.072)
			_beam(pin,pin+Vector3(-dir*.22,-.17,.0),.036,gold)

func _docks(side: float) -> void:
	var accent := amber if side<0 else opal
	var metalwork := bronze if side<0 else verdigris
	# Cargo hoists on the west, hanging ice prisms on the east.
	for i in 5:
		var p := Vector3(side*(8.5+2.*i),-.57,4.7)
		_block(p-Vector3.UP*.36,Vector3(1.97,1.63,.22),dark)
		_block(p+Vector3.UP*.32,Vector3(1.96,.12,.33),metalwork)
		var post := p+Vector3(side*.94,-.36,.16)
		_disc(post,.182,1.84,_archstone,8,.8)
		for h: float in [-.89,.72]:
			_disc(post+Vector3.UP*h,.226,.155,bronze,8,1.14)
		var pin := p+Vector3.BACK*.22
		if i%2 == 0:
			_pennant(pin+Vector3.UP*.27,.85,1.81+i*.11,"913b32" if side<0 else "23638b")
			_arc(pin+Vector3(0.,-.33,.12),.293,.037,gold,0,TAU,false,12)
			_beam(pin+Vector3(0.,-.62,.12),pin+Vector3(0.,-.04,.12),.049,accent)
		elif side<0.:
			var wheel := pin-Vector3.UP*.49
			_arc(wheel,.65,.105,metalwork,0,TAU,false,24)
			_arc(wheel,.47,.048,metal,0,TAU,false,16)
			for j in 8:
				var v := Vector3(cos(j*PI*.25),sin(j*PI*.25),0.)
				_beam(wheel,wheel+v*.7,.072,bronze)
				_block(wheel+v*.72,Vector3(.177,.16,.14),metalwork)
			_swag(wheel+Vector3.RIGHT*.62,wheel-Vector3.RIGHT*.62,2.2,metal,.063)
			_disc(wheel-Vector3.UP*2.3,.13,.28,amber,6,.9)
		else:
			for j in 5:
				var hook := pin+Vector3((j-2)*.31,.2,.0)
				var length: float = [1.1,1.68,2.18,1.68,1.1][j]
				_beam(hook,hook-Vector3.UP*length,.04,metalwork)
				_disc(hook-Vector3.UP*length,.053,.73,opal,5,1.8)
				_disc(hook-Vector3.UP*(length-.43),.13,.18,bronze,6)
	# Suspended stair remnants beneath the landing. Kept below the walking surface.
	var root := Vector3(side*2.67,-.63,9.01)
	_disc(root-Vector3.UP*1.01,.24,2.12,slate,8,1.21)
	for j in 3:
		_disc(root-Vector3.UP*(j*.86),.307,.13,bronze,8)
	var end := root+Vector3(side*3.71,-1.83,-1.02)
	_swag(root,end,1.22,metal,.056,8)
	_island(end, .76)
	_disc(end+Vector3.UP*.15,.45,.29,metalwork,8,.81)
	_disc(end+Vector3.UP*.45,.167,.46,accent,6,.41)

var _archstone := _surface("stone_wall","938169",.6)

func _ready() -> void:
	_heavens()
	paving.shader = preload("res://shaders/rift_causeway.gdshader")
	paving.set_shader_parameter("bed",preload("res://assets/textures/rift_breccia.png"))
	paving.set_shader_parameter("tint",Color("667081"))
	_stonework.append(paving)
	# Separate foundations leave the sky visible through the negative space.
	_block(Vector3(0,-.38,2.42),Vector3(6.,.76,13.56),paving)
	_rim(Vector3(0,.04,9.04),5.96,true)
	_south_balcony()
	for j in 6:
		_rock(Vector3(j-2.49,-.5,8.32),Vector3(.83,-_rng.randf_range(2.,4.),.82))
	for side: float in [-1.,1.]:
		var x := side*12.52
		var z := -1. if side<0 else -.54
		var floor_mat := paving.duplicate() as ShaderMaterial
		floor_mat.set_shader_parameter("tint",Color("94624a") if side<0 else Color("457984"))
		_stonework.append(floor_mat)
		_viaduct(side)
		_block(Vector3(x,-.51,z+.31),Vector3(9.58,1.02,8.56-2.*z),floor_mat)
		if side<0: _hoist()
		else: _ice_gallery()
		_block(Vector3(side*5.36,-.344,1.2),Vector3(4.77,.68,4.52),paving)
		_rim(Vector3(side*2.85,.038,6.34),5.46,false)
		_rim(Vector3(side*5.39,.035,3.42),4.6,true)
		_rim(Vector3(side*5.39,.035,-1.),4.6,true)
		_rim(Vector3(x,.03,4.45),9.34,true)
		_rim(Vector3(side*2.85,.04,-2.43),2.31,false)
		for q: float in [-1.,1.]:
			_block(Vector3(side*5.38,.001,1.2+q*1.63),Vector3(4.78,.012,.085),bronze)
			_block(Vector3(q*2.11,.002,2.36),Vector3(.062,.013,13.61),bronze)
		for i in 10:
			var fx := x+i-4.5
			_rock(Vector3(fx,-.44,4.),Vector3(.95,-_rng.randf_range(2.,6.),.93))
		_docks(side)
		_arc(Vector3(x,.012,z),2.62,.028,bronze,0,TAU,true)
		_arc(Vector3(x,.012,z),2.41,.038,verdigris,0,TAU,true)
		for j in 16:
			var p := Vector3(x,.013,z)
			var v := Vector3(cos(j*PI/8.),0,sin(j*PI/8.))
			_beam(p+v*2.32,p+v*2.72,.022,bronze)
		_pillar(Vector3(side*17.12,-.44,2.),.373,2.81,false)
		for i in 14:
			var point := Vector3(x+_rng.randf_range(-3.9,3.9),-.55,z+_rng.randf_range(-3.7,3.7))
			_rock(point,Vector3(1.49,-_rng.randf_range(2.,6.),1.36))
		for i in 6:
			var pos := Vector3(x+(i-2.5)*1.7,-.29,z*2.-3.94)
			_veins(pos,amber if side<0 else opal,.76+i%3*.28)
		for i in 2:
			_pillar(Vector3(x+side*(i*2.86+1.44),-.7,z*2.-4.5),.49,3.17 if i==0 else 4.37,i==0)
		_bulb(Vector3(x,2.,z-2.),Color("ff8843") if side<0 else Color("75efef"),2.2,7.)
		_swag(Vector3(side*3.,-.24,3.46),Vector3(side*7.75,-.43,3.46),1.44,bronze,.065)
		_swag(Vector3(side*3.,-.23,-1.),Vector3(side*7.75,-.36,-1.),1.06,bronze,.065)
	for i in 5:
		_disc(Vector3(0,.436-i*.135,-9.8),ALTAR_INNER_R+i*.25,.178,paving if i==0 else (bronze if i==2 else slate),64)
	_disc(Vector3(0,-.72,-9.8),4.92,1.25,dark,24,1.21)
	for i in 36:
		var a := TAU*i/36.
		var foot := Vector3(cos(a),0,sin(a))*5.72+Vector3(0,-.44,-9.8)
		_rock(foot,Vector3(.94,-_rng.randf_range(1.1,4.9),.93))
		if i%3==0 and sin(a)<.32:
			_pillar(foot,.43,3.95 if i%2==0 else 2.32,i%2!=0)
	for point: Vector3 in [Vector3(0,.532,-9.8),Vector3(0,.01,1.2)]:
		var r := 4.81 if point.z<0 else 1.83
		_arc(point,r,.033,bronze,0,TAU,true,72)
		_arc(point,r*.91,.027,opal,0,TAU,true,72)
		for i in 16:
			var v := Vector3(cos(i*PI/8.),0,sin(i*PI/8.))
			_beam(point+v*r*.94,point+v*r*(.56 if i%4==0 else .82),.025,bronze)
	_bulb(Vector3(0,3.2,-11.2),Color("76fff6"),3.,8.)
	_flush(self)
	_meridian(Vector3(0,3.2,-16.3),6.33)
	illuminate(GameState.rift_powered(true),GameState.rift_powered(false),GameState.flags.get("rift_aligned",false))

# The suspended berth and shrine share two corbelled balconies.
func _south_balcony() -> void:
	for side:float in [-1.,1.]:
		var p:=Vector3(2.85*side,0.,5.2 if side<0. else 6.83)
		_disc(p-Vector3.UP*.41,.66,.8,slate,8,1.28)
		_disc(p-Vector3.UP*.134,.83,.114,bronze,8)
		_disc(p-Vector3.UP*.82,.39,.27,gold,8,1.6)
		_disc(p-Vector3.UP*1.36,.08,.96,dark,8,5.)
		_disc(p-Vector3.UP*1.77,.06,.36,opal,6,2.)
		var base:=Vector3(side*2.54,-.46,9.04)
		_beam(base,base+Vector3(-side*.78,-2.18,0),.21,bronze)
		_beam(base,base-Vector3.UP*1.19,.15,marble)
		_swag(base,Vector3(side*.29,-.23,9.04),.63,bronze,.035,4)
		for j in 4:
			var q:=Vector3(side*(.64+j*.471),-.32,9.12)
			_block(q,Vector3(.32,.55,.148),slate)
			_block(q,Vector3(.042,.29,.166),gold)
	for y:float in [-.091,-.62]:
		_block(Vector3(0,y,9.1),Vector3(5.83,.073,.09),bronze)
	var center:=Vector3(0,-.53,9.2)
	_arc(center,.495,.063,gold)
	_arc(center,.37,.036,bronze)
	for j in 4:
		var v:=Vector3(cos(j*PI*.5),sin(j*PI*.5),0)
		_beam(center,center+v*.48,.054,opal)
	_disc(center,.155,.76,opal,4,.01)
	_disc(center-Vector3.UP*.63,.01,.63,opal,4,14.)

# Suspended mine cage and the blackened timber of the old west shaft.
func _hoist() -> void:
	var p := Vector3(-10.54,0,-6.25)
	var iron := _surface("", "47363a")
	var red := _surface("wood_plank","823a21",.4)
	_disc(p-Vector3.UP*.54,2.21,1.08,slate,8)
	for side: float in [-1.,1.]:
		for depth: float in [-.52,.52]:
			var base := p+Vector3(side*1.57,0,depth)
			var top := p+Vector3(side*.86,5.06,depth)
			_beam(base,top,.27,red)
			for j in 5:
				var q := base.lerp(top,j*.21+.085)
				_block(q,Vector3(.33,.139,.33),iron)
				_block(q+Vector3.BACK*.177,Vector3(.064,.064,.064),gold)
			_beam(base+Vector3.UP*2.43,top-Vector3.RIGHT*side*1.5,.137,iron)
		_block(p+Vector3(0,4.78,side*.54),Vector3(3.63,.32,.26),timber)
		_lantern(p+Vector3(side*1.59,4.36,.54),1.44,amber)
		_pennant(p+Vector3(side*1.61,3.92,.54),.48,1.78,"a1341b")
		_beam(p+Vector3(side*.51,2.15,0),p+Vector3(side*.41,4.79,0),.057,bronze)
		_block(p+Vector3(0,1.5+side*.68,0),Vector3(1.51,.13,1.14),iron)
		for i in 5:
			_block(p+Vector3((i-2)*.315,1.47,side*.47),Vector3(.065,1.37,.065),bronze)
	_block(p+Vector3.UP*1.5,Vector3(1.21,1.21,.71),red)
	_lantern(p+Vector3(0,1.5,.54),1.1,amber)
	_arc(p+Vector3(0,4.69,.73),.756,.17,bronze)
	_arc(p+Vector3(0,4.69,.78),.54,.058,amber)
	for i in 4:
		var axis := Vector3(cos(i*PI/4.),sin(i*PI/4.),0)
		var hub := p+Vector3(0,4.69,.77)
		_beam(hub-axis*.68,hub+axis*.68,.092,iron)
	_swag(p+Vector3(0,4.83,0),Vector3(-17.,2.51,-6.27),.94,metal,.053,9)
	for side: float in [-1.,1.]:
		_block(Vector3(-10.54+side*.56,.016,-2.04),Vector3(.065,.026,7.71),iron)
	for i in 15:
		_block(Vector3(-10.54,.007,1.64-i*.5),Vector3(1.49,.013,.176),timber)

# A covered observatory with slender cloister vaults above columns of blue ice.
func _ice_gallery() -> void:
	var base := Vector3(10.98,0,-5.54)
	_block(base-Vector3.UP*.55,Vector3(6.15,1.04,1.83),slate)
	for i in 4:
		var p := base+Vector3((i-1.5)*1.87,0,0)
		var height := 2.54+sin(i*PI/3.)*1.38
		_pillar(p,.235,height,false)
		_disc(p+Vector3.UP*(height+1.09),.37,1.87,verdigris,6,.018)
		_disc(p+Vector3.UP*(height+1.8),.142,.92,opal,6,.019)
		if i==3: continue
		var apex := p+Vector3(.935,2.36,0)
		for j in 2:
			var side := 1. if j==0 else -1.
			var start := apex+Vector3(side*.21,0,0)
			_arc(start,1.127,.165,marble,PI*.191 if j==0 else PI*.5,PI*.309)
			_arc(start+Vector3.BACK*.066,1.02,.041,gold,PI*.191 if j==0 else PI*.5,PI*.309)
		_pennant(apex+Vector3.UP*.71,.845,1.86,"145280")
		_lantern(apex+Vector3.UP*1.07,1.06,opal)
	for j in 3:
		var p := Vector3(11.98,.016,-1.91)
		_arc(p,.83+j*.344,.029,verdigris,PI*.14,PI*1.67,true,36)
	for i in 20:
		var a := i*TAU/20.
		var vec := Vector3(cos(a),0,sin(a))
		var p := Vector3(11.98,.018,-1.91)
		_beam(p+vec*.59,p+vec*(1.76 if i%5==0 else .89),.028,marble)
