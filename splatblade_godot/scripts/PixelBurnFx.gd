extends RefCounted
class_name PixelBurnFx

## 统一像素风燃烧蔓延与破坏特效工具：
## - 提供低分辨率 Nearest 像素火星贴图（全局复用缓存）
## - 提供各向异性木纹/织物热传导炭化材质构造
## - 提供石圈篝火升级与低对比战棋焦炭残留贴片

const BURN_SHADER := preload("res://shaders/pixel_char_burn.gdshader")

static var _cached_spark_tex: ImageTexture
static var _cached_ash_tex: ImageTexture

## 生成 12x12 像素菱形火星贴图（搭配 TEXTURE_FILTER_NEAREST 呈现硬朗像素颗粒）
static func get_pixel_spark_texture() -> ImageTexture:
	if _cached_spark_tex != null:
		return _cached_spark_tex
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y: int in range(12):
		for x: int in range(12):
			var dx := absi(x - 5) + (0 if x >= 6 else 0)
			var dy := absi(y - 5) + (0 if y >= 6 else 0)
			var dist := absf(float(x) - 5.5) + absf(float(y) - 5.5)
			if dist <= 1.6:
				img.set_pixel(x, y, Color(1.0, 0.96, 0.78, 1.0))
			elif dist <= 3.1:
				img.set_pixel(x, y, Color(1.0, 0.62, 0.18, 0.92))
			elif dist <= 4.3 and (dx <= 2 or dy <= 2):
				img.set_pixel(x, y, Color(0.92, 0.26, 0.06, 0.55))
	_cached_spark_tex = ImageTexture.create_from_image(img)
	return _cached_spark_tex

## 生成 16x16 低对比方形像素焦炭灰烬贴图（保持地面低对比降噪，绝不遮抢战棋高亮格）
static func get_pixel_ash_texture() -> ImageTexture:
	if _cached_ash_tex != null:
		return _cached_ash_tex
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4817
	for y: int in range(16):
		for x: int in range(16):
			var dx := (float(x) - 7.5) / 7.5
			var dy := (float(y) - 7.5) / 7.5
			var r := sqrt(dx * dx + dy * dy) + rng.randf_range(-0.18, 0.20)
			if r < 0.58:
				var tone := rng.randf_range(0.05, 0.10)
				img.set_pixel(x, y, Color(tone, tone * 0.92, tone * 0.95, 0.66))
			elif r < 0.84 and rng.randf() < 0.55:
				img.set_pixel(x, y, Color(0.09, 0.08, 0.085, 0.36))
			else:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
	_cached_ash_tex = ImageTexture.create_from_image(img)
	return _cached_ash_tex

## 构造各向异性像素燃烧炭化材质
static func create_burn_material(opts: Dictionary = {}) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = BURN_SHADER
	mat.set_shader_parameter("base_color", opts.get("base_color", Color(0.42, 0.30, 0.21)))
	mat.set_shader_parameter("grain_dark_color", opts.get("grain_dark_color", Color(0.24, 0.16, 0.11)))
	mat.set_shader_parameter("char_color", opts.get("char_color", Color(0.055, 0.045, 0.048)))
	mat.set_shader_parameter("ember_color", opts.get("ember_color", Color(0.98, 0.28, 0.05)))
	mat.set_shader_parameter("flame_color", opts.get("flame_color", Color(1.0, 0.64, 0.16)))
	mat.set_shader_parameter("pixels_per_meter", float(opts.get("pixels_per_meter", 18.0)))
	mat.set_shader_parameter("grain_axis", opts.get("grain_axis", Vector3.RIGHT))
	mat.set_shader_parameter("grain_spread", float(opts.get("grain_spread", 2.25)))
	mat.set_shader_parameter("heat_origin", opts.get("heat_origin", Vector3.ZERO))
	mat.set_shader_parameter("max_radius", float(opts.get("max_radius", 1.25)))
	mat.set_shader_parameter("burn_progress", float(opts.get("burn_progress", 0.0)))
	mat.set_shader_parameter("char_band", float(opts.get("char_band", 0.24)))
	mat.set_shader_parameter("fire_band", float(opts.get("fire_band", 0.085)))
	mat.set_shader_parameter("noise_strength", float(opts.get("noise_strength", 0.22)))
	mat.set_shader_parameter("flame_intensity", float(opts.get("flame_intensity", 1.50)))
	mat.set_shader_parameter("ember_intensity", float(opts.get("ember_intensity", 0.85)))
	mat.set_shader_parameter("pulse_speed", float(opts.get("pulse_speed", 4.2)))
	mat.set_shader_parameter("is_cloth", bool(opts.get("is_cloth", false)))
	mat.set_shader_parameter("discard_burned", bool(opts.get("discard_burned", false)))
	mat.set_shader_parameter("wind_sway", float(opts.get("wind_sway", 0.0)))
	mat.set_shader_parameter("wind_phase", float(opts.get("wind_phase", 0.0)))
	mat.set_shader_parameter("seed_offset", float(opts.get("seed_offset", 0.0)))
	return mat

