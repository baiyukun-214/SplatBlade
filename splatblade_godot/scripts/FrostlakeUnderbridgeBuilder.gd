extends "res://scripts/FrostlakeGeometry.gd"
class_name FrostlakeUnderbridgeBuilder

## Act 2 Explorable Sub-Dungeon: 霜冻之湖 · 沉桥下层
## Continuous multi-level sunken causeway & tidal ice cavern:
## - West Pier Stairs (y=1.0) + Underwater Beacon Switch
## - Sunken Stepping Road (unlocked once beacon lit) -> Central Sluice Island (y=0.25)
## - North Submerged Ice Cavern (y=-0.35, exposed after lowering sluice wheel):
##     2x Frost Core crystal veins (single-run anti-farm) + Fisherman / Sunken Cache choice
## - East Waiting Sanctuary (y=0.45): warm checkpoint sanctuary + Frost Ward crafting +
##     permanent Pier Shortcut + Ice Warden boss gate.
## Strictly uses southern cutaway (no tall foreground geometry z > 3.0) for unobstructed camera.

const Passage := preload("res://scripts/IcePassage.gd")
const STONE := preload("res://shaders/submerged_stone.gdshader")
var _flagstones := ShaderMaterial.new()
var _shelf := ShaderMaterial.new()
var _boards := ShaderMaterial.new()
var _ridge := Node3D.new()
var _chart_post := Node3D.new()
var _water_motion: Tween
var _foreground: Array[Dictionary] = []
@onready var _hero := get_node_or_null("../Party/HeroAsh") as Node3D
const WEST_LANDING := Rect2(-14.2, -2.6, 8.0, 5.4)       # x: -14.2..-6.2, z: -2.6..2.8 (y=1.0)
const WEST_RAMP := Rect2(-6.2, -1.5, 2.8, 3.1)           # x: -6.2..-3.4, z: -1.5..1.6 (y=1.0->0.25)
const CENTER_ISLAND := Rect2(-3.4, -2.8, 7.6, 5.2)       # x: -3.4..4.2, z: -2.8..2.4 (y=0.25)
const CAVERN_RAMP := Rect2(-2.0, -4.6, 4.2, 1.8)         # x: -2.0..2.2, z: -4.6..-2.8 (y=0.25->-0.35)
const ICE_CAVERN := Rect2(-5.4, -10.8, 11.0, 6.2)        # x: -5.4..5.6, z: -10.8..-4.6 (y=-0.35)
const EAST_RAMP := Rect2(4.2, -1.6, 2.2, 3.2)            # x: 4.2..6.4, z: -1.6..1.6 (y=0.25->0.45)
const EAST_SANCTUARY := Rect2(6.4, -2.8, 7.0, 5.6)       # x: 6.4..13.4, z: -2.8..2.8 (y=0.45)

var _water_plane: MeshInstance3D
var _road_lights: Array[MeshInstance3D] = []
var _road_omnis: Array[OmniLight3D] = []
var _beacon_orb: MeshInstance3D
var _beacon_light: OmniLight3D
var _sluice_wheel: Node3D
var _sluice_gate: Node3D
var _shortcut_ladder: Node3D
var _ladder_motion: Tween
var _water_y_target: float = 0.16

static func _is_lantern_lit() -> bool:
	var st := GameState.ensure_depths_state()
	return bool(st.get("frost_lantern_lit", false)) or bool(GameState.flags.get("causeway_lit", false))

static func _is_sluice_lowered() -> bool:
	var st := GameState.ensure_depths_state()
	return bool(st.get("frost_sluice_lowered", false))

# X, clearance radius, Z. Leave approach space on each side.
const FIXTURES := [
	Vector3(-7.6,0.62,-0.6), Vector3(-0.4,0.72,-1.10),
	Vector3(1.8,0.74,-8.9), Vector3(8.4,0.6,-1.2),
	Vector3(7.6,0.59,1.7), Vector3(11.2,0.48,2.0),
	Vector3(-4.,.56,-7.2), Vector3(4.2,.56,-6.8),
	Vector3(7.2,0.42,-2.65), Vector3(10.2,0.42,-2.65), Vector3(12.8,0.42,-2.65),
	Vector3(10.88,0.63,-8.97), Vector3(13.45,0.57,-0.3), Vector3(13.45,0.57,-2.3),
	Vector3(-5.6,.31,-1.35),Vector3(-4.2,.31,1.35),Vector3(-2.6,.31,-2.1),
	Vector3(2.8,.31,1.9),Vector3(5.3,.31,-1.35),
]

