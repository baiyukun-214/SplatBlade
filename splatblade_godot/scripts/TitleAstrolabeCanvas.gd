extends Control
class_name TitleAstrolabeCanvas

# 移植 Web 版断裂黄铜星盘仪美学至 Godot 2D：三层倾斜椭圆透视刻度环，缓慢反方向旋转

var _time: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()

func _draw() -> void:
	var c: Vector2 = size * 0.5
	var base_r: float = minf(size.x * 0.30, size.y * 0.92)
	if base_r < 24.0:
		return

	# 三层断裂星盘环配置: [半径系数, 倾角rad, 纵轴压扁, 自转速度, 刻度总数, 断裂角度列表]
	var rings: Array = [
		[1.00, -0.18, 0.44, 0.065, 72, [0.4, 2.55, 4.95]],
		[0.78, 0.24, 0.56, -0.095, 48, [1.1, 3.85]],
		[0.56, -0.08, 0.72, 0.13, 36, [0.8, 3.2, 5.1]],
	]

	var col_brass := Color(0.89, 0.72, 0.42, 0.24)
	var col_rim := Color(1.0, 0.90, 0.65, 0.30)
	var col_tick := Color(0.95, 0.80, 0.50, 0.26)

	for r_cfg_var in rings:
		var r_cfg: Array = r_cfg_var as Array
		var radius: float = base_r * float(r_cfg[0])
		var roll: float = float(r_cfg[1])
		var squash: float = float(r_cfg[2])
		var spin: float = _time * float(r_cfg[3])
		var divs: int = int(r_cfg[4])
		var gaps: Array = r_cfg[5] as Array

		# 分段绘制带断裂缺口的圆弧
		var segs: int = 96
		var prev_pt: Vector2 = Vector2.ZERO
		var has_prev: bool = false
		for i: int in range(segs + 1):
			var ang: float = float(i) / float(segs) * TAU
			var in_gap: bool = false
			for g_var in gaps:
				var g_ang: float = fposmod(float(g_var) + spin, TAU)
				var diff: float = absf(wrapf(ang - g_ang, -PI, PI))
				if diff < 0.14:
					in_gap = true
					break
			var local_pt := Vector2(cos(ang) * radius, sin(ang) * radius * squash).rotated(roll)
			var pt: Vector2 = c + local_pt
			if in_gap:
				has_prev = false
			else:
				if has_prev:
					draw_line(prev_pt, pt, col_brass, 1.5, true)
					draw_line(prev_pt + Vector2(0.0, -1.0), pt + Vector2(0.0, -1.0), col_rim, 0.8, true)
				prev_pt = pt
				has_prev = true

		# 刻度线
		for j: int in range(divs):
			var ang: float = float(j) / float(divs) * TAU + spin
			var skip: bool = false
			for g_var in gaps:
				var g_ang: float = fposmod(float(g_var) + spin, TAU)
				if absf(wrapf(ang - g_ang, -PI, PI)) < 0.15:
					skip = true
					break
			if skip:
				continue
			var major: bool = (j % 6 == 0)
			var inner_r: float = radius * (0.91 if major else 0.955)
			var outer_r: float = radius * (1.04 if major else 1.015)
			var p0: Vector2 = c + Vector2(cos(ang) * inner_r, sin(ang) * inner_r * squash).rotated(roll)
			var p1: Vector2 = c + Vector2(cos(ang) * outer_r, sin(ang) * outer_r * squash).rotated(roll)
			draw_line(p0, p1, col_tick, 1.4 if major else 0.9, true)
