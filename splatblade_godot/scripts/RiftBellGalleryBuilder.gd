extends "res://scripts/RiftGeometry.gd"
class_name RiftBellGalleryBuilder

## Act 3 Explorable Sub-Dungeon: 苍穹裂谷 · 悬钟底层
## Suspended underside maintenance gallery behind the floating rift islands:
## - West Bell Ladder Deck (y=0.85): return ladder, 3 resonant hanging bronze bells, sanctuary checkpoint
## - Central Gale Corridor (y=0.30) + North Windbreak Alcove (safe shelter from crosswind gusts + crystal vein)
## - East Winch Platform (y=0.45): turning the bell winch slides out the permanent South Windbreak Catwalk
##     AND slides open the Northeast Bellkeeper Secret Chamber door (flat sliding, no tall vertical gate)
## - Northeast Secret Chamber (y=0.65): one-time Bellkeeper Folio Note + Echo Chest + warm lamp sanctuary.

const WEST_DECK := Rect2(-13.6, -2.6, 7.6, 5.2)          # x: -13.6..-6.0, z: -2.6..2.6 (y=0.85)
const WEST_RAMP := Rect2(-6.0, -1.6, 2.0, 3.2)           # x: -6.0..-4.0, z: -1.6..1.6 (y=0.85->0.30)
const WIND_CORRIDOR := Rect2(-4.0, -1.6, 8.8, 3.2)       # x: -4.0..4.8, z: -1.6..1.6 (y=0.30)
const SHELTER_ALCOVE := Rect2(-2.0, -3.5, 3.8, 1.9)      # x: -2.0..1.8, z: -3.5..-1.6 (y=0.30, safe)
const EAST_RAMP := Rect2(4.8, -1.6, 1.4, 3.2)            # x: 4.8..6.2, z: -1.6..1.6 (y=0.30->0.45)
const EAST_WINCH := Rect2(6.2, -3.0, 6.6, 5.8)           # x: 6.2..12.8, z: -3.0..2.8 (y=0.45)
const CATWALK_BYPASS := Rect2(-8.0, 2.6, 16.4, 1.8)      # x: -8.0..8.4, z: 2.6..4.4 (permanent bypass)
const CHAMBER_RAMP := Rect2(8.2, -4.6, 3.2, 1.6)         # x: 8.2..11.4, z: -4.6..-3.0 (y=0.45->0.65)
const SECRET_CHAMBER := Rect2(6.8, -10.2, 6.2, 5.6)      # x: 6.8..13.0, z: -10.2..-4.6 (y=0.65)

# North maintenance walk. Its east elbow ends on the winch deck,
# with an air gap to both the locked chamber and the main bridge.
const NORTH_IN := Rect2(-8.2, -4.8, 2.2, 2.2)
const NORTH_SPAN := Rect2(-8.2, -7.0, 14.4, 2.2)
const NORTH_OUT := Rect2(4.0, -4.8, 2.2, 2.95)
const OBSTACLES := [
	Rect2(-13.6, -.24, .62, 1.28), Rect2(-9.68, -1.98, 1.36, 1.16),
	Rect2(-.76, -3.5, 1.12, 1.06), Rect2(1.52, -3.5, .3, 1.98),
	Rect2(6.75, .25, 1.3, 1.28), Rect2(10.84, .1, 1.12, 1.0),
	Rect2(11.72, -3., 1.08, 1.27), Rect2(7.23, -6.68, 1.14, .96),
	Rect2(8.9, -9.04, 1.8, 1.21),
]
var _catwalk_node: Node3D
var _chamber_door: Node3D
var _winch_wheel: Node3D
var _bells: Array[Node3D] = []
var _wind_ribbons: Array[MeshInstance3D] = []
var _wind_phase_mode: String = "calm" # "calm" | "warn" | "gale"
var _rig := Node3D.new()
var _swing := 0.
var _amplitude := .045
var _wind_mat := ShaderMaterial.new()
var _oak := _surface("wood_plank", "654332", .7)
var _copper := _surface("stone_wall", "b78056", .62)
var _patina := _surface("stone_wall", "42837e", .66)
var _honey := _glow("ffbe68", .48)

static func on_north_walk(p: Vector2) -> bool:
	return NORTH_IN.has_point(p) or NORTH_SPAN.has_point(p) or NORTH_OUT.has_point(p)

static func _span_y(x: float) -> float:
	return lerpf(.85, .45, clampf((x + 6.) / 10., 0., 1.))