static func is_walkable(pos: Vector3) -> bool:
	var p := Vector2(pos.x, pos.z)
	# Shared by the lead actor, followers and resume checks.
	for obstacle: Vector3 in FIXTURES:
		if p.distance_squared_to(Vector2(obstacle.x,obstacle.z)) < obstacle.y*obstacle.y:
			return false
	if Passage.choice()=="" and p.distance_squared_to(Vector2(-1.4,-8.5))<.26:return false
	if Passage.choice()=="escort" and p.distance_squared_to(Vector2(9.6,-1.6))<.26:return false
	if WEST_LANDING.has_point(p):
		return true
	if _is_lantern_lit():
		if WEST_RAMP.has_point(p) or CENTER_ISLAND.has_point(p):
			return true
		if EAST_RAMP.has_point(p) or EAST_SANCTUARY.has_point(p):
			return true
		if _is_sluice_lowered():
			if Passage.raised() and (Passage.SPAN.has_point(p) or Passage.LEDGE.has_point(p)):
				return true
			if CAVERN_RAMP.has_point(p) or ICE_CAVERN.has_point(p):
				return true
	elif EAST_SANCTUARY.has_point(p) and bool(GameState.ensure_depths_state().get("frost_shortcut_open", false)):
		return true
	return false

static func get_ground_y(pos: Vector3) -> float:
	var p := Vector2(pos.x, pos.z)
	if WEST_LANDING.has_point(p):
		return 1.0
	if WEST_RAMP.has_point(p):
		var t := clampf((pos.x - (-6.2)) / 2.8, 0.0, 1.0)
		return lerpf(1.0, 0.25, t)
	if CAVERN_RAMP.has_point(p):
		var t := clampf(((-2.8) - pos.z) / 1.8, 0.0, 1.0)
		return lerpf(0.25, -0.35, t)
	if Passage.SPAN.has_point(p) or Passage.LEDGE.has_point(p):
		return Passage.height(p.x)
	if ICE_CAVERN.has_point(p):
		return -0.35
	if EAST_RAMP.has_point(p):
		var t := clampf((pos.x - 4.2) / 2.2, 0.0, 1.0)
		return lerpf(0.25, 0.45, t)
	if EAST_SANCTUARY.has_point(p):
		return 0.45
	return 0.25

static func safe_landing(pos: Vector3) -> Vector3:
	if is_walkable(pos):
		var p := pos
		p.y = get_ground_y(p)
		return p
	return Vector3(-11.8, 1.0, 0.4)

func _ready() -> void:
	_prepare_lake(9217)
	if _beacon != null and not _beacon.is_inside_tree():
		add_child(_beacon)
	# Tone down glowing materials slightly so HDR + Glow stays crisp without clipping
	_window = _glow("ffb35c", 0.92)
	_ice_light = _glow("66e5f5", 0.95)
	_ice_rock.emission_energy_multiplier = 0.35

	for i in 3:
		var surface: ShaderMaterial = [_flagstones,_shelf,_boards][i]
		surface.shader = STONE
		surface.set_shader_parameter("strata",i)
	_build_aurora_dome()
	_build_underbridge_platforms()
	_build_north_ice_cavern()
	_build_sunken_arches_backdrop()
	_build_dynamic_water()
	_build_beacon_and_road_glow()
	_build_sluice_mechanism()
	_build_sanctuary_and_shortcut()
	_shore_detail()
	_flush(self)
	_chart_path()
	sync_state(true)

func _build_aurora_dome() -> void:
	var sky := MeshInstance3D.new()
	var globe := SphereMesh.new()
	globe.radius = 96.0
	globe.height = 192.0
	var mat := ShaderMaterial.new()
	mat.shader = VISTA
	mat.set_shader_parameter("mountain", preload("res://assets/textures/cg/cg_act2_frostlake_arrival.jpg"))
	globe.material = mat
	sky.name = "UnderbridgeAuroraSky"
	sky.mesh = globe
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky)

	# Deep icy lake bed far below walkways
	var bed := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(130, 110)
	var bed_mat := _surface("", "0b1d2e")
	bed_mat.roughness = 0.92
	sheet.material = bed_mat
	bed.mesh = sheet
	bed.position = Vector3(0.0, -1.65, -4.0)
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bed)

