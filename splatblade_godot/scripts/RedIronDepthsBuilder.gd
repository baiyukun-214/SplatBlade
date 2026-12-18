extends "res://scripts/IronworksGeometry.gd"
class_name RedIronDepthsBuilder

## Continuous multi-elevation walkable dungeon: Red Iron Shaft #3 (三号井).
## Connects Lift & Old Fork -> North Catwalk (+ West Vent Gallery) & South Flooded Pump Room
## -> Twin-Cage Lookout (with deployable drawbridge) -> Shift Office Sanctuary -> Furnace Gate & Molten Caldera.

const Jobs := preload("res://scripts/ShaftJobs.gd")
const Branches := preload("res://scripts/ShaftBranches.gd")
const Rescue := preload("res://scripts/MineRescue.gd")
const ENTRY_POSITIONS := {
	"lift": Vector3(13.2, 0.85, 0.0),
	"cage_lookout": Vector3(-3.6, 0.85, 0.0),
	"vent_shortcut": Vector3(2.2, 1.65, -9.2),
	"shift_office": Vector3(12.4, 0.0, 14.4),
	"colossus_door": Vector3(-5.8, 0.0, 14.6),
}

const POI := {
	"rail_signal": Vector3(9.28,0.,12.54),
	"rail_start": Vector3(5.4,0.,6.5),
	"rail_splice": Vector3(1.56,0.,6.5),
	"rail_end": Vector3(-2.74,0.,6.5),
	"sample_east": Vector3(6.23,0.,16.79),
	"sample_west": Vector3(1.12,0.,16.79),
	"quench": Vector3(9.66,0.,16.87),
	"lift": Vector3(14.8, 0.85, 0.0),
	"copper_pipe": Vector3(12.7, 0.85, -1.45),
	"rail_notches": Vector3(10.0, 0.85, 0.0),
	"mine_cart": Vector3(6.2, 1.65, -6.1),
	"shift_log": Branches.LOG_POS,
	"breaker": Branches.SWITCH_POS,
	"distributor": Branches.VALVE_POS,
	"fitter": Branches.FITTER_POS,
	"deep_vein": Branches.ORE_POS,
	"tom_mark": Vector3(1.3, 1.65, -11.2),
	"vent_vein": Vector3(3.27, 1.65, -10.2),
	"vent_ladder": Vector3(1.5, 1.65, -8.2),
	"vent_nest": Vector3(2.2, 1.65, -12.3),
	"pump_valve": Vector3(7.4, 0.0, 7.5),
	"pump_vein": Vector3(1.2, 0.0, 5.82),
	"tool_chest": Vector3(2.8, 0.0, 5.6),
	"bridge_wheel": Vector3(-0.3, 0.85, 0.0),
	"cage_gate": Vector3(-5.3, 0.85, 0.0),
	"shift_checkpoint": Vector3(12.4, 0.0, 13.0),
	"shift_bench": Vector3(12.4, 0.0, 16.3),
	"furnace_gate": Vector3(15.5, 0.0, 14.5),
	"caldera_vein": Vector3(4.0, 0.0, 16.82),
	"colossus_checkpoint": Vector3(-5.6, 0.0, 13.2),
	"colossus_gate": Vector3(-7.7, 0.0, 14.5),
}

var _timber: StandardMaterial3D
var _oak: StandardMaterial3D
var _steel: Material
var _brass: Material
var _copper: Material
var _stone: Material
var _wet_rock: Material
var _floor: Material
var _abyss_lava_mat: Material
var _pipe_teal_mat: Material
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
var caldera_warn_mat: ShaderMaterial
var ore_vein_nodes: Dictionary = {}
var _flicker_lights: Array[OmniLight3D] = []
var _time := 0.0
var _light_levels: Array[float] = []
var _cutaways: Array[Dictionary] = []
var _ghost := StandardMaterial3D.new()
var _signal_lamps: Array[MeshInstance3D] = []
var _signal_tween: Tween
var _hoists: Rescue
var branches := Branches.new()

static func _state() -> Dictionary:
	return GameState.depths_state if GameState.depths_state.has("shop_dry") else GameState.ensure_depths_state()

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
	if (z < -7.3 and (x >= 9.6 or z < -9.7)) or (z > 7.5 and z < 11.5 and x >= -3.9 and x <= 7.5):
		return Branches.floor_y(x, z)
	# Match the four beam end points, including the flat overlaps at the landings.
	if z < -2.0:
		if x > 12.5 and is_vent_ladder_dropped():
			return lerpf(0.85, 1.65, clampf((-z - 2.0) / 4.6, 0.0, 1.0))
		return lerpf(0.85, 1.65, clampf((-z - 2.1) / 3.1, 0.0, 1.0))
	if z <= 2.1:
		return 0.85
	if z <= 5.4:
		if x < 0.0:
			return lerpf(0.85, 0.0, clampf((z - 2.5) / 2.9, 0.0, 1.0))
		return lerpf(0.85, 0.0, clampf((z - 2.1) / 3.1, 0.0, 1.0))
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
	if (z < -7.0 or z > 7.5) and Branches.walkable(Vector2(x,z), _state()):
		return true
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

var _solid_props: Array[Rect2] = []
const CART_SIZE := Vector3(1.15, 0.72, 0.82)

func _solid_block(center: Vector3, size: Vector3, mat: Material) -> void:
	_block(center, size, mat)
	_register_prop(center, Vector2(size.x, size.z))

func _register_prop(center: Vector3, footprint: Vector2) -> void:
	_solid_props.append(Rect2(Vector2(center.x, center.z) - footprint*0.5, footprint))

func clear_of_props(foot: Vector2, radius: float) -> bool:
	for box in _solid_props:
		if box.grow(radius).has_point(foot):
			return false
	if mine_cart_node != null:
		var cart := mine_cart_node.position
		if absf(foot.x - cart.x) < CART_SIZE.x * 0.5 + radius and foot.y > cart.z - CART_SIZE.z * 0.5 - radius and foot.y < -5.05:
			return false
	return true

const SHAFT_SHADER := preload("res://shaders/shaft_surface.gdshader")
const SLATE := preload("res://assets/textures/shaft_slate.png")
var _rounds: Dictionary = {}
var _veins: ImageTexture
var _basalt: Material
var _polish: Material

