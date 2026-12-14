extends "res://scripts/IronworksGeometry.gd"
class_name RedIronMineBuilder

# Red Iron Lower Mine: three playable elevations above a lower haulage track.

const GRID_W: int = 10
const GRID_H: int = 6
const CELL_SIZE: float = 1.45
const ORIGIN_X: float = -6.525
const ORIGIN_Z: float = -3.625
const STEP_HEIGHT: float = 0.92

# 10x6 Elevation Map (z=0 is North back, z=5 is South front; x=0 is West, x=9 is East)
# Level 0 = 0.0m, Level 1 = 0.92m, Level 2 = 1.84m
const ELEVATION_MAP: Array = [
	[2, 2, 2, 1, 1, 1, 1, 2, 2, 2], # z=0 (North cliff ledges & central ridge)
	[2, 2, 1, 1, 0, 0, 1, 1, 2, 2], # z=1 (Stepped flanks descending to center)
	[2, 1, 1, 0, 0, 0, 0, 1, 1, 1], # z=2 (West vantage ledge -> central pit -> East ramp)
	[1, 1, 0, 0, 0, 0, 0, 0, 1, 1], # z=3 (Main mine floor & ramp)
	[1, 0, 0, 0, 1, 1, 0, 0, 0, 1], # z=4 (South central raised ore dais!)
	[0, 0, 0, 0, 1, 1, 0, 0, 0, 0], # z=5 (South mine walkway)
]

static func get_cell_elevation(cell: Vector2i) -> int:
	if cell.x < 0 or cell.x >= GRID_W or cell.y < 0 or cell.y >= GRID_H:
		return 0
	var row: Array = ELEVATION_MAP[cell.y]
	return int(row[cell.x])

static func elevation_to_y(elev: int) -> float:
	return float(elev) * STEP_HEIGHT

static func grid_to_world(cell: Vector2i) -> Vector3:
	var elev: int = get_cell_elevation(cell)
	return Vector3(
		ORIGIN_X + float(cell.x) * CELL_SIZE,
		elevation_to_y(elev),
		ORIGIN_Z + float(cell.y) * CELL_SIZE
	)

# Static scenery is batched by material. The logical grid is used only for the deck
# and exposed risers; the gallery, rails and lift continue beyond its perimeter.
var _lamps: Array[OmniLight3D] = []
var _timber: StandardMaterial3D
var _oak: StandardMaterial3D
var _steel: StandardMaterial3D
var _brass: StandardMaterial3D
var _stone: StandardMaterial3D
var _slate: StandardMaterial3D
var _floor: StandardMaterial3D
var _flare: StandardMaterial3D
var _coals: StandardMaterial3D
var _time := 0.0
var _north: Node3D
var _hoist: Node3D
var _winch: Node3D
var _cage: Node3D
var _cables: Node3D

func _ready() -> void:
	_rng.seed = 4379
	_timber = _surface("wood_plank", "af9374", 0.36)
	_oak = _surface("wood_plank", "dbb58c", 0.28)
	_steel = _surface("", "46505a")
	_steel.metallic = 0.45
	_brass = _surface("", "c69b62")
	_brass.metallic = 0.32
	_stone = _surface("stone_wall", "8c8b8b", 0.27)
	_slate = _surface("stone_cobble", "646e71", 0.29)
	_floor = _surface("stone_cobble", "a8a39f", 0.43)
	_flare = _glow("ffb350", 4.8)
	_coals = _glow("f47a37", 1.22)
	for i in 5:
		_rock_meshes.append(shale_mesh(_rng, _slate))
	_build_terraces()
	_build_depth()
	_flush(self)
	_north = Node3D.new()
	_north.name = "HaulageGallery"
	add_child(_north)
	_build_gallery()
	_build_daylight()
	_ore_cart(Vector3(-5.8, 1.05, -5.8))
	_flush(_north)
	var machinery := preload("res://scripts/IronworksMachinery.gd").new()
	_north.add_child(machinery)
	machinery.install(false)
	_hoist = Node3D.new()
	_hoist.name = "OreLift"
	add_child(_hoist)
	_build_lift()

