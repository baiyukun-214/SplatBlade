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

var _catwalk_node: Node3D
var _chamber_door: Node3D
var _winch_wheel: Node3D
var _bells: Array[Node3D] = []
var _wind_ribbons: Array[MeshInstance3D] = []
var _wind_phase_mode: String = "calm" # "calm" | "warn" | "gale"
var _gallery_time: float = 0.0

static func is_catwalk_linked() -> bool:
	return bool(GameState.ensure_depths_state().get("rift_catwalk_linked", false))

static func is_in_wind_corridor(pos: Vector3) -> bool:
	var p := Vector2(pos.x, pos.z)
	return WIND_CORRIDOR.has_point(p) or WEST_RAMP.has_point(p) or EAST_RAMP.has_point(p)

static func is_in_shelter(pos: Vector3) -> bool:
	var p := Vector2(pos.x, pos.z)
	return SHELTER_ALCOVE.has_point(p) or CATWALK_BYPASS.has_point(p) or WEST_DECK.has_point(p) or EAST_WINCH.has_point(p) or SECRET_CHAMBER.has_point(p)

static func is_walkable(pos: Vector3) -> bool:
	var p := Vector2(pos.x, pos.z)
	if WEST_DECK.has_point(p) or WEST_RAMP.has_point(p) or WIND_CORRIDOR.has_point(p):
		return true
	if SHELTER_ALCOVE.has_point(p) or EAST_RAMP.has_point(p) or EAST_WINCH.has_point(p):
		return true
	if is_catwalk_linked():
		if CATWALK_BYPASS.has_point(p) or CHAMBER_RAMP.has_point(p) or SECRET_CHAMBER.has_point(p):
			return true
	return false

static func get_ground_y(pos: Vector3) -> float:
	var p := Vector2(pos.x, pos.z)
	if WEST_DECK.has_point(p):
		return 0.85
	if WEST_RAMP.has_point(p):
		var t := clampf((pos.x - (-6.0)) / 2.0, 0.0, 1.0)
		return lerpf(0.85, 0.30, t)
	if CATWALK_BYPASS.has_point(p):
		var t := clampf((pos.x - (-8.0)) / 16.4, 0.0, 1.0)
		return lerpf(0.85, 0.45, t)
	if EAST_RAMP.has_point(p):
		var t := clampf((pos.x - 4.8) / 1.4, 0.0, 1.0)
		return lerpf(0.30, 0.45, t)
	if EAST_WINCH.has_point(p):
		return 0.45
	if CHAMBER_RAMP.has_point(p):
		var t := clampf(((-3.0) - pos.z) / 1.6, 0.0, 1.0)
		return lerpf(0.45, 0.65, t)
	if SECRET_CHAMBER.has_point(p):
		return 0.65
	return 0.30

static func safe_landing(pos: Vector3) -> Vector3:
	if is_walkable(pos):
		var p := pos
		p.y = get_ground_y(p)
		return p
	return Vector3(-11.4, 0.85, 0.4)

func _ready() -> void:
	_heavens()
	_meridian(Vector3(0.5, 2.2, -23.5), 14.5)
	_build_gallery_masonry()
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
	_rim(Vector3(-9.8, 0.90, -2.75), 7.6, true)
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
	_lantern(Vector3(-12.6, 2.15, -1.9), 1.0, amber)

	# 2. West Ramp (x: -6.0..-4.0, y: 0.85 -> 0.30)
	for i in 4:
		var t := float(i) / 3.0
		var rx := lerpf(-5.8, -4.15, t)
		var ry := lerpf(0.82, 0.32, t)
		_block(Vector3(rx, ry - 0.48, 0.0), Vector3(0.68, 0.96, 3.3), slate)
		_block(Vector3(rx, ry - 0.01, 0.0), Vector3(0.66, 0.07, 3.2), marble)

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
		_block(Vector3(rx, ry - 0.01, 0.0), Vector3(0.62, 0.07, 3.2), marble)

	# 5. East Winch Platform (x: 6.2..12.8, y=0.45)
	_block(Vector3(9.5, -0.30, -0.1), Vector3(7.0, 1.5, 6.1), slate)
	_block(Vector3(9.5, 0.42, -0.1), Vector3(6.9, 0.08, 6.0), paving)
	for i in 4:
		_rock(Vector3(7.0 + i * 1.7, -1.65, -0.2), Vector3(1.2, -_rng.randf_range(2.2, 3.8), 1.3))
	_pillar(Vector3(12.5, 0.45, -2.5), 0.42, 3.8, false)
	_pillar(Vector3(6.6, 0.45, -2.6), 0.38, 3.2, true)
	_lantern(Vector3(7.2, 1.78, -2.2), 0.95, opal)
	_lantern(Vector3(11.8, 1.78, -2.2), 0.95, amber)

