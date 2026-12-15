extends "res://scripts/IronworksGeometry.gd"
class_name RedIronDepthsBuilder

## Continuous multi-elevation walkable dungeon: Red Iron Shaft #3 (三号井).
## Connects Lift & Old Fork -> North Catwalk (+ West Vent Gallery) & South Flooded Pump Room
## -> Twin-Cage Lookout (with deployable drawbridge) -> Shift Office Sanctuary -> Furnace Gate & Molten Caldera.

const ENTRY_POSITIONS := {
	"lift": Vector3(13.2, 0.85, 0.0),
	"cage_lookout": Vector3(-3.6, 0.85, 0.0),
	"vent_shortcut": Vector3(2.2, 1.65, -9.2),
	"shift_office": Vector3(12.4, 0.0, 14.4),
	"colossus_door": Vector3(-5.8, 0.0, 14.6),
}

const POI := {
	"lift": Vector3(14.8, 0.85, 0.0),
	"copper_pipe": Vector3(11.6, 0.85, -1.5),
	"rail_notches": Vector3(10.0, 0.85, 0.0),
	"mine_cart": Vector3(6.2, 1.65, -6.1),
	"tom_mark": Vector3(1.3, 1.65, -11.2),
	"vent_vein": Vector3(3.0, 1.65, -10.2),
	"vent_ladder": Vector3(1.5, 1.65, -8.2),
	"vent_nest": Vector3(2.2, 1.65, -12.3),
	"pump_valve": Vector3(7.4, 0.0, 7.5),
	"pump_vein": Vector3(1.2, 0.0, 7.1),
	"tool_chest": Vector3(2.8, 0.0, 5.6),
	"bridge_wheel": Vector3(-0.3, 0.85, 0.0),
	"cage_gate": Vector3(-5.3, 0.85, 0.0),
	"shift_checkpoint": Vector3(12.4, 0.0, 13.0),
	"shift_bench": Vector3(12.4, 0.0, 16.3),
	"furnace_gate": Vector3(15.5, 0.0, 14.5),
	"caldera_vein": Vector3(4.0, 0.0, 16.3),
	"colossus_checkpoint": Vector3(-5.6, 0.0, 13.2),
	"colossus_gate": Vector3(-7.7, 0.0, 14.5),
}

var _timber: StandardMaterial3D
var _oak: StandardMaterial3D
var _steel: StandardMaterial3D
var _brass: StandardMaterial3D
var _copper: StandardMaterial3D
var _stone: StandardMaterial3D
var _wet_rock: StandardMaterial3D
var _floor: StandardMaterial3D
var _lava_mat: StandardMaterial3D
var _abyss_lava_mat: StandardMaterial3D
var _water_mat: StandardMaterial3D
var _pipe_teal_mat: StandardMaterial3D
var _warm_glow: StandardMaterial3D
var _red_glow: StandardMaterial3D
var _teal_glow: StandardMaterial3D

var drawbridge_pivot: Node3D
var pump_water: MeshInstance3D
var vent_ladder_mesh: Node3D
var south_gate_grille: Node3D
var mine_cart_node: Node3D
var patrol_node: Node3D
var patrol_beam: MeshInstance3D
var caldera_lava: MeshInstance3D
var caldera_warn_mat: StandardMaterial3D
var ore_vein_nodes: Dictionary = {}
var _flicker_lights: Array[OmniLight3D] = []
var _time := 0.0

static func _state() -> Dictionary:
	return GameState.ensure_depths_state()

static func is_shift_office_open() -> bool:
	return bool(GameState.flags.get("mine_cleared", false))

static func is_bridge_lowered() -> bool:
	return bool(_state().get("bridge_lowered", false))

static func is_pump_drained() -> bool:
	return bool(_state().get("pump_drained", false))

static func is_vent_ladder_dropped() -> bool:
	return bool(_state().get("vent_ladder_dropped", false))

static func is_in_safe_zone(pos: Vector3) -> bool:
	# Shift Office Sanctuary or Colossus Vestibule Sanctuary
	if pos.x >= 8.4 and pos.x <= 16.4 and pos.z >= 11.4 and pos.z <= 17.6:
		return true
	if pos.x >= -8.6 and pos.x <= -3.4 and pos.z >= 11.8 and pos.z <= 17.2:
		return true
	return false

static func is_in_caldera_bed(pos: Vector3) -> bool:
	return pos.x >= 0.0 and pos.x <= 7.8 and pos.z >= 14.9 and pos.z <= 17.3