func _build_underbridge_platforms() -> void:
	# 1. West Pier Landing (y = 1.0)
	_block(Vector3(-10.2, 0.25, 0.1), Vector3(8.4, 1.5, 5.8), _wall)
	_block(Vector3(-10.2, 0.96, 0.1), Vector3(8.5, 0.10, 5.9), _flagstones)
	_snow(Vector3(-13.4, 1.04, -2.1), Vector3(1.5, 0.24, 1.0))
	_snow(Vector3(-7.0, 1.04, 2.3), Vector3(1.4, 0.22, 0.9))
	# Pier stairs descending from surface village on far west
	for i in 6:
		var sx := -14.6 - i * 0.42
		var sy := 1.08 + i * 0.34
		_block(Vector3(sx, sy, 0.2), Vector3(0.55, 0.28, 2.8), _timber)
		_block(Vector3(sx, sy - 0.55, 0.2), Vector3(0.45, 0.95, 2.5), _rock_mat)
	# North balustrade on west landing (south stays low for camera!)
	for i in 4:
		var px := -13.6 + i * 2.15
		_block(Vector3(px, 1.48, -2.65), Vector3(0.22, 0.96, 0.22), _timber)
		_block(Vector3(px, 1.98, -2.65), Vector3(0.28, 0.12, 0.28), _brass)
	_beam(Vector3(-13.6, 1.72, -2.65), Vector3(-7.15, 1.72, -2.65), 0.08, _oak)
	_lamp(Vector3(-13.2, 2.25, -2.1))

	# 2. West Ramp & Sunken Stepping Road (x: -6.2..-3.4, y: 1.0 -> 0.25)
	for i in 5:
		var t := float(i) / 4.0
		var rx := lerpf(-6.0, -3.55, t)
		var ry := lerpf(0.95, 0.28, t)
		_block(Vector3(rx, ry - 0.52, 0.05), Vector3(0.76, 1.04, 3.2), _rock_mat)
		_block(Vector3(rx, ry - 0.01, 0.05), Vector3(0.72, 0.08, 3.0), _flagstones)

	# 3. Central Sluice Island (x: -3.4..4.2, z: -2.8..2.4, y = 0.25)
	_block(Vector3(0.4, -0.55, -0.2), Vector3(8.0, 1.6, 5.5), _rock_mat)
	_block(Vector3(0.4, 0.21, -0.2), Vector3(7.9, 0.09, 5.4), _flagstones)
	# Brass drainage conduit tracing from Sluice Wheel toward North Ice Cavern
	_beam(Vector3(-0.4, 0.28, -1.2), Vector3(-0.4, 0.28, -2.9), 0.12, _brass)
	_beam(Vector3(0.2, 0.28, -1.2), Vector3(0.2, 0.28, -2.9), 0.12, _brass)
	_lamp(Vector3(-3.1, 1.48, -2.3))
	_lamp(Vector3(3.6, 1.48, -2.3))

	# 4. East Ramp (x: 4.2..6.4, y: 0.25 -> 0.45)
	for i in 4:
		var t := float(i) / 3.0
		var rx := lerpf(4.45, 6.2, t)
		var ry := lerpf(0.27, 0.44, t)
		_block(Vector3(rx, ry - 0.45, 0.0), Vector3(0.75, 0.90, 3.2), _timber)
		_block(Vector3(rx, ry, 0.0), Vector3(0.78, 0.08, 3.25), _boards)

	# 5. East Waiting Sanctuary (x: 6.4..13.4, z: -2.8..2.8, y = 0.45)
	_block(Vector3(9.9, -0.35, 0.0), Vector3(7.4, 1.6, 5.9), _wall)
	_block(Vector3(9.9, 0.42, 0.0), Vector3(7.3, 0.08, 5.8), _boards)
	_flush(self)
	# Warm waiting shelter canopy on north edge only
	for px: float in [7.2, 10.2, 12.8]:
		_block(Vector3(px, 1.85, -2.65), Vector3(0.24, 2.8, 0.24), _timber)
		_block(Vector3(px, 3.25, -2.65), Vector3(0.32, 0.14, 0.32), _brass)
	_block(Vector3(10.0, 3.35, -2.45), Vector3(6.6, 0.22, 1.65), _dark)
	_snow(Vector3(10.0, 3.55, -2.45), Vector3(6.8, 0.24, 1.75))
	for i in 14:
		var x := 6.76+i*.495
		_beam(Vector3(x,3.43,-3.12),Vector3(x,3.22,-1.56),.107,_oak)
		if i%2==0:
			_cylinder(Vector3(x,3.09,-1.64),.068,.38+float(i%3)*.14,_ice_rock,.07,5,PI)
	for x: float in [7.2,10.2,12.8]:
		for sign_x: float in [-1.,1.]:
			_beam(Vector3(x,2.46,-2.65),Vector3(x+.65*sign_x,3.22,-2.65),.115,_oak)
		for y: float in [.61,1.06,2.86]:
			_block(Vector3(x,y,-2.65),Vector3(.29,.094,.29),_brass)
	_foreground_batch("Canopy",AABB(Vector3(6.25,.45,-3.43),Vector3(7.38,3.42,2.03)))
	_lamp(Vector3(7.5, 2.55, -2.1))
	_lamp(Vector3(12.2, 2.55, -2.1))
	_foreground_batch("PierLights",AABB(Vector3(6.85,1.87,-2.66),Vector3(6.37,1.18,1.01)))
	# Eastern Boss Gate Arch leading onto open frostlake
	for gz: float in [-2.3, -0.3]:
		_cylinder(Vector3(13.45, 1.85, gz), 0.26, 2.9, _wall, 0.9, 8)
		_cylinder(Vector3(13.45, 3.35, gz), 0.34, 0.22, _brass, 0.85, 8)
	_block(Vector3(13.45, 3.52, -1.3), Vector3(0.42, 0.32, 2.6), _wall)
	_cylinder(Vector3(13.45, 3.85, -1.3), 0.18, 0.42, _ice_light, 0.25, 6)

	_foreground_batch("IceGate",AABB(Vector3(13.03,.45,-2.72),Vector3(.83,3.73,2.83)))
	# Low submerged bridge stumps along south side (strictly below y = -0.05)
	for sx: float in [-11.5, -5.0, 1.5, 8.2, 13.5]:
		_cylinder(Vector3(sx, -0.78, 4.8), 0.62, 1.35, _rock_mat, 0.86, 8)
		_snow(Vector3(sx, -0.10, 4.8), Vector3(0.95, 0.18, 0.92))

