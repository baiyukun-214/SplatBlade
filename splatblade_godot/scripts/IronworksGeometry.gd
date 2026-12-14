extends Node3D
## Shared batched stone, brass and timber geometry for the Red Iron works.
var _rng := RandomNumberGenerator.new()
var _batches: Dictionary = {}
var _rock_meshes: Array[ArrayMesh] = []

func _surface(texture: String, tint: String, density: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(tint)
	m.roughness = 0.83
	if texture != "":
		var path := "res://assets/textures/" + texture
		m.albedo_texture = load(path + "_albedo.png")
		m.normal_enabled = true
		m.normal_texture = load(path + "_normal.png")
		m.normal_scale = 0.65
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * density
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func _glow(tint: String, energy: float) -> StandardMaterial3D:
	var m := _surface("", tint)
	m.emission_enabled = true
	m.emission = Color(tint)
	m.emission_energy_multiplier = energy
	return m

func _add(piece: Variant, pose: Transform3D) -> void:
	if not _batches.has(piece):
		_batches[piece] = []
	_batches[piece].append(pose)

func _flush(parent: Node3D) -> void:
	for piece in _batches:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		if piece is Material:
			var box := BoxMesh.new()
			box.material = piece
			mm.mesh = box
		else:
			mm.mesh = piece
		var poses: Array = _batches[piece]
		mm.instance_count = poses.size()
		for i in poses.size():
			mm.set_instance_transform(i, poses[i])
		var group := MultiMeshInstance3D.new()
		group.multimesh = mm
		parent.add_child(group)
	_batches.clear()

func _block(p: Vector3, size: Vector3, mat: Material) -> void:
	_add(mat, Transform3D(Basis.from_scale(size), p))

func _beam(a: Vector3, b: Vector3, radius: float, mat: Material) -> void:
	var axis := a.direction_to(b)
	var up := Vector3.RIGHT if absf(axis.y) > 0.99 else Vector3.UP
	var basis := Basis.looking_at(axis, up).scaled_local(Vector3(radius, radius, a.distance_to(b)))
	_add(mat, Transform3D(basis, (a + b) * 0.5))

static func shale_mesh(rng: RandomNumberGenerator, stone: Material) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous: Array[Vector3] = []
	for level in 4:
		var ring: Array[Vector3] = []
		for i in 8:
			var theta := TAU * i / 8 + 0.12 * level
			var radius: float = rng.randf_range(0.78, 1.12) * [0.85, 1.0, 0.82, 0.48][level]
			var height := level / 3.0 + rng.randf_range(-0.08, 0.08)
			ring.append(Vector3(cos(theta) * radius, height, sin(theta) * radius))
		for i in 8:
			var j := (i + 1) % 8
			if level > 0:
				for v in [previous[i], previous[j], ring[i], ring[i], previous[j], ring[j]]:
					surface.add_vertex(v)
			if level == 3:
				for v in [ring[i], ring[j], Vector3(0, 1.08, 0)]:
					surface.add_vertex(v)
		previous = ring
	surface.generate_normals()
	surface.set_material(stone)
	return surface.commit()

func _rock(p: Vector3, size: Vector3) -> void:
	var basis := Basis(Vector3.UP, _rng.randf_range(-0.4, 0.4)).scaled_local(size)
	_add(_rock_meshes[_rng.randi_range(0, 4)], Transform3D(basis, p))