static func is_catwalk_linked() -> bool:
	return bool(GameState.ensure_depths_state().get("rift_catwalk_linked", false))

static func is_in_wind_corridor(pos: Vector3) -> bool:
	var p := Vector2(pos.x, pos.z)
	return WIND_CORRIDOR.has_point(p) or WEST_RAMP.has_point(p) or EAST_RAMP.has_point(p)

static func is_in_shelter(pos: Vector3) -> bool:
	return not is_in_wind_corridor(pos) and is_walkable(pos)

static func is_walkable(pos: Vector3) -> bool:
	var p := Vector2(pos.x, pos.z)
	for obstacle: Rect2 in OBSTACLES:
		if obstacle.has_point(p):
			return false
	if WEST_DECK.has_point(p) or is_in_wind_corridor(pos) or on_north_walk(p):
		return true
	if SHELTER_ALCOVE.has_point(p) or EAST_WINCH.has_point(p):
		return true
	return (CATWALK_BYPASS.has_point(p) or CHAMBER_RAMP.has_point(p) or SECRET_CHAMBER.has_point(p)) and is_catwalk_linked()

static func get_ground_y(pos: Vector3) -> float:
	var p := Vector2(pos.x, pos.z)
	if WEST_DECK.has_point(p): return .85
	if WEST_RAMP.has_point(p): return lerpf(.85, .30, (pos.x+6.) / 2.)
	if EAST_RAMP.has_point(p): return lerpf(.30, .45, (pos.x-4.8) / 1.4)
	if EAST_WINCH.has_point(p): return .45
	if on_north_walk(p) or CATWALK_BYPASS.has_point(p): return _span_y(pos.x)
	if CHAMBER_RAMP.has_point(p): return lerpf(.45, .65, (-3.-pos.z) / 1.6)
	if SECRET_CHAMBER.has_point(p): return .65
	return .30

static func safe_landing(pos: Vector3) -> Vector3:
	if is_walkable(pos):
		var p := pos
		p.y = get_ground_y(p)
		return p
	return Vector3(-11.4, 0.85, 0.4)

func _ready() -> void:
	_heavens()
	paving.shader = preload("res://shaders/rift_scree.gdshader")
	paving.set_shader_parameter("grit", preload("res://assets/textures/stone_wall_albedo.png"))
	var env := (get_parent().get_node("WorldEnvironment") as WorldEnvironment).environment
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 17.
	env.fog_depth_end = 55.
	env.fog_density = .78
	env.fog_light_color = Color("60859d")
	_meridian(Vector3(0.5, 2.2, -23.5), 14.5)
	_build_gallery_masonry()
	_build_north_walk()
	_build_hanging_bells()
	_build_windbreak_shelter()
	_build_winch_and_dynamic_catwalk()
	_build_secret_chamber()
	_build_wind_ribbons()
	_flush(self)
	sync_state(true)