func _build_north_ice_cavern() -> void:
	# North ramp down from sluice island (z: -2.8 -> -4.6, y: 0.25 -> -0.35)
	for i in 4:
		var t := float(i) / 3.0
		var rz := lerpf(-2.95, -4.45, t)
		var ry := lerpf(0.22, -0.34, t)
		_block(Vector3(0.1, ry - 0.50, rz), Vector3(4.5, 1.0, 0.65), _rock_mat)
		_block(Vector3(0.1, ry - 0.01, rz), Vector3(4.3, 0.08, 0.62), _flagstones)

	# Cavern floor (y = -0.35)
	_block(Vector3(0.1, -0.92, -7.7), Vector3(11.6, 1.14, 6.6), _rock_mat)
	_block(Vector3(0.1, -0.38, -7.7), Vector3(11.3, 0.08, 6.4), _shelf)

	# Dramatic arched icy cavern walls along north/west/east perimeter (open on south)
	for i in 9:
		var cx := -6.2 + i * 1.58
		var h := _rng.randf_range(3.2, 4.8)
		_rock(Vector3(cx, h * 0.35 - 0.4, -11.4), Vector3(1.55, h * 0.72, 1.45))
		_snow(Vector3(cx, h * 0.68 - 0.2, -11.2), Vector3(1.8, 0.55, 1.4))
		if i % 2 == 0:
			_cylinder(Vector3(cx, 0.65, -10.9), 0.22, 1.85, _ice_rock, 0.18, 6, _rng.randf_range(-0.18, 0.18))
	_flush(self)
	for side: float in [-1.0, 1.0]:
		for j in 4:
			var cz := (-5.6 if side > 0.0 else -4.8) - j * 1.65
			if side>0 and absf(cz+8.82)<1.4:continue
			var h := .44 if side>0 and j==1 else 1.1+_rng.randf()*.75
			_rock(Vector3(side*6.58,h*.34-.24,cz),Vector3(1.02,h,1.27))
			_rock(Vector3(side*6.42,.06,cz+.47),Vector3(.6,.74,.71))
			_snow(Vector3(side*6.58,h*.78-.21,cz),Vector3(1.25,.21,1.38))
			_cylinder(Vector3(side*5.92,h*.2-.25,cz),.145,h*.61,_ice_rock,.12,6,side*.22)
		_foreground_batch("RidgeWall" if side>0 else "WestWall",AABB(Vector3(5.68 if side>0 else -7.88,-.6,-11.6),Vector3(2.2,2.75,7.5)))

	# Cavern ambient cool light (restrained so crystals read clearly)
	_light(Vector3(0.1, 2.2, -7.8), Color("7de8ff"), 11.5, 1.35)

func _build_sunken_arches_backdrop() -> void:
	# Monumental sunken causeway stone arches rising in the northern lake behind the cavern
	for i in 5:
		var ax := -15.0 + i * 7.5
		var az := -15.8 - absf(ax) * 0.14
		var h := 5.6 - absf(ax) * 0.08
		_cylinder(Vector3(ax, h * 0.5 - 1.2, az), 0.95, h + 1.2, _wall, 0.85, 8)
		_cylinder(Vector3(ax, h - 0.15, az), 1.08, 0.32, _blue, 0.92, 8)
		_snow(Vector3(ax, h + 0.12, az), Vector3(1.4, 0.35, 1.4))
		if i < 4:
			var next_ax := ax + 7.5
			var next_az := -15.8 - absf(next_ax) * 0.14
			for s in 8:
				var u0 := float(s) / 8.0
				var u1 := float(s + 1) / 8.0
				var p0 := Vector3(lerpf(ax, next_ax, u0), h - 1.5 + sin(u0 * PI) * 1.65, lerpf(az, next_az, u0))
				var p1 := Vector3(lerpf(ax, next_ax, u1), h - 1.5 + sin(u1 * PI) * 1.65, lerpf(az, next_az, u1))
				_beam(p0, p1, 0.42, _wall)
	# Distant northern pine treeline silhouettes
	for i in 22:
		var fx := -28.0 + i * 2.65
		_fir(Vector3(fx, -0.6, -24.5 - _rng.randf_range(0.0, 5.0)), _rng.randf_range(3.0, 5.8))