static func get_ground_y(pos: Vector3) -> float:
	var x := pos.x
	var z := pos.z
	# North catwalk & West Vent Gallery (Y = 1.65)
	if z <= -5.0 and x >= -4.8 and x <= 14.8:
		return 1.65
	# North ramp (east side: x in [10.0, 12.8], z in [-5.4, -1.8])
	if x >= 10.0 and x <= 12.8 and z > -5.4 and z < -1.8:
		var t := clampf((-1.8 - z) / 3.6, 0.0, 1.0)
		return lerpf(0.85, 1.65, t)
	# Vent shortcut stairs (east side: x in [12.0, 14.8], z in [-6.8, -1.8])
	if is_vent_ladder_dropped() and x >= 12.0 and x <= 14.8 and z > -6.8 and z < -1.8:
		var t := clampf((-1.8 - z) / 5.0, 0.0, 1.0)
		return lerpf(0.85, 1.65, t)
	# NW ramp down to Twin-Cage Lookout (x in [-4.8, -2.0], z in [-5.4, -1.8])
	if x >= -4.8 and x <= -2.0 and z > -5.4 and z < -1.8:
		var t := clampf((-1.8 - z) / 3.6, 0.0, 1.0)
		return lerpf(0.85, 1.65, t)
	# Mid-level: Lift & Old Fork, Drawbridge, Twin-Cage Lookout (Y = 0.85)
	if z >= -2.7 and z <= 2.7 and x >= -6.6 and x <= 16.2:
		return 0.85
	# South ramp down to Pump Room (x in [10.0, 12.8], z in [1.8, 5.4])
	if x >= 10.0 and x <= 12.8 and z > 1.8 and z < 5.4:
		var t := clampf((z - 1.8) / 3.6, 0.0, 1.0)
		return lerpf(0.85, 0.0, t)
	# SW ramp up from Pump Room to Twin-Cage Lookout (x in [-4.8, -2.0], z in [1.8, 5.6])
	if x >= -4.8 and x <= -2.0 and z > 1.8 and z < 5.6:
		var t := clampf((z - 1.8) / 3.8, 0.0, 1.0)
		return lerpf(0.85, 0.0, t)
	# Caldera high stone ridge (safe path: x in [-4.2, 9.0], z in [12.0, 14.0])
	if z >= 12.0 and z <= 14.1 and x >= -4.2 and x <= 9.0:
		if x > 7.4:
			return lerpf(0.48, 0.0, clampf((x - 7.4) / 1.6, 0.0, 1.0))
		if x < -2.6:
			return lerpf(0.48, 0.0, clampf((-2.6 - x) / 1.6, 0.0, 1.0))
		return 0.48
	return 0.0

static func is_walkable(pos: Vector3) -> bool:
	var x := pos.x
	var z := pos.z
	# 1. Lift Landing & Old Fork
	if x >= 8.4 and x <= 15.6 and z >= -2.1 and z <= 2.1:
		return true
	# 2. Deployable Central Drawbridge
	if is_bridge_lowered() and x >= 0.1 and x <= 8.8 and z >= -1.25 and z <= 1.25:
		return true
	# 3. North Ramp (Fork -> North Catwalk)
	if x >= 10.3 and x <= 12.5 and z >= -5.5 and z <= -1.7:
		return true
	# 4. Vent Shortcut Stair (if dropped)
	if is_vent_ladder_dropped() and x >= 12.3 and x <= 14.5 and z >= -7.0 and z <= -1.7:
		return true
	# 5. Upper North Catwalk + Alcove Cover
	if x >= -4.3 and x <= 12.5 and z >= -7.3 and z <= -5.1:
		return true
	if x >= 3.8 and x <= 7.0 and z >= -8.3 and z <= -7.0:
		return true
	# 6. West Vent Gallery
	if x >= 0.9 and x <= 3.5 and z >= -12.8 and z <= -6.9:
		return true
	# 7. NW Ramp (North Catwalk -> Twin-Cage Lookout)
	if x >= -4.5 and x <= -2.3 and z >= -5.5 and z <= -1.7:
		return true
	# 8. Twin-Cage Lookout
	if x >= -6.1 and x <= 0.5 and z >= -2.5 and z <= 2.5:
		return true
	# 9. South Ramp (Fork -> Flooded Pump Room)
	if x >= 10.3 and x <= 12.5 and z >= 1.7 and z <= 5.5:
		return true
	# 10. Pump Room East (always walkable, holds valve)
	if x >= 4.7 and x <= 12.5 and z >= 5.1 and z <= 8.3:
		return true
	# 11. Pump Room Flooded West & SW Ramp (walkable after pump drained)
	if is_pump_drained():
		if x >= -4.3 and x <= 5.1 and z >= 5.3 and z <= 7.7:
			return true
		if x >= -4.5 and x <= -2.3 and z >= 1.7 and z <= 5.7:
			return true
	# 12. Shift Office Hallway, Shift Office Sanctuary & Molten Caldera (unlocked after rescue)
	if is_shift_office_open():
		if x >= 10.3 and x <= 12.5 and z >= 7.9 and z <= 12.1:
			return true
		# Shift Office Sanctuary
		if x >= 8.7 and x <= 16.0 and z >= 11.7 and z <= 17.2:
			return true
		# Caldera Safe Stone Ridge
		if x >= -4.2 and x <= 9.1 and z >= 12.2 and z <= 13.8:
			return true
		# Caldera Connectors & Low Ore Bed
		if x >= 6.8 and x <= 9.1 and z >= 13.4 and z <= 17.0:
			return true
		if x >= -0.2 and x <= 7.4 and z >= 15.1 and z <= 17.0:
			return true
		if x >= -4.2 and x <= 0.4 and z >= 13.4 and z <= 17.0:
			return true
		# Colossus Vestibule Sanctuary
		if x >= -8.2 and x <= -3.7 and z >= 12.1 and z <= 16.9:
			return true
	return false

