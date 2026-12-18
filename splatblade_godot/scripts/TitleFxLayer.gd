extends Control
class_name TitleFxLayer

# 编排《碎星远征》标题页所有光学动态特效（加法混合 + 高斯径向柔光贴图）：
# 1. 古龙定时喷射头浓尾散的星蓝龙焰粒子云 + 等离子流芯 + 火星
# 2. 堕落星神魔六翼挥动吸积聚能（柔光核 + 两端渐隐流光丝线 + 细柔冲击波环）
# 3. 左上星蚀风暴区多分支高压闪电交织
# 4. 前景篝火火星、莱拉法杖星芒、剑锋与圣骸射线、星龙飘落星尘

@export var key_art_rect_path: NodePath
@export var storm_rain_rect_path: NodePath

var _key_art_mat: ShaderMaterial
var _rain_mat: ShaderMaterial
var _soft_glow_tex: GradientTexture2D

var _time: float = 0.0
var _rng := RandomNumberGenerator.new()

# 演出 1：古龙喷焰状态机
var _dragon_cooldown: float = 2.0
var _dragon_timer: float = -1.0
var _dragon_breath: float = 0.0
var _dragon_charge_part: float = 0.0
var _dragon_flame_intensity: float = 0.0
var _dragon_particles: Array[Dictionary] = []

# 演出 2：恶魔六翼聚能状态机
var _demon_cooldown: float = 4.2
var _demon_timer: float = -1.0
var _demon_charge: float = 0.0
var _demon_shockwaves: Array[Dictionary] = []

# 演出 3：天空闪电
var _lightning_cooldown: float = 1.2
var _lightning_flash: float = 0.0
var _bolts: Array[Dictionary] = []

# 演出 4：常驻环境粒子池 (篝火火星、法杖微光、星龙尘埃)
var _embers: Array[Dictionary] = []
var _staff_motes: Array[Dictionary] = []
var _dragon_dust: Array[Dictionary] = []

var _showcase_locked: bool = false

# 新版三人团 10s 标题 CG 定格模式（锚点对齐 title_cg_end_frame.png）
var _cg_trio_mode: bool = false
var _trio_anchor_alpha: float = 0.0
var _trio_embers: Array[Dictionary] = []
var _trio_sparks: Array[Dictionary] = []
var _trio_meteors: Array[Dictionary] = []
var _trio_meteor_cooldown: float = 2.6
var _trio_sword_arcs: Array[Dictionary] = []
var _trio_sword_arc_cooldown: float = 0.55

const UV_TRIO_LYRA_STAFF := Vector2(0.160, 0.145)
const UV_TRIO_MIA_LANTERN := Vector2(0.378, 0.415)
const UV_TRIO_ECLIPSE := Vector2(0.640, 0.160)
const UV_TRIO_SWORD_HILT := Vector2(0.805, 0.625)
const UV_TRIO_SWORD_MID := Vector2(0.895, 0.455)
const UV_TRIO_SWORD_TIP := Vector2(0.975, 0.310)

# 3D 深度视差状态 (与 hd2d_title_living_canvas.gdshader 严格同步)
var _parallax_offset: Vector2 = Vector2.ZERO
var _depth_strength: float = 0.042
var _focus_depth: float = 0.52

const DEPTH_RELIC: float = 0.33
const DEPTH_DEMON_CHEST: float = 0.27
const DEPTH_DEMON_ECLIPSE: float = 0.21
const DEPTH_DEMON_TIP: float = 0.25
const DEPTH_LIGHTNING: float = 0.22
const DEPTH_DRAGON: float = 0.455
const DEPTH_CAMPFIRE: float = 0.87
const DEPTH_LYRA_STAFF: float = 0.82
const DEPTH_ASH_BLADE: float = 0.885
const DEPTH_MIA_STAFF: float = 0.86

# 母图归一化锚点坐标 (2048x1152)
const UV_DEMON_CHEST := Vector2(0.228, 0.305)
const UV_DEMON_ECLIPSE := Vector2(0.212, 0.115)
const UV_DEMON_TIPS: Array[Vector2] = [
	Vector2(0.055, 0.125),
	Vector2(0.048, 0.225),
	Vector2(0.088, 0.340),
	Vector2(0.388, 0.138),
	Vector2(0.398, 0.238),
	Vector2(0.362, 0.338),
]
const UV_DRAGON_MOUTH := Vector2(0.835, 0.212)
const UV_DRAGON_BODY := Vector2(0.888, 0.215)
const UV_RELIC_CORE := Vector2(0.735, 0.205)
const UV_CAMPFIRE := Vector2(0.500, 0.770)
const UV_LYRA_STAFF := Vector2(0.480, 0.595)
const UV_ASH_BLADE := Vector2(0.415, 0.830)
const UV_MIA_STAFF := Vector2(0.548, 0.680)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_rng.randomize()

	# 启用加法混合使所有光焰/闪电/聚能呈真实光学辉光
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add_mat

	_build_soft_glow_texture()

	var key_node := get_node_or_null(key_art_rect_path) as CanvasItem
	if key_node != null and key_node.material is ShaderMaterial:
		_key_art_mat = key_node.material as ShaderMaterial
	else:
		_key_art_mat = null
	var rain_node := get_node_or_null(storm_rain_rect_path) as CanvasItem
	if rain_node != null and rain_node.material is ShaderMaterial:
		_rain_mat = rain_node.material as ShaderMaterial

	if _embers.is_empty():
		_init_ambient_pools()
	if _trio_embers.is_empty():
		_init_trio_pools()

func set_cg_trio_mode(enabled: bool) -> void:
	_cg_trio_mode = enabled
	if _cg_trio_mode and _trio_embers.is_empty():
		_init_trio_pools()
	queue_redraw()

func set_cg_trio_anchor_alpha(alpha: float) -> void:
	_trio_anchor_alpha = clampf(alpha, 0.0, 1.0)
	queue_redraw()