func _process(delta: float) -> void:
	_time += delta
	for i in _lamps.size():
		_lamps[i].light_energy = 2.25 + sin(_time * 4.3 + i * 2.4) * 0.13 + sin(_time * 7.6 + i) * 0.07
	# Cut away tall structures only when orbiting behind them.
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var view := cam.global_basis.z
		_north.visible = view.z > -0.16
		_hoist.visible = view.x < 0.24

		if _hoist.visible:
			# Pay the rope out from the fixed hub, keeping both ends attached.
			var rise := 0.74 * cos(_time * 0.53) - 0.14
			_winch.rotation.z = rise / 0.66
			_cage.position.y = rise
			_cables.scale.y = (2.22 - rise) / 2.22

func _build_terraces() -> void:
	# Staggered boards run across cell boundaries. Keep the walking plane at y=0
	# relative to its tier so mesh picking and the projected range stay aligned.
	var grain := RandomNumberGenerator.new()
	grain.seed = 6103
	var pine := _surface("wood_plank", "bf9f7d", 0.33)
	var aged := _surface("wood_plank", "907e70", 0.38)
	var recess := _surface("", "30292a")
	for z in GRID_H:
		var x := 0
		while x < GRID_W:
			var start := x
			var level := get_cell_elevation(Vector2i(x, z))
			while x < GRID_W and get_cell_elevation(Vector2i(x, z)) == level:
				x += 1
			var p := grid_to_world(Vector2i(start, z))
			var width := (x - start) * CELL_SIZE
			p.x += (width - CELL_SIZE) * 0.5
			if level == 0:
				_block(p - Vector3.UP * 0.14, Vector3(width, 0.28, CELL_SIZE), _floor)
			else:
				_block(p - Vector3.UP * 0.20, Vector3(width, 0.16, CELL_SIZE), recess)
				var tones := [_timber, pine, aged, _timber] if level == 1 else [pine, _oak, _oak, _timber]
				for j in 5:
					var left := p.x - width * 0.5
					var right := left + width
					while right - left > 0.02:
						var length := grain.randf_range(1.75, 3.7)
						if right - left - length < 0.68:
							length = right - left
						var center := Vector3(left + length * 0.5, p.y - 0.061, p.z + (j - 2) * 0.29)
						_block(center, Vector3(length - 0.016, 0.122, 0.279), tones[grain.randi_range(0, 3)])
						for sign_x in [-1, 1]:
							var peg := center + Vector3((length * 0.5 - 0.092) * sign_x, 0.061, 0)
							_block(peg, Vector3(0.041, 0.008, 0.041), _steel)
						left += length
			_block(p - Vector3.UP * (p.y * 0.5 + 1.54), Vector3(width - 0.015, p.y + 2.52, CELL_SIZE - 0.015), _stone)
	for z in GRID_H:
		for x in GRID_W:
			var cell := Vector2i(x, z)
			var p := grid_to_world(cell)
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var next := cell + d
				var outside := not Rect2i(0, 0, GRID_W, GRID_H).has_point(next)
				if not outside and get_cell_elevation(next) >= get_cell_elevation(cell):
					continue
				var face := Vector3(d.x, 0, d.y)
				var side := Vector3(-d.y, 0, d.x)
				var lip := p + face * (CELL_SIZE * 0.5) - Vector3.UP * 0.076
				_beam(lip - side * 0.725, lip + side * 0.725, 0.135, _oak)
				var h := p.y + 2.5 if outside else STEP_HEIGHT - 0.12
				var post := lip - side * 0.62
				_block(post - Vector3.UP * h * 0.5, Vector3(0.13, h, 0.13), _timber)
				_block(post - Vector3.UP * 0.14, Vector3(0.15, 0.10, 0.15), _steel)
				_block(post + face * 0.08 - Vector3.UP * 0.14, Vector3.ONE * 0.053, _brass)
				if not outside:
					# Recessed ladder rungs sit within the riser, below both targeting planes.
					var top := lip + face * 0.057
					for edge in [-1, 1]:
						var stile: Vector3 = top + side * (edge * 0.31)
						_beam(stile, stile - Vector3.UP * 0.80, 0.064, _steel)
						_block(stile + Vector3.UP * 0.048, Vector3(0.094, 0.053, 0.094), _brass)
					for j in 3:
						var rung := top + face * 0.054 - Vector3.UP * (0.16 + j * 0.25)
						_beam(rung - side * 0.36, rung + side * 0.36, 0.068, _oak)
				if outside:
					_beam(post - Vector3.UP * 1.62, lip + side * 0.68 - Vector3.UP * 0.28, 0.16, _timber)
	# Cart rails run through the lowest, central aisle.
	for i in 15:
		_block(Vector3(-4.05 + i * 0.58, 0.006, 0.725), Vector3(0.16, 0.018, 1.24), _timber)
	for z: float in [0.31, 1.14]:
		_block(Vector3(0, 0.018, z), Vector3(8.68, 0.026, 0.082), _steel)
		_block(Vector3(0, 0.032, z), Vector3(8.68, 0.006, 0.033), _brass)
		for j in 15:
			_block(Vector3(-4.05 + j * 0.58, 0.02, z), Vector3(0.10, 0.021, 0.18), _steel)
	# Braced ore transfer hatch on the central dais, with a brass inset and
	# a seam down the middle. Its edges stop short of the range overlay.
	var grate := Vector3(0, STEP_HEIGHT + 0.006, 2.90)
	for side in [-1, 1]:
		for i in 2:
			var edge := Vector3.RIGHT if i == 0 else Vector3.BACK
			var across := edge.cross(Vector3.UP)
			var mid: Vector3 = grate + edge * (1.31 * side)
			_beam(mid - across * 1.34, mid + across * 1.34, 0.053, _steel)
			for j in 8:
				_block(mid + across * ((j - 3.5) * 0.35) + Vector3.UP * 0.021, Vector3(0.058, 0.022, 0.058), _brass)
		_block(grate + Vector3.RIGHT * side * 0.075, Vector3(0.086, 0.038, 2.53), _steel)
		for dz: float in [-0.93, 0.93]:
			_block(grate + Vector3(side * 0.16, 0.015, dz), Vector3(0.28, 0.035, 0.12), _brass)

