extends Node3D
class_name FlammableBarricade

## 战棋可燃旧木障开路原型：
## - 由左右木栈半片 + 垂挂粗麻警示帆布 + 角灯油罐构成
## - 受击引燃后执行三段式像素热传导演出：
##   1) 布料从底边与木纹接缝沿像素网格蔓延起燃并烧出焦黑残边
##   2) 木梁沿木纹方向传导炭化烧穿并向内倾塌
##   3) 火势与点光源自然衰减，地面留下低对比像素焦炭灰烬并放行该格

var intact: bool = true
var cell: Vector2i = Vector2i.ZERO

var _left_half: Node3D
var _right_half: Node3D
var _cloth_mi: MeshInstance3D
var _oil_cask: Node3D
var _telltale_light: OmniLight3D
var _burn_light: OmniLight3D
var _flame_particles: GPUParticles3D
var _ash_patch: MeshInstance3D
var _wood_entries: Array[Dictionary] = []
var _cloth_mat: ShaderMaterial

func _ready() -> void:
	_build_structure()

func _build_structure() -> void:
	_left_half = Node3D.new()
	_left_half.position = Vector3(-0.50, 0.0, 0.0)
	add_child(_left_half)

	_right_half = Node3D.new()
	_right_half.position = Vector3(0.50, 0.0, 0.0)
	add_child(_right_half)

	# 左右立柱 + 横向交错木梁（各半片在中心 x=0 交接，烧穿后自然向内折断塌陷）
	for side_idx: int in range(2):
		var is_left := side_idx == 0
		var host := _left_half if is_left else _right_half
		var s := -1.0 if is_left else 1.0

		var post := MeshInstance3D.new()
		var pbm := BoxMesh.new()
		pbm.size = Vector3(0.15, 0.96, 0.16)
		var post_mat := PixelBurnFx.create_burn_material({
			"base_color": Color(0.40, 0.28, 0.19),
			"grain_dark_color": Color(0.22, 0.15, 0.10),
			"pixels_per_meter": 18.0,
			"grain_axis": Vector3(0.0, 1.0, 0.0),
			"grain_spread": 1.75,
			"max_radius": 0.62,
			"char_band": 0.14,
			"fire_band": 0.055,
			"noise_strength": 0.14,
			"discard_burned": true,
			"seed_offset": 1.2 + float(side_idx) * 2.1,
		})
		pbm.material = post_mat
		post.mesh = pbm
		post.position = Vector3(0.0, 0.48, 0.0)
		host.add_child(post)
		_wood_entries.append({"node": post, "mat": post_mat})

		for row_i: int in range(3):
			var plank := MeshInstance3D.new()
			var pl_bm := BoxMesh.new()
			var pw := 0.62 if row_i != 1 else 0.56
			pl_bm.size = Vector3(pw, 0.17, 0.11)
			var pmat := PixelBurnFx.create_burn_material({
				"base_color": Color(0.48, 0.35, 0.23) if row_i == 1 else Color(0.39, 0.28, 0.19),
				"grain_dark_color": Color(0.24, 0.16, 0.11),
				"pixels_per_meter": 20.0,
				"grain_axis": Vector3(1.0, 0.0, 0.0),
				"grain_spread": 1.70,
				"max_radius": 0.62,
				"char_band": 0.14,
				"fire_band": 0.06,
				"noise_strength": 0.14,
				"discard_burned": true,
				"seed_offset": float(row_i) * 1.9 + float(side_idx) * 3.4,
			})
			pl_bm.material = pmat
			plank.mesh = pl_bm
			plank.position = Vector3(-s * (pw * 0.5 - 0.05), 0.20 + float(row_i) * 0.25, 0.04 if row_i == 1 else -0.02)
			plank.rotation_degrees.z = s * (-3.5 if row_i == 1 else 2.5)
			host.add_child(plank)
			_wood_entries.append({"node": plank, "mat": pmat})

		# 斜撑木档
		var brace := MeshInstance3D.new()
		var b_bm := BoxMesh.new()
		b_bm.size = Vector3(0.11, 0.62, 0.11)
		var bmat := PixelBurnFx.create_burn_material({
			"base_color": Color(0.35, 0.24, 0.16),
			"grain_dark_color": Color(0.19, 0.13, 0.09),
			"pixels_per_meter": 18.0,
			"grain_axis": Vector3(0.0, 1.0, 0.0),
			"grain_spread": 1.65,
			"max_radius": 0.60,
			"char_band": 0.14,
			"fire_band": 0.055,
			"noise_strength": 0.14,
			"discard_burned": true,
			"seed_offset": 7.3 + float(side_idx),
		})
		b_bm.material = bmat
		brace.mesh = b_bm
		brace.position = Vector3(-s * 0.14, 0.30, 0.16)
		brace.rotation_degrees = Vector3(-26.0, 0.0, s * 18.0)
		host.add_child(brace)
		_wood_entries.append({"node": brace, "mat": bmat})

	# 垂挂在木障正面的红色警示帆布条带（点燃后先从底部边缘烧出像素残边）
	_cloth_mi = MeshInstance3D.new()
	var cm := PlaneMesh.new()
	cm.orientation = PlaneMesh.FACE_Z
	cm.size = Vector2(0.82, 0.54)
	cm.subdivide_width = 8
	cm.subdivide_depth = 8
	_cloth_mat = PixelBurnFx.create_burn_material({
		"base_color": Color(0.64, 0.22, 0.16),
		"grain_dark_color": Color(0.42, 0.13, 0.10),
		"pixels_per_meter": 22.0,
		"max_radius": 0.95,
		"char_band": 0.18,
		"fire_band": 0.085,
		"noise_strength": 0.24,
		"is_cloth": true,
		"discard_burned": true,
		"wind_sway": 0.06,
		"wind_phase": 0.8,
		"seed_offset": 4.6,
	})
	cm.material = _cloth_mat
	_cloth_mi.mesh = cm
	_cloth_mi.position = Vector3(0.0, 0.52, 0.12)
	add_child(_cloth_mi)

	# 右前角易燃矿油罐提示点（微小暖橙余烬指示“可引燃”）
	_oil_cask = Node3D.new()
	_oil_cask.position = Vector3(0.36, 0.0, 0.26)
	add_child(_oil_cask)

	var cask := MeshInstance3D.new()
	var c_cyl := CylinderMesh.new()
	c_cyl.top_radius = 0.13
	c_cyl.bottom_radius = 0.14
	c_cyl.height = 0.30
	c_cyl.radial_segments = 10
	var cask_mat := PixelBurnFx.create_burn_material({
		"base_color": Color(0.44, 0.25, 0.15),
		"grain_dark_color": Color(0.24, 0.13, 0.09),
		"pixels_per_meter": 22.0,
		"grain_axis": Vector3(0.0, 1.0, 0.0),
		"burn_progress": 0.18,
		"heat_origin": Vector3(0.0, 0.15, 0.0),
		"max_radius": 0.30,
		"flame_intensity": 0.9,
		"ember_intensity": 0.7,
		"discard_burned": false,
		"seed_offset": 2.1,
	})
	c_cyl.material = cask_mat
	cask.mesh = c_cyl
	cask.position = Vector3(0.0, 0.15, 0.0)
	_oil_cask.add_child(cask)
	_wood_entries.append({"node": cask, "mat": cask_mat})

	_telltale_light = OmniLight3D.new()
	_telltale_light.position = Vector3(0.0, 0.38, 0.05)
	_telltale_light.light_color = Color(1.0, 0.56, 0.18)
	_telltale_light.light_energy = 0.65
	_telltale_light.omni_range = 2.6
	_oil_cask.add_child(_telltale_light)

	# 燃烧期间激活的 Nearest 像素火星与暖光（平时隐藏）
	_flame_particles = GPUParticles3D.new()
	_flame_particles.position = Vector3(0.0, 0.32, 0.05)
	_flame_particles.amount = 36
	_flame_particles.lifetime = 0.75
	_flame_particles.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.46, 0.28, 0.18)
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 28.0
	pm.initial_velocity_min = 0.85
	pm.initial_velocity_max = 1.95
	pm.gravity = Vector3(0.0, 0.45, 0.0)
	pm.scale_min = 0.75
	pm.scale_max = 1.55
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.42, 0.80, 1.0])
	ramp.colors = PackedColorArray([
		Color(1.0, 0.94, 0.58, 1.0),
		Color(1.0, 0.52, 0.12, 0.92),
		Color(0.55, 0.14, 0.05, 0.55),
		Color(0.10, 0.08, 0.08, 0.0),
	])
	var ramp_tex := GradientTexture1D.new()
	ramp_tex.gradient = ramp
	pm.color_ramp = ramp_tex
	_flame_particles.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.14, 0.14)
	qm.material = PixelBurnFx.create_pixel_spark_material(Color(1.0, 0.86, 0.50, 0.96))
	_flame_particles.draw_pass_1 = qm
	add_child(_flame_particles)

	_burn_light = OmniLight3D.new()
	_burn_light.position = Vector3(0.0, 0.78, 0.18)
	_burn_light.light_color = Color(1.0, 0.52, 0.16)
	_burn_light.light_energy = 0.0
	_burn_light.omni_range = 5.2
	add_child(_burn_light)

	# 地面低对比像素焦炭灰烬（烧穿塌陷后淡入，不影响战棋格子可读性）
	_ash_patch = PixelBurnFx.make_char_patch(Vector2(1.16, 1.16))
	_ash_patch.position = Vector3(0.0, 0.018, 0.0)
	_ash_patch.visible = false
	add_child(_ash_patch)