func _build_dynamic_water() -> void:
	_water_plane = MeshInstance3D.new()
	_water_plane.name = "TidalWaterPlane"
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(56.0, 42.0)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/submerged_water.gdshader")
	mesh.material = mat
	_water_plane.mesh = mesh
	_water_plane.position = Vector3(0.0, 0.16, -5.5)
	_water_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_water_plane)

func _build_beacon_and_road_glow() -> void:
	# Beacon pedestal at West Landing (-7.6, 1.0, -0.6)
	var base := Vector3(-7.6, 1.0, -0.6)
	_cylinder(base + Vector3.UP * 0.55, 0.36, 1.1, _wall, 0.82, 8)
	_cylinder(base + Vector3.UP * 1.16, 0.44, 0.14, _brass, 0.9, 8)
	_beacon_orb = MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.28
	sp.height = 0.56
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color("5f7c92")
	smat.emission_enabled = true
	smat.emission = Color("ffc869")
	smat.emission_energy_multiplier = 0.25
	sp.material = smat
	_beacon_orb.mesh = sp
	_beacon_orb.position = base + Vector3.UP * 1.52
	add_child(_beacon_orb)

	_beacon_light = _light(base + Vector3.UP * 1.75, Color("ffd27d"), 8.5, 0.6)

	# Submerged guiding lantern markers along the sunken stepping road & east ramp
	for p: Vector3 in [
		Vector3(-5.6, 0.92, -1.35),
		Vector3(-4.2, 0.48, 1.35),
		Vector3(-2.6, 0.30, -2.1),
		Vector3(2.8, 0.30, 1.9),
		Vector3(5.3, 0.40, -1.35),
	]:
		var m := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.123
		cyl.bottom_radius = 0.13
		cyl.height = 0.29
		cyl.radial_segments = 6
		_cylinder(p+Vector3.UP*.055,.183,.136,_iron,.89,8)
		_cylinder(p+Vector3.UP*.41,.205,.12,_iron,.19,8)
		_cylinder(p+Vector3.UP*.475,.054,.066,_brass,.95,6)
		for i in 4:
			var strut := p+Vector3.RIGHT.rotated(Vector3.UP,i*PI*.5)*.136
			_beam(strut+Vector3.UP*.08,strut+Vector3.UP*.39,.032,_brass)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("3a5d74")
		mat.emission_enabled = true
		mat.emission = Color("6ae8ff")
		mat.emission_energy_multiplier = 0.15
		cyl.material = mat
		m.mesh = cyl
		m.position = p + Vector3.UP * 0.22
		add_child(m)
		_road_lights.append(m)
		var l := _light(p + Vector3.UP * 0.65, Color("7ee8ff"), 4.6, 0.15)
		_road_omnis.append(l)

func _build_sluice_mechanism() -> void:
	var hub := Vector3(-0.4, 0.25, -1.2)
	_block(hub + Vector3.UP * 0.46, Vector3(0.76, 0.92, 0.56), _iron)
	_block(hub + Vector3.UP * 0.95, Vector3(0.84, 0.10, 0.64), _brass)
	_sluice_wheel = Node3D.new()
	_sluice_wheel.position = hub + Vector3(0.0, 0.66, 0.36)
	add_child(_sluice_wheel)
	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.28
	torus.outer_radius = 0.36
	torus.material = _brass
	rim.mesh = torus
	rim.rotation.x = PI * 0.5
	_sluice_wheel.add_child(rim)
	for i in 4:
		var spk := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.64, 0.06, 0.06)
		bm.material = _brass
		spk.mesh = bm
		spk.rotation.z = float(i) * PI * 0.25
		_sluice_wheel.add_child(spk)

	# Low sliding sluice weir at north cavern entry (drops cleanly downward when lowered)
	_sluice_gate = Node3D.new()
	_sluice_gate.position = Vector3(0.1, 0.12, -2.92)
	add_child(_sluice_gate)
	var weir := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(4.1, 0.72, 0.24)
	wm.material = _iron
	weir.mesh = wm
	_sluice_gate.add_child(weir)