func _build_depth() -> void:
	_block(Vector3(0, -4.4, 0), Vector3(90, 1, 90), _slate)
	for i in 145:
		var angle := _rng.randf_range(0, TAU)
		var x := cos(angle)
		var z := sin(angle)
		var r := _rng.randf_range(1.25, 2.95) / maxf(absf(x), absf(z))
		var s := _rng.randf_range(0.5, 2.8)
		_rock(Vector3(x * (7.4 * r + s), -4.3, z * (4.55 * r + s)), Vector3(s, _rng.randf_range(2, 4), s))
	for side in [-1, 1]:
		var x: float = side * 8.35
		_block(Vector3(x, -2.32, 0), Vector3(1.05, 0.32, 12), _coals)
		for i in 38:
			var z := _rng.randf_range(-12, 12)
			_rock(Vector3(x + _rng.randf_range(-0.65, 0.65), -3, z), Vector3(0.46, _rng.randf_range(0.72, 1.25), 0.69))
		_light(self, Vector3(x, -0.6, 1.4), Color("ff592a"), 5.2)
		for i in 17:
			var p := Vector3(side * _rng.randf_range(7.8, 8.5), -2.8, _rng.randf_range(-6, 6))
			_rock(p, Vector3(0.48, _rng.randf_range(1.5, 2.9), 0.83))
	for i in 33:
		var x := _rng.randf_range(-12.0, 12.0)
		_rock(Vector3(x, -3.8, _rng.randf_range(5.9, 7.4)), Vector3(1.1, _rng.randf_range(2.3, 3.9), 1.4))
	# A lower track in the foreground gives the pit a visible floor.
	_block(Vector3(0, -1.17, 5.52), Vector3(27, 0.24, 1.73), _timber)
	for i in 45:
		_block(Vector3(-13 + 0.6 * i, -1.01, 5.52), Vector3(0.18, 0.12, 1.48), _oak)
	for z: float in [5.05, 6.0]:
		_block(Vector3(0, -0.91, z), Vector3(27, 0.14, 0.09), _steel)
	for x: float in [-7.25, -4.5, 4.5, 7.25]:
		_lantern(self, Vector3(x, 0.11, 4.62))
	_ore_cart(Vector3(-7.8, -0.85, 5.54))
	for x: float in [-8.4, 8.8]:
		_light(self, Vector3(x, 1.9, 3.0), Color("5dbabc"), 4.6)
		for i in 8:
			var foot := Vector3(x + _rng.randf_range(-0.42, 0.42), -1.85, _rng.randf_range(2.3, 3.6))
			_rock(foot, Vector3(0.39, _rng.randf_range(1.4, 2.5), 0.52))