func _build_gallery_masonry() -> void:
	# 1. West Bell Ladder Deck (x: -13.6..-6.0, y=0.85)
	_block(Vector3(-9.8, 0.10, 0.0), Vector3(8.0, 1.5, 5.5), slate)
	_block(Vector3(-9.8, 0.82, 0.0), Vector3(7.9, 0.08, 5.4), paving)
	_rim(Vector3(-11.1, .90, -2.75), 4.9, true)
	# Underside floating cliff taper beneath West Deck
	for i in 5:
		_rock(Vector3(-12.8 + i * 1.5, -1.3, -0.4 + (i % 2) * 0.8), Vector3(1.15, -_rng.randf_range(2.2, 3.6), 1.25))
	# Entry copper hanging ladder climbing up to main rift island
	var lx := -13.3
	for side: float in [-0.42, 0.42]:
		_beam(Vector3(lx, 0.85, 0.4 + side), Vector3(lx - 0.55, 4.4, 0.4 + side), 0.075, bronze)
	for r in 9:
		var t := float(r) / 8.0
		var rx := lerpf(lx, lx - 0.55, t)
		var ry := lerpf(1.1, 4.2, t)
		_beam(Vector3(rx, ry, -0.02), Vector3(rx, ry, 0.82), 0.055, gold)
	# The return ladder catches a broken landing above the deck.
	_block(Vector3(-14.31,4.42,.4),Vector3(1.26,.24,1.8),_oak)
	for side: float in [-.57,.57]:
		_beam(Vector3(-13.53,.5,.4+side),Vector3(-14.53,4.42,.4+side),.18,_oak)
		for h: float in [1.11,2.44,3.71]:
			_block(Vector3(-13.43-.24*h,h,.4+side),Vector3(.23,.12,.22),_patina)
		_beam(Vector3(-14.71,4.38,.4+side),Vector3(-15.6,11.,.4+side),.075,metal)
	_rock(Vector3(-14.46,4.35,.38),Vector3(.54,-.62,.79))
	_bulb(Vector3(-11.64,2.02,-1.75),Color("ffae66"),1.63,4.15)

	# 2. West Ramp (x: -6.0..-4.0, y: 0.85 -> 0.30)
	for i in 4:
		var t := float(i) / 3.0
		var rx := lerpf(-5.8, -4.15, t)
		var ry := lerpf(0.82, 0.32, t)
		_block(Vector3(rx, ry - 0.48, 0.0), Vector3(0.68, 0.96, 3.3), slate)
		_block(Vector3(rx, ry - 0.01, 0.0), Vector3(0.66, 0.07, 3.2), paving)

	# 3. Central Gale Corridor (x: -4.0..4.8, y=0.30) — slender suspended stone truss
	_block(Vector3(0.4, -0.22, 0.0), Vector3(9.2, 1.04, 3.35), slate)
	_block(Vector3(0.4, 0.27, 0.0), Vector3(9.1, 0.07, 3.25), paving)
	for ix: float in [-3.4, 0.4, 4.2]:
		_disc(Vector3(ix, -1.25, 0.0), 0.34, 1.4, dark, 8, 1.2)
		_disc(Vector3(ix, -0.58, 0.0), 0.44, 0.16, bronze, 8)
	# North curb along gale corridor (breaks open for shelter alcove x: -2.0..1.8)
	_block(Vector3(-3.0, 0.42, -1.65), Vector3(2.0, 0.24, 0.24), marble)
	_block(Vector3(3.3, 0.42, -1.65), Vector3(3.0, 0.24, 0.24), marble)

	# 4. East Ramp (x: 4.8..6.2, y: 0.30 -> 0.45)
	for i in 3:
		var t := float(i) / 2.0
		var rx := lerpf(5.0, 6.05, t)
		var ry := lerpf(0.32, 0.44, t)
		_block(Vector3(rx, ry - 0.45, 0.0), Vector3(0.64, 0.90, 3.3), slate)
		_block(Vector3(rx, ry - 0.01, 0.0), Vector3(0.62, 0.07, 3.2), paving)

	# 5. East Winch Platform (x: 6.2..12.8, y=0.45)
	_block(Vector3(9.5, -0.30, -0.1), Vector3(7.0, 1.5, 6.1), slate)
	_block(Vector3(9.5, 0.42, -0.1), Vector3(6.9, 0.08, 6.0), paving)
	for i in 4:
		_rock(Vector3(7.0 + i * 1.7, -1.65, -0.2), Vector3(1.2, -_rng.randf_range(2.2, 3.8), 1.3))
	_pillar(Vector3(12.5, 0.45, -2.5), 0.42, 3.8, false)
	# Shattered corbels, stacked courses and an inlaid path on the leeward edge.
	for edge: Vector4 in [Vector4(-13.65,-6.,2.71,.85), Vector4(-4.,4.8,1.64,.3), Vector4(6.2,12.8,2.87,.45)]:
		var n := roundi(edge.y - edge.x)
		var step := (edge.y - edge.x) / n
		for i in n:
			var p := Vector3(edge.x + (i+.5)*step, edge.w, edge.z)
			_block(p + Vector3(0,-.17,.01),Vector3(step-.018,.31,_rng.randf_range(.22,.36)), slate if i%3 else dark)
			_block(p + Vector3(0,-.38,.04),Vector3(step,.067,.22), _patina)
			_rock(p + Vector3(0,-.47,-.33), Vector3(.63,-_rng.randf_range(.78,2.32),.58))
			if i%3==1:
				_block(p+Vector3(0,-.27,.11),Vector3(.19,.54,.17),_copper)
				_block(p+Vector3(0,-.17,.21),Vector3.ONE*.084,gold)
	for x: float in [-10.85, .15, 9.42]:
		var q := Vector3(x, get_ground_y(Vector3(x,0,0))+.025, 0)
		for r: float in [.86,1.0]:
			_arc(q,r,.035,bronze,0.,TAU,true,32)
		for k in 8:
			var arm := Vector3.RIGHT.rotated(Vector3.UP,k*PI/4.)
			for side: float in [-.13,.13]:
				_beam(q+arm*.21+arm.rotated(Vector3.UP, PI/2.)*side,q+arm*(.52 if k%2 else .83),.044,_honey if k==0 else _copper)
	for x: float in [-3.55,-2.36,2.6,3.79]:
		for z: float in [-1.23,1.23]:
			for side: float in [-.18,.18]:
				_beam(Vector3(x-.13,.332,z+side),Vector3(x+.15,.332,z),.053,_honey)