func _build_hanging_bells() -> void:
	# Three giant underside bronze bells aligned from west deck into the gale corridor
	var bell_xs := [-10.4, -7.2, -3.2]
	for i in bell_xs.size():
		var bx := float(bell_xs[i])
		var top_y := 3.95 if i < 2 else 3.45
		var pivot := Node3D.new()
		pivot.name = "HangingBell_%d" % i
		pivot.position = Vector3(bx, top_y, -2.45)
		add_child(pivot)
		# Support bracket arm from north edge
		_block(Vector3(bx, top_y * 0.5 + 0.35, -2.75), Vector3(0.32, top_y - 0.4, 0.32), dark)
		_beam(Vector3(bx, top_y, -2.75), Vector3(bx, top_y, -2.35), 0.14, bronze)

		var body := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.24
		cyl.bottom_radius = 0.46
		cyl.height = 0.78
		cyl.radial_segments = 12
		cyl.material = bronze
		body.mesh = cyl
		body.position = Vector3(0.0, -0.58, 0.0)
		pivot.add_child(body)

		var rim := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.38
		torus.outer_radius = 0.48
		torus.material = gold
		rim.mesh = torus
		rim.position = Vector3(0.0, -0.94, 0.0)
		pivot.add_child(rim)

		var clapper := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.11
		sph.height = 0.22
		sph.material = opal
		clapper.mesh = sph
		clapper.position = Vector3(0.0, -1.04, 0.0)
		pivot.add_child(clapper)

		_bells.append(pivot)

func _build_windbreak_shelter() -> void:
	# North alcove (x: -2.0..1.8, z: -3.5..-1.6, y=0.30) shielded by curved bronze & marble wind baffle
	_block(Vector3(-0.1, -0.22, -2.6), Vector3(4.2, 1.04, 2.2), slate)
	_block(Vector3(-0.1, 0.27, -2.6), Vector3(4.1, 0.07, 2.1), marble)
	# East-facing thick windbreak bastion that physically blocks east->west gales!
	_block(Vector3(1.95, 1.42, -2.55), Vector3(0.45, 2.25, 2.15), dark)
	_block(Vector3(1.95, 1.42, -2.55), Vector3(0.52, 0.18, 2.22), bronze)
	# North back wall of shelter
	_block(Vector3(-0.1, 1.42, -3.65), Vector3(4.4, 2.25, 0.36), slate)
	_block(Vector3(-0.1, 2.58, -3.62), Vector3(4.6, 0.16, 0.44), bronze)
	_lantern(Vector3(-0.1, 2.1, -3.25), 0.92, amber)

func _build_winch_and_dynamic_catwalk() -> void:
	# Winch pedestal at East Platform (7.4, 0.45, 0.8)
	var wp := Vector3(7.4, 0.45, 0.8)
	_block(wp + Vector3.UP * 0.44, Vector3(0.84, 0.88, 0.64), dark)
	_block(wp + Vector3.UP * 0.90, Vector3(0.92, 0.10, 0.72), bronze)
	_winch_wheel = Node3D.new()
	_winch_wheel.position = wp + Vector3(0.0, 0.68, 0.40)
	add_child(_winch_wheel)
	var torus_m := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.30
	tm.outer_radius = 0.38
	tm.material = gold
	torus_m.mesh = tm
	torus_m.rotation.x = PI * 0.5
	_winch_wheel.add_child(torus_m)
	for i in 4:
		var spoke := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.70, 0.065, 0.065)
		bm.material = bronze
		spoke.mesh = bm
		spoke.rotation.z = float(i) * PI * 0.25
		_winch_wheel.add_child(spoke)

	# Permanent South Windbreak Catwalk (slides smoothly into place along X, never rises vertically!)
	_catwalk_node = Node3D.new()
	_catwalk_node.name = "WindbreakCatwalk"
	_catwalk_node.position = Vector3(0.2, 0.0, 3.5)
	add_child(_catwalk_node)
	for i in 12:
		var t := (float(i) + 0.5) / 12.0
		var sx := lerpf(-7.8, 8.2, t) - 0.2
		var sy := lerpf(0.82, 0.42, t)
		var plank := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(1.32, 0.16, 1.78)
		pm.material = slate if i % 2 == 0 else marble
		plank.mesh = pm
		plank.position = Vector3(sx, sy - 0.04, 0.0)
		_catwalk_node.add_child(plank)
		var trim_s := MeshInstance3D.new()
		var tsm := BoxMesh.new()
		tsm.size = Vector3(1.34, 0.10, 0.12)
		tsm.material = bronze
		trim_s.mesh = tsm
		trim_s.position = Vector3(sx, sy + 0.01, 0.86)
		_catwalk_node.add_child(trim_s)
		# Low north wind-baffle curb only (south side stays open for clear camera view)
		var baffle := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.32, 0.46, 0.14)
		bm.material = bronze
		baffle.mesh = bm
		baffle.position = Vector3(sx, sy + 0.22, -0.84)
		_catwalk_node.add_child(baffle)