func _build_soft_glow_texture() -> void:
	if _soft_glow_tex != null:
		return
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.22, 0.55, 0.85, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.58),
		Color(1.0, 1.0, 1.0, 0.16),
		Color(1.0, 1.0, 1.0, 0.025),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	_soft_glow_tex = GradientTexture2D.new()
	_soft_glow_tex.gradient = grad
	_soft_glow_tex.width = 128
	_soft_glow_tex.height = 128
	_soft_glow_tex.fill = GradientTexture2D.FILL_RADIAL
	_soft_glow_tex.fill_from = Vector2(0.5, 0.5)
	_soft_glow_tex.fill_to = Vector2(1.0, 0.5)

func _draw_glow(center: Vector2, radius: float, color: Color) -> void:
	if _soft_glow_tex == null or radius <= 0.5 or color.a <= 0.002:
		return
	var rect := Rect2(center - Vector2(radius, radius), Vector2(radius * 2.0, radius * 2.0))
	draw_texture_rect(_soft_glow_tex, rect, false, color)

func _init_ambient_pools() -> void:
	for _i: int in range(44):
		_embers.append(_make_ember(true))
	for i: int in range(14):
		_staff_motes.append({
			"ang": float(i) / 14.0 * TAU,
			"dist": _rng.randf_range(0.012, 0.032),
			"spd": _rng.randf_range(0.9, 1.8),
			"phase": _rng.randf_range(0.0, TAU),
			"size": _rng.randf_range(2.6, 5.2),
		})
	for _i: int in range(28):
		_dragon_dust.append(_make_dragon_dust(true))

func _make_ember(random_age: bool) -> Dictionary:
	var life: float = _rng.randf_range(1.4, 2.8)
	return {
		"uv": UV_CAMPFIRE + Vector2(_rng.randf_range(-0.022, 0.022), _rng.randf_range(-0.01, 0.012)),
		"vx": _rng.randf_range(0.004, 0.016),
		"vy": _rng.randf_range(-0.085, -0.042),
		"age": _rng.randf_range(0.0, life) if random_age else 0.0,
		"life": life,
		"size": _rng.randf_range(3.2, 6.2),
		"sway": _rng.randf_range(1.5, 4.0),
		"phase": _rng.randf_range(0.0, TAU),
	}

func _make_dragon_dust(random_age: bool) -> Dictionary:
	var life: float = _rng.randf_range(1.5, 3.2)
	return {
		"uv": UV_DRAGON_BODY + Vector2(_rng.randf_range(-0.055, 0.075), _rng.randf_range(-0.065, 0.065)),
		"vx": _rng.randf_range(0.008, 0.026),
		"vy": _rng.randf_range(0.012, 0.035),
		"age": _rng.randf_range(0.0, life) if random_age else 0.0,
		"life": life,
		"size": _rng.randf_range(2.8, 5.5),
	}

func force_showcase_state(dragon_val: float, demon_val: float, with_lightning: bool) -> void:
	_showcase_locked = true
	_dragon_breath = clampf(dragon_val, 0.0, 1.0)
	_dragon_flame_intensity = _dragon_breath
	_dragon_charge_part = 0.22 if _dragon_breath > 0.5 else 0.0
	if _dragon_breath > 0.5:
		_dragon_particles.clear()
		for i: int in range(34):
			var frac: float = float(i) / 34.0
			_dragon_particles.append({
				"t": frac,
				"spread": _rng.randf_range(-1.0, 1.0),
				"size": _rng.randf_range(6.0, 16.0),
				"age": frac * 0.45,
				"life": 0.55,
			})

	_demon_charge = clampf(demon_val, 0.0, 1.0)
	_demon_shockwaves.clear()
	if _demon_charge > 0.5:
		_demon_shockwaves.append({"radius": 0.085, "alpha": 0.35})

	_bolts.clear()
	if with_lightning:
		_lightning_flash = 0.85
		_spawn_lightning_bolt(Vector2(0.11, 0.04), Vector2(0.06, 0.36))
		_spawn_lightning_bolt(Vector2(0.32, 0.05), Vector2(0.37, 0.33))
	else:
		_lightning_flash = 0.0

	_sync_shader_uniforms()
	queue_redraw()

func _process(delta: float) -> void:
	_time += delta
	if _cg_trio_mode and not _showcase_locked:
		_step_trio_particles(delta)
		_step_lightning_cycle(delta)
		_sync_shader_uniforms()
		queue_redraw()
		return
	if not _showcase_locked:
		_step_dragon_cycle(delta)
		_step_demon_cycle(delta)
		_step_lightning_cycle(delta)
		_step_ambient_particles(delta)
		_step_dragon_flame_particles(delta)
		_step_shockwaves(delta)
	_sync_shader_uniforms()
	queue_redraw()

func _step_dragon_cycle(delta: float) -> void:
	if _dragon_timer < 0.0:
		_dragon_cooldown -= delta
		_dragon_breath = move_toward(_dragon_breath, 0.0, delta * 1.5)
		_dragon_charge_part = 0.0
		_dragon_flame_intensity = 0.0
		if _dragon_cooldown <= 0.0:
			_dragon_timer = 0.0
	else:
		_dragon_timer += delta
		if _dragon_timer < 0.55:
			var p: float = _dragon_timer / 0.55
			_dragon_charge_part = p
			_dragon_flame_intensity = 0.0
			_dragon_breath = p * 0.55
		elif _dragon_timer < 2.00:
			var p: float = (_dragon_timer - 0.55) / 1.45
			_dragon_charge_part = maxf(0.0, 1.0 - p * 1.6)
			_dragon_flame_intensity = sin(clampf(p, 0.0, 1.0) * PI * 0.85 + 0.15)
			_dragon_breath = 0.65 + 0.35 * _dragon_flame_intensity
			if _rng.randf() < 0.9:
				_dragon_particles.append({
					"t": 0.0,
					"spread": _rng.randf_range(-1.0, 1.0),
					"size": _rng.randf_range(6.0, 16.0),
					"age": 0.0,
					"life": _rng.randf_range(0.38, 0.65),
				})
		elif _dragon_timer < 2.65:
			var p: float = (_dragon_timer - 2.00) / 0.65
			_dragon_charge_part = 0.0
			_dragon_flame_intensity = maxf(0.0, 1.0 - p) * 0.75
			_dragon_breath = maxf(0.0, 0.65 * (1.0 - p))
		else:
			_dragon_timer = -1.0
			_dragon_cooldown = _rng.randf_range(5.8, 8.2)
			_dragon_flame_intensity = 0.0
			_dragon_breath = 0.0