func _shaft(tint: String, kind: int, pitch: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHAFT_SHADER
	mat.set_shader_parameter("tint",Color(tint))
	mat.set_shader_parameter("kind",kind)
	mat.set_shader_parameter("pitch",pitch)
	mat.set_shader_parameter("slate",SLATE)
	mat.set_shader_parameter("veins",_veins)
	return mat

# One mesh per alloy, batched with the existing cutaway and static geometry.
func _tube(a: Vector3, b: Vector3, radius: float, mat: Material) -> void:
	if not _rounds.has(mat):
		var mesh := CylinderMesh.new()
		mesh.height = 1.
		mesh.top_radius = 1.
		mesh.bottom_radius = 1.
		mesh.radial_segments = 10
		mesh.material = mat
		_rounds[mat] = mesh
	var axis := a.direction_to(b)
	var basis := Basis(Quaternion(Vector3.UP,axis)).scaled_local(Vector3(radius,a.distance_to(b),radius))
	_add(_rounds[mat],Transform3D(basis,(a+b)*0.5))

func _pipe(a: Vector3, b: Vector3, radius: float, mat: Material) -> void:
	_tube(a,b,radius,mat)
	var d := a.direction_to(b)
	var n := maxi(1,ceili(a.distance_to(b)/1.4))
	for i in n+1:
		var mid := a.lerp(b,float(i)/n)
		_tube(mid-d*0.061,mid+d*0.061,radius*1.29,_steel)
		_tube(mid-d*0.022,mid+d*0.022,radius*1.37,_brass)

# Fractured strata stay below the collision surface. No new upright obstacles.
func _skirt(cx: float, cz: float, w: float, d: float, y: float) -> void:
	for axis: Vector3 in [Vector3.RIGHT,Vector3.BACK]:
		var normal: Vector3 = Vector3.UP.cross(axis)
		var length := w if axis == Vector3.RIGHT else d
		var width := d if axis == Vector3.RIGHT else w
		for side: float in [-1.,1.]:
			var center := Vector3(cx,y,cz) + normal*width*0.5*side
			var count := ceili(length/1.18)
			for i in count:
				var p: Vector3 = center + axis*length*((i+0.5)/count-0.5)
				var size := _rng.randf_range(0.62,1.08)
				var radius := Vector3(size,0.,0.41) if axis == Vector3.RIGHT else Vector3(0.41,0.,size)
				for layer in 3:
					var h := _rng.randf_range(0.48,1.16)
					var top := -0.27 - layer*1.22 - _rng.randf_range(0.,0.36)
					var foot: Vector3 = p + Vector3.UP*(top-h*1.11) + axis*_rng.randf_range(-0.18,0.18)
					_rock(foot,radius*(1.+0.11*layer) + Vector3.UP*h)
				var toe := p-normal*side*0.07
				_rock(toe-Vector3.UP*0.11,Vector3(size*0.31,0.13,0.19))
				for j in 3:
					var chip: Vector3 = toe + axis*_rng.randf_range(-0.4,0.4) - normal*side*_rng.randf_range(0.,0.25)
					_rock(chip-Vector3.UP*0.016,Vector3(_rng.randf_range(0.04,0.14),0.044,0.054))

func _shore_lights() -> void:
	# Braced service line below the broken track. A sagging cable and a few
	# surviving lanterns pick out the opposite bank without bridging the gap.
	for x in [0.61,8.17]:
		for z in [-1.54,1.54]:
			_block(Vector3(x,-1.42,z),Vector3(0.23,4.36,0.24),_timber)
			for h in [-1.7,-0.44,0.51]:
				_block(Vector3(x,h,z),Vector3(0.32,0.19,0.32),_steel)
			_beam(Vector3(x,-1.76,z),Vector3(x,0.61,z*0.32),0.14,_copper)
	for z in [-1.54,1.54]:
		var last := Vector3(0.61,-0.41,z)
		for i in range(1,19):
			var t := float(i)/18.
			var p := Vector3(0.61+7.56*t,-0.41-4.6*t*(1.-t),z)
			_beam(last,p,0.053,_copper)
			if i%5 == 1:
				_tube(p,p-Vector3.UP*0.17,0.025,_steel)
				_lantern(p-Vector3.UP*0.28,0.68,_warm_glow)
			last = p

func _ready() -> void:
	_rng.seed = 9317
	# Bake the same seamless vein pattern once for all local surfaces.
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = 9317
	noise.frequency = 0.042
	noise.fractal_octaves = 4
	var grains := noise.get_seamless_image(128,128)
	grains.generate_mipmaps()
	_veins = ImageTexture.create_from_image(grains)
	_ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost.albedo_color = Color("66829319")
	_ghost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_timber = _surface("wood_plank", "a78a6a", 0.36)
	_oak = _surface("wood_plank", "cfa97e", 0.30)
	_steel = _shaft("435065",2,0.74)
	_brass = _shaft("d8a35e",2,0.64)
	_copper = _shaft("a3593c",2,0.71)
	_polish = _shaft("b9b6aa",2,0.60)
	_stone = _shaft("4c5463",1,0.18)
	_basalt = _shaft("5c5660",1,0.25)
	_wet_rock = _shaft("789296",0,0.21)
	_floor = _shaft("b49b83",0,0.19)
	_warm_glow = _glow("ffb853",2.8)
	_red_glow = _glow("ff4f28",2.1)
	_teal_glow = _glow("61f2d2",1.16)
	_pipe_teal_mat = _shaft("359a92",2,0.67)
	_abyss_lava_mat = _shaft("4b211b",3,0.34)

	for i in 5:
		_rock_meshes.append(shale_mesh(_rng, _basalt))

	_build_abyss_and_walls()
	_build_lift_and_old_fork()
	_build_north_catwalk_and_vent()
	_build_pump_room()
	_build_cage_lookout_and_twin_cages()
	_build_shift_office_and_caldera()
	_flush(self)

	branches.name = "ShaftBranches"
	add_child(branches)
	_register_prop(Branches.LOG_POS, Vector2(1.78,0.65))
	_register_prop(Branches.SWITCH_POS, Vector2(0.83,0.36))
	_register_prop(Branches.FITTER_POS, Vector2(0.61,0.69))
	_register_prop(Branches.VALVE_POS, Vector2(1.18,0.42))
	_hoists = Rescue.new()
	_hoists.name = "LookoutHoists"
	_hoists.lookout = true
	_hoists.evacuated = is_shift_office_open()
	add_child(_hoists)
	_build_dynamic_parts()
	_build_job_props()
	_build_lighting_and_atmosphere()
	sync_visual_state(true)

func _lantern(p: Vector3, s: float, glow_mat: Material) -> void:
	_tube(p+Vector3.UP*0.16*s,p+Vector3.UP*0.23*s,0.18*s,_steel)
	_tube(p-Vector3.UP*0.14*s,p+Vector3.UP*0.16*s,0.106*s,glow_mat)
	_tube(p-Vector3.UP*0.19*s,p-Vector3.UP*0.14*s,0.15*s,_brass)
	for v in [Vector3.LEFT,Vector3.RIGHT,Vector3.BACK,Vector3.FORWARD]:
		var side: Vector3 = p+v*0.117*s
		_tube(side-Vector3.UP*0.14*s,side+Vector3.UP*0.16*s,0.014*s,_copper)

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
	_flush(self)
	_shore_lights()
	_flush(self)
	# Separate the walls so only the foreground disappears when orbiting.
	for x_wall: float in [-10.8, 18.6]:
		var inward := -signf(x_wall)
		_block(Vector3(x_wall, 1.5, 2.5), Vector3(2.2, 13.0, 38.0), _stone)
		for iz in range(-13, 20, 4):
			var p := Vector3(x_wall + inward * 1.15, 0.0, iz)
			_block(p, Vector3(0.42, 14., 0.38), _timber)
			_beam(p + Vector3(0, -2, 0), p + Vector3(0, 2, 4), 0.21, _timber)
			for y in [-1., 2., 5.]:
				_block(p + Vector3(0, y, 2), Vector3(0.25, 0.35, 4.0), _steel)
				_block(p + Vector3.UP*y, Vector3(0.5, 0.46, 0.58), _copper)
			for j in 4:
				var shelf := p+Vector3(inward*0.17,-3.65+j*2.4,1.3+_rng.randf_range(-0.55,0.55))
				_rock(shelf,Vector3(_rng.randf_range(0.56,1.10),_rng.randf_range(1.7,3.6),2.57))
			_rock(p + Vector3(inward * 0.1, -5.3, 1.5), Vector3(1.2, _rng.randf_range(3.6, 6.4), 2.7))
		_cutaway("WestWall" if x_wall < 0. else "EastWall", Vector3(x_wall, 1., 2.5), Vector3(3.4, 14., 38.))
	_block(Vector3(4.0, 2.2, -15.2), Vector3(32.0, 12.5, 2.4), _stone)
	for ix in range(-8, 17, 4):
		_block(Vector3(float(ix), 1.8, -13.8), Vector3(0.7, 11.0, 0.9), _steel)
		_rock(Vector3(ix, -4.6, -13.6), Vector3(3., _rng.randf_range(4.,8.), 1.5))
	_cutaway("NorthWall", Vector3(4., 2., -15.2), Vector3(32., 13., 4.))
	# South edge low cliff skirt (top stays at y=-0.12 so camera never gets occluded!)
	_block(Vector3(4.0, -2.62, 19.6), Vector3(32.0, 5.0, 2.0), _stone)
	# Layered crag rocks along shaft edges for silhouette depth
	for rp in [
		[Vector3(-9.2, 0.2, -9.0), Vector3(1.6, 2.4, 1.8)],
		[Vector3(-9.4, -0.2, 5.2), Vector3(1.5, 2.0, 1.7)],
		[Vector3(16.8, 0.4, -7.8), Vector3(1.4, 2.2, 1.6)],
		[Vector3(16.9, -0.3, 5.5), Vector3(1.4, 1.9, 1.5)],
		[Vector3(6.2, -3.65, 11.7), Vector3(1.1, 2.2, 1.0)],
		[Vector3(-1.4, -3.6, 11.7), Vector3(1.2, 2.1, 1.0)],
	]:
		_rock(rp[0], rp[1])
	# Basalt shelves at the channel lip, out of reach below the walking surfaces.
	for side: float in [-1.,1.]:
		for i in 12:
			var x := 3.8 + side * _rng.randf_range(1.65,2.4)
			_rock(Vector3(x,-5.7, i*1.23 - 6.7),Vector3(1.,_rng.randf_range(0.8,2.3),1.2))

func _cutaway(label: String, center: Vector3, size: Vector3) -> void:
	var group := Node3D.new()
	group.name = label
	add_child(group)
	_flush(group)
	_cutaways.append({"node": group, "bounds": AABB(center - size*0.5, size), "faded": false})

func _update_cutaways() -> void:
	var camera := get_viewport().get_camera_3d()
	var party := get_node_or_null("../Party")
	if not camera or not party:
		return
	var eye := camera.global_position
	for part: Dictionary in _cutaways:
		var bounds: AABB = part.bounds
		var fade := false
		for actor: Node3D in party.get_children():
			if not actor.visible:
				continue
			if part.node.name == &"StoneRidge":
				if actor.position.z < 11.5 and actor.position.z > 8.8 and eye.z > 12.1 and actor.position.x < 8.0:
					fade = true
					break
				continue
			if bounds.grow(0.22).intersects_segment(eye, actor.global_position + Vector3.UP * 0.66) != null:
				fade = true
				break
		if fade == part.faded:
			continue
		part.faded = fade
		if part.node.name.ends_with("Wall"):
			part.node.visible = not fade
			continue
		for mesh: MultiMeshInstance3D in part.node.get_children():
			mesh.material_override = _ghost if fade else null

func _add_slab(cx: float, cz: float, w: float, d: float, y: float, mat: Material, depth: float = 4.6) -> void:
	_skirt(cx,cz,w,d,y)
	_block(Vector3(cx, y - 0.12, cz), Vector3(w, 0.24, d), mat)
	_block(Vector3(cx, y - 0.24 - depth * 0.5, cz), Vector3(w - 0.12, depth, d - 0.12), _stone)

func _add_ramp(p_a: Vector3, p_b: Vector3, width: float, mat: Material) -> void:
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
		_beam(p_a + side * s * gauge + Vector3.UP * 0.04, p_b + side * s * gauge + Vector3.UP * 0.04, 0.069, _steel)
		var edge := side*s*gauge + Vector3.UP*0.079
		_beam(p_a+edge, p_b+edge, 0.023, _polish)
	var dist := p_a.distance_to(p_b)
	var ties := maxi(2, int(dist / 0.62))
	for i in ties:
		var p := p_a.lerp(p_b, float(i) / float(ties - 1))
		_beam(p - side * (gauge * 0.87) + Vector3.UP * 0.015, p + side * (gauge * 0.87) + Vector3.UP * 0.015, 0.085, _timber)
		for sign_s: float in [-1.,1.]:
			var head := p+side*sign_s*gauge*0.71
			_tube(head+Vector3.UP*0.05,head+Vector3.UP*0.076,0.036,_brass)

func _wheel(p: Vector3, r: float) -> void:
	_arc(p, r, r*0.18, _brass, 0., TAU)
	_arc(p + Vector3.BACK*0.04, r*0.78, r*0.08, _copper, 0., TAU)
	for i in 4:
		var spoke := Vector3(cos(i * PI/4.), sin(i * PI/4.), 0.) * r
		_beam(p - spoke, p + spoke, 0.065, _copper)
	_tube(p-Vector3.BACK*0.19,p+Vector3.BACK*0.09,0.127,_steel)
	_tube(p+Vector3.BACK*0.08,p+Vector3.BACK*0.16,0.085,_brass)
	for i in 8:
		var bolt := p+Vector3(cos(i*PI/4.),sin(i*PI/4.),0.)*r
		_tube(bolt,bolt+Vector3.BACK*0.063,0.033,_polish)

func _route_seal(p: Vector3, sign_z: float) -> void:
	var north := sign_z < 0.0
	var mat := _warm_glow if north else _teal_glow
	_tube(p-Vector3.UP*0.034,p+Vector3.UP*0.028,0.47,_steel)
	_arc(p+Vector3.UP*0.036,0.32,0.022,_copper,0.,TAU,true)
	_arc(p + Vector3.UP*0.042, 0.41, 0.052, _brass, 0., TAU, true)
	for i in (1 if north else 2):
		var dx := 0.0 if north else (i - 0.5)*0.24
		_block(p+Vector3(dx,0.048,0.), Vector3(0.11,0.04,0.46), mat)
	for side in [-1.,1.]:
		_beam(p+Vector3(side*0.32,0.046,sign_z*0.51), p+Vector3(0.,0.046,sign_z*0.68),0.075,mat)

func _build_lift_and_old_fork() -> void:
	# Main landing deck (x: 8.2..16.2, z: -2.3..2.3, y=0.85)
	_add_slab(12.2, 0.0, 8.0, 4.6, 0.85, _floor)
	_add_rails(Vector3(15.2, 0.85, 0.0), Vector3(8.5, 0.85, 0.0))
	_flush(self)
	# Lift, cross-braces and a traction wheel. Keep the ramp aperture clear.
	for sz: float in [-1.25, 1.25]:
		for x in [13.8, 15.4]:
			_solid_block(Vector3(x, 2.65, sz), Vector3(0.21, 3.6, 0.21), _timber)
			for y in [1.0, 2.8, 4.35]:
				_block(Vector3(x,y,sz), Vector3(0.3, 0.18, 0.3), _brass)
		_beam(Vector3(13.8, 4.33, sz), Vector3(15.4, 4.33, sz), 0.19, _steel)
		_beam(Vector3(13.8, 3.45, sz), Vector3(14.62, 4.33, sz), 0.14, _copper)
		_beam(Vector3(15.4, 3.45, sz), Vector3(14.62, 4.33, sz), 0.14, _copper)
		_solid_block(Vector3(14.6, 1.26, sz), Vector3(1.6, 0.1, 0.1), _steel)
		_lantern(Vector3(13.7, 2.58, sz), 0.85, _warm_glow)
		_cutaway("LiftBack" if sz < 0. else "LiftFront", Vector3(14.6, 2.65, sz), Vector3(1.96, 3.6, 0.28))
	_block(Vector3(14.6, 4.48, 0.0), Vector3(1.9, 0.22, 2.8), _steel)
	_wheel(Vector3(14.6,4.54,0.2), 0.62)
	_cutaway("LiftTop", Vector3(14.6, 4.73, 0), Vector3(1.98, 0.76, 2.78))
	# The pipe runs down the outside of the north stair instead of across it.
	_pipe(Vector3(14.2, 1.62, -1.95), Vector3(12.92, 1.62, -1.95), 0.094, _copper)
	_pipe(Vector3(12.92, 1.62, -1.95), Vector3(12.92, 2.37, -5.37), 0.094, _copper)
	_solid_block(Vector3(12.92,1.27,-1.95), Vector3(0.32, 0.84, 0.32), _brass)
	_block(Vector3(12.92,1.64,-1.76),Vector3(0.23,0.23,0.13),_warm_glow)
	for sign_z: float in [-1.,1.]:
		_route_seal(Vector3(11.4, 0.88, sign_z*1.42), sign_z)
		var light := _warm_glow if sign_z < 0. else _teal_glow
		for i in 3:
			var z := sign_z * (2.56 + i * 1.07)
			var y := get_ground_y(Vector3(11.4,0,z))
			for x in [10.23, 12.57]:
				_block(Vector3(x, y+0.13, z),Vector3(0.17,0.18,0.28), _steel)
				_block(Vector3(x, y+0.24, z),Vector3(0.14,0.06,0.21), light)
	for dx: float in [-0.14, 0.14]:
		_block(Vector3(10.0 + dx, 0.93, 0.36), Vector3(0.08, 0.04, 0.24), _teal_glow)
	# Broken bridge stub on east bank (clearly communicates broken bridge gap)
	_block(Vector3(8.15, 0.80, 0.0), Vector3(0.55, 0.18, 2.3), _timber)
	_beam(Vector3(8.2, 0.72, -1.05), Vector3(7.5, 0.55, -1.05), 0.11, _steel)
	_beam(Vector3(8.2, 0.72, 1.05), Vector3(7.6, 0.62, 1.05), 0.11, _steel)

func _build_north_catwalk_and_vent() -> void:
	# North ramp up from Old Fork
	_add_ramp(Vector3(11.4, 0.85, -2.1), Vector3(11.4, 1.65, -5.2), 2.5, _timber)
	# Upper wooden riveted catwalk (x: -4.5..12.7, z: -7.5..-4.9, y=1.65)
	for i in 49:
		var x := -4.60 + (i+0.5)*17.4/49.
		_block(Vector3(x,1.56,-6.2),Vector3(0.344,0.18,_rng.randf_range(2.65,2.79)),_timber if i%7 in [0,4] else _oak)
		for z in [-7.38,-5.02]:
			_tube(Vector3(x,1.64,z),Vector3(x,1.68,z),0.036,_brass)
	for z in [-7.31,-5.09]:
		_block(Vector3(4.1,1.34,z),Vector3(17.4,0.27,0.24),_timber)
		for i in 4:
			var brace := Vector3(-3.4+3.8*i,1.20,z)
			_beam(brace,brace+Vector3(3.8,-2.83,0.),0.16,_timber)
			_beam(brace+Vector3.DOWN*2.83,brace+Vector3.RIGHT*3.8,0.16,_timber)
	# Support trestles underneath so nothing floats
	for sx: float in [-3.4, 0.4, 4.2, 8.0, 11.8]:
		_block(Vector3(sx, -1.4, -7.2), Vector3(0.26, 6.0, 0.26), _timber)
		_block(Vector3(sx, -1.4, -5.2), Vector3(0.26, 6.0, 0.26), _timber)
		_beam(Vector3(sx, -1.2, -7.2), Vector3(sx, 1.45, -5.2), 0.12, _steel)
	# Cover alcove with supply crates (lets player hide & time patrol)
	_block(Vector3(5.4, 1.56, -7.9), Vector3(3.4, 0.18, 1.3), _timber)
	_solid_block(Vector3(4.3, 2.02, -7.7), Vector3(0.72, 0.74, 0.72), _timber)
	_solid_block(Vector3(6.5, 1.98, -7.8), Vector3(0.66, 0.66, 0.66), _oak)
	_add_rails(Vector3(11.8, 1.65, -6.1), Vector3(-3.6, 1.65, -6.1), 0.64)
	# Ore tip siding: the released cart clears the patrol lane rather than rolling into the party.
	for i in 10:
		_block(Vector3(4.64+i*0.25,1.56,-4.33),Vector3(0.236,0.18,1.64),_timber)
	for x in [4.64,6.94]:
		_beam(Vector3(x,0.12,-5.23),Vector3(x,1.47,-3.62),0.18,_steel)
		_block(Vector3(x,1.72,-3.63),Vector3(0.18,0.34,0.18),_brass)
		_lantern(Vector3(x,2.,-3.63),0.64,_warm_glow)
	_add_rails(Vector3(6.2, 1.65, -6.1), Vector3(6.2, 1.65, -3.65), 0.64)
	_block(Vector3(6.2, 1.79, -3.62), Vector3(1.52, 0.28, 0.16), _steel)
	# West Vent Gallery (x: 0.7..3.7, z: -13.0..-7.1, y=1.65)
	_add_slab(2.2, -10.1, 3.1, 5.9, 1.65, _wet_rock)
	_add_rails(Vector3(2.2, 1.65, -7.4), Vector3(2.2, 1.65, -12.4), 0.60)
	# Tom's crooked lantern carving on west rock wall of Vent Gallery
	_block(Vector3(0.62, 2.45, -11.2), Vector3(0.22, 1.4, 1.3), _stone)
	_block(Vector3(0.76, 2.55, -11.2), Vector3(0.05, 0.36, 0.26), _warm_glow)
	# Vent nest iron arch (leads to act1_vent_swarm) with iron bars over soft teal glow
	_solid_block(Vector3(2.2, 2.9, -12.95), Vector3(2.5, 2.5, 0.35), _steel)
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
	_pipe(Vector3(9.92, 0.22, 4.95), Vector3(9.92, 0.76, 2.1), 0.126, _pipe_teal_mat)
	_pipe(Vector3(9.92, 0.22, 4.95), Vector3(7.4, 0.22, 4.95), 0.126, _pipe_teal_mat)
	for x in [7.4, 8.66, 9.92]:
		_block(Vector3(x, 0.16, 4.95), Vector3(0.14, 0.42, 0.33), _brass)
	# Pipe terminates just outside the traversable area. No pipe at knee height.
	_pipe(Vector3(7.4, 0.20, 4.95), Vector3(7.4, -0.6, 4.95), 0.126, _pipe_teal_mat)
	_solid_block(Vector3(7.4, 0.56, 6.35), Vector3(1.46, 1.12, 0.72), _steel)
	for side in [-1.,1.]:
		var p := Vector3(7.4 + side*0.64, 0., 6.36)
		_pipe(p, p + Vector3.UP*1.44, 0.107, _pipe_teal_mat)
		_block(p + Vector3.UP*1.35, Vector3(0.28,0.13,0.27), _brass)
		_lantern(p + Vector3.UP*1.58, 0.74, _teal_glow)
	_block(Vector3(7.4, 1.16, 6.35), Vector3(1.32, 0.16, 0.54), _copper)
	_wheel(Vector3(7.4, 0.85, 6.85), 0.51)
	for i in 6:
		var p := Vector3(4.76 - i*1.79,0.,5.13)
		_block(p + Vector3.UP*0.29, Vector3(0.18,0.88,0.18), _steel)
		for h in [0.22,0.37,0.52]:
			_block(p + Vector3(0.,h,0.1),Vector3(0.19,0.056,0.04),_teal_glow)
		if i < 5:
			_beam(p + Vector3.UP*0.43,p + Vector3(-1.79,0.43,0.), 0.12, _copper)
	# One-time tool chest (revealed after draining)
	_build_lockbox()
	# Masonry lip and rust stains stay outside the walking strip.
	for i in 21:
		var x := -4.4+i*0.464
		_block(Vector3(x,-0.068,5.004),Vector3(0.443,0.35,0.20),_basalt if i%3==0 else _wet_rock)
		if x < -3.4 or x > 3.1:
			_block(Vector3(x,-0.042,7.95),Vector3(0.443,0.294,0.20),_stone)
	# SW Ramp climbing from Pump Room West to Twin-Cage Lookout
	_add_ramp(Vector3(-3.4, 0.0, 5.4), Vector3(-3.4, 0.85, 2.5), 2.5, _stone)

func _build_cage_lookout_and_twin_cages() -> void:
	# Twin-Cage Lookout deck (x: -6.4..0.6, z: -2.6..2.6, y=0.85)
	_add_slab(-2.9, 0.0, 7.0, 5.3, 0.85, _floor)
	_add_rails(Vector3(0.3, 0.85, 0.0), Vector3(-5.8, 0.85, 0.0))
	# Drawbridge handwheel on east edge
	_solid_block(POI["bridge_wheel"] + Vector3(0.0, 0.52, -0.82), Vector3(0.34, 1.04, 0.34), _steel)
	_wheel(POI["bridge_wheel"] + Vector3(0.0, 0.92, -0.62), 0.34)
	# A pair of floor inlays lines up with the pressure plates in the fight.
	for sign_z: float in [-1., 1.]:
		_route_seal(Vector3(-4.0, 0.88, sign_z * 1.64), sign_z)
	_flush(self)
	# Gate posts leading to Twin-Cage Battle
	for sz: float in [-1.15, 1.15]:
		_solid_block(Vector3(-5.9, 2.0, sz), Vector3(0.28, 2.3, 0.28), _steel)
		_lantern(Vector3(-5.9, 3.2, sz), 0.78, _red_glow)
		_cutaway("GateNorth" if sz < 0 else "GateSouth", Vector3(-5.9,2.,sz), Vector3(0.32,2.6,0.32))

func _build_shift_office_and_caldera() -> void:
	# South Hallway from Pump East to Shift Office
	_add_slab(11.4, 10.0, 2.5, 4.2, 0.0, _floor)
	# Shift Office Sanctuary (x: 8.5..16.3, z: 11.5..17.5, y=0.0)
	_add_slab(12.4, 14.5, 7.8, 6.0, 0.0, _oak)
	# Dispatch lever, signal mast and a short section of the lower siding.
	if GameState.depths_state.get("active_run_tag","")=="act1_ore_run":
		var pos: Vector3 = POI.rail_signal
		for i in 6:
			_block(pos+Vector3(i*0.29-0.6,0.041,0),Vector3(0.18,0.075,1.36),_timber)
		for sign_z: float in [-1.,1.]:
			_block(pos+Vector3(0.12,0.098,sign_z*0.44),Vector3(1.6,0.08,0.086),_steel)
		_solid_block(pos+Vector3.UP*0.29,Vector3(0.63,0.48,0.65),_steel)
		_block(pos+Vector3.UP*0.58,Vector3(0.67,0.09,0.69),_brass)
		_tube(pos+Vector3.UP*0.62,pos+Vector3(0.32,1.16,0),0.049,_copper)
		_block(pos+Vector3(0.32,1.16,0),Vector3(0.14,0.13,0.38),_warm_glow)
		for j in 3:
			_block(pos+Vector3(-0.19+0.19*j,0.31,0.334),Vector3(0.104,0.19,0.04),_teal_glow)
	# Warm stove + kettle + Baldo's workbench
	_solid_block(Vector3(14.5, 0.55, 12.1), Vector3(1.1, 1.1, 0.9), _steel)
	_block(Vector3(14.5, 0.48, 12.56), Vector3(0.55, 0.36, 0.08), _warm_glow)
	_block(Vector3(14.4, 1.24, 12.1), Vector3(0.32, 0.28, 0.32), _copper)
	# Workbench table at POI["shift_bench"]
	_solid_block(POI["shift_bench"] + Vector3(0.0, 0.46, 0.0), Vector3(2.1, 0.14, 0.92), _oak)
	for sx: float in [-0.88, 0.88]:
		_block(POI["shift_bench"] + Vector3(sx, 0.22, 0.0), Vector3(0.14, 0.44, 0.76), _steel)
	_block(POI["shift_bench"] + Vector3(-0.4, 0.62, 0.0), Vector3(0.45, 0.22, 0.26), _steel)
	# Door leaves, firebricks and a paired set of oil-pressure lines.
	for side: float in [-1.,1.]:
		for i in 6:
			var z := 14.5+side*0.698
			_block(Vector3(16.007,0.324+i*0.505,z),Vector3(0.091,0.475,1.044),_copper if i==0 or i==5 else _steel)
			for dz in [-0.38,0.38]:
				var stud := Vector3(15.958,0.33+i*0.505,z+dz)
				_tube(stud-Vector3.RIGHT*0.052,stud,0.053,_brass)
		var p := Vector3(15.81,0.,14.5+side*1.34)
		_pipe(p,p+Vector3.UP*3.76,0.144,_copper)
		for h in [0.19,1.13,2.45,3.36]:
			_block(p+Vector3.UP*h,Vector3(0.45,0.151,0.45),_steel)
		_beam(Vector3(15.911,0.32,14.5+side*1.17),Vector3(15.911,1.31,14.5+side*0.23),0.091,_brass)
		_beam(Vector3(15.911,2.85,14.5+side*1.17),Vector3(15.911,1.91,14.5+side*0.23),0.091,_brass)
	_block(Vector3(15.92,3.24,14.5),Vector3(0.33,0.28,3.29),_copper)
	_block(Vector3(15.74,3.25,14.5),Vector3(0.05,0.07,2.58),_warm_glow)
	_solid_block(Vector3(16.25, 1.75, 14.5), Vector3(0.42, 3.5, 3.2), _steel)
	_block(Vector3(16.02, 1.65, 14.5), Vector3(0.08, 2.9, 0.18), _red_glow)
	for sz: float in [-1.3, 1.3]:
		_solid_block(Vector3(15.9, 1.75, 14.5 + sz), Vector3(0.36, 3.5, 0.36), _brass)
	_flush(self)
	# Molten Caldera: North Safe Stone Ridge (y=0.48) + Low Ore Bed (y=0.0)
	_add_slab(2.4, 13.0, 10.2, 1.8, 0.48, _stone)
	_add_ramp(Vector3(7.4, 0.48, 13.0), Vector3(9.0, 0.0, 13.0), 1.8, _stone)
	_add_ramp(Vector3(-2.6, 0.48, 13.0), Vector3(-4.2, 0.0, 13.0), 1.8, _stone)
	_cutaway("StoneRidge",Vector3(2.4,-1.89,13.0),Vector3(13.2,5.11,1.8))
	# Low Ore Bed & side connectors
	_add_slab(3.6, 16.0, 8.6, 2.3, 0.0, _wet_rock)
	_add_slab(8.0, 15.2, 2.2, 3.6, 0.0, _wet_rock)
	_add_slab(-1.8, 15.2, 2.4, 3.6, 0.0, _wet_rock)
	# 熔岩釜南缘受热焦化警示木桩（静态微脉动余烬，贴近热源边缘且不阻挡通道）
	for sx_idx: int in range(2):
		var post_x: float = 0.45 if sx_idx == 0 else 6.95
		var scorch_post := MeshInstance3D.new()
		var spm := BoxMesh.new()
		spm.size = Vector3(0.24, 0.72, 0.24)
		spm.material = PixelBurnFx.create_burn_material({
			"base_color": Color(0.36, 0.25, 0.18),
			"grain_dark_color": Color(0.19, 0.13, 0.09),
			"pixels_per_meter": 20.0,
			"grain_axis": Vector3(0.0, 1.0, 0.0),
			"grain_spread": 2.2,
			"heat_origin": Vector3(0.0, -0.22, -0.10),
			"max_radius": 0.64,
			"burn_progress": 0.40,
			"char_band": 0.18,
			"fire_band": 0.04,
			"flame_intensity": 0.55,
			"ember_intensity": 0.90,
			"discard_burned": false,
			"seed_offset": float(sx_idx) * 3.7,
		})
		scorch_post.mesh = spm
		scorch_post.position = Vector3(post_x, 0.34, 17.28)
		add_child(scorch_post)
	# Shift Office warm lantern posts along north wall for strong sanctuary identity
	for lx: float in [9.6, 15.2]:
		_solid_block(Vector3(lx, 1.15, 11.8), Vector3(0.14, 2.3, 0.14), _steel)
		_lantern(Vector3(lx, 2.1, 11.8), 0.78, _warm_glow)
	# Colossus Vestibule Sanctuary (x: -8.4..-3.6, z: 12.0..17.0, y=0.0)
	_add_slab(-6.0, 14.5, 4.9, 5.2, 0.0, _floor)
	_solid_block(Vector3(-4.2, 1.15, 12.2), Vector3(0.14, 2.3, 0.14), _steel)
	_lantern(Vector3(-4.2, 2.1, 12.2), 0.74, _warm_glow)
	# Colossus Gate (West edge of vestibule)
	_solid_block(Vector3(-8.35, 1.75, 14.5), Vector3(0.40, 3.5, 3.1), _steel)
	_block(Vector3(-8.12, 1.65, 14.5), Vector3(0.08, 2.8, 0.22), _red_glow)

func _make_dynamic_ore_vein(vid: String, pos: Vector3, col: Color) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Vein_" + vid
	holder.position = pos
	add_child(holder)
	var base := MeshInstance3D.new()
	var bm := _rock_meshes[1]
	_solid_props.append(Rect2(Vector2(pos.x, pos.z) - Vector2(0.38,0.33), Vector2(0.76,0.66)))
	base.mesh = bm
	base.scale = Vector3(0.43,0.42,0.35)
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
		var sm := CylinderMesh.new()
		sm.top_radius = 0.014
		sm.bottom_radius = 0.14
		sm.height = 0.58 + float(i)*0.13
		sm.radial_segments = 5
		sm.material = cmat
		shard.mesh = sm
		shard.position = Vector3(cos(ang) * 0.18, 0.48, sin(ang) * 0.18)
		shard.rotation = Vector3(0.43, ang, -0.22)
		crystals.add_child(shard)
	return crystals

func _build_signal_lamps() -> void:
	for i in 3:
		var lamp := MeshInstance3D.new()
		var stud := CylinderMesh.new()
		stud.top_radius = 0.12
		stud.bottom_radius = 0.15
		stud.height = 0.09
		stud.radial_segments = 8
		stud.material = _brass
		lamp.mesh = stud
		lamp.position = Vector3(10.73 - 0.58*i, 0.95, -0.36)
		add_child(lamp)
		_signal_lamps.append(lamp)
	if _state().pipe_answered:
		set_reply_lights(3)

func set_reply_lights(count: int) -> void:
	if _signal_tween:
		_signal_tween.kill()
	for i in _signal_lamps.size():
		_signal_lamps[i].material_override = _teal_glow if i < count else null

func send_knocks() -> void:
	set_reply_lights(0)
	_signal_tween = create_tween()
	for lamp in _signal_lamps:
		_signal_tween.tween_callback(lamp.set_material_override.bind(_warm_glow))
		_signal_tween.tween_interval(0.35)

func _build_dynamic_parts() -> void:
	_build_signal_lamps()
	# 0. Dynamic ore veins (crystals hide cleanly once harvested in this run)
	ore_vein_nodes["vent_vein"] = _make_dynamic_ore_vein("vent_vein", POI["vent_vein"], Color("e8b24c"))
	ore_vein_nodes["deep_vein"] = _make_dynamic_ore_vein("deep_vein", Branches.ORE_POS, Color("4df1eb"))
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
	wm.size = Vector2(9.16, 2.82)
	wm.material = Branches.pool_material(wm.size)
	pump_water.mesh = wm
	pump_water.position = Vector3(0.10, 0.34, 6.5)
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
	_build_shift_gate()

	# 5. Pushable Ore Cart on North Catwalk
	mine_cart_node = Node3D.new()
	mine_cart_node.name = "PushableMineCart"
	mine_cart_node.position = POI["mine_cart"]
	add_child(mine_cart_node)
	_build_wagon()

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
	lm.size = Vector2(7.80, 2.4)
	caldera_warn_mat = _shaft("451613",4,0.53)
	lm.material = caldera_warn_mat
	caldera_lava.mesh = lm
	caldera_lava.position = Vector3(3.9, -0.35, 16.10)
	add_child(caldera_lava)

func _build_lighting_and_atmosphere() -> void:
	var lights := [
		# Lift landing warm light + shaft blue daylight
		[Vector3(13.6, 3.2, 0.0), Color("ffb45e"), 3.25, 6.1],
		[Vector3(10.0, 4.5, 0.0), Color("73bfff"), 2.9, 7.5],
		# North catwalk & vent gallery
		[Vector3(5.5, 3.8, -6.2), Color("ffae5b"), 2.0, 10.5],
		[Vector3(2.2, 3.6, -10.8), Color("7de0d8"), 1.8, 8.5],
		# Flooded pump room cool teal reflections
		[Vector3(8.2, 2.2, 6.8), Color("66e8df"), 3.2, 6.5],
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
		_light_levels.append(omni.light_energy)

func sync_visual_state(instant: bool = true) -> void:
	branches.sync(_state(),instant)
	open_lockbox(true)
	sync_job()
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
		south_gate_grille.visible = not is_shift_office_open()
	if mine_cart_node != null:
		var diverted := bool(_state().get("patrol_diverted", false))
		var tz := -4.25 if diverted else POI["mine_cart"].z
		if instant:
			_roll(tz)
		elif not is_equal_approx(tz,mine_cart_node.position.z):
			if _cart_tween:_cart_tween.kill()
			_cart_tween = create_tween()
			_cart_tween.tween_method(_roll,mine_cart_node.position.z,tz,0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for vid: String in ore_vein_nodes.keys():
		var cnode := ore_vein_nodes[vid] as Node3D
		if cnode != null:
			cnode.visible = not GameState.has_harvested_depths_node(vid)

func _process(delta: float) -> void:
	_time += delta
	for i in _flicker_lights.size():
		_flicker_lights[i].light_energy = _light_levels[i] * (1.0 + sin(_time * 3.2 + float(i) * 1.7) * 0.04)
	_update_cutaways()

var _chest_lid: Node3D
var _chest_light: Node3D
var _wheels: Array[Node3D] = []
var _cart_tween: Tween
var crew: Sprite3D
var _job_parts: Dictionary = {}
var _signals: Array[MeshInstance3D] = []

func _build_lockbox() -> void:
	var p: Vector3 = POI.tool_chest
	_register_prop(p,Vector2(1.05,0.69))
	_block(p+Vector3.UP*0.11,Vector3(1.02,0.18,0.64),_steel)
	for s: float in [-1.,1.]:
		for i in 3:
			_block(p+Vector3(0.,0.19+i*0.118,s*0.285),Vector3(0.99,0.107,0.066),_oak)
		_block(p+Vector3(s*0.48,0.31,0.),Vector3(0.067,0.39,0.55),_timber)
		for z in [-0.31,0.31]:
			_block(p+Vector3(s*0.36,0.295,z),Vector3(0.087,0.45,0.056),_brass)
			for y in [0.15,0.44]:
				var c := p+Vector3(s*0.36,y,z)
				_tube(c,c+Vector3.BACK*signf(z)*0.055,0.025,_steel)
	_block(p+Vector3(0.,0.38,0.34),Vector3(0.2,0.21,0.06),_brass)
	_block(p+Vector3(0.,0.39,0.38),Vector3(0.043,0.095,0.022),_steel)
	_flush(self)
	_chest_lid = Node3D.new()
	_chest_lid.name = "CopperBoundLid"
	add_child(_chest_lid)
	_chest_lid.position = p+Vector3(0.,0.505,-0.318)
	for i in 8:
		var z := 0.04+i*0.08
		var y := 0.095+0.116*sin(PI*z/0.64)
		_block(Vector3(0.,y*0.5,z),Vector3(1.025,y,0.082),_oak)
		for s: float in [-1.,1.]:
			_block(Vector3(s*0.36,y*0.5,z),Vector3(0.089,y+0.034,0.082),_brass)
	_block(Vector3(0.,0.028,0.65),Vector3(1.05,0.067,0.057),_steel)
	_flush(_chest_lid)
	_chest_light = Node3D.new()
	add_child(_chest_light)
	_block(p+Vector3(0.,0.53,0.346),Vector3(0.97,0.025,0.026),_warm_glow)
	_flush(_chest_light)

func open_lockbox(instant: bool) -> void:
	var opened := bool(_state().tool_chest_opened)
	_chest_light.visible = not opened
	var angle := -1.76 if opened else 0.
	if instant: _chest_lid.rotation.x = angle
	else: _chest_lid.create_tween().tween_property(_chest_lid,"rotation:x",angle,0.54).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _build_wagon() -> void:
	# Keep the hopper inside CART_SIZE. Both axles run along the siding.
	var cart := mine_cart_node
	_block(Vector3(0.,0.33,0.),Vector3(0.98,0.12,0.69),_steel)
	for side: float in [-1.,1.]:
		var axis := Vector3(0.,0.26,side*0.243)
		_tube(axis-Vector3.RIGHT*0.46,axis+Vector3.RIGHT*0.46,0.067,_steel)
		for i in 4:
			var h := 0.405+i*0.133
			var w := 0.415+i*0.035
			var d := 0.279+i*0.029
			_block(Vector3(0.,h,side*d),Vector3(w*2.+0.063,0.132,0.056),_copper if i==3 else _steel)
			_block(Vector3(side*w,h,0.),Vector3(0.06,0.132,d*2.),_steel)
		for sx: float in [-1.,1.]:
			_beam(Vector3(sx*0.28,0.34,side*0.313),Vector3(sx*0.34,0.89,side*0.392),0.061,_brass)
			var stud := Vector3(sx*0.34,0.81,side*0.38)
			_tube(stud,stud+Vector3.BACK*side*0.046,0.032,_polish)
		_block(Vector3(0.,0.885,0.387*side),Vector3(1.14,0.053,0.051),_polish)
		_block(Vector3(0.54*side,0.885,0.),Vector3(0.052,0.053,0.78),_polish)
	for i in 11:
		var center := Vector3((i%4-1.55)*0.225,0.754+0.1*sin(i*3.82),floorf(i/4.)*0.186-0.18)
		_add(_rock_meshes[i%5],Transform3D(Basis(Vector3.UP,i*1.85).scaled_local(Vector3(0.184,0.32,0.16)),center))
		if i%3==2:_beam(center,center+Vector3(0.073,0.34,0.069),0.105,_brass)
	_flush(cart)
	for s: float in [-1.,1.]:
		var axle := Node3D.new()
		axle.position = Vector3(0.,0.261,s*0.243)
		cart.add_child(axle)
		_wheels.append(axle)
		for side: float in [-1.,1.]:
			var c := Vector3.RIGHT*side*0.32
			_tube(c-Vector3.RIGHT*0.07,c+Vector3.RIGHT*0.07,0.185,_steel)
			_tube(c,c+Vector3.RIGHT*side*0.12,0.086,_brass)
			for i in 3:
				var spoke := Vector3(0.,cos(i*PI/3.),sin(i*PI/3.))*0.156
				var hub := c+Vector3.RIGHT*side*0.08
				_beam(hub-spoke,hub+spoke,0.025,_polish)
		_flush(axle)

func _roll(z: float) -> void:
	mine_cart_node.position.z = z
	for axle in _wheels: axle.rotation.x = (z-POI.mine_cart.z)/0.185

func _build_shift_gate() -> void:
	for s: float in [-1.,1.]:
		var p := Vector3(11.4+s*1.31,0.,9.6)
		_block(p+Vector3.UP*1.25,Vector3(0.26,2.5,0.48),_steel)
		for h in [0.16,1.94,2.38]:
			_block(p+Vector3.UP*h,Vector3(0.32,0.19,0.56),_copper)
		_lantern(p+Vector3(0.,2.12,0.32),0.84,_teal_glow if is_shift_office_open() else _red_glow)
	_flush(self)
	for i in range(-4,5):
		_block(Vector3(i*0.26,1.16,0.),Vector3(0.071,2.28,0.075),_steel)
	for y in [0.2,1.13,2.18]:
		_block(Vector3(0.,y,0.),Vector3(2.32,0.134,0.16),_copper)
		for x in [-1.,-0.46,0.,0.46,1.]:
			_tube(Vector3(x,y,-0.106),Vector3(x,y,0.106),0.044,_brass)
	for s: float in [-1.,1.]:
		_beam(Vector3(1.05*s,2.12,0.),Vector3(0.,1.14,0.),0.082,_brass)
	_flush(south_gate_grille)
	# Remove the raised portcullis from the camera path.
	south_gate_grille.visible = not is_shift_office_open()

func _build_job_props() -> void:
	var job := Jobs.current(_state())
	if job==Jobs.RAIL:
		crew = Sprite3D.new()
		crew.texture = preload("res://assets/sprites/npc_mechanic.png")
		crew.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		crew.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		crew.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		crew.pixel_size = 1.55/crew.texture.get_height()
		add_child(crew)
		crew.position = Vector3(POI.rail_splice.x if _state().rail_stage==2 else POI.rail_start.x,0.82,6.1)
		for id: String in ["rail_splice","rail_end"]:
			var patch := Node3D.new()
			patch.position = POI[id]
			add_child(patch)
			_job_parts[id] = patch
			for sign_z: float in [1.,-1.]:
				var p := Vector3(0.,0.088,sign_z*0.34)
				_block(p,Vector3(0.53,0.072,0.17),_copper)
				for dx: float in [-0.19,0.19]:
					var bolt := p+Vector3.RIGHT*dx
					_tube(bolt,bolt+Vector3.UP*0.082,0.062,_warm_glow)
			_flush(patch)
	elif job==Jobs.TIDE:
		for id: String in Jobs.SAMPLES:
			var sample := Node3D.new()
			sample.position = POI[id]
			add_child(sample)
			_job_parts[id] = sample
			_register_prop(sample.position,Vector2(0.68,0.56))
			var base := _rock_meshes[1]
			_add(base,Transform3D(Basis.from_scale(Vector3(0.39,0.32,0.29)),sample.position))
			_flush(self)
			var quartz := _surface("","66cdb9")
			quartz.emission_enabled = true
			quartz.emission = Color("2e807c")
			for i in 5:
				var tilt := Vector3(cos(1.25*i),0.,sin(1.25*i))
				var point := tilt*0.19
				var tip := point+tilt*0.12+Vector3.UP*(0.39+0.092*i)
				_beam(point,tip,0.135,quartz)
				_beam(tip-(tip-point).normalized()*0.052,tip,0.105,_teal_glow)
			_arc(Vector3.UP*0.139,0.47,0.049,_brass,0.,TAU,true)
			_flush(sample)
		var trough := Node3D.new()
		trough.position = POI.quench
		add_child(trough)
		_job_parts.quench = trough
		_tube(Vector3.ZERO,Vector3.UP*0.5,0.46,_steel)
		_tube(Vector3.UP*0.47,Vector3.UP*0.59,0.51,_copper)
		_tube(Vector3.UP*0.58,Vector3.UP*0.61,0.433,_pipe_teal_mat)
		_arc(Vector3.UP*0.62,0.32,0.021,_teal_glow,0.,TAU,true)
		for i in 8:
			var rib := Vector3(cos(i*PI/4.),0.,sin(i*PI/4.))*0.457
			_tube(rib,rib+Vector3.UP*0.48,0.049,_brass)
		_register_prop(POI.quench,Vector2.ONE)
		_flush(trough)
		for i in 7:
			var beacon := MeshInstance3D.new()
			var shape := BoxMesh.new()
			shape.size = Vector3(0.63,0.09,0.14)
			beacon.mesh = shape
			beacon.position = Vector3(0.37+1.1*i,0.183,15.01)
			add_child(beacon)
			_signals.append(beacon)
	sync_job()

func sync_job() -> void:
	var st := _state()
	for id: String in _job_parts:
		var part: Node3D = _job_parts[id]
		if id in Jobs.SAMPLES:part.visible = Jobs.enabled(st,id)
		elif id in Jobs.RAIL_STOPS:part.visible = Jobs.goal(st)==id
	if crew:crew.visible = Jobs.current(st)==Jobs.RAIL and st.pump_drained
	if Jobs.current(st)!=Jobs.TIDE:
		for beacon in _signals:beacon.hide()

func signal_tide(seconds: float) -> void:
	for i in _signals.size():
		var next := _red_glow if seconds>=5.2 else (_brass if i>=ceili((5.2-seconds)*7./5.2) else (_warm_glow if seconds>=3.6 else _teal_glow))
		if _signals[i].material_override!=next:_signals[i].material_override=next