func _ore_cart(p: Vector3) -> void:
	var wheel := CylinderMesh.new()
	wheel.top_radius = 0.24
	wheel.bottom_radius = 0.24
	wheel.height = 0.14
	wheel.radial_segments = 12
	wheel.material = _steel
	for side in [-1, 1]:
		for end in [-1, 1]:
			var center := p + Vector3(end * 0.56, 0.23, side * 0.52)
			_add(wheel, Transform3D(Basis(Vector3.RIGHT, PI / 2), center))
			_block(center + Vector3.BACK * side * 0.08, Vector3.ONE * 0.12, _brass)
		for y: float in [0.41, 0.98]:
			_block(p + Vector3(0, y, side * 0.55), Vector3(1.82, 0.07, 0.09), _steel)
		for x: float in [-0.68, 0.68]:
			_block(p + Vector3(x, 0.68, side * 0.56), Vector3(0.10, 0.66, 0.08), _steel)
	_block(p + Vector3.UP * 0.68, Vector3(1.74, 0.60, 1.08), _oak)
	for i in 14:
		var ore := p + Vector3(_rng.randf_range(-0.62, 0.62), 0.93, _rng.randf_range(-0.34, 0.34))
		_rock(ore, Vector3(0.26, _rng.randf_range(0.12, 0.46), 0.22))