func _step_demon_cycle(delta: float) -> void:
	if _demon_timer < 0.0:
		_demon_cooldown -= delta
		_demon_charge = move_toward(_demon_charge, 0.0, delta * 0.8)
		if _demon_cooldown <= 0.0:
			_demon_timer = 0.0
	else:
		var prev_t: float = _demon_timer
		_demon_timer += delta
		if _demon_timer < 1.8:
			_demon_charge = smoothstep(0.0, 1.0, _demon_timer / 1.8)
		elif _demon_timer < 2.5:
			_demon_charge = 1.0
			if prev_t < 1.85 and _demon_timer >= 1.85:
				_demon_shockwaves.append({"radius": 0.020, "alpha": 0.42})
		elif _demon_timer < 3.6:
			_demon_charge = 1.0 - smoothstep(0.0, 1.0, (_demon_timer - 2.5) / 1.1)
		else:
			_demon_timer = -1.0
			_demon_cooldown = _rng.randf_range(6.8, 9.5)
			_demon_charge = 0.0

func _step_lightning_cycle(delta: float) -> void:
	if GameState.low_flash:
		_lightning_flash = 0.
		_bolts.clear()
		return
	_lightning_cooldown -= delta
	_lightning_flash = maxf(0.0, _lightning_flash - delta * 3.8)
	for i: int in range(_bolts.size() - 1, -1, -1):
		var b: Dictionary = _bolts[i]
		b["age"] = float(b["age"]) + delta
		if float(b["age"]) >= float(b["life"]):
			_bolts.remove_at(i)

	if _lightning_cooldown <= 0.0:
		_lightning_cooldown = _rng.randf_range(3.0, 5.8)
		_lightning_flash = _rng.randf_range(0.65, 0.95)
		var left_side: bool = _rng.randf() < 0.72
		if left_side:
			var sx: float = _rng.randf_range(0.04, 0.34)
			_spawn_lightning_bolt(Vector2(sx, 0.02), Vector2(sx + _rng.randf_range(-0.07, 0.08), _rng.randf_range(0.28, 0.44)))
			if _rng.randf() < 0.55:
				var sx2: float = _rng.randf_range(0.08, 0.36)
				_spawn_lightning_bolt(Vector2(sx2, 0.04), Vector2(sx2 + _rng.randf_range(-0.05, 0.06), _rng.randf_range(0.24, 0.38)))
		else:
			var sx: float = _rng.randf_range(0.38, 0.58)
			_spawn_lightning_bolt(Vector2(sx, 0.02), Vector2(sx + _rng.randf_range(-0.05, 0.06), _rng.randf_range(0.22, 0.35)))

func _spawn_lightning_bolt(start_uv: Vector2, end_uv: Vector2) -> void:
	var main_pts: Array[Vector2] = _build_jagged_line(start_uv, end_uv, 10, 0.024)
	var branches: Array = []
	for i: int in range(2, main_pts.size() - 2, 2):
		if _rng.randf() < 0.75:
			var b_start: Vector2 = main_pts[i]
			var b_end: Vector2 = b_start + Vector2(_rng.randf_range(-0.055, 0.055), _rng.randf_range(0.05, 0.11))
			branches.append(_build_jagged_line(b_start, b_end, 5, 0.014))
	_bolts.append({
		"main": main_pts,
		"branches": branches,
		"age": 0.0,
		"life": _rng.randf_range(0.20, 0.30),
	})

func _build_jagged_line(p0: Vector2, p1: Vector2, steps: int, jitter: float) -> Array[Vector2]:
	var pts: Array[Vector2] = [p0]
	var perp: Vector2 = (p1 - p0).normalized().orthogonal()
	for i: int in range(1, steps):
		var t: float = float(i) / float(steps)
		var base: Vector2 = p0.lerp(p1, t)
		var off: float = _rng.randf_range(-jitter, jitter) * sin(t * PI)
		pts.append(base + perp * off)
	pts.append(p1)
	return pts

func _step_ambient_particles(delta: float) -> void:
	for i: int in range(_embers.size()):
		var e: Dictionary = _embers[i]
		e["age"] = float(e["age"]) + delta
		if float(e["age"]) >= float(e["life"]):
			_embers[i] = _make_ember(false)
			continue
		var uv: Vector2 = e["uv"] as Vector2
		uv.x += (float(e["vx"]) + sin(_time * float(e["sway"]) + float(e["phase"])) * 0.012) * delta
		uv.y += float(e["vy"]) * delta
		e["uv"] = uv

	for i: int in range(_dragon_dust.size()):
		var d: Dictionary = _dragon_dust[i]
		d["age"] = float(d["age"]) + delta
		if float(d["age"]) >= float(d["life"]):
			_dragon_dust[i] = _make_dragon_dust(false)
			continue
		var uv: Vector2 = d["uv"] as Vector2
		uv += Vector2(float(d["vx"]), float(d["vy"])) * delta
		d["uv"] = uv

func _step_dragon_flame_particles(delta: float) -> void:
	for i: int in range(_dragon_particles.size() - 1, -1, -1):
		var p: Dictionary = _dragon_particles[i]
		p["age"] = float(p["age"]) + delta
		p["t"] = clampf(float(p["age"]) / float(p["life"]), 0.0, 1.0)
		if float(p["age"]) >= float(p["life"]):
			_dragon_particles.remove_at(i)

