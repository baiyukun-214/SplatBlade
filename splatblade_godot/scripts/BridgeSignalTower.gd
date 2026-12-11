extends MeshInstance3D
## Octagonal border beacon. Static masonry, ironwork and joinery share one mesh.

const FLAME := preload("res://shaders/bridge_signal_flame.gdshader")
var _ashlar := SurfaceTool.new()
var _trim := SurfaceTool.new()
var _iron := SurfaceTool.new()
var _copper := SurfaceTool.new()
var _wood := SurfaceTool.new()

func build(masonry: StandardMaterial3D, capstone: StandardMaterial3D, timber: StandardMaterial3D) -> void:
	for surface: SurfaceTool in [_ashlar, _trim, _iron, _copper, _wood]:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ashlar.set_material(masonry)
	_trim.set_material(capstone)
	_wood.set_material(timber)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("38434a")
	metal.metallic = 0.69
	metal.roughness = 0.62
	metal.roughness_texture = preload("res://assets/models/village/T_RockTrim_ORM.png")
	metal.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	metal.uv1_triplanar = true
	metal.uv1_scale = Vector3(0.6, 0.30, 0.6)
	_iron.set_material(metal)
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color("927150")
	bronze.metallic = 0.64
	bronze.roughness = 0.58
	bronze.roughness_texture = metal.roughness_texture
	bronze.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	bronze.uv1_triplanar = true
	bronze.uv1_scale = metal.uv1_scale
	_copper.set_material(bronze)
	_build_keep()
	_build_entrance()
	_build_beacon()
	var tower_mesh := ArrayMesh.new()
	for surface: SurfaceTool in [_ashlar, _trim, _iron, _copper, _wood]:
		surface.commit(tower_mesh)
	mesh = tower_mesh
	_add_flames()
	_ashlar = null
	_trim = null
	_iron = null
	_copper = null
	_wood = null

func _frustum(surface: SurfaceTool, center: Vector3, bottom: float, top: float, height: float, sides := 8, rotation_y := PI / 8.0) -> void:
	var piece := CylinderMesh.new()
	piece.radial_segments = sides
	piece.rings = 0
	piece.bottom_radius = bottom
	piece.top_radius = top
	piece.height = height
	surface.append_from(piece, 0, Transform3D(Basis(Vector3.UP, rotation_y), center))

func _course(surface: SurfaceTool, bottom: float, top: float, r1: float, r2: float, sides := 8) -> void:
	_frustum(surface, Vector3.UP * (bottom + top) * 0.5, r1, r2, top - bottom, sides)

func _block(surface: SurfaceTool, center: Vector3, size: Vector3, facing := Basis.IDENTITY) -> void:
	var block := BoxMesh.new()
	block.size = size
	surface.append_from(block, 0, Transform3D(facing, center))

func _rod(surface: SurfaceTool, a: Vector3, b: Vector3, lower_radius: float, upper_radius: float) -> void:
	var direction := b - a
	var tube := CylinderMesh.new()
	tube.radial_segments = 8
	tube.rings = 0
	tube.bottom_radius = lower_radius
	tube.top_radius = upper_radius
	tube.height = direction.length()
	surface.append_from(tube, 0, Transform3D(Basis(Quaternion(Vector3.UP, direction.normalized())), (a + b) * 0.5))