func _build_sanctuary_and_shortcut() -> void:
	# Keep a winch in reach before the ladder drops. It owns a collision
	# footprint even when stowed, so the player always sees the obstruction.
	_flush(self)
	var dock := Vector3(11.2,.45,2.18)
	for side: float in [-1.,1.]:
		var foot := dock+Vector3.RIGHT*side*.49
		_block(foot+Vector3.UP*.38,Vector3(.13,.76,.16),_timber)
		_block(foot+Vector3.UP*.77,Vector3(.19,.09,.21),_brass)
		_block(foot+Vector3.UP*.84,Vector3(.21,.06,.24),_powder)
		_beam(foot+Vector3.UP*.65,foot+Vector3.BACK*.48,.09,_iron)
	_block(dock+Vector3.UP*.65,Vector3(1.23,.14,.20),_iron)
	var latch := dock+Vector3(.0,.36,.16)
	_beam(latch+Vector3.UP*.19,latch+Vector3.UP*.35,.043,_brass)
	for i in 10:
		var a := TAU*i/10.
		var b := TAU*(i+1)/10.
		_beam(latch+Vector3(cos(a),sin(a),0)*.19,latch+Vector3(cos(b),sin(b),0)*.19,.055,_window)
	_flush(self)
	_shortcut_ladder = Node3D.new()
	_shortcut_ladder.name = "FerryLadder"
	_shortcut_ladder.position = dock+Vector3(0,.07,.54)
	_shortcut_ladder.rotation.x = -1.14
	add_child(_shortcut_ladder)
	for side: float in [-.34,.34]:
		_beam(Vector3(side,0,0),Vector3(side,-2.35,0),.075,_oak)
	for r in 7:
		var p := Vector3(0,-.19-r*.34,0.)
		_block(p,Vector3(.85,.094,.13),_timber)
		_block(p+Vector3(0,.019,.068),Vector3(.84,.054,.019),_powder)
		for side: float in [-.34,.34]:
			_block(p+Vector3.RIGHT*side,Vector3(.08,.135,.15),_brass)
	_flush(_shortcut_ladder)

func sync_state(instant: bool = false) -> void:
	var lit := _is_lantern_lit()
	var lowered := _is_sluice_lowered()
	var shortcut := bool(GameState.ensure_depths_state().get("frost_shortcut_open", false))

	if _beacon_orb != null:
		var smat := (_beacon_orb.mesh as SphereMesh).material as StandardMaterial3D
		smat.albedo_color = Color("ffe6a0") if lit else Color("5f7c92")
		smat.emission_energy_multiplier = 1.15 if lit else 0.18
	if _beacon_light != null:
		_beacon_light.light_energy = 2.2 if lit else 0.45

	for m: MeshInstance3D in _road_lights:
		var mat := (m.mesh as CylinderMesh).material as StandardMaterial3D
		mat.albedo_color = Color("8ef2ff") if lit else Color("344b5e")
		mat.emission_energy_multiplier = 0.56 if lit else 0.09
	for l: OmniLight3D in _road_omnis:
		l.light_energy = 1.35 if lit else 0.10

	_water_y_target = -0.88 if lowered else 0.16
	var gate_target_y := -0.95 if lowered else 0.12
	_chart_post.visible = Passage.choice()=="treasure" and not Passage.raised()
	_ridge.visible = Passage.raised()
	if _water_motion:_water_motion.kill()
	if instant:
		if _water_plane: _water_plane.position.y = _water_y_target
		if _sluice_gate: _sluice_gate.position.y = gate_target_y
	elif _water_plane and absf(_water_plane.position.y-_water_y_target)>.05:
		_water_motion = create_tween().set_parallel()
		_water_motion.tween_property(_water_plane,"position:y",_water_y_target,1.35).set_trans(Tween.TRANS_SINE)
		_water_motion.tween_property(_sluice_gate,"position:y",gate_target_y,0.95).set_trans(Tween.TRANS_SINE)
		_water_motion.tween_property(_sluice_wheel,"rotation:z",_sluice_wheel.rotation.z+TAU,0.95).set_trans(Tween.TRANS_SINE)

	if _shortcut_ladder != null:
		var length_scale := 1. if shortcut else .26
		if _ladder_motion:_ladder_motion.kill()
		if instant:
			_shortcut_ladder.scale.y = length_scale
		else:
			_ladder_motion = _shortcut_ladder.create_tween()
			_ladder_motion.tween_property(_shortcut_ladder,"scale:y",length_scale,.52).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

func _foreground_batch(id: String, bounds: AABB) -> void:
	var root := Node3D.new()
	root.name=id
	add_child(root)
	_flush(root)
	_foreground.append({"root":root,"bounds":bounds})

func _process(delta: float) -> void:
	_animate_lake(delta)
	var camera := get_viewport().get_camera_3d()
	if camera and _hero:
		var target := _hero.global_position+Vector3.UP*.8
		for batch: Dictionary in _foreground:
			var bounds: AABB = batch.bounds
			var blocked: bool = bounds.grow(.4).intersects_segment(camera.global_position,target)!=null
			# Cut away near-field roofs even when the ray just skims the eaves.
			if batch.root.name in [&"Canopy",&"PierLights"] and _hero.global_position.z < -4.5:
				blocked = blocked or (bounds.grow(1.8).intersects_segment(camera.global_position,target)!=null and camera.global_position.z>-3.5)
			batch.root.visible = not blocked
	if _water_plane != null and (not _water_motion or not _water_motion.is_running()):
		_water_plane.position.y = lerpf(_water_plane.position.y, _water_y_target + sin(_time * 1.4) * 0.018, clampf(delta * 2.5, 0.0, 1.0))