func _build_north_walk() -> void:
	_planks(NORTH_IN)
	_planks(NORTH_SPAN)
	_planks(NORTH_OUT)
	for x: float in [-8.32, -5.87, 3.88, 6.32]:
		var finish := -2.65 if x < 0 else -3.12
		_rope(Vector3(x,_span_y(x),-4.71),Vector3(x,_span_y(x),finish),true)
	for i in 6:
		var x := -8.22 + i*2.41
		_rope(Vector3(x,_span_y(x),-7.09),Vector3(x+2.41,_span_y(x+2.41),-7.09),i%2==0)
		var p := Vector3(x, _span_y(x), -5.9)
		_block(p+Vector3.DOWN*.29,Vector3(.2,.23,2.7),_oak)
		_beam(p+Vector3(0,-1.24,0),p+Vector3(0,-.3,1.08),.15,timber)
		_disc(p+Vector3.DOWN*.81,.21,1.32,metal,8)
		_disc(p+Vector3.DOWN*1.5,.28,.13,_patina,8)
	for x: float in [-7.24,5.11]:
		_bulb(Vector3(x,1.73,-4.77),Color("ffb260"),1.8,3.48)

func _planks(walk: Rect2, origin := Vector3.ZERO) -> void:
	var across := walk.size.x > walk.size.y
	var span := walk.size.x if across else walk.size.y
	var width := walk.size.y if across else walk.size.x
	var n := ceili(span/.37)
	for i in n:
		var t := (i+.5)/n
		var at := walk.position + walk.size * (Vector2(t,.5) if across else Vector2(.5,t))
		var p := Vector3(at.x, _span_y(at.x), at.y) - origin
		var length := width+_rng.randf_range(.03,.18)
		var size := Vector3(span/n-.012,.156,length)
		if not across: size = Vector3(size.z,size.y,size.x)
		_block(p+Vector3.DOWN*.079,size,timber if i%4 else _oak)
		for edge: float in [-1.,1.]:
			var q := p + (Vector3.BACK if across else Vector3.RIGHT)*edge*(width/2.-.19)
			_disc(q,.039,.023,bronze,6)
			_block(q+Vector3.DOWN*.23, Vector3(span/n,.18,.15) if across else Vector3(.15,.18,span/n),metal)

func _rope(a: Vector3, b: Vector3, lit: bool) -> void:
	for p: Vector3 in [a,b]:
		_block(p+Vector3.UP*.14,Vector3(.154,1.12,.154),_oak)
		_block(p+Vector3.UP*.59,Vector3(.18,.103,.18),_copper)
	_swag(a+Vector3.UP*.54,b+Vector3.UP*.54,.16,bronze,.043)
	if lit: _lantern(a+Vector3.UP*.91,.86,amber)

