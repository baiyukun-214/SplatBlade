extends MeshInstance3D
## Three masonry barrel vaults. The entire structure is baked into two opaque mesh surfaces.

const HALF_DEPTH := 2.77
const SPRING := -2.14
const TOP := -0.065
const FOUNDATION := -3.6
const BAYS := [
	# Centre, horizontal radius, rise from springing, number of voussoirs.
	Vector4(-7.9, 2.85, 1.46, 15), Vector4(0, 3.82, 1.65, 19), Vector4(7.9, 2.85, 1.46, 15),
]

var _body := SurfaceTool.new()
var _dress := SurfaceTool.new()

func _ready() -> void:
	_body.begin(Mesh.PRIMITIVE_TRIANGLES)
	_dress.begin(Mesh.PRIMITIVE_TRIANGLES)
	_body.set_material(_stone_material(false))
	_dress.set_material(_stone_material(true))
	var left := -12.0
	for bay: Vector4 in BAYS:
		_pier_body(left, bay.x - bay.y)
		_vault(bay)
		left = bay.x + bay.y
	_pier_body(left, 12.0)
	for side: float in [-1.0, 1.0]:
		for center: float in [-11.37, -4.44, 4.44, 11.37]:
			_cutwater(center, side)
		for i in 24:
			var x := -12.0 + i
			var profile := PackedVector2Array([Vector2(x + 0.008, -0.18), Vector2(x + 0.992, -0.18), Vector2(x + 0.992, -0.016), Vector2(x + 0.008, -0.016)])
			_facing_stone(profile, side, 2.87, Color(0.89, 0.87, 0.81))
	var result := ArrayMesh.new()
	for surface: SurfaceTool in [_body, _dress]:
		surface.generate_tangents()
		surface.index()
		surface.commit(result)
	mesh = result
	_body = null
	_dress = null

func _stone_material(dressed: bool) -> StandardMaterial3D:
	var stone := StandardMaterial3D.new()
	if dressed:
		stone.albedo_texture = preload("res://assets/models/village/T_RockTrim_BaseColor.png")
		stone.normal_texture = preload("res://assets/models/village/T_RockTrim_Normal.png")
		stone.roughness_texture = preload("res://assets/models/village/T_RockTrim_ORM.png")
		stone.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	else:
		stone.albedo_texture = preload("res://assets/models/village/T_Brick_BaseColor.png")
		stone.normal_texture = preload("res://assets/models/village/T_Brick_Normal.png")
		stone.roughness_texture = preload("res://assets/models/village/T_Brick_Roughness.png")
	stone.albedo_color = Color("adb8c1") if dressed else Color("93a0ac")
	stone.vertex_color_use_as_albedo = true
	stone.normal_enabled = true
	stone.normal_scale = 0.62 if dressed else 0.80
	stone.roughness = 0.60
	stone.metallic_specular = 0.37
	stone.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return stone

func _face(surface: SurfaceTool, points: PackedVector3Array, outward: Vector3, stain: Color, uvs := PackedVector2Array()) -> void:
	var n := (points[1] - points[0]).cross(points[2] - points[0]).normalized()
	var reverse := n.dot(outward) > 0.0
	if not reverse:
		n = -n
	var horizontal := Vector3(n.z, 0.0, -n.x).normalized()
	for i in range(1, points.size() - 1):
		for index: int in [0, i + 1 if reverse else i, i if reverse else i + 1]:
			var p := points[index]
			var uv := Vector2(p.dot(horizontal), -p.y)
			if absf(n.y) > 0.70:
				uv = Vector2(p.x, p.z)
			if not uvs.is_empty():
				uv = uvs[index]
			# The middle course of RockTrim is solid cut stone. Keep wedge UVs within that strip.
			if surface == _dress:
				uv = uv * Vector2(0.075, 0.018) + Vector2(0.46, 0.50)
			else:
				uv *= 0.275
			surface.set_color(stain)
			surface.set_normal(n)
			surface.set_uv(uv)
			surface.add_vertex(p)

func _profile(point: Vector2, depth: float) -> Vector3:
	return Vector3(point.x, point.y, depth)

func _arch_point(bay: Vector4, angle: float, thickness := 0.0) -> Vector2:
	var radial := Vector2(-cos(angle) / bay.y, sin(angle) / bay.z).normalized()
	return Vector2(bay.x - bay.y * cos(angle), SPRING + bay.z * sin(angle)) + radial * thickness