func _shore_detail() -> void:
	var slate := _surface("stone_wall","364357",.51)
	var salt := _surface("stone_wall","8399a8",.44)
	var copper := _surface("wood_plank","57827d",.37)
	# Chipped retaining walls and snow aprons stop short of the walkable path.
	for segment: Vector4 in [Vector4(-14.2,-6.2,2.91,1.),Vector4(-3.55,4.31,2.56,.25),Vector4(6.2,13.6,2.97,.45),Vector4(-5.54,-2.23,-4.44,-.35),Vector4(2.4,5.7,-4.44,-.35)]:
		var x := segment.x
		while x<segment.y:
			var w := minf(segment.y-x+0.02,_rng.randf_range(.54,1.17))
			var top := segment.w + _rng.randf_range(-.07,.026)
			var at := Vector3(x+w*.5,top,segment.z+_rng.randf_range(-.04,.08))
			_block(at-Vector3.UP*.28,Vector3(w-.012,.53,.36),salt if x>3 else slate)
			if _rng.randf()<.67:_snow(at,Vector3(w*1.46,.09+_rng.randf()*.14,.38))
			_block(at-Vector3.UP*.64,Vector3(w*.95,.24,.47),slate)
			if _rng.randf()<.53:
				_cylinder(at+Vector3(.05,-.24,.21),.059,.48,_ice_rock,.07,5,PI)
			x+=w
	# Mooring rings and distinct groups of bolts on the lock, with a short rail.
	for side: float in [-1.,1.]:
		var base := Vector3(-.4+side*.58,.25,-1.22)
		_block(base+Vector3.UP*.31,Vector3(.16,.62,.49),copper)
		_cylinder(base+Vector3.UP*.66,.156,.12,_brass,.94,8)
		_beam(base+Vector3.UP*.42,base+Vector3(.0,.1,-1.56),.12,_iron)
		for j in 4:
			_block(base+Vector3(.0,.12,-.4*j),Vector3(.23,.13,.084),_brass)
	# Pier lamp cage with a peaked metal hood.
	var lamp := Vector3(-7.6,1.,-.6)
	for j in 6:
		var axis := Vector3.RIGHT.rotated(Vector3.UP,TAU*j/6.)
		_beam(lamp+axis*.35+Vector3.UP*1.19,lamp+axis*.30+Vector3.UP*1.89,.055,_iron)
	_cylinder(lamp+Vector3.UP*1.90,.47,.095,copper,.94,8)
	_cylinder(lamp+Vector3.UP*2.06,.54,.29,_iron,.2,8)
	_cylinder(lamp+Vector3.UP*2.22,.11,.11,_brass,.58,8)
	for j in 40:
		var x := _rng.randf_range(-5.2,5.3)
		var z := -10.82+_rng.randf_range(-.10,.25)
		var h := _rng.randf_range(.25,1.8)
		_cylinder(Vector3(x,h*.5-.36,z),.075+h*.07,h,salt if j%3==1 else _ice_rock,.05,5,_rng.randf_range(-.31,.31))
	for x: float in [-3.15,3.5]:
		var p := Vector3(x,.25,-2.38)
		_cylinder(p+Vector3.UP*.56,.11,1.12,_timber,.85,8)
		_cylinder(p+Vector3.UP*.84,.14,.14,_brass,.93,8)
	# The supporting timbers of the old ferry, half-buried against the cave wall.
	for i in 7:
		var x := -1.97+float(i)*.64
		var up := .37+pow(x*.48,2.)*.52
		_beam(Vector3(x,-.33,-10.36),Vector3(x,up,-10.02),.115,_timber)
		if i>0:
			var prior := .37+pow((x-.64)*.48,2.)*.52
			_beam(Vector3(x-.64,prior,-10.02),Vector3(x,up,-10.02),.14,_oak)

