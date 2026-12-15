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
var _water_y_target: float = 0.16

static func _is_lantern_lit() -> bool:
	var st := GameState.ensure_depths_state()
	return bool(st.get("frost_lantern_lit", false)) or bool(GameState.flags.get("causeway_lit", false))

static func _is_sluice_lowered() -> bool:
	var st := GameState.ensure_depths_state()
	return bool(st.get("frost_sluice_lowered", false))

static func is_walkable(pos: Vector3) -> bool:
	var p := Vector2(pos.x, pos.z)
	if WEST_LANDING.has_point(p):
		return true
	if _is_lantern_lit():
		if WEST_RAMP.has_point(p) or CENTER_ISLAND.has_point(p):
			return true
		if EAST_RAMP.has_point(p) or EAST_SANCTUARY.has_point(p):
			return true
		if _is_sluice_lowered():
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

	_build_aurora_dome()
	_build_underbridge_platforms()
	_build_north_ice_cavern()
	_build_sunken_arches_backdrop()
	_build_dynamic_water()
	_build_beacon_and_road_glow()
	_build_sluice_mechanism()
	_build_sanctuary_and_shortcut()
	_flush(self)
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
	_block(Vector3(-10.2, 0.96, 0.1), Vector3(8.5, 0.10, 5.9), _blue)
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
		_block(Vector3(rx, ry - 0.01, 0.05), Vector3(0.72, 0.08, 3.0), _blue)

	# 3. Central Sluice Island (x: -3.4..4.2, z: -2.8..2.4, y = 0.25)
	_block(Vector3(0.4, -0.55, -0.2), Vector3(8.0, 1.6, 5.5), _rock_mat)
	_block(Vector3(0.4, 0.21, -0.2), Vector3(7.9, 0.09, 5.4), _blue)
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
		_block(Vector3(rx, ry, 0.0), Vector3(0.78, 0.08, 3.25), _oak)

	# 5. East Waiting Sanctuary (x: 6.4..13.4, z: -2.8..2.8, y = 0.45)
	_block(Vector3(9.9, -0.35, 0.0), Vector3(7.4, 1.6, 5.9), _wall)
	_block(Vector3(9.9, 0.42, 0.0), Vector3(7.3, 0.08, 5.8), _timber)
	# Warm waiting shelter canopy on north edge only
	for px: float in [7.2, 10.2, 12.8]:
		_block(Vector3(px, 1.85, -2.65), Vector3(0.24, 2.8, 0.24), _timber)
		_block(Vector3(px, 3.25, -2.65), Vector3(0.32, 0.14, 0.32), _brass)
	_block(Vector3(10.0, 3.35, -2.45), Vector3(6.6, 0.22, 1.65), _dark)
	_snow(Vector3(10.0, 3.55, -2.45), Vector3(6.8, 0.24, 1.75))
	_lamp(Vector3(7.5, 2.55, -2.1))
	_lamp(Vector3(12.2, 2.55, -2.1))
	# Eastern Boss Gate Arch leading onto open frostlake
	for gz: float in [-2.3, -0.3]:
		_cylinder(Vector3(13.45, 1.85, gz), 0.26, 2.9, _wall, 0.9, 8)
		_cylinder(Vector3(13.45, 3.35, gz), 0.34, 0.22, _brass, 0.85, 8)
	_block(Vector3(13.45, 3.52, -1.3), Vector3(0.42, 0.32, 2.6), _wall)
	_cylinder(Vector3(13.45, 3.85, -1.3), 0.18, 0.42, _ice_light, 0.25, 6)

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
		_block(Vector3(0.1, ry - 0.01, rz), Vector3(4.3, 0.08, 0.62), _blue)

	# Cavern floor (y = -0.35)
	_block(Vector3(0.1, -0.92, -7.7), Vector3(11.6, 1.14, 6.6), _rock_mat)
	_block(Vector3(0.1, -0.38, -7.7), Vector3(11.3, 0.08, 6.4), _ice_rock)

	# Dramatic arched icy cavern walls along north/west/east perimeter (open on south)
	for i in 9:
		var cx := -6.2 + i * 1.58
		var h := _rng.randf_range(3.2, 4.8)
		_rock(Vector3(cx, h * 0.35 - 0.4, -11.4), Vector3(1.55, h * 0.72, 1.45))
		_snow(Vector3(cx, h * 0.68 - 0.2, -11.2), Vector3(1.8, 0.55, 1.4))
		if i % 2 == 0:
			_cylinder(Vector3(cx, 0.65, -10.9), 0.22, 1.85, _ice_rock, 0.18, 6, _rng.randf_range(-0.18, 0.18))
	for side: float in [-1.0, 1.0]:
		for j in 4:
			var cz := (-5.6 if side > 0.0 else -4.8) - j * 1.65
			var rw := 1.15 if side > 0.0 else 1.35
			_rock(Vector3(side * 6.45, 0.95, cz), Vector3(rw, 2.35, 1.45))
			_cylinder(Vector3(side * 5.75, 0.35, cz), 0.18, 1.25, _ice_rock, 0.22, 6, side * 0.22)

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
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.11, 0.36, 0.52, 0.80)
	mat.roughness = 0.14
	mat.metallic = 0.20
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color("164b68")
	mat.emission_energy_multiplier = 0.32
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
		cyl.top_radius = 0.14
		cyl.bottom_radius = 0.18
		cyl.height = 0.42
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
	# Shortcut rope-and-timber pier ladder on East Sanctuary south-east corner
	_shortcut_ladder = Node3D.new()
	_shortcut_ladder.position = Vector3(11.2, 0.45, 2.2)
	add_child(_shortcut_ladder)
	for side: float in [-0.42, 0.42]:
		var rail := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.09, 2.2, 0.09)
		bm.material = _oak
		rail.mesh = bm
		rail.position = Vector3(side, 0.95, 0.0)
		rail.rotation.x = -0.26
		_shortcut_ladder.add_child(rail)
	for r in 6:
		var rung := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.86, 0.07, 0.09)
		rm.material = _brass
		rung.mesh = rm
		rung.position = Vector3(0.0, 0.22 + r * 0.34, -0.09 * r)
		_shortcut_ladder.add_child(rung)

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
		mat.emission_energy_multiplier = 0.95 if lit else 0.12
	for l: OmniLight3D in _road_omnis:
		l.light_energy = 1.35 if lit else 0.10

	_water_y_target = -0.88 if lowered else 0.16
	var gate_target_y := -0.95 if lowered else 0.12
	if instant:
		if _water_plane: _water_plane.position.y = _water_y_target
		if _sluice_gate: _sluice_gate.position.y = gate_target_y
	else:
		if _water_plane:
			create_tween().tween_property(_water_plane, "position:y", _water_y_target, 1.35).set_trans(Tween.TRANS_SINE)
		if _sluice_gate:
			create_tween().tween_property(_sluice_gate, "position:y", gate_target_y, 0.95).set_trans(Tween.TRANS_SINE)
		if _sluice_wheel:
			create_tween().tween_property(_sluice_wheel, "rotation:z", _sluice_wheel.rotation.z + TAU, 0.95).set_trans(Tween.TRANS_SINE)

	if _shortcut_ladder != null:
		_shortcut_ladder.visible = shortcut

func _process(delta: float) -> void:
	_animate_lake(delta)
	if _water_plane != null:
		_water_plane.position.y = lerpf(_water_plane.position.y, _water_y_target + sin(_time * 1.4) * 0.018, clampf(delta * 2.5, 0.0, 1.0))