static func safe_landing(pos: Vector3) -> Vector3:
	if is_walkable(pos):
		return Vector3(pos.x, get_ground_y(pos), pos.z)
	if is_shift_office_open() and pos.z > 9.5:
		return ENTRY_POSITIONS["shift_office"]
	return ENTRY_POSITIONS["lift"]

func _ready() -> void:
	_rng.seed = 9317
	_timber = _surface("wood_plank", "a78a6a", 0.36)
	_oak = _surface("wood_plank", "cfa97e", 0.30)
	_steel = _surface("", "3b4450")
	_steel.metallic = 0.56
	_brass = _surface("", "c29659")
	_brass.metallic = 0.42
	_copper = _surface("", "a96442")
	_copper.metallic = 0.48
	_stone = _surface("stone_wall", "6e7076", 0.30)
	_wet_rock = _surface("stone_cobble", "49545e", 0.24)
	_wet_rock.roughness = 0.34
	_floor = _surface("stone_cobble", "8e8a86", 0.38)
	_warm_glow = _glow("ffbe62", 1.85)
	_red_glow = _glow("ff4f28", 2.1)
	_teal_glow = _glow("4fd4be", 0.85)

	_pipe_teal_mat = _surface("", "2c857e")
	_pipe_teal_mat.metallic = 0.42
	_pipe_teal_mat.roughness = 0.36
	_pipe_teal_mat.emission_enabled = true
	_pipe_teal_mat.emission = Color("36b8aa")
	_pipe_teal_mat.emission_energy_multiplier = 0.35

	_abyss_lava_mat = StandardMaterial3D.new()
	_abyss_lava_mat.albedo_color = Color("5e1508")
	_abyss_lava_mat.emission_enabled = true
	_abyss_lava_mat.emission = Color("b8320e")
	_abyss_lava_mat.emission_energy_multiplier = 1.05
	_abyss_lava_mat.roughness = 0.55

	_lava_mat = StandardMaterial3D.new()
	_lava_mat.albedo_color = Color("8c240c")
	_lava_mat.emission_enabled = true
	_lava_mat.emission = Color("e04a18")
	_lava_mat.emission_energy_multiplier = 1.45
	_lava_mat.roughness = 0.46

	_water_mat = StandardMaterial3D.new()
	_water_mat.albedo_color = Color(0.09, 0.28, 0.36, 0.82)
	_water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_water_mat.roughness = 0.14
	_water_mat.metallic = 0.22

	for i in 5:
		_rock_meshes.append(shale_mesh(_rng, _wet_rock))

	_build_abyss_and_walls()
	_build_lift_and_old_fork()
	_build_north_catwalk_and_vent()
	_build_pump_room()
	_build_cage_lookout_and_twin_cages()
	_build_shift_office_and_caldera()
	_flush(self)

	_build_dynamic_parts()
	_build_lighting_and_atmosphere()
	sync_visual_state(true)

func _lantern(p: Vector3, s: float, glow_mat: Material) -> void:
	_block(p + Vector3(0.0, 0.22 * s, 0.0), Vector3(0.28, 0.08, 0.28) * s, _steel)
	_block(p, Vector3(0.20, 0.30, 0.20) * s, glow_mat)
	_block(p - Vector3(0.0, 0.19 * s, 0.0), Vector3(0.26, 0.08, 0.26) * s, _brass)

func _arc(center: Vector3, radius: float, thickness: float, mat: Material, a0: float, a1: float, flat: bool = false, segs: int = 16) -> void:
	for i in segs:
		var t0 := lerpf(a0, a1, float(i) / float(segs))
		var t1 := lerpf(a0, a1, float(i + 1) / float(segs))
		var p0 := center + (Vector3(cos(t0), 0.0, sin(t0)) if flat else Vector3(cos(t0), sin(t0), 0.0)) * radius
		var p1 := center + (Vector3(cos(t1), 0.0, sin(t1)) if flat else Vector3(cos(t1), sin(t1), 0.0)) * radius
		_beam(p0, p1, thickness, mat)

func _build_abyss_and_walls() -> void:
	# Deep shaft floor with restrained narrow furnace channel far below
	_block(Vector3(4.0, -5.6, 2.0), Vector3(38.0, 0.4, 42.0), _wet_rock)
	_block(Vector3(3.8, -5.3, 0.0), Vector3(3.4, 0.14, 15.0), _abyss_lava_mat)
	# Perimeter rock cliff faces (three-wall cutaway: keep South camera side below floor!)
	for x_wall: float in [-10.8, 18.6]:
		_block(Vector3(x_wall, 1.5, 2.5), Vector3(2.2, 13.0, 38.0), _stone)
	_block(Vector3(4.0, 2.2, -15.2), Vector3(32.0, 12.5, 2.4), _stone)
	# South edge low cliff skirt (top stays at y=-0.12 so camera never gets occluded!)
	_block(Vector3(4.0, -2.62, 19.6), Vector3(32.0, 5.0, 2.0), _stone)
	# Layered crag rocks along shaft edges for silhouette depth
	for rp in [
		[Vector3(-9.2, 0.2, -9.0), Vector3(1.6, 2.4, 1.8)],
		[Vector3(-9.4, -0.2, 5.2), Vector3(1.5, 2.0, 1.7)],
		[Vector3(16.8, 0.4, -7.8), Vector3(1.4, 2.2, 1.6)],
		[Vector3(16.9, -0.3, 5.5), Vector3(1.4, 1.9, 1.5)],
		[Vector3(6.2, -0.2, 11.4), Vector3(1.1, 1.2, 1.0)],
		[Vector3(-1.4, -0.2, 11.4), Vector3(1.2, 1.1, 1.0)],
	]:
		_rock(rp[0], rp[1])
	# Distant shaft wall ribs for parallax depth
	for ix in range(-8, 17, 4):
		_block(Vector3(float(ix), 1.8, -13.8), Vector3(0.7, 11.0, 0.9), _steel)
		_block(Vector3(float(ix), -2.2, -3.5), Vector3(0.55, 6.4, 0.55), _steel)