func _chart_path() -> void:
	_chart_post.name = "ChartBearing"
	_ridge.name = "EastIceRidge"
	add_child(_chart_post)
	add_child(_ridge)
	var pin := Passage.MARK+Vector3(0,0,-.76)
	_cylinder(pin+Vector3.UP*.44,.09,.9,_timber,.88,8)
	_beam(pin+Vector3(-.36,.78,0),pin+Vector3(.43,.78,0),.11,_brass)
	_cylinder(pin+Vector3.UP*1.06,.15,.34,_window,.6,6)
	_flush(_chart_post)
	for i in 12:
		var x := 5.72+float(i)*.355
		var top := Passage.height(x)
		_block(Vector3(x,top-.35,-8.72),Vector3(.37,.70,2.03),_shelf)
		for sign_z: float in [-1.,1.]:
			var rim := Vector3(x,top,-8.72+sign_z*.99)
			_snow(rim,Vector3(.48,.13,.21))
			if i%3==0:
				_cylinder(rim+Vector3.UP*.12,.08,.28,_ice_light,.67,5)
	_block(Vector3(11.17,-.40,-8.85),Vector3(2.93,1.04,3.26),_shelf)
	for i in 17:
		var a := TAU*i/17.
		var direction := Vector3(cos(a),0,sin(a))
		if direction.x<-.45 and absf(direction.z)<.63:continue
		var point := Vector3(11.17,-.24,-8.85)+direction*1.56
		_rock(point,Vector3(.50,.63,.58))
		_snow(point+Vector3.UP*.36,Vector3(.63,.19,.63))
		if direction.z<-.3:
			_cylinder(point+Vector3.UP*.67,.09+float(i%3)*.035,.8+float(i%4)*.21,_ice_rock,.06,5)
	var p := Passage.BELL
	_cylinder(p+Vector3.UP*.13,.56,.26,_wall,.92,8)
	_cylinder(p+Vector3.UP*.3,.49,.085,_brass,.96,8)
	for sign_x: float in [-1.,1.]:
		var foot := p+Vector3(sign_x*.39,.34,0.)
		_beam(foot,foot+Vector3.UP*1.31,.125,_oak)
	_beam(p+Vector3(-.68,1.69,0),p+Vector3(.68,1.69,0),.16,_iron)
	_cylinder(p+Vector3.UP*1.12,.35,.91,_brass,.35,12)
	_cylinder(p+Vector3.UP*.66,.41,.105,_window,.96,12)
	_cylinder(p+Vector3.UP*.5,.075,.21,_iron,1.,8)
	for i in 9:
		var n := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/9.)
		_beam(p+n*.32+Vector3.UP*.73,p+n*.175+Vector3.UP*1.51,.032,_iron)
	for y: float in [.78,1.35]:
		_cylinder(p+Vector3.UP*y,.36-(y-.78)*.23,.048,_window,.95,12)
	_snow(p+Vector3.UP*1.79,Vector3(1.39,.16,.35))
	_flush(_ridge)

# Local coordinates keep each lid hinged at the back. Flush the two sets
# separately so a restored save opens the same prop without replacing meshes.
func fit_coffer(base: Node3D, small: bool, opened: bool) -> void:
	var box := Node3D.new()
	box.name = "Hull"
	if small:box.scale = Vector3.ONE*.83
	base.add_child(box)
	_block(Vector3(0,.215,0),Vector3(1.01,.36,.62),_dark)
	for row in 3:
		_block(Vector3(0,.101+.125*row,0),Vector3(1.04,.112,.65),_timber if row!=1 else _oak)
	for x: float in [-.405,.405]:
		_block(Vector3(x,.24,0),Vector3(.088,.44,.69),_iron)
		for y: float in [.11,.32]:
			_block(Vector3(x,y,.35),Vector3(.048,.05,.031),_brass)
	for y: float in [.053,.418]:
		_block(Vector3(0,y,0),Vector3(1.10,.061,.69),_brass)
	_block(Vector3(0,.453,0),Vector3(.91,.026,.54),_dark)
	_flush(box)
	var lid := Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0,.47,-.35)
	box.add_child(lid)
	for i in 5:
		var h := .062 + .102*sin(i*PI/4.)
		_block(Vector3(0,h*.5,.07+i*.14),Vector3(1.08,h,.137),_oak if i%2 else _timber)
		for x: float in [-.405,.405]:
			_block(Vector3(x,h,.07+i*.14),Vector3(.095,.044,.151),_brass)
	_block(Vector3(0,-.04,.70),Vector3(.183,.21,.055),_iron)
	_block(Vector3(0,-.033,.736),Vector3(.085,.101,.031),_window)
	_snow(Vector3(-.27,.177,.28),Vector3(.55,.09,.37))
	_flush(lid)
	if opened:lid.rotation.x = -1.36

func open_coffer(base: Node3D) -> void:
	var lid := base.get_node("Hull/Lid") as Node3D
	lid.create_tween().tween_property(lid,"rotation:x",-1.36,.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func fit_ore(base: Node3D, harvested: bool) -> void:
	var deposit := Node3D.new()
	deposit.name = "Crystals"
	base.add_child(deposit)
	var color := _surface("stone_wall","276a98",.86)
	var gleam := _glow("70cbbb",.29)
	for i in 5:
		var t := 0. if i==0 else TAU*float(i-1)/4.+.35
		var contact := Vector3(cos(t),0.,sin(t))*(.0 if i==0 else .28)
		_rock(contact,Vector3(.23,.15,.24))
	_flush(base)
	for i in 5:
		var a := float(i)*2.39
		var h := 1.09 if i==0 else .36+float(i)*.096
		var foot := Vector3(cos(a),0.,sin(a))*(.0 if i==0 else .29)
		var tilt := -.09 if i==0 else foot.x*1.39
		var r := .19 if i==0 else .12
		var axis := Vector3(sin(tilt),cos(tilt),0.)
		_cylinder(foot+axis*h*.36,r,h*.72,color,.86,5,tilt)
		_cylinder(foot+axis*h*.86,r*.86,h*.28,gleam,.03,5,tilt)
		_beam(foot+Vector3.BACK*r+axis*h*.12,foot+Vector3.BACK*r*.86+axis*h*.72,.023,gleam)
	_flush(deposit)
	deposit.visible = not harvested