func _build_keep() -> void:
	_course(_ashlar, -0.88, 0.20, 1.77, 1.64)
	_course(_trim, 0.20, 0.37, 1.66, 1.55)
	_course(_ashlar, 0.37, 2.59, 1.53, 1.22)
	_course(_trim, 1.91, 2.02, 1.38, 1.36)
	_course(_trim, 2.44, 2.60, 1.32, 1.36)
	_course(_ashlar, 2.60, 2.85, 1.41, 1.56)
	_course(_trim, 2.85, 2.99, 1.59, 1.55)
	for i in 8:
		var angle := TAU * i / 8.0
		var radial := Vector3(sin(angle), 0, cos(angle))
		var facing := Basis(Vector3.UP, angle)
		# Corbels carry the oversailing fighting gallery. Notches between the merlons
		# keep the beacon visible from the far bank and break the wall silhouette.
		_block(_trim, radial * 1.26 + Vector3.UP * 2.48, Vector3(0.25, 0.30, 0.26), facing)
		_block(_ashlar, radial * 1.33 + Vector3.UP * 3.13, Vector3(0.66, 0.29, 0.23), facing)
		_block(_trim, radial * 1.33 + Vector3.UP * 3.30, Vector3(0.72, 0.08, 0.28), facing)
		if i in [1, 2, 5, 7]:
			_block(_iron, radial * 1.25 + Vector3.UP * 1.77, Vector3(0.10, 0.54, 0.04), facing)
			_block(_trim, radial * 1.26 + Vector3.UP * 1.49, Vector3(0.27, 0.08, 0.12), facing)

func _build_entrance() -> void:
	var door := Vector3(-0.12, 0, 1.41)
	# Each door leaf has an arched top. Dressed radial stones follow the same arch.
	for i in 8:
		var offset := (i - 3.5) * 0.090
		var top := 1.36 + sqrt(maxf(0.0, 0.365 * 0.365 - offset * offset))
		var height := top - 0.36
		_block(_wood, door + Vector3(offset, 0.36 + height * 0.5, 0.012), Vector3(0.088, height, 0.105))
	for side: float in [-1.0, 1.0]:
		for i in 4:
			_block(_trim, door + Vector3(side * 0.46, 0.49 + i * 0.25, 0.002), Vector3(0.175, 0.239, 0.28))
	for i in 9:
		var angle := (i + 0.5) * PI / 9
		_block(_trim, door + Vector3(cos(angle) * 0.455, 1.36 + sin(angle) * 0.455, 0.008), Vector3(0.165, 0.186, 0.30), Basis(Vector3.BACK, angle - PI * 0.5))
	for y: float in [0.65, 1.20]:
		_block(_iron, door + Vector3(0, y, 0.074), Vector3(0.70, 0.061, 0.035))
		for x: float in [-0.30, 0.30]:
			_block(_copper, door + Vector3(x, y, 0.095), Vector3(0.035, 0.035, 0.018))
	# Ferruled side buttress and the hoist wheel used to lift the weather shutters.
	var hoist := Vector3(1.23, 2.22, 0.34)
	var ring := TorusMesh.new()
	ring.rings = 20
	ring.ring_segments = 6
	ring.inner_radius = 0.20
	ring.outer_radius = 0.243
	var basis := Basis(Vector3.FORWARD, PI * 0.5)
	_iron.append_from(ring, 0, Transform3D(basis, hoist))
	for i in 3:
		var ray := Vector3(0, cos(i * PI / 3.0), sin(i * PI / 3.0)) * 0.21
		_rod(_iron, hoist - ray, hoist + ray, 0.016, 0.016)
	_rod(_copper, hoist - Vector3.RIGHT * 0.22, hoist + Vector3.RIGHT * 0.065, 0.046, 0.048)