func _step_shockwaves(delta: float) -> void:
	for i: int in range(_demon_shockwaves.size() - 1, -1, -1):
		var sw: Dictionary = _demon_shockwaves[i]
		sw["radius"] = float(sw["radius"]) + delta * 0.22
		sw["alpha"] = float(sw["alpha"]) - delta * 0.55
		if float(sw["alpha"]) <= 0.0:
			_demon_shockwaves.remove_at(i)

func _sync_shader_uniforms() -> void:
	var flicker: float = 0.48 + 0.28 * sin(_time * 9.5) + 0.22 * cos(_time * 15.7)
	if _key_art_mat != null:
		_key_art_mat.set_shader_parameter("demon_charge", _demon_charge)
		_key_art_mat.set_shader_parameter("dragon_breath", _dragon_breath)
		_key_art_mat.set_shader_parameter("lightning_flash", _lightning_flash)
		_key_art_mat.set_shader_parameter("fire_flicker", clampf(flicker, 0.0, 1.0))
		_key_art_mat.set_shader_parameter("wind_strength", 1.0 + 0.45 * _demon_charge)
	if _rain_mat != null:
		_rain_mat.set_shader_parameter("storm_boost", maxf(_demon_charge * 0.85, _lightning_flash))

func set_parallax_state(offset: Vector2, strength: float, focus: float = 0.52) -> void:
	_parallax_offset = offset
	_depth_strength = strength
	_focus_depth = focus

func _uv_to_px_d(uv: Vector2, depth_val: float) -> Vector2:
	var screen_uv: Vector2 = uv - _parallax_offset * (depth_val - _focus_depth) * _depth_strength
	return Vector2(screen_uv.x * size.x, screen_uv.y * size.y)

func _uv_to_px(uv: Vector2) -> Vector2:
	return _uv_to_px_d(uv, _focus_depth)

func _draw() -> void:
	if size.x < 10.0 or size.y < 10.0:
		return

	if _cg_trio_mode and not _showcase_locked:
		_draw_cg_trio_fx()
		return

	_draw_relic_rays()
	_draw_demon_charge_fx()
	_draw_lightning_fx()
	_draw_dragon_breath_fx()
	_draw_party_and_campfire_fx()

func _init_trio_pools() -> void:
	_trio_embers.clear()
	_trio_sparks.clear()
	for _i: int in range(46):
		_trio_embers.append(_make_trio_ember(true))
	for _i: int in range(28):
		_trio_sparks.append(_make_trio_spark(true))

func _make_trio_ember(random_age: bool) -> Dictionary:
	var life: float = _rng.randf_range(2.2, 4.4)
	var near_lantern: bool = _rng.randf() < 0.42
	var start_uv: Vector2 = (
		UV_TRIO_MIA_LANTERN + Vector2(_rng.randf_range(-0.045, 0.045), _rng.randf_range(-0.03, 0.05))
		if near_lantern
		else Vector2(_rng.randf_range(0.02, 0.98), _rng.randf_range(0.55, 1.02))
	)
	return {
		"uv": start_uv,
		"vx": _rng.randf_range(-0.042, -0.012),
		"vy": _rng.randf_range(-0.075, -0.026),
		"age": _rng.randf_range(0.0, life) if random_age else 0.0,
		"life": life,
		"size": _rng.randf_range(3.0, 6.4),
		"sway": _rng.randf_range(1.8, 4.2),
		"phase": _rng.randf_range(0.0, TAU),
		"warm": near_lantern or _rng.randf() < 0.72,
		"anchored": near_lantern,
	}

func _make_trio_spark(random_age: bool) -> Dictionary:
	var life: float = _rng.randf_range(0.9, 2.0)
	var u: float = _rng.randf_range(0.08, 0.96)
	var blade_pt: Vector2 = UV_TRIO_SWORD_HILT.lerp(UV_TRIO_SWORD_TIP, u)
	return {
		"uv": blade_pt + Vector2(_rng.randf_range(-0.014, 0.014), _rng.randf_range(-0.014, 0.014)),
		"vx": _rng.randf_range(-0.055, -0.014),
		"vy": _rng.randf_range(-0.055, 0.015),
		"age": _rng.randf_range(0.0, life) if random_age else 0.0,
		"life": life,
		"size": _rng.randf_range(2.4, 5.0),
	}

func _step_trio_particles(delta: float) -> void:
	for i: int in range(_trio_embers.size()):
		var e: Dictionary = _trio_embers[i]
		e["age"] = float(e["age"]) + delta
		if float(e["age"]) >= float(e["life"]):
			_trio_embers[i] = _make_trio_ember(false)
			continue
		var uv: Vector2 = e["uv"] as Vector2
		uv.x += (float(e["vx"]) + sin(_time * float(e["sway"]) + float(e["phase"])) * 0.010) * delta
		uv.y += float(e["vy"]) * delta
		e["uv"] = uv

	for i: int in range(_trio_sparks.size()):
		var sp: Dictionary = _trio_sparks[i]
		sp["age"] = float(sp["age"]) + delta
		if float(sp["age"]) >= float(sp["life"]):
			_trio_sparks[i] = _make_trio_spark(false)
			continue
		var uv: Vector2 = sp["uv"] as Vector2
		uv += Vector2(float(sp["vx"]), float(sp["vy"])) * delta
		sp["uv"] = uv

	# 艾什剑锋间歇星蓝电弧
	_trio_sword_arc_cooldown -= delta
	for i: int in range(_trio_sword_arcs.size() - 1, -1, -1):
		var arc: Dictionary = _trio_sword_arcs[i]
		arc["age"] = float(arc["age"]) + delta
		if float(arc["age"]) >= float(arc["life"]):
			_trio_sword_arcs.remove_at(i)
	if _trio_sword_arc_cooldown <= 0.0:
		_trio_sword_arc_cooldown = _rng.randf_range(0.45, 1.35)
		var u0: float = _rng.randf_range(0.05, 0.35)
		var u1: float = _rng.randf_range(0.68, 0.98)
		var p0: Vector2 = UV_TRIO_SWORD_HILT.lerp(UV_TRIO_SWORD_TIP, u0)
		var p1: Vector2 = UV_TRIO_SWORD_HILT.lerp(UV_TRIO_SWORD_TIP, u1)
		_trio_sword_arcs.append({
			"pts": _build_jagged_line(p0, p1, 8, 0.016),
			"age": 0.0,
			"life": _rng.randf_range(0.14, 0.24),
		})

	# 高空斜划流星（呼应尾帧星雨轨迹）
	_trio_meteor_cooldown -= delta
	for i: int in range(_trio_meteors.size() - 1, -1, -1):
		var m: Dictionary = _trio_meteors[i]
		m["age"] = float(m["age"]) + delta
		if float(m["age"]) >= float(m["life"]):
			_trio_meteors.remove_at(i)
	if _trio_meteor_cooldown <= 0.0:
		_trio_meteor_cooldown = _rng.randf_range(2.8, 5.4)
		var start_x: float = _rng.randf_range(0.45, 0.98)
		var start_y: float = _rng.randf_range(0.02, 0.14)
		_trio_meteors.append({
			"start": Vector2(start_x, start_y),
			"vel": Vector2(-0.34, 0.20) * _rng.randf_range(0.85, 1.25),
			"age": 0.0,
			"life": _rng.randf_range(0.65, 1.05),
		})