func _add_slab(cx: float, cz: float, w: float, d: float, y: float, mat: StandardMaterial3D, depth: float = 4.6) -> void:
	_block(Vector3(cx, y - 0.12, cz), Vector3(w, 0.24, d), mat)
	_block(Vector3(cx, y - 0.24 - depth * 0.5, cz), Vector3(w - 0.12, depth, d - 0.12), _stone)

func _add_ramp(p_a: Vector3, p_b: Vector3, width: float, mat: StandardMaterial3D) -> void:
	var mid := (p_a + p_b) * 0.5
	var delta := p_b - p_a
	var length := delta.length()
	var steps := 10
	for i in steps:
		var t := (float(i) + 0.5) / float(steps)
		var p := p_a.lerp(p_b, t)
		var along_x := absf(delta.x) > absf(delta.z)
		var sx := length / float(steps) + 0.14 if along_x else width
		var sz := width if along_x else length / float(steps) + 0.14
		_block(Vector3(p.x, p.y - 0.11, p.z), Vector3(sx, 0.22, sz), mat)
		_block(Vector3(p.x, p.y - 1.5, p.z), Vector3(sx - 0.08, 2.6, sz - 0.08), _stone)
	# Subtle guard beams
	var side := Vector3(0.0, 0.0, 1.0) if absf(delta.x) > absf(delta.z) else Vector3(1.0, 0.0, 0.0)
	for s: float in [-1.0, 1.0]:
		_beam(p_a + side * s * (width * 0.48) + Vector3.UP * 0.08, p_b + side * s * (width * 0.48) + Vector3.UP * 0.08, 0.09, _steel)

func _add_rails(p_a: Vector3, p_b: Vector3, gauge: float = 0.72) -> void:
	var d := (p_b - p_a).normalized()
	var side := Vector3(-d.z, 0.0, d.x)
	for s: float in [-0.5, 0.5]:
		_beam(p_a + side * s * gauge + Vector3.UP * 0.04, p_b + side * s * gauge + Vector3.UP * 0.04, 0.05, _steel)
	var dist := p_a.distance_to(p_b)
	var ties := maxi(2, int(dist / 0.62))
	for i in ties:
		var p := p_a.lerp(p_b, float(i) / float(ties - 1))
		_beam(p - side * (gauge * 0.68) + Vector3.UP * 0.015, p + side * (gauge * 0.68) + Vector3.UP * 0.015, 0.06, _timber)

func _build_lift_and_old_fork() -> void:
	# Main landing deck (x: 8.2..16.2, z: -2.3..2.3, y=0.85)
	_add_slab(12.2, 0.0, 8.0, 4.6, 0.85, _floor)
	_add_rails(Vector3(15.2, 0.85, 0.0), Vector3(8.5, 0.85, 0.0))
	# Entry lift cage framing (eastern shaft headframe)
	for sz: float in [-1.25, 1.25]:
		_block(Vector3(15.4, 3.1, sz), Vector3(0.24, 4.6, 0.24), _steel)
		_block(Vector3(13.8, 3.1, sz), Vector3(0.22, 4.6, 0.22), _steel)
		_beam(Vector3(13.8, 5.2, sz), Vector3(15.4, 5.2, sz), 0.16, _brass)
	_block(Vector3(14.6, 5.35, 0.0), Vector3(1.9, 0.22, 2.8), _steel)
	_lantern(Vector3(13.7, 3.2, -1.25), 0.85, _warm_glow)
	# Copper signal pipe along North edge (taps once on entry)
	_beam(Vector3(14.2, 1.85, -2.0), Vector3(9.4, 1.85, -2.0), 0.13, _copper)
	_block(Vector3(11.6, 1.85, -2.0), Vector3(0.24, 0.24, 0.24), _brass)
	_beam(Vector3(11.6, 1.85, -2.0), Vector3(11.6, 4.6, -2.0), 0.11, _copper)
	# Two rail notches (Tom's mark on track)
	for dx: float in [-0.14, 0.14]:
		_block(Vector3(10.0 + dx, 0.90, -0.36), Vector3(0.05, 0.03, 0.18), _warm_glow)
	# Broken bridge stub on east bank (clearly communicates broken bridge gap)
	_block(Vector3(8.15, 0.80, 0.0), Vector3(0.55, 0.18, 2.3), _timber)
	_beam(Vector3(8.2, 0.72, -1.05), Vector3(7.5, 0.55, -1.05), 0.11, _steel)
	_beam(Vector3(8.2, 0.72, 1.05), Vector3(7.6, 0.62, 1.05), 0.11, _steel)