func _build_beacon() -> void:
	# The hood opens toward the bridge. Rear baffles keep a crosswind off the fire.
	for i in 6:
		var angle := TAU * i / 6.0 + PI / 6.0
		var radial := Vector3(sin(angle), 0, cos(angle))
		_rod(_iron, radial * 1.03 + Vector3.UP * 2.96, radial * 1.12 + Vector3.UP * 3.68, 0.091, 0.064)
		_rod(_iron, radial * 1.12 + Vector3.UP * 3.68, radial * 1.03 + Vector3.UP * 4.33, 0.064, 0.058)
		_rod(_iron, radial * 1.03 + Vector3.UP * 4.33, radial * 0.83 + Vector3.UP * 4.65, 0.058, 0.078)
		_frustum(_copper, radial * 1.11 + Vector3.UP * 3.64, 0.084, 0.084, 0.073)
		if radial.z < -0.15:
			for j in 4:
				var basis := Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, -0.24)
				_block(_iron, radial * 0.98 + Vector3.UP * (3.44 + 0.20 * j), Vector3(0.94, 0.216, 0.074), basis)
	_course(_trim, 2.99, 3.15, 0.45, 0.38)
	_course(_iron, 3.15, 3.37, 0.27, 0.33, 12)
	_course(_iron, 3.35, 3.61, 0.29, 0.64, 12)
	_course(_copper, 3.59, 3.65, 0.67, 0.65, 12)
	for i in 10:
		var r := Vector3(sin(i * TAU / 10), 0, cos(i * TAU / 10))
		_rod(_iron, r * 0.41 + Vector3.UP * 3.42, r * 0.62 + Vector3.UP * 3.79, 0.038, 0.025)
	for i in 3:
		var a := Vector3(sin(i * PI / 3), 0, cos(i * PI / 3)) * 0.47
		_rod(_wood, -a + Vector3.UP * 3.66, a + Vector3.UP * (3.68 + i * 0.05), 0.062, 0.070)

	# Overlapping, sloping metal courses form a domed smoke cowl with a vented crown.
	_course(_copper, 4.52, 4.60, 1.27, 1.30, 12)
	_course(_iron, 4.595, 4.73, 1.34, 1.16, 12)
	_course(_iron, 4.73, 4.93, 1.16, 1.04, 12)
	_course(_iron, 4.93, 5.18, 1.04, 0.76, 12)
	_course(_iron, 5.18, 5.36, 0.76, 0.38, 12)
	_course(_copper, 5.35, 5.42, 0.39, 0.34, 12)
	for i in 12:
		var angle := TAU * i / 12 + PI / 8
		var radial := Vector3(sin(angle), 0, cos(angle))
		_rod(_copper, radial * 1.30 + Vector3.UP * 4.63, radial * 1.04 + Vector3.UP * 4.94, 0.017, 0.015)
		_rod(_copper, radial * 1.04 + Vector3.UP * 4.94, radial * 0.76 + Vector3.UP * 5.19, 0.015, 0.015)
		_rod(_copper, radial * 0.76 + Vector3.UP * 5.19, radial * 0.38 + Vector3.UP * 5.37, 0.015, 0.012)
	for i in 6:
		var v := Vector3(sin(TAU * i / 6), 0, cos(TAU * i / 6)) * 0.25
		_rod(_iron, v + Vector3.UP * 5.42, v + Vector3.UP * 5.61, 0.034, 0.034)
	_course(_iron, 5.60, 5.74, 0.41, 0.115, 8)
	_course(_copper, 5.735, 6.03, 0.115, 0.007, 8)

func _add_flames() -> void:
	var flame := SurfaceTool.new()
	flame.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material := ShaderMaterial.new()
	material.shader = FLAME
	flame.set_material(material)
	for tongue in 7:
		var phase := TAU * tongue / 7.0
		var center := Vector3(cos(phase), 0, sin(phase)) * (0.0 if tongue == 0 else 0.27)
		var height := 0.69 if tongue == 0 else 0.35 + 0.17 * sin(phase * 2.0)
		var previous := PackedVector3Array()
		for level in 4:
			var t := float(level) / 3.0
			var r: float = [0.082, 0.143, 0.087, 0.004][level]
			var ring := PackedVector3Array()
			for j in 7:
				var a := TAU * j / 7 + phase + t * 0.7
				ring.append(center + Vector3(cos(a) * r + 0.09 * t, t * height, sin(a) * r))
			if level > 0:
				for j in 7:
					var k := (j + 1) % 7
					for id: int in [j, j + 7, k, k, j + 7, k + 7]:
						var upper := id >= 7
						flame.set_uv(Vector2(phase, t if upper else t - 1.0 / 3.0))
						flame.add_vertex(ring[id % 7] if upper else previous[id])
			previous = ring
	var fire := MeshInstance3D.new()
	fire.name = "SignalFire"
	fire.position = Vector3(0, 3.67, 0)
	fire.mesh = flame.commit()
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fire)