func _build_hanging_bells() -> void:
	_flush(self)
	_rig.name = "Belfry"
	add_child(_rig)
	for bx: float in [-10.73,-5.37,-3.07]:
		var top := Vector3(bx, 3.92 if bx < -6. else 3.28, -2.98)
		_block(top+Vector3.DOWN*1.99,Vector3(.33,4.02,.37),_oak)
		_block(top+Vector3.BACK*.57,Vector3(.32,.24,1.68),timber)
		_beam(top+Vector3.DOWN*.84,top+Vector3.BACK*.75,.18,_copper)
		_beam(Vector3(bx,-.58,-1.21),top+Vector3.DOWN*3.83,.29,metal)
		_block(top+Vector3.BACK*1.28,Vector3(.37,.32,.16),_patina)
		for dy: float in [-.21,-.86,-2.5]:
			_block(top+Vector3.UP*dy,Vector3(.4,.105,.42),_copper)
		var pivot := Node3D.new()
		pivot.position = top + Vector3.BACK*1.12
		pivot.name = "HangingBell_%d" % _bells.size()
		_rig.add_child(pivot)
		_bells.append(pivot)
	_swag(Vector3(-5.37,3.21,-2.98),Vector3(-3.07,3.21,-2.98),.26,bronze,.047)
	_flush(_rig)
	# Crown, waist, flared lip, engraved studs and a luminous clapper.
	_arc(Vector3(0,-.23,0),.153,.067,bronze,0.,TAU,false,12)
	_disc(Vector3(0,-.49,0),.38,.27,_patina,16,.45)
	_disc(Vector3(0,-.82,0),.43,.5,_copper,16,.86)
	_disc(Vector3(0,-1.16,0),.57,.21,_patina,16,.74)
	for band: Vector2 in [Vector2(-.59,.39),Vector2(-.68,.395),Vector2(-1.01,.441),Vector2(-1.26,.59)]:
		_disc(Vector3.UP*band.x,band.y,.054,bronze,16)
	for i in 12:
		var p := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/12.)*.404 + Vector3.DOWN*.846
		_add(gold,Transform3D(Basis(Vector3.BACK,.785).scaled_local(Vector3(.098,.098,.077)),p))
	_disc(Vector3.DOWN*1.39,.055,.28,metal,8)
	_disc(Vector3.DOWN*1.53,.115,.17,_honey,8,.72)
	_flush(_bells[0])
	for i in [1,2]:
		for part: MultiMeshInstance3D in _bells[0].get_children():
			var copy := MultiMeshInstance3D.new()
			copy.multimesh = part.multimesh
			_bells[i].add_child(copy)