func _trio_uv_to_px(uv: Vector2) -> Vector2:
	return Vector2(uv.x * size.x, uv.y * size.y)

func _draw_cg_trio_fx() -> void:
	var aa: float = _trio_anchor_alpha

	# 1. 高空远景闪电与流星（播片期间与定格后均可自然出现）
	_draw_lightning_fx()
	for m: Dictionary in _trio_meteors:
		var p: float = clampf(float(m["age"]) / maxf(float(m["life"]), 0.01), 0.0, 1.0)
		var head_uv: Vector2 = (m["start"] as Vector2) + (m["vel"] as Vector2) * float(m["age"])
		var tail_uv: Vector2 = head_uv - (m["vel"] as Vector2) * 0.26
		var head_px: Vector2 = _trio_uv_to_px(head_uv)
		var tail_px: Vector2 = _trio_uv_to_px(tail_uv)
		var alpha: float = sin(p * PI) * 0.72
		draw_polyline_colors(
			PackedVector2Array([tail_px, head_px]),
			PackedColorArray([Color(0.42, 0.78, 1.0, 0.0), Color(0.92, 0.98, 1.0, alpha)]),
			2.6, true
		)
		_draw_glow(head_px, 10.0, Color(0.58, 0.88, 1.0, alpha * 0.75))

	# 2. 以下人物与日蚀锚点特效仅在 CG 定格尾帧后随 aa 柔和浮现，避免播片期间空天漂浮
	if aa > 0.01:
		# 2a. 高空黑日蚀绯红日冕微脉动
		var eclipse_pt: Vector2 = _trio_uv_to_px(UV_TRIO_ECLIPSE)
		var ec_pulse: float = 0.78 + 0.22 * sin(_time * 1.45)
		_draw_glow(eclipse_pt, size.x * 0.095 * ec_pulse, Color(0.96, 0.30, 0.14, 0.20 * ec_pulse * aa))
		_draw_glow(eclipse_pt, size.x * 0.052 * ec_pulse, Color(1.0, 0.52, 0.22, 0.22 * ec_pulse * aa))

		# 2b. 莱拉法杖顶端的星蓝星盘柔光与环绕星尘（克制四芒星尺寸以保留原画水晶球质感）
		var staff_pt: Vector2 = _trio_uv_to_px(UV_TRIO_LYRA_STAFF)
		var sp: float = 0.72 + 0.28 * sin(_time * 2.4)
		_draw_glow(staff_pt, size.x * 0.044 * sp, Color(0.28, 0.84, 1.0, 0.28 * sp * aa))
		_draw_glow(staff_pt, size.x * 0.016 * sp, Color(0.88, 0.99, 1.0, 0.42 * sp * aa))
		_draw_four_star(staff_pt, size.x * 0.0068 * sp, Color(0.86, 0.98, 1.0, 0.48 * sp * aa))
		for m: Dictionary in _staff_motes:
			var ang: float = float(m["ang"]) + _time * float(m["spd"]) * 0.75
			var dist: float = float(m["dist"]) * size.x * 1.45
			var pt: Vector2 = staff_pt + Vector2(cos(ang) * dist, sin(ang) * dist * 0.62)
			var a: float = (0.35 + 0.50 * sin(_time * 3.1 + float(m["phase"]))) * aa
			var col := Color(0.56, 0.94, 1.0, a * 0.72) if (int(m["phase"]) % 2 == 0) else Color(1.0, 0.90, 0.60, a * 0.62)
			_draw_glow(pt, float(m["size"]) * 1.15, col)

		# 2c. 米娅黄铜提灯暖金摇曳火光
		var lantern_pt: Vector2 = _trio_uv_to_px(UV_TRIO_MIA_LANTERN)
		var lf: float = 0.80 + 0.14 * sin(_time * 8.4) + 0.06 * cos(_time * 13.7)
		_draw_glow(lantern_pt, size.x * 0.068 * lf, Color(1.0, 0.58, 0.16, 0.28 * lf * aa))
		_draw_glow(lantern_pt, size.x * 0.030 * lf, Color(1.0, 0.82, 0.38, 0.42 * lf * aa))
		_draw_glow(lantern_pt, size.x * 0.012 * lf, Color(1.0, 0.96, 0.78, 0.56 * lf * aa))

		# 2d. 艾什星蓝巨剑的剑锋流光、间歇电弧与飞散电火花
		var blade_mid: Vector2 = _trio_uv_to_px(UV_TRIO_SWORD_MID)
		var blade_tip: Vector2 = _trio_uv_to_px(UV_TRIO_SWORD_TIP)
		var bp: float = 0.68 + 0.32 * sin(_time * 3.2)
		_draw_glow(blade_mid, size.x * 0.036 * bp, Color(0.32, 0.80, 1.0, 0.24 * bp * aa))
		var tip_glint: float = pow(maxf(0.0, sin(_time * 1.45)), 8.0)
		if tip_glint > 0.05:
			_draw_four_star(blade_tip, size.x * 0.009 * tip_glint, Color(0.90, 0.98, 1.0, tip_glint * 0.78 * aa))
		var arc_scale: float = (0.42 if GameState.low_flash else 1.0) * aa
		for arc: Dictionary in _trio_sword_arcs:
			var p: float = clampf(float(arc["age"]) / maxf(float(arc["life"]), 0.01), 0.0, 1.0)
			var a: float = (1.0 - p) * (0.65 + 0.35 * absf(sin(p * PI * 3.0))) * arc_scale
			var uv_pts: Array[Vector2] = arc["pts"] as Array[Vector2]
			if uv_pts.size() >= 2:
				var px_pts := PackedVector2Array()
				for uv: Vector2 in uv_pts:
					px_pts.append(_trio_uv_to_px(uv))
				draw_polyline(px_pts, Color(0.28, 0.76, 1.0, a * 0.34), 6.0, true)
				draw_polyline(px_pts, Color(0.86, 0.98, 1.0, a * 0.88), 1.8, true)
		for sp_item: Dictionary in _trio_sparks:
			var t: float = float(sp_item["age"]) / maxf(float(sp_item["life"]), 0.01)
			var a: float = sin(t * PI) * 0.85 * aa
			var pt: Vector2 = _trio_uv_to_px(sp_item["uv"] as Vector2)
			var r: float = float(sp_item["size"]) * (1.0 - t * 0.35)
			_draw_glow(pt, r * 1.5, Color(0.30, 0.82, 1.0, a * 0.45))
			_draw_glow(pt, r * 0.65, Color(0.92, 0.99, 1.0, a * 0.88))

	# 3. 全屏风卷暖金余烬与星尘微粒（提灯源头余烬同样受 aa 控制）
	for e: Dictionary in _trio_embers:
		var ea: float = aa if bool(e.get("anchored", false)) else 1.0
		if ea <= 0.01:
			continue
		var t: float = float(e["age"]) / maxf(float(e["life"]), 0.01)
		var a: float = sin(t * PI) * 0.80 * ea
		var pt: Vector2 = _trio_uv_to_px(e["uv"] as Vector2)
		var r: float = float(e["size"]) * (1.0 - t * 0.30)
		if bool(e["warm"]):
			_draw_glow(pt, r * 1.55, Color(1.0, 0.48, 0.14, a * 0.44))
			_draw_glow(pt, r * 0.68, Color(1.0, 0.90, 0.52, a * 0.86))
		else:
			_draw_glow(pt, r * 1.35, Color(0.54, 0.90, 1.0, a * 0.55))