func _build_north_catwalk_and_vent() -> void:
	# North ramp up from Old Fork
	_add_ramp(Vector3(11.4, 0.85, -2.1), Vector3(11.4, 1.65, -5.2), 2.5, _timber)
	# Upper wooden riveted catwalk (x: -4.5..12.7, z: -7.5..-4.9, y=1.65)
	_block(Vector3(4.1, 1.56, -6.2), Vector3(17.4, 0.18, 2.7), _oak)
	# Support trestles underneath so nothing floats
	for sx: float in [-3.4, 0.4, 4.2, 8.0, 11.8]:
		_block(Vector3(sx, -1.4, -7.2), Vector3(0.26, 6.0, 0.26), _timber)
		_block(Vector3(sx, -1.4, -5.2), Vector3(0.26, 6.0, 0.26), _timber)
		_beam(Vector3(sx, -1.2, -7.2), Vector3(sx, 1.45, -5.2), 0.12, _steel)
	# Cover alcove with supply crates (lets player hide & time patrol)
	_block(Vector3(5.4, 1.56, -7.9), Vector3(3.4, 0.18, 1.3), _timber)
	_block(Vector3(4.3, 2.02, -7.7), Vector3(0.72, 0.74, 0.72), _timber)
	_block(Vector3(6.5, 1.98, -7.8), Vector3(0.66, 0.66, 0.66), _oak)
	_add_rails(Vector3(11.8, 1.65, -6.1), Vector3(-3.6, 1.65, -6.1), 0.64)
	# West Vent Gallery (x: 0.7..3.7, z: -13.0..-7.1, y=1.65)
	_add_slab(2.2, -10.1, 3.1, 5.9, 1.65, _wet_rock)
	_add_rails(Vector3(2.2, 1.65, -7.4), Vector3(2.2, 1.65, -12.4), 0.60)
	# Tom's crooked lantern carving on west rock wall of Vent Gallery
	_block(Vector3(0.62, 2.45, -11.2), Vector3(0.22, 1.4, 1.3), _stone)
	_block(Vector3(0.76, 2.55, -11.2), Vector3(0.05, 0.36, 0.26), _warm_glow)
	# Vent nest iron arch (leads to act1_vent_swarm) with iron bars over soft teal glow
	_block(Vector3(2.2, 2.9, -12.95), Vector3(2.5, 2.5, 0.35), _steel)
	_block(Vector3(2.2, 2.55, -12.82), Vector3(1.45, 1.75, 0.16), _teal_glow)
	for bx in [-0.45, 0.0, 0.45]:
		_block(Vector3(2.2 + bx, 2.55, -12.72), Vector3(0.08, 1.75, 0.08), _steel)
	# NW Ramp descending from North Catwalk to Twin-Cage Lookout
	_add_ramp(Vector3(-3.4, 1.65, -5.2), Vector3(-3.4, 0.85, -2.1), 2.5, _timber)

func _build_pump_room() -> void:
	# South Ramp descending from Old Fork to Flooded Pump Room
	_add_ramp(Vector3(11.4, 0.85, 2.1), Vector3(11.4, 0.0, 5.2), 2.5, _stone)
	# Pump Room East deck (always dry, holds teal-colored pipe & valve)
	_add_slab(8.6, 6.7, 8.2, 3.6, 0.0, _wet_rock)
	# Pump Room West submerged trench & rails (revealed when drained!)
	_add_slab(0.3, 6.5, 9.6, 2.8, 0.0, _wet_rock)
	_add_rails(Vector3(5.2, 0.0, 6.5), Vector3(-3.5, 0.0, 6.5), 0.68)
	# Colored copper/teal water pipeline guiding player cleanly along north edge to valve
	_beam(Vector3(11.6, 0.68, 4.95), Vector3(7.4, 0.68, 4.95), 0.14, _pipe_teal_mat)
	_beam(Vector3(7.4, 0.68, 4.95), Vector3(7.4, 0.68, 6.55), 0.14, _pipe_teal_mat)
	_block(Vector3(7.4, 0.68, 4.95), Vector3(0.26, 0.26, 0.26), _brass)
	# Pump machine sits on the NORTH side of the deck so it NEVER blocks camera view of hero!
	_block(Vector3(7.4, 0.56, 6.35), Vector3(1.25, 1.12, 0.72), _steel)
	_block(Vector3(7.4, 1.16, 6.35), Vector3(0.92, 0.16, 0.54), _copper)
	_arc(Vector3(7.4, 0.86, 6.76), 0.34, 0.06, _brass, 0.0, TAU, false, 16)
	_lantern(Vector3(8.25, 1.45, 6.35), 0.68, _teal_glow)
	# One-time tool chest (revealed after draining)
	_block(POI["tool_chest"] + Vector3(0.0, 0.28, 0.0), Vector3(0.86, 0.56, 0.58), _oak)
	_block(POI["tool_chest"] + Vector3(0.0, 0.58, 0.0), Vector3(0.90, 0.12, 0.62), _brass)
	# SW Ramp climbing from Pump Room West to Twin-Cage Lookout
	_add_ramp(Vector3(-3.4, 0.0, 5.4), Vector3(-3.4, 0.85, 2.1), 2.5, _stone)