func _vault(bay: Vector4) -> void:
	var count := int(bay.w)
	var arc_distance := 0.0
	for i in count:
		var a := PI * i / count
		var b := PI * (i + 1) / count
		var l := _arch_point(bay, a)
		var r := _arch_point(bay, b)
		var next_distance := arc_distance + l.distance_to(r)
		var underside := Vector3(r.y - l.y, l.x - r.x, 0.0)
		_face(_body, [_profile(l, -HALF_DEPTH), _profile(r, -HALF_DEPTH), _profile(r, HALF_DEPTH), _profile(l, HALF_DEPTH)], underside, Color(0.61, 0.63, 0.65), [Vector2(arc_distance, 0), Vector2(next_distance, 0), Vector2(next_distance, 2 * HALF_DEPTH), Vector2(arc_distance, 2 * HALF_DEPTH)])
		arc_distance = next_distance
		var key := i == count / 2
		var thick := 0.38 if key else 0.31
		var joint := 0.0038
		var block := PackedVector2Array([_arch_point(bay, a + joint, -0.025), _arch_point(bay, b - joint, -0.025), _arch_point(bay, b - joint, thick), _arch_point(bay, a + joint, thick)])
		var variation := 0.88 + 0.09 * sin(float(i * 17 + int(bay.x)))
		var stone := Color(0.98, 0.91, 0.82) * variation
		stone.a = 1.0
		if key:
			stone = Color(1.0, 0.95, 0.84)
		for side: float in [-1.0, 1.0]:
			var z := side * HALF_DEPTH
			_face(_body, [_profile(l, z), _profile(r, z), Vector3(r.x, TOP, z), Vector3(l.x, TOP, z)], Vector3.BACK * side, Color(0.73, 0.75, 0.77))
			_facing_stone(block, side, 2.98 if key else 2.91, stone)

# A shallow bevel catches grazing light around the exposed face of each stone.
func _facing_stone(profile: PackedVector2Array, side: float, depth: float, stone: Color) -> void:
	var centre := Vector2.ZERO
	for p in profile:
		centre += p
	centre /= profile.size()
	var front := PackedVector3Array()
	for i in profile.size():
		var j := (i + 1) % profile.size()
		var a := profile[i]
		var b := profile[j]
		var fa := _profile(a.move_toward(centre, 0.017), side * depth)
		var fb := _profile(b.move_toward(centre, 0.017), side * depth)
		front.append(fa)
		var ma := _profile(a, side * (depth - 0.023))
		var mb := _profile(b, side * (depth - 0.023))
		var midpoint := (a + b) * 0.5
		var edge_normal := Vector3(midpoint.x - centre.x, midpoint.y - centre.y, 0.0)
		_face(_dress, [_profile(a, side * (HALF_DEPTH - 0.008)), _profile(b, side * (HALF_DEPTH - 0.008)), mb, ma], edge_normal, stone.darkened(0.09))
		_face(_dress, [ma, mb, fb, fa], edge_normal.normalized() + Vector3.BACK * side, stone)
	_face(_dress, front, Vector3.BACK * side, stone)

func _pier_body(left: float, right: float) -> void:
	for side: float in [-1.0, 1.0]:
		var z := side * HALF_DEPTH
		_face(_body, [Vector3(left, FOUNDATION, z), Vector3(right, FOUNDATION, z), Vector3(right, TOP, z), Vector3(left, TOP, z)], Vector3.BACK * side, Color(0.69, 0.71, 0.73))
	# Vertical jambs are below the spring line. End abutments also close the ends of the bridge.
	for edge: float in [left, right]:
		var ceiling := TOP if absf(edge) == 12.0 else SPRING
		_face(_body, [Vector3(edge, FOUNDATION, -HALF_DEPTH), Vector3(edge, FOUNDATION, HALF_DEPTH), Vector3(edge, ceiling, HALF_DEPTH), Vector3(edge, ceiling, -HALF_DEPTH)], Vector3.RIGHT if edge == right else Vector3.LEFT, Color(0.54, 0.57, 0.61))

func _cutwater(x: float, side: float) -> void:
	# The splayed plinth crosses the visible waterline at -2.25 m. Above it a pitched
	# coping drains toward the pointed nose instead of exposing a flat horizontal block.
	var base := PackedVector2Array([Vector2(x - 0.58, side * 2.75), Vector2(x - 0.58, side * 3.02), Vector2(x, side * 3.57), Vector2(x + 0.58, side * 3.02), Vector2(x + 0.58, side * 2.75)])
	var courses := [Vector3(FOUNDATION, 1.12, 1.08), Vector3(-2.19, 1.12, 1.08), Vector3(-2.10, 1.01, 1.0), Vector3(-1.30, 1.01, 1.0), Vector3(-1.27, 1.07, 1.04), Vector3(-1.18, 1.07, 1.04)]
	var previous := PackedVector3Array()
	for index in courses.size():
		var course: Vector3 = courses[index]
		var layer := PackedVector3Array()
		for p in base:
			layer.append(Vector3(x + (p.x - x) * course.y, course.x, side * 2.75 + (p.y - side * 2.75) * course.z))
		if index > 0:
			for j in range(4):
				var outward := (layer[j] + layer[j + 1]) * 0.5 - Vector3(x, course.x, side * 2.75)
				var dressed := index != 3
				_face(_dress if dressed else _body, [previous[j], previous[j + 1], layer[j + 1], layer[j]], outward, Color(0.66, 0.68, 0.67) if index <= 2 else Color(0.84, 0.82, 0.75))
		previous = layer
	var peak := Vector3(x, -0.78, side * 2.75)
	for j in range(4):
		_face(_dress, [previous[j], previous[j + 1], peak], Vector3.UP, Color(0.87, 0.83, 0.77))