func _draw_relic_rays() -> void:
	var core: Vector2 = _uv_to_px_d(UV_RELIC_CORE, DEPTH_RELIC)
	var ray_len: float = size.x * 0.095
	for i: int in range(6):
		var ang: float = _time * 0.14 + float(i) * (PI / 3.0)
		var dir := Vector2(cos(ang), sin(ang))
		var perp := dir.orthogonal()
		var p1: Vector2 = core + dir * ray_len
		var pts := PackedVector2Array([
			core - perp * 4.0,
			p1,
			core + perp * 4.0,
		])
		var a: float = 0.05 + 0.025 * sin(_time * 1.8 + float(i))
		draw_colored_polygon(pts, Color(1.0, 0.86, 0.52, a))

func _draw_demon_charge_fx() -> void:
	var chest: Vector2 = _uv_to_px_d(UV_DEMON_CHEST, DEPTH_DEMON_CHEST)
	var eclipse: Vector2 = _uv_to_px_d(UV_DEMON_ECLIPSE, DEPTH_DEMON_ECLIPSE)

	# 极克制的细柔冲击波环
	for sw: Dictionary in _demon_shockwaves:
		var r: float = float(sw["radius"]) * size.x
		var a: float = clampf(float(sw["alpha"]), 0.0, 0.38)
		draw_arc(chest, r, 0.0, TAU, 64, Color(0.74, 0.24, 0.94, a), 2.2, true)
		draw_arc(chest, r * 0.94, 0.0, TAU, 64, Color(1.0, 0.28, 0.48, a * 0.65), 1.2, true)

	if _demon_charge <= 0.02:
		return

	# 从六翼翼尖汇聚至胸口与日蚀的两端渐隐暗紫/绯红流光丝线
	for i: int in range(UV_DEMON_TIPS.size()):
		var tip: Vector2 = _uv_to_px_d(UV_DEMON_TIPS[i], DEPTH_DEMON_TIP)
		var target: Vector2 = chest if (i % 2 == 1) else eclipse.lerp(chest, 0.62)
		var ctrl: Vector2 = tip.lerp(target, 0.5) + Vector2(0.0, -size.y * 0.048 * sin(_time * 3.8 + float(i)))
		var segs: int = 18
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		for s: int in range(segs + 1):
			var t: float = float(s) / float(segs)
			var pt: Vector2 = tip.lerp(ctrl, t).lerp(ctrl.lerp(target, t), t)
			var end_fade: float = sin(t * PI)
			var pulse: float = 0.45 + 0.55 * sin(t * 10.0 - _time * 10.0 + float(i))
			var alpha: float = _demon_charge * end_fade * (0.28 + 0.42 * pulse)
			var col_seg := Color(0.84, 0.28, 0.96, alpha).lerp(Color(1.0, 0.32, 0.52, alpha), t * 0.6)
			pts.append(pt)
			cols.append(col_seg)
		draw_polyline_colors(pts, cols, 2.2, true)

		# 翼尖小尺寸柔光聚能点
		var tip_r: float = size.x * (0.008 + 0.009 * _demon_charge) * (0.85 + 0.15 * sin(_time * 7.0 + float(i)))
		_draw_glow(tip, tip_r * 1.8, Color(0.68, 0.18, 0.90, _demon_charge * 0.28))
		_draw_glow(tip, tip_r * 0.85, Color(1.0, 0.36, 0.56, _demon_charge * 0.52))

		# 沿丝线飞驰的柔光能量珠
		for k: int in range(2):
			var u: float = fposmod(_time * 1.45 + float(i) * 0.17 + float(k) * 0.5, 1.0)
			var orb_p: Vector2 = tip.lerp(ctrl, u).lerp(ctrl.lerp(target, u), u)
			var orb_a: float = sin(u * PI) * _demon_charge
			_draw_glow(orb_p, 9.0, Color(1.0, 0.42, 0.72, orb_a * 0.72))

	# 胸口核采用纯高斯柔光，保留底图胸甲细节，绝无硬边靶心
	var core_r: float = size.x * (0.020 + 0.024 * _demon_charge)
	_draw_glow(chest, core_r * 1.9, Color(0.54, 0.12, 0.86, _demon_charge * 0.30))
	_draw_glow(chest, core_r * 1.05, Color(0.96, 0.20, 0.38, _demon_charge * 0.42))
	_draw_glow(chest, core_r * 0.42, Color(1.0, 0.74, 0.84, _demon_charge * 0.52))