func _set_burn_uniforms(progress: float, flame_i: float, ember_i: float) -> void:
	for entry: Dictionary in _wood_entries:
		var mat := entry["mat"] as ShaderMaterial
		mat.set_shader_parameter("burn_progress", progress)
		mat.set_shader_parameter("flame_intensity", flame_i)
		mat.set_shader_parameter("ember_intensity", ember_i)
	if _cloth_mat != null:
		_cloth_mat.set_shader_parameter("burn_progress", clampf(progress * 1.12, 0.0, 1.3))
		_cloth_mat.set_shader_parameter("flame_intensity", flame_i * 1.10)
		_cloth_mat.set_shader_parameter("ember_intensity", ember_i)

## 异步三段式点燃蔓延 -> 焦黑烧穿塌陷 -> 火势衰减开路
func ignite_and_collapse(hit_world: Vector3, intense_fire: bool = false, low_flash: bool = false) -> void:
	if not intact:
		return
	intact = false

	# 从油罐/命中侧木梁交接处起燃，精确换算到每个子网格自身局部坐标系，呈现清晰的沿着木纹横向传导蔓延
	var local_hit: Vector3 = to_local(hit_world)
	var ignite_local := Vector3(clampf(local_hit.x * 0.45, -0.22, 0.22), 0.36, 0.06)
	var ignite_world: Vector3 = to_global(ignite_local)
	for entry: Dictionary in _wood_entries:
		var node := entry["node"] as Node3D
		var mat := entry["mat"] as ShaderMaterial
		mat.set_shader_parameter("heat_origin", node.to_local(ignite_world))
	if _cloth_mat != null:
		_cloth_mat.set_shader_parameter("heat_origin", _cloth_mi.to_local(ignite_world) + Vector3(0.0, -0.22, 0.0))

	_flame_particles.emitting = true
	if _oil_cask != null:
		_oil_cask.visible = false
	if _telltale_light != null:
		_telltale_light.light_energy = 0.0

	var peak_light: float = (2.1 if low_flash else 3.4) if intense_fire else (1.7 if low_flash else 2.7)
	var peak_flame: float = 1.85 if low_flash else 2.40

	# 阶段 1 (0.0 - 0.65s): 热量沿木纹与帆布边缘逐步传导蔓延（保留半焦木架与清晰橙红火线）
	var phase1 := create_tween().set_parallel(true)
	phase1.tween_method(func(t: float) -> void:
		_set_burn_uniforms(lerpf(0.06, 0.48, t), lerpf(0.8, peak_flame, t), lerpf(0.5, 1.20, t))
	, 0.0, 1.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	phase1.tween_property(_burn_light, "light_energy", peak_light, 0.32).set_trans(Tween.TRANS_SINE)
	await phase1.finished

	# 阶段 2 (0.65 - 1.13s): 焦黑烧穿 + 木架向内折断塌陷 + 地面显现焦炭残迹
	_ash_patch.visible = true
	var phase2 := create_tween().set_parallel(true)
	phase2.tween_method(func(t: float) -> void:
		_set_burn_uniforms(lerpf(0.48, 1.10, t), peak_flame * (1.0 - t * 0.40), 1.15 * (1.0 - t * 0.3))
	, 0.0, 1.0, 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	phase2.tween_property(_left_half, "rotation:z", -0.68, 0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	phase2.tween_property(_left_half, "position:y", -0.46, 0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	phase2.tween_property(_right_half, "rotation:z", 0.68, 0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	phase2.tween_property(_right_half, "position:y", -0.46, 0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	phase2.tween_property(_cloth_mi, "position:y", 0.14, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await phase2.finished

	# 阶段 3 (1.13 - 1.43s): 火势与点光源自然衰减熄灭，木障残骸收起放行通道
	_flame_particles.emitting = false
	var phase3 := create_tween().set_parallel(true)
	phase3.tween_method(func(t: float) -> void:
		_set_burn_uniforms(1.18, lerpf(peak_flame * 0.60, 0.0, t), lerpf(0.80, 0.0, t))
	, 0.0, 1.0, 0.30).set_trans(Tween.TRANS_SINE)
	phase3.tween_property(_burn_light, "light_energy", 0.0, 0.30).set_trans(Tween.TRANS_SINE)
	phase3.tween_property(_left_half, "scale", Vector3(0.85, 0.1, 0.85), 0.28)
	phase3.tween_property(_right_half, "scale", Vector3(0.85, 0.1, 0.85), 0.28)
	await phase3.finished

	_left_half.visible = false
	_right_half.visible = false
	_cloth_mi.visible = false