func _build_cage_lookout_and_twin_cages() -> void:
	# Twin-Cage Lookout deck (x: -6.4..0.6, z: -2.6..2.6, y=0.85)
	_add_slab(-2.9, 0.0, 7.0, 5.3, 0.85, _floor)
	_add_rails(Vector3(0.3, 0.85, 0.0), Vector3(-5.8, 0.85, 0.0))
	# Drawbridge handwheel on east edge
	_block(POI["bridge_wheel"] + Vector3(0.0, 0.52, -0.82), Vector3(0.34, 1.04, 0.34), _steel)
	_arc(POI["bridge_wheel"] + Vector3(0.0, 0.92, -0.62), 0.34, 0.055, _brass, 0.0, TAU, false, 16)
	# Visual Twin Hoist Cages suspended across the western pit (visible from Entry Fork!)
	for sz: float in [-2.1, 2.1]:
		var cx := -7.8
		_block(Vector3(cx, 1.2, sz), Vector3(1.5, 1.7, 1.25), _steel)
		_block(Vector3(cx, 1.2, sz), Vector3(1.26, 1.42, 1.02), _timber)
		_beam(Vector3(cx, 2.05, sz), Vector3(cx, 6.2, sz), 0.06, _brass)
		_lantern(Vector3(cx + 0.72, 2.1, sz), 0.9, _warm_glow)
	# Gate posts leading to Twin-Cage Battle
	for sz: float in [-1.15, 1.15]:
		_block(Vector3(-5.9, 2.0, sz), Vector3(0.28, 2.3, 0.28), _steel)
		_lantern(Vector3(-5.9, 3.2, sz), 0.78, _red_glow)

func _build_shift_office_and_caldera() -> void:
	# South Hallway from Pump East to Shift Office
	_add_slab(11.4, 10.0, 2.5, 4.2, 0.0, _floor)
	# Shift Office Sanctuary (x: 8.5..16.3, z: 11.5..17.5, y=0.0)
	_add_slab(12.4, 14.5, 7.8, 6.0, 0.0, _oak)
	# Warm stove + kettle + Baldo's workbench
	_block(Vector3(14.5, 0.55, 12.1), Vector3(1.1, 1.1, 0.9), _steel)
	_block(Vector3(14.5, 0.48, 12.56), Vector3(0.55, 0.36, 0.08), _warm_glow)
	_block(Vector3(14.4, 1.24, 12.1), Vector3(0.32, 0.28, 0.32), _copper)
	# Workbench table at POI["shift_bench"]
	_block(POI["shift_bench"] + Vector3(0.0, 0.46, 0.0), Vector3(2.1, 0.14, 0.92), _oak)
	for sx: float in [-0.88, 0.88]:
		_block(POI["shift_bench"] + Vector3(sx, 0.22, 0.0), Vector3(0.14, 0.44, 0.76), _steel)
	_block(POI["shift_bench"] + Vector3(-0.4, 0.62, 0.0), Vector3(0.45, 0.22, 0.26), _steel)
	# East Furnace Core Gate (Kain boss gate with menacing crimson seam light!)
	_block(Vector3(16.25, 1.75, 14.5), Vector3(0.42, 3.5, 3.2), _steel)
	_block(Vector3(16.02, 1.65, 14.5), Vector3(0.08, 2.9, 0.18), _red_glow)
	for sz: float in [-1.3, 1.3]:
		_block(Vector3(15.9, 1.75, 14.5 + sz), Vector3(0.36, 3.5, 0.36), _brass)
	# Molten Caldera: North Safe Stone Ridge (y=0.48) + Low Ore Bed (y=0.0)
	_add_slab(2.4, 13.0, 10.2, 1.8, 0.48, _stone)
	_add_ramp(Vector3(7.4, 0.48, 13.0), Vector3(9.0, 0.0, 13.0), 1.8, _stone)
	_add_ramp(Vector3(-2.6, 0.48, 13.0), Vector3(-4.2, 0.0, 13.0), 1.8, _stone)
	# Low Ore Bed & side connectors
	_add_slab(3.6, 16.0, 8.6, 2.3, 0.0, _wet_rock)
	_add_slab(8.0, 15.2, 2.2, 3.6, 0.0, _wet_rock)
	_add_slab(-1.8, 15.2, 2.4, 3.6, 0.0, _wet_rock)
	# Shift Office warm lantern posts along north wall for strong sanctuary identity
	for lx: float in [9.6, 15.2]:
		_block(Vector3(lx, 1.15, 11.8), Vector3(0.14, 2.3, 0.14), _steel)
		_lantern(Vector3(lx, 2.1, 11.8), 0.78, _warm_glow)
	# Colossus Vestibule Sanctuary (x: -8.4..-3.6, z: 12.0..17.0, y=0.0)
	_add_slab(-6.0, 14.5, 4.9, 5.2, 0.0, _floor)
	_block(Vector3(-4.2, 1.15, 12.2), Vector3(0.14, 2.3, 0.14), _steel)
	_lantern(Vector3(-4.2, 2.1, 12.2), 0.74, _warm_glow)
	# Colossus Gate (West edge of vestibule)
	_block(Vector3(-8.35, 1.75, 14.5), Vector3(0.40, 3.5, 3.1), _steel)
	_block(Vector3(-8.12, 1.65, 14.5), Vector3(0.08, 2.8, 0.22), _red_glow)