func _draw_lightning_fx() -> void:
	for b: Dictionary in _bolts:
		var age: float = float(b["age"])
		var life: float = float(b["life"])
		var p: float = clampf(age / maxf(life, 0.01), 0.0, 1.0)
		var flicker: float = (1.0 - p) * (0.65 + 0.35 * absf(sin(p * PI * 3.0)))
		var main_pts: Array[Vector2] = b["main"] as Array[Vector2]
		_draw_bolt_polyline(main_pts, flicker, 1.0)
		var branches: Array = b["branches"] as Array
		for br_var in branches:
			var br_pts: Array[Vector2] = br_var as Array[Vector2]
			_draw_bolt_polyline(br_pts, flicker * 0.75, 0.55)

func _draw_bolt_polyline(uv_pts: Array[Vector2], alpha: float, width_scale: float) -> void:
	if uv_pts.size() < 2:
		return
	var px_pts := PackedVector2Array()
	for uv: Vector2 in uv_pts:
		px_pts.append(_uv_to_px_d(uv, DEPTH_LIGHTNING))
	draw_polyline(px_pts, Color(0.68, 0.24, 0.96, alpha * 0.28), 9.0 * width_scale, true)
	draw_polyline(px_pts, Color(0.86, 0.72, 1.0, alpha * 0.65), 3.4 * width_scale, true)
	draw_polyline(px_pts, Color(1.0, 0.96, 1.0, alpha * 0.92), 1.3 * width_scale, true)

func _draw_dragon_breath_fx() -> void:
	# 苍穹星龙周身飘落星尘（柔光点）
	for d: Dictionary in _dragon_dust:
		var t: float = float(d["age"]) / maxf(float(d["life"]), 0.01)
		var a: float = sin(t * PI) * 0.68
		var pt: Vector2 = _uv_to_px_d(d["uv"] as Vector2, DEPTH_DRAGON)
		_draw_glow(pt, float(d["size"]) * 1.4, Color(0.55, 0.92, 1.0, a * 0.72))

	var mouth: Vector2 = _uv_to_px_d(UV_DRAGON_MOUTH, DEPTH_DRAGON)

	# 龙嘴蓄力柔光
	if _dragon_charge_part > 0.02:
		var cr: float = size.x * (0.014 + 0.020 * _dragon_charge_part)
		_draw_glow(mouth, cr * 2.2, Color(0.28, 0.82, 1.0, _dragon_charge_part * 0.42))
		_draw_glow(mouth, cr * 0.95, Color(0.88, 0.99, 1.0, _dragon_charge_part * 0.75))
		draw_arc(mouth, cr * (1.8 - _dragon_charge_part), 0.0, TAU, 36, Color(0.62, 0.96, 1.0, _dragon_charge_part * 0.48), 1.5, true)

	# 喷射头浓尾散、自然羽化消散的星蓝龙焰粒子云 + 等离子流芯
	if _dragon_flame_intensity > 0.02:
		var dir := Vector2(-0.92, 0.38).normalized()
		var perp := dir.orthogonal()
		var length: float = size.x * 0.22 * (0.48 + 0.52 * _dragon_flame_intensity)
		var puff_count: int = 44

		# 1) 44 团依次膨胀、头浓尾散的柔光龙焰云
		for s: int in range(puff_count):
			var u: float = float(s) / float(puff_count - 1)
			var wave: float = sin(u * 13.0 - _time * 22.0) * (size.y * 0.011 * u) + cos(u * 21.0 - _time * 16.0) * (size.y * 0.004 * u)
			var center_pt: Vector2 = mouth + dir * (length * u) + perp * wave
			var puff_r: float = size.y * (0.018 + 0.070 * pow(u, 0.78)) * (0.75 + 0.25 * _dragon_flame_intensity)
			var fade: float = smoothstep(0.0, 0.08, u) * pow(1.0 - u, 1.55)
			var alpha: float = fade * _dragon_flame_intensity * 0.42

			var col_puff: Color
			if u < 0.28:
				col_puff = Color(0.85, 0.98, 1.0, alpha).lerp(Color(0.28, 0.82, 1.0, alpha), u / 0.28)
			else:
				col_puff = Color(0.28, 0.82, 1.0, alpha).lerp(Color(0.14, 0.48, 0.95, alpha), (u - 0.28) / 0.72)
			_draw_glow(center_pt, puff_r, col_puff)

		# 2) 两条沿喷射轴扭动、尾部完全透明的灼白等离子流芯
		for strand: int in range(2):
			var strand_pts := PackedVector2Array()
			var strand_cols := PackedColorArray()
			var segs: int = 24
			var phase_off: float = float(strand) * 2.1
			for s: int in range(segs + 1):
				var u: float = float(s) / float(segs)
				var wave: float = sin(u * 13.0 - _time * 22.0) * (size.y * 0.011 * u)
				var jitter: float = sin(u * 19.0 - _time * 28.0 + phase_off) * (size.y * 0.008 * u)
				var pt: Vector2 = mouth + dir * (length * 0.86 * u) + perp * (wave + jitter)
				var a_core: float = pow(1.0 - u, 2.0) * _dragon_flame_intensity * (0.78 if strand == 0 else 0.48)
				strand_pts.append(pt)
				strand_cols.append(Color(0.92, 0.99, 1.0, a_core))
			draw_polyline_colors(strand_pts, strand_cols, 3.2 if strand == 0 else 1.8, true)

		# 3) 龙嘴灼热起点柔光核
		_draw_glow(mouth, size.x * 0.030 * _dragon_flame_intensity, Color(0.50, 0.94, 1.0, 0.62 * _dragon_flame_intensity))
		_draw_glow(mouth, size.x * 0.013 * _dragon_flame_intensity, Color(0.95, 1.0, 1.0, 0.88 * _dragon_flame_intensity))

		# 4) 喷射沿途柔光火星
		for p: Dictionary in _dragon_particles:
			var t: float = float(p["t"])
			var sp: float = float(p["spread"])
			var wave: float = sin(t * 13.0 - _time * 22.0) * (size.y * 0.011 * t)
			var w_max: float = size.y * (0.015 + 0.072 * t)
			var pt: Vector2 = mouth + dir * (length * t) + perp * (wave + sp * w_max)
			var a: float = pow(1.0 - t, 1.35) * _dragon_flame_intensity
			var r: float = float(p["size"]) * (1.0 - t * 0.35)
			_draw_glow(pt, r * 1.4, Color(0.32, 0.88, 1.0, a * 0.45))
			_draw_glow(pt, r * 0.65, Color(0.94, 0.99, 1.0, a * 0.78))