## 创建 Nearest 放大像素火星粒子材质
static func create_pixel_spark_material(tint: Color = Color(1.0, 0.72, 0.26, 0.94)) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = get_pixel_spark_texture()
	mat.albedo_color = tint
	mat.vertex_color_use_as_albedo = true
	return mat

## 统一升级石圈篝火：木柴由中心向两端沿木纹炭化发光，粒子转为 Nearest 像素火星
static func upgrade_stone_campfire(logs: Array[MeshInstance3D], fire_particles: GPUParticles3D, rain_damped: bool = false) -> void:
	for i: int in range(logs.size()):
		var log_mi := logs[i]
		if log_mi == null or log_mi.mesh == null:
			continue
		var mat := create_burn_material({
			"base_color": Color(0.32, 0.22, 0.16),
			"grain_dark_color": Color(0.18, 0.12, 0.09),
			"pixels_per_meter": 24.0,
			"grain_axis": Vector3(0.0, 1.0, 0.0),
			"grain_spread": 1.05,
			"heat_origin": Vector3.ZERO,
			"max_radius": 0.28,
			"burn_progress": 0.42 if rain_damped else 0.48,
			"char_band": 0.075,
			"fire_band": 0.024,
			"noise_strength": 0.08,
			"flame_intensity": 0.68 if rain_damped else 1.05,
			"ember_intensity": 0.65 if rain_damped else 1.00,
			"pulse_speed": 3.8,
			"discard_burned": false,
			"seed_offset": float(i) * 2.37,
		})
		log_mi.material_override = mat

	if fire_particles != null:
		var pm := fire_particles.process_material as ParticleProcessMaterial
		if pm != null:
			var ramp := Gradient.new()
			ramp.offsets = PackedFloat32Array([0.0, 0.45, 0.82, 1.0])
			ramp.colors = PackedColorArray([
				Color(1.0, 0.90, 0.50, 0.95),
				Color(1.0, 0.48, 0.12, 0.90),
				Color(0.55, 0.14, 0.04, 0.55),
				Color(0.14, 0.10, 0.10, 0.0),
			])
			var ramp_tex := GradientTexture1D.new()
			ramp_tex.gradient = ramp
			pm.color_ramp = ramp_tex
		var qm := fire_particles.draw_pass_1 as QuadMesh
		if qm != null:
			qm.size = Vector2(0.11, 0.11)
			qm.material = create_pixel_spark_material(Color(1.0, 0.85, 0.52, 0.92 if not rain_damped else 0.78))

## 生成烧穿后的地面低对比像素焦炭贴片
static func make_char_patch(patch_size: Vector2 = Vector2(1.18, 1.18)) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = patch_size
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = get_pixel_ash_texture()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.98
	mat.metallic_specular = 0.05
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	pm.material = mat
	mi.mesh = pm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