func _make_dynamic_ore_vein(vid: String, pos: Vector3, col: Color) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Vein_" + vid
	holder.position = pos
	add_child(holder)
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.76, 0.42, 0.66)
	bm.material = _wet_rock
	base.mesh = bm
	base.position = Vector3(0.0, 0.21, 0.0)
	holder.add_child(base)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = col
	cmat.emission_enabled = true
	cmat.emission = col
	cmat.emission_energy_multiplier = 0.88
	cmat.roughness = 0.24
	cmat.metallic = 0.25
	var crystals := Node3D.new()
	crystals.name = "Crystals"
	holder.add_child(crystals)
	for i in 3:
		var ang := float(i) * 2.1
		var shard := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.16, 0.44 + float(i) * 0.06, 0.16)
		sm.material = cmat
		shard.mesh = sm
		shard.position = Vector3(cos(ang) * 0.18, 0.48, sin(ang) * 0.18)
		shard.rotation = Vector3(0.22, ang, -0.15)
		crystals.add_child(shard)
	return crystals

func _build_dynamic_parts() -> void:
	# 0. Dynamic ore veins (crystals hide cleanly once harvested in this run)
	ore_vein_nodes["vent_vein"] = _make_dynamic_ore_vein("vent_vein", POI["vent_vein"], Color("e8b24c"))
	ore_vein_nodes["pump_vein"] = _make_dynamic_ore_vein("pump_vein", POI["pump_vein"], Color("58c4dc"))
	ore_vein_nodes["caldera_vein"] = _make_dynamic_ore_vein("caldera_vein", POI["caldera_vein"], Color("f08242"))

	# 1. Central Retractable Steel-Timber Drawbridge (extends smoothly from west bank x=0.45 -> x=8.45, NEVER blocks camera!)
	drawbridge_pivot = Node3D.new()
	drawbridge_pivot.name = "DrawbridgePivot"
	drawbridge_pivot.position = Vector3(0.45, 0.85, 0.0)
	add_child(drawbridge_pivot)
	var deck := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(8.1, 0.20, 2.35)
	bm.material = _oak
	deck.mesh = bm
	deck.position = Vector3(4.05, -0.10, 0.0)
	drawbridge_pivot.add_child(deck)
	for sz: float in [-1.05, 1.05]:
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(8.1, 0.12, 0.12)
		rm.material = _steel
		rail.mesh = rm
		rail.position = Vector3(4.05, 0.22, sz)
		drawbridge_pivot.add_child(rail)

	# 2. Pump Room water plane (drops smoothly when pump_drained flips true)
	pump_water = MeshInstance3D.new()
	pump_water.name = "PumpWater"
	var wm := PlaneMesh.new()
	wm.size = Vector2(10.6, 3.6)
	wm.material = _water_mat
	pump_water.mesh = wm
	pump_water.position = Vector3(0.3, 0.34, 6.5)
	add_child(pump_water)

	# 3. Vent Shortcut Stair (east side x=13.4, z=-6.8..-1.8)
	vent_ladder_mesh = Node3D.new()
	vent_ladder_mesh.name = "VentShortcutStairs"
	add_child(vent_ladder_mesh)
	for i in 9:
		var t := (float(i) + 0.5) / 9.0
		var step := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(2.1, 0.14, 0.58)
		sm.material = _oak
		step.mesh = sm
		step.position = Vector3(13.4, lerpf(0.85, 1.65, t) - 0.07, lerpf(-2.0, -6.6, t))
		vent_ladder_mesh.add_child(step)

	# 4. South Gate Grille locking Shift Office before first rescue
	south_gate_grille = Node3D.new()
	south_gate_grille.name = "ShiftOfficeGate"
	south_gate_grille.position = Vector3(11.4, 0.0, 9.6)
	add_child(south_gate_grille)
	for bx in range(-4, 5):
		var bar := MeshInstance3D.new()
		var barm := BoxMesh.new()
		barm.size = Vector3(0.08, 2.3, 0.08)
		barm.material = _steel
		bar.mesh = barm
		bar.position = Vector3(float(bx) * 0.26, 1.15, 0.0)
		south_gate_grille.add_child(bar)

	# 5. Pushable Ore Cart on North Catwalk
	mine_cart_node = Node3D.new()
	mine_cart_node.name = "PushableMineCart"
	mine_cart_node.position = POI["mine_cart"]
	add_child(mine_cart_node)
	var body := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.15, 0.72, 0.82)
	cm.material = _steel
	body.mesh = cm
	body.position = Vector3(0.0, 0.52, 0.0)
	mine_cart_node.add_child(body)
	var ore := MeshInstance3D.new()
	var om := BoxMesh.new()
	om.size = Vector3(0.92, 0.28, 0.64)
	om.material = _brass
	ore.mesh = om
	ore.position = Vector3(0.0, 0.92, 0.0)
	mine_cart_node.add_child(ore)

	# 6. Patrolling Royal Mine Guard on North Catwalk
	patrol_node = Node3D.new()
	patrol_node.name = "CatwalkPatrol"
	patrol_node.position = Vector3(4.5, 1.65, -6.0)
	add_child(patrol_node)
	var guard_sp := Sprite3D.new()
	var gtex := load("res://assets/sprites/enemy_mine_axe.png") as Texture2D
	if gtex != null:
		guard_sp.texture = gtex
		guard_sp.pixel_size = 1.48 / float(gtex.get_height())
	guard_sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	guard_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	guard_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	guard_sp.position = Vector3(0.0, 0.76, 0.0)
	patrol_node.add_child(guard_sp)
	patrol_beam = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.6, 1.6)
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = Color(1.0, 0.36, 0.22, 0.32)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.material = pmat
	patrol_beam.mesh = pm
	patrol_beam.position = Vector3(0.0, 0.05, 0.0)
	patrol_node.add_child(patrol_beam)

	# 7. Caldera pulsing lava tide plane
	caldera_lava = MeshInstance3D.new()
	caldera_lava.name = "CalderaLava"
	var lm := PlaneMesh.new()
	lm.size = Vector2(9.0, 3.0)
	caldera_warn_mat = _lava_mat.duplicate() as StandardMaterial3D
	lm.material = caldera_warn_mat
	caldera_lava.mesh = lm
	caldera_lava.position = Vector3(3.6, -0.35, 16.0)
	add_child(caldera_lava)