func _draw_party_and_campfire_fx() -> void:
	# 1. 篝火中心柔光 + 上升余烬火星
	var fire_pt: Vector2 = _uv_to_px_d(UV_CAMPFIRE, DEPTH_CAMPFIRE)
	var f_pulse: float = 0.78 + 0.22 * sin(_time * 11.0)
	_draw_glow(fire_pt, size.x * 0.036 * f_pulse, Color(1.0, 0.56, 0.18, 0.24))
	_draw_glow(fire_pt, size.x * 0.015 * f_pulse, Color(1.0, 0.84, 0.42, 0.30))

	for e: Dictionary in _embers:
		var t: float = float(e["age"]) / maxf(float(e["life"]), 0.01)
		var a: float = sin(t * PI) * 0.82
		var pt: Vector2 = _uv_to_px_d(e["uv"] as Vector2, DEPTH_CAMPFIRE)
		var r: float = float(e["size"]) * (1.0 - t * 0.35)
		_draw_glow(pt, r * 1.45, Color(1.0, 0.48, 0.14, a * 0.42))
		_draw_glow(pt, r * 0.65, Color(1.0, 0.88, 0.46, a * 0.85))

	# 2. 莱拉法杖星蓝环绕微粒与星芒
	var staff_pt: Vector2 = _uv_to_px_d(UV_LYRA_STAFF, DEPTH_LYRA_STAFF)
	var sp: float = 0.65 + 0.35 * sin(_time * 2.8)
	_draw_glow(staff_pt, size.x * 0.020 * sp, Color(0.38, 0.88, 1.0, 0.32 * sp))
	_draw_four_star(staff_pt, size.x * 0.0082 * sp, Color(0.75, 0.96, 1.0, 0.68 * sp))
	for m: Dictionary in _staff_motes:
		var ang: float = float(m["ang"]) + _time * float(m["spd"])
		var dist: float = float(m["dist"]) * size.x
		var pt: Vector2 = staff_pt + Vector2(cos(ang) * dist, sin(ang) * dist * 0.65)
		var a: float = 0.4 + 0.45 * sin(_time * 3.5 + float(m["phase"]))
		_draw_glow(pt, float(m["size"]), Color(0.56, 0.92, 1.0, a * 0.72))

	# 3. 艾什剑锋与米娅法杖间歇星芒闪光
	var blade_pulse: float = pow(maxf(0.0, sin(_time * 1.25)), 10.0)
	if blade_pulse > 0.05:
		_draw_four_star(_uv_to_px_d(UV_ASH_BLADE, DEPTH_ASH_BLADE), size.x * 0.0072 * blade_pulse, Color(1.0, 0.95, 0.82, blade_pulse * 0.82))
	var mia_pulse: float = pow(maxf(0.0, sin(_time * 1.1 + 1.8)), 8.0)
	if mia_pulse > 0.05:
		_draw_four_star(_uv_to_px_d(UV_MIA_STAFF, DEPTH_MIA_STAFF), size.x * 0.0066 * mia_pulse, Color(1.0, 0.90, 0.66, mia_pulse * 0.74))

func _draw_four_star(center: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array([
		center + Vector2(0.0, -r * 1.45),
		center + Vector2(r * 0.22, -r * 0.22),
		center + Vector2(r * 1.25, 0.0),
		center + Vector2(r * 0.22, r * 0.22),
		center + Vector2(0.0, r * 1.45),
		center + Vector2(-r * 0.22, r * 0.22),
		center + Vector2(-r * 1.25, 0.0),
		center + Vector2(-r * 0.22, -r * 0.22),
	])
	draw_colored_polygon(pts, color)
