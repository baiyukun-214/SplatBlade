extends RefCounted

const GROUND_SHADER := preload("res://shaders/bridge_riverbank.gdshader")
const MOSS := preload("res://assets/textures/grass_moss_albedo.png")

static func shore_x(side: int, z: float) -> float:
	# The river widens at the crossing and curls behind the two headlands.
	var bend := 1.55 * sin(z * 0.39 + side * 0.8) + 0.78 * sin(z * 0.78)
	return 11.85 + smoothstep(1.9, 7.5, absf(z)) * (bend - 1.05)

static func height_at(x: float, z: float) -> float:
	var side := 1 if x > 0.0 else -1
	var inland := absf(x) - shore_x(side, z)
	var shelves := -3.58 + 2.22 * smoothstep(-2.7, -0.85, inland)
	shelves += 1.42 * smoothstep(-0.67, 1.75, inland) + 1.35 * smoothstep(2.2, 5.9, inland)
	var folds := sin(z * 0.89 + x * 0.41) * 0.22 + sin(x * 1.24 - z * 0.44) * 0.14
	shelves += folds * smoothstep(-2.3, 0.2, inland)
	var road_z := 0.58 * sin((absf(x) - 12.0) * 0.38)
	var road := -3.35 + 3.32 * smoothstep(-2.2, -0.1, inland)
	road += smoothstep(0.3, 8.5, inland) * (1.25 if side < 0 else 0.92)
	var grade := lerpf(road, shelves, smoothstep(1.15, 3.7, absf(z - road_z)))
	# The watchtower sits on a cut shoulder, with sloping ground around the footing.
	var shoulder := (Vector2(x, z) - Vector2(-15.7, -4.5)).abs()
	var terrace := 1.0 - smoothstep(1.45, 2.85, maxf(shoulder.x, shoulder.y))
	var land_height := lerpf(grade, 1.12, terrace)
	var distant_tip := smoothstep(16.0, 24.6, absf(z) + sin(x * 0.47) * 1.8)
	var outer_edge := smoothstep(24.5, 29.5, absf(x) + sin(z * 0.33) * 1.5)
	return lerpf(land_height, -3.65, maxf(distant_tip, outer_edge))

static func ground(x: float, z: float) -> Vector3:
	return Vector3(x, height_at(x, z), z)

static func make_terrain(side: int, parent: Node3D) -> void:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns := 43
	var rows := 101
	for row in rows:
		var z := -29.0 + row * 0.54
		for column in columns:
			var x := side * (shore_x(side, z) - 3.15 + column * 0.54)
			builder.set_normal(Vector3(height_at(x - 0.08, z) - height_at(x + 0.08, z), 0.16, height_at(x, z - 0.08) - height_at(x, z + 0.08)).normalized())
			builder.add_vertex(ground(x, z))
	for row in range(rows - 1):
		for column in range(columns - 1):
			var a := row * columns + column
			var b := a + 1
			var c := a + columns
			var d := c + 1
			var order := [a, b, c, b, d, c] if side > 0 else [a, c, b, b, c, d]
			for index: int in order:
				builder.add_index(index)
	var material := ShaderMaterial.new()
	material.shader = GROUND_SHADER
	material.set_shader_parameter("moss", MOSS)
	material.set_shader_parameter("soil", preload("res://assets/textures/bridge_shore/moss_and_shale.webp"))
	var surface := MeshInstance3D.new()
	surface.name = "ShoreTerrain"
	surface.mesh = builder.commit()
	surface.material_override = material
	parent.add_child(surface)