func _build_secret_chamber() -> void:
	# Entry ramp from East Winch to Northeast Chamber (z: -3.0 -> -4.6, y: 0.45 -> 0.65)
	for i in 3:
		var t := float(i) / 2.0
		var rz := lerpf(-3.2, -4.4, t)
		var ry := lerpf(0.47, 0.63, t)
		_block(Vector3(9.8, ry - 0.45, rz), Vector3(3.4, 0.90, 0.65), slate)
		_block(Vector3(9.8, ry - 0.01, rz), Vector3(3.2, 0.07, 0.62), marble)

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
	_block(Vector3(9.9, 0.62, -7.4), Vector3(6.5, 0.08, 5.9), marble)
	# North & East / West enclosing stonework (open south side toward camera)
	_block(Vector3(9.9, 2.15, -10.45), Vector3(6.8, 3.1, 0.42), slate)
	_block(Vector3(9.9, 3.72, -10.42), Vector3(7.0, 0.18, 0.50), bronze)
	_block(Vector3(6.55, 2.05, -7.4), Vector3(0.42, 2.9, 5.8), dark)
	_block(Vector3(13.25, 2.05, -7.4), Vector3(0.42, 2.9, 5.8), dark)
	# Bellkeeper desk / lectern at (9.8, 0.65, -8.4)
	_block(Vector3(9.8, 1.12, -8.4), Vector3(1.35, 0.94, 0.78), dark)
	_block(Vector3(9.8, 1.62, -8.4), Vector3(1.46, 0.10, 0.88), bronze)
	_lantern(Vector3(8.7, 2.05, -8.4), 0.92, amber)
	_lantern(Vector3(10.9, 2.05, -8.4), 0.92, opal)

func _build_wind_ribbons() -> void:
	# Subtle translucent glowing wind streaks moving east->west across the gale corridor
	for i in 5:
		var r := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.85, 0.055, 0.055)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.55, 0.92, 1.0, 0.45)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.emission_enabled = true
		mat.emission = Color("6ae8ff")
		mat.emission_energy_multiplier = 0.55
		bm.material = mat
		r.mesh = bm
		r.position = Vector3(-3.0 + float(i) * 1.9, 0.95 + float(i % 3) * 0.42, -1.0 + float(i % 4) * 0.62)
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(r)
		_wind_ribbons.append(r)

func set_wind_visual(mode: String) -> void:
	_wind_phase_mode = mode
	var col := Color("7be5ff") if mode == "calm" else (Color("ffd06e") if mode == "warn" else Color("9ef5ff"))
	var em := 0.35 if mode == "calm" else (0.95 if mode == "warn" else 1.25)
	for r: MeshInstance3D in _wind_ribbons:
		var mat := (r.mesh as BoxMesh).material as StandardMaterial3D
		mat.albedo_color = Color(col.r, col.g, col.b, 0.25 if mode == "calm" else (0.58 if mode == "warn" else 0.85))
		mat.emission = col
		mat.emission_energy_multiplier = em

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
			create_tween().tween_property(_catwalk_node, "position:x", target_catwalk_x, 1.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if _chamber_door:
			create_tween().tween_property(_chamber_door, "position:x", target_door_x, 0.95).set_trans(Tween.TRANS_SINE)
		if _winch_wheel:
			create_tween().tween_property(_winch_wheel, "rotation:z", _winch_wheel.rotation.z - TAU, 1.0).set_trans(Tween.TRANS_SINE)

func _process(delta: float) -> void:
	super._process(delta)
	_gallery_time += delta
	var swing_amp := 0.06 if _wind_phase_mode == "calm" else (0.16 if _wind_phase_mode == "warn" else 0.32)
	var swing_spd := 1.8 if _wind_phase_mode == "calm" else (3.6 if _wind_phase_mode == "warn" else 5.5)
	for i in _bells.size():
		_bells[i].rotation.z = sin(_gallery_time * swing_spd + float(i) * 1.1) * swing_amp

	var speed := 1.4 if _wind_phase_mode == "calm" else (4.2 if _wind_phase_mode == "warn" else 9.8)
	var dir := 1.0 if _wind_phase_mode == "calm" else -1.0
	for i in _wind_ribbons.size():
		var r := _wind_ribbons[i]
		r.position.x += dir * speed * delta
		if r.position.x < -5.2:
			r.position.x = 5.4
		elif r.position.x > 5.4:
			r.position.x = -5.2