func _light(parent: Node3D, pos: Vector3, tint: Color, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = tint
	light.omni_range = reach
	light.light_energy = 2.25
	light.omni_attenuation = 1.35
	parent.add_child(light)
	_lamps.append(light)

func _lantern(parent: Node3D, p: Vector3) -> void:
	_block(p - Vector3.UP * 0.8, Vector3(0.22, 1.6, 0.22), _timber)
	_block(p, Vector3(0.21, 0.36, 0.21), _flare)
	for y: float in [-0.21, 0.21]:
		_block(p + Vector3.UP * y, Vector3(0.33, 0.08, 0.33), _steel)
	for x: float in [-0.11, 0.11]:
		_block(p + Vector3(x, 0, 0.115), Vector3(0.028, 0.38, 0.028), _brass)
	_light(parent, p + Vector3.UP * 0.18, Color("ff963d"), 4.3)

func _build_daylight() -> void:
	var shaft := QuadMesh.new()
	shaft.size = Vector2(5.3, 8.8)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/hd2d_mine_daylight.gdshader")
	shaft.material = material
	for side: float in [-1.0, 1.0]:
		var haze := MeshInstance3D.new()
		haze.mesh = shaft
		haze.position = Vector3(side * 4.25, 4.25, -4.74)
		haze.rotation.z = side * -0.30
		haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_north.add_child(haze)
		var light := SpotLight3D.new()
		light.position = Vector3(side * 5.4, 7.8, -4.75)
		light.light_color = Color("b4e7ec")
		light.light_energy = 7.5
		light.spot_range = 12.0
		light.spot_angle = 31.0
		light.spot_attenuation = 0.72
		add_child(light)
		light.look_at(Vector3(side * 3.25, 0.0, -2.55))

func _build_gallery() -> void:
	for i in 28:
		var x := _rng.randf_range(-21, 21)
		var h := _rng.randf_range(7, 14)
		_rock(Vector3(x, -4, -_rng.randf_range(10, 14)), Vector3(_rng.randf_range(2.4, 4.1), h, 2.8))
	for side in [-1, 1]:
		for i in 12:
			_rock(Vector3(side * _rng.randf_range(10.2, 14), -4, _rng.randf_range(-10, -3)), Vector3(2.3, _rng.randf_range(4, 10), 2.1))
	for i in 10:
		var x := (i - 4.5) * 3.25
		var p := Vector3(x, 0, -6.65)
		_block(p, Vector3(0.37, 10.0, 0.42), _timber)
		for y: float in [0.88, 3.36, 4.78]:
			_block(p + Vector3.UP * y, Vector3(0.46, 0.17, 0.52), _steel)
			_block(p + Vector3(0, y, 0.28), Vector3.ONE * 0.09, _brass)
		for dx in [-1, 1]:
			_beam(p + Vector3(0, 3.1, 0), p + Vector3(dx * 1.42, 4.59, 0), 0.24, _timber)
		if absf(x) > 2.0:
			_block(p + Vector3(0, 0.9, 0.68), Vector3(3.25, 0.26, 1.93), _oak)
			_beam(p + Vector3(0, -1.0, 0), p + Vector3(0, 0.83, 1.62), 0.22, _timber)
			_block(p + Vector3(0, 1.4, 1.55), Vector3(0.11, 0.93, 0.11), _timber)
			_block(p + Vector3(0, 1.82, 1.55), Vector3(3.25, 0.12, 0.13), _timber)
		if absf(x) < 10:
			_lantern(_north, p + Vector3(0, 2.55, 0.34))
	_block(Vector3(0, 4.64, -6.65), Vector3(34, 0.38, 0.54), _oak)
	for z: float in [-7.8, -9.0, -10.2]:
		for x: float in [-1.4, 1.4]:
			_block(Vector3(x, 2.63, z), Vector3(0.25, 3.5, 0.24), _timber)
		_block(Vector3(0, 4.2, z), Vector3(3.16, 0.27, 0.24), _timber)
	_block(Vector3(0, 0.72, -8), Vector3(3.25, 0.38, 7.4), _timber)
	for i in 12:
		_block(Vector3(0, 0.94, -4.68 - i * 0.58), Vector3(1.64, 0.08, 0.16), _oak)
	for x: float in [-0.52, 0.52]:
		_block(Vector3(x, 1.01, -8.0), Vector3(0.08, 0.12, 7.2), _steel)
	_light(_north, Vector3(0, 2.2, -6.4), Color("70dff7"), 5.5)
	# Narrow furnace grates set into the far wall.
	for x: float in [-9.6, -6.0, 6.0, 9.6]:
		for i in 6:
			_block(Vector3(x + 0.22 * i, 2.0, -7.75), Vector3(0.11, 1.77, 0.16), _coals)
		_light(_north, Vector3(x, 2.32, -7.34), Color("ff7831"), 4.8)

func _build_lift() -> void:
	var center := Vector3(8.92, 0.2, -1.8)
	for x: float in [-1.28, 1.28]:
		var base := center + Vector3(x, 0, 0)
		_block(base, Vector3(0.28, 9, 0.36), _oak)
		_beam(base + Vector3(0, 2.6, 0), base + Vector3(-x * 0.78, 4, 0), 0.20, _timber)
		for y: float in [-0.4, 2.4, 3.9]:
			_block(base + Vector3.UP * y, Vector3(0.36, 0.2, 0.43), _steel)
	_block(center + Vector3.UP * 4.1, Vector3(3.48, 0.34, 0.48), _timber)
	_flush(_hoist)
	_winch = Node3D.new()
	_hoist.add_child(_winch)
	_winch.position = center + Vector3(0, 4.06, 0.32)
	for i in 16:
		var a := TAU * i / 16.0
		var b := TAU * (i + 1) / 16.0
		var hub := Vector3.ZERO
		var rim := hub + Vector3(cos(a), sin(a), 0) * 0.66
		_beam(rim, hub + Vector3(cos(b), sin(b), 0) * 0.66, 0.105, _brass)
		if i % 2 == 0:
			_beam(hub, rim, 0.07, _steel)
	_block(Vector3(0, 0, 0.04), Vector3(0.24, 0.24, 0.25), _brass)
	_flush(_winch)
	_cables = Node3D.new()
	_hoist.add_child(_cables)
	_cables.position = _winch.position
	for x: float in [-0.62, 0.62]:
		_block(Vector3(x, -1.11, 0), Vector3(0.047, 2.22, 0.047), _steel)
	_flush(_cables)
	_cage = Node3D.new()
	_hoist.add_child(_cage)
	for y: float in [0.06, 1.85]:
		_block(center + Vector3.UP * y, Vector3(2.02, 0.13, 1.63), _steel)
	for i in 8:
		_block(center + Vector3(-0.9 + 0.26 * i, 0.96, 0.75), Vector3(0.051, 1.8, 0.06), _brass)
	_lantern(_cage, center + Vector3(0, 1.24, 0))
	_flush(_cage)