func cutaway_for(hero: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		_rig.visible = not (hero.z < -3.4 and hero.x < 6.2 and cam.global_basis.z.z > .35)

func fit_shards(base: Node3D) -> void:
	for i in 9:
		var arm := Vector3.RIGHT.rotated(Vector3.UP, TAU*i/9.)
		_rock(arm*.33,Vector3(.186,_rng.randf_range(.1,.31),.17))
		if i%2==0:
			_disc(arm*.27+Vector3.UP*.21,.134,.41,_patina,5,.06)
	_flush(base)

func _build_windbreak_shelter() -> void:
	# North alcove (x: -2.0..1.8, z: -3.5..-1.6, y=0.30) shielded by curved bronze & marble wind baffle
	_block(Vector3(-0.1, -0.22, -2.6), Vector3(4.2, 1.04, 2.2), slate)
	_block(Vector3(-0.1, 0.27, -2.6), Vector3(4.1, 0.07, 2.1), paving)
	# East-facing thick windbreak bastion that physically blocks east->west gales!
	_block(Vector3(1.95, 1.42, -2.55), Vector3(0.45, 2.25, 2.15), dark)
	_block(Vector3(1.95, 1.42, -2.55), Vector3(0.52, 0.18, 2.22), bronze)
	for i in 5:
		var y := .43 + .242*i
		_block(Vector3(-.14,y,-3.66),Vector3(4.23,.229,.43),slate if i%2 else dark)
	_block(Vector3(-.14,1.56,-3.66),Vector3(4.41,.109,.49),_patina)
	_lantern(Vector3(-1.55,1.81,-3.66),.9,amber)
	_bulb(Vector3(-1.43,1.83,-3.06),Color("ffc082"),1.42,3.46)

func _build_winch_and_dynamic_catwalk() -> void:
	# Winch pedestal at East Platform (7.4, 0.45, 0.8)
	var wp := Vector3(7.4, 0.45, 0.8)
	_block(wp + Vector3.UP * 0.44, Vector3(0.84, 0.88, 0.64), _oak)
	_block(wp + Vector3.UP * 0.90, Vector3(0.92, 0.10, 0.72), _patina)
	_winch_wheel = Node3D.new()
	_winch_wheel.position = wp + Vector3(0.0, 0.68, 0.40)
	add_child(_winch_wheel)
	for side: float in [-1.,1.]:
		var p := wp+Vector3(side*.41,0.,0.)
		_block(p+Vector3.UP*.5,Vector3(.13,1.,.72),_copper)
		_beam(p+Vector3(0,.04,.54),p+Vector3(0,.76,.24),.12,metal)
	_flush(self)
	_arc(Vector3.ZERO,.426,.086,bronze,0.,TAU,false,16)
	_arc(Vector3.BACK*.025,.36,.061,_patina,0.,TAU,false,16)
	for i in 8:
		var v := Vector3.RIGHT.rotated(Vector3.BACK, i*PI*.25)
		_beam(Vector3.ZERO,v*.55,.068,_copper)
		_block(v*.426+Vector3.BACK*.055,Vector3.ONE*.082,gold)
	_block(Vector3.BACK*.054,Vector3(.18,.18,.17),_honey)
	_flush(_winch_wheel)

	_catwalk_node = Node3D.new()
	_catwalk_node.name = "WindbreakCatwalk"
	var origin := Vector3(.2,0.,3.5)
	_catwalk_node.position = origin
	add_child(_catwalk_node)
	_planks(CATWALK_BYPASS, origin)
	for i in 5:
		var x := -6.+i*2.4
		_rope(Vector3(x,_span_y(x),2.54)-origin,Vector3(x+2.4,_span_y(x+2.4),2.54)-origin,i%2==0)
	_flush(_catwalk_node)

func _build_secret_chamber() -> void:
	# Entry ramp from East Winch to Northeast Chamber (z: -3.0 -> -4.6, y: 0.45 -> 0.65)
	for i in 3:
		var t := float(i) / 2.0
		var rz := lerpf(-3.2, -4.4, t)
		var ry := lerpf(0.47, 0.63, t)
		_block(Vector3(9.8, ry - 0.45, rz), Vector3(3.4, 0.90, 0.65), slate)
		_block(Vector3(9.8, ry - 0.01, rz), Vector3(3.2, 0.07, 0.62), paving)

	# Sliding bronze door at z = -3.15 (slides horizontally east when unlocked)
	_chamber_door = Node3D.new()
	_chamber_door.name = "SecretChamberDoor"
	_chamber_door.position = Vector3(9.8, 1.55, -3.15)
	add_child(_chamber_door)
	var slab := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(3.2, 2.2, 0.26)
	sm.material = dark
	slab.mesh = sm
	_chamber_door.add_child(slab)
	var trim := MeshInstance3D.new()
	var trm := BoxMesh.new()
	trm.size = Vector3(2.8, 0.16, 0.34)
	trm.material = gold
	trim.mesh = trm
	trim.position = Vector3(0.0, 0.25, 0.0)
	_chamber_door.add_child(trim)

	# Secret Bellkeeper Chamber (x: 6.8..13.0, z: -10.2..-4.6, y=0.65)
	_block(Vector3(9.9, -0.10, -7.4), Vector3(6.6, 1.5, 6.0), slate)
	_block(Vector3(9.9, 0.62, -7.4), Vector3(6.5, 0.08, 5.9), paving)
	# North & East / West enclosing stonework (open south side toward camera)
	_block(Vector3(9.9, 2.15, -10.45), Vector3(6.8, 3.1, 0.42), slate)
	_block(Vector3(9.9, 3.72, -10.42), Vector3(7.0, 0.18, 0.50), bronze)
	_block(Vector3(6.55, 2.05, -7.4), Vector3(0.42, 2.9, 5.8), dark)
	_block(Vector3(13.25, 2.05, -7.4), Vector3(0.42, 2.9, 5.8), dark)
	# Bellkeeper desk / lectern at (9.8, 0.65, -8.4)
	_block(Vector3(9.8, 1.12, -8.4), Vector3(1.35, 0.94, 0.78), dark)
	_block(Vector3(9.8, 1.62, -8.4), Vector3(1.46, 0.10, 0.88), bronze)
	for side: float in [-1.,1.]:
		var p := Vector3(9.8+side*1.19,.65,-8.4)
		_disc(p+Vector3.UP*.54,.14,1.08,_copper,8,.56)
		_disc(p+Vector3.UP*.1,.27,.22,dark,8)
		_lantern(p+Vector3.UP*1.31,.92,amber)
		_pennant(Vector3(9.8+side*2.,3.55,-10.18),.94,2.31,"23636a")
	_bulb(Vector3(9.8,2.43,-8.16),Color("ffb96a"),3.2,4.81)
	_arc(Vector3(9.8,2.33,-10.18),1.02,.067,_copper)
	_arc(Vector3(9.8,2.33,-10.17),.82,.027,_honey)
	for i in 12:
		var arm := Vector3.RIGHT.rotated(Vector3.BACK,i*PI/6.)
		var p := Vector3(9.8,2.33,-10.13)
		_beam(p+arm*.69,p+arm*.94,.06,gold)
	_flush(self)
	# A sliding door needs a visible catch on its eastern end.
	for x: float in [-1.42,-.78,0.,.78,1.42]:
		_block(Vector3(x,0,.16),Vector3(.072,2.14,.073),_copper)
	_arc(Vector3(0.,0.,.22),.71,.083,_patina)
	_arc(Vector3(0.,0.,.25),.57,.023,_honey)
	_flush(_chamber_door)

func _build_wind_ribbons() -> void:
	_wind_mat.shader = preload("res://shaders/rift_wind.gdshader")
	var mesh := QuadMesh.new()
	mesh.size = Vector2(1.89,.45)
	mesh.material = _wind_mat
	for i in 9:
		var r := MeshInstance3D.new()
		r.mesh = mesh
		r.position = Vector3(-5.+fmod(i*3.57,10.),.77+(i%3)*.44,-1.27+(i%4)*.77)
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(r)
		_wind_ribbons.append(r)

func set_wind_visual(mode: String) -> void:
	_wind_phase_mode = mode
	var color := Color("79e0ec") if mode=="calm" else (Color("ffbd65") if mode=="warn" else Color("ffd9bc"))
	_wind_mat.set_shader_parameter("tint",color)
	_wind_mat.set_shader_parameter("strength",.49 if mode=="calm" else .87)
	for r in _wind_ribbons:
		r.rotation.y = 0. if mode=="calm" else PI

func sync_state(instant: bool = false) -> void:
	var linked := is_catwalk_linked()
	var target_catwalk_x := 0.2 if linked else 16.5
	var target_door_x := 13.0 if linked else 9.8
	if instant:
		if _catwalk_node:
			_catwalk_node.visible = linked
			_catwalk_node.position.x = target_catwalk_x
		if _chamber_door:
			_chamber_door.position.x = target_door_x
	else:
		if _catwalk_node:
			_catwalk_node.visible = true
			# The winch end stays underfoot throughout deployment.
			_catwalk_node.position.x = 12.
			create_tween().tween_property(_catwalk_node,"position:x",target_catwalk_x,.88).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if _chamber_door:
			create_tween().tween_property(_chamber_door, "position:x", target_door_x, 0.95).set_trans(Tween.TRANS_SINE)
		if _winch_wheel:
			create_tween().tween_property(_winch_wheel, "rotation:z", _winch_wheel.rotation.z - TAU, 1.0).set_trans(Tween.TRANS_SINE)

func _process(delta: float) -> void:
	super._process(delta)
	var calm := _wind_phase_mode=="calm"
	var warn := _wind_phase_mode=="warn"
	_swing += delta*(1.93 if calm else (4.1 if warn else 5.2))
	_amplitude = move_toward(_amplitude,.045 if calm else (.38 if warn else .54),delta*.9)
	for i in _bells.size():
		_bells[i].rotation.z = sin(_swing-i*.45)*_amplitude
	var speed := 1.9 if calm else (-3.1 if warn else -9.8)
	for r in _wind_ribbons:
		r.position.x = wrapf(r.position.x+delta*speed,-5.23,5.42)

func fit_echo_chest(parent: Node3D, opened: bool) -> void:
	_block(Vector3(0,.23,0),Vector3(.94,.45,.62),_oak)
	for y: float in [.06,.43]:
		_block(Vector3(0,y,0),Vector3(1.,.061,.67),_patina)
	for x: float in [-.36,.36]:
		_block(Vector3(x,.24,0),Vector3(.084,.46,.66),_copper)
		for y: float in [.13,.37]:
			_block(Vector3(x,y,.34),Vector3.ONE*.055,gold)
	_flush(parent)
	var lid := Node3D.new()
	lid.name = "Cover"
	lid.position = Vector3(0,.47,-.32)
	parent.add_child(lid)
	for i in 6:
		var h := .062 + .11*sin(i*PI/5.)
		_block(Vector3(0,h*.5,.054+i*.107),Vector3(.97,h,.106),timber)
		for x: float in [-.36,.36]:
			_block(Vector3(x,h,.054+i*.107),Vector3(.088,.044,.115),bronze)
	_block(Vector3(0,-.01,.66),Vector3(.2,.22,.07),metal)
	_block(Vector3(0,-.01,.71),Vector3(.094,.094,.042),opal)
	_flush(lid)
	if opened: lid.rotation.x = -1.36