func _build_lighting_and_atmosphere() -> void:
	var lights := [
		# Lift landing warm light + shaft blue daylight
		[Vector3(13.6, 3.2, 0.0), Color("ffbe6e"), 2.2, 9.0],
		[Vector3(10.0, 4.5, 0.0), Color("7daeff"), 1.6, 10.0],
		# North catwalk & vent gallery
		[Vector3(5.5, 3.8, -6.2), Color("ffae5b"), 2.0, 10.5],
		[Vector3(2.2, 3.6, -10.8), Color("7de0d8"), 1.8, 8.5],
		# Flooded pump room cool teal reflections
		[Vector3(8.2, 2.2, 6.8), Color("6fe6d6"), 2.1, 9.5],
		[Vector3(0.5, 2.2, 6.5), Color("5dc7d6"), 1.6, 9.0],
		# Twin-Cage lookout + warm beacon on cages visible from entry
		[Vector3(-3.2, 3.2, 0.0), Color("ffbe68"), 2.5, 10.5],
		[Vector3(-7.4, 3.4, 0.0), Color("ff9e4c"), 3.2, 12.0],
		# Shift Office warm sanctuary lantern vs East Furnace crimson door seam!
		[Vector3(12.4, 2.8, 14.4), Color("ffd182"), 2.8, 9.5],
		[Vector3(15.6, 1.9, 14.5), Color("ff4420"), 3.1, 6.2],
		# Molten Caldera lava glow + Colossus vestibule sanctuary lamp
		[Vector3(3.6, 1.8, 15.8), Color("ff5c24"), 2.6, 10.5],
		[Vector3(-5.8, 2.6, 14.5), Color("ffd288"), 2.2, 7.8],
		[Vector3(-7.8, 1.9, 14.5), Color("ff4824"), 2.4, 5.2],
	]
	for entry in lights:
		var omni := OmniLight3D.new()
		omni.position = entry[0]
		omni.light_color = entry[1]
		omni.light_energy = float(entry[2])
		omni.omni_range = float(entry[3])
		omni.omni_attenuation = 1.35
		add_child(omni)
		_flicker_lights.append(omni)

func sync_visual_state(instant: bool = true) -> void:
	var lowered := is_bridge_lowered()
	if drawbridge_pivot != null:
		var sx := 1.0 if lowered else 0.08
		if instant:
			drawbridge_pivot.scale.x = sx
		else:
			create_tween().tween_property(drawbridge_pivot, "scale:x", sx, 1.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var drained := is_pump_drained()
	if pump_water != null:
		var wy := -0.44 if drained else 0.34
		if instant:
			pump_water.position.y = wy
		else:
			create_tween().tween_property(pump_water, "position:y", wy, 1.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if vent_ladder_mesh != null:
		vent_ladder_mesh.visible = is_vent_ladder_dropped()
	if south_gate_grille != null:
		south_gate_grille.position.y = 2.6 if is_shift_office_open() else 0.0
	if mine_cart_node != null:
		var diverted := bool(_state().get("patrol_diverted", false))
		var tx := 9.2 if diverted else POI["mine_cart"].x
		if instant:
			mine_cart_node.position.x = tx
		else:
			create_tween().tween_property(mine_cart_node, "position:x", tx, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for vid: String in ore_vein_nodes.keys():
		var cnode := ore_vein_nodes[vid] as Node3D
		if cnode != null:
			cnode.visible = not GameState.has_harvested_depths_node(vid)

func _process(delta: float) -> void:
	_time += delta
	for i in _flicker_lights.size():
		var base_e := _flicker_lights[i].light_energy
		_flicker_lights[i].light_energy = clampf(base_e + sin(_time * 4.2 + float(i) * 1.7) * 0.015, 1.2, 3.8)
