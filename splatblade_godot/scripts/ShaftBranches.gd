extends "res://scripts/LandscapeDetail.gd"
## The high service walk and the two sumps share their construction dimensions
## with the floor query. Only the drained parts of the lower loop are traversable.
const TOP := 2.66
const LOW := -0.60
const UPPER := Rect2(5.90, -11.97, 6.12, 1.99)
const RECORDS := Rect2(8.35, -13.25, 3.67, 1.50)
const CLIMB := Rect2(9.65, -10.14, 1.93, 3.02)
const DESCENT := Rect2(3.34, -11.91, 2.66, 1.64)
const HUB := Rect2(0.60, 7.55, 2.20, 3.61)
const WEST := Rect2(-3.77, 9.38, 4.43, 1.78)
const EAST := Rect2(2.74, 9.38, 4.54, 1.78)
const WEST_EXIT := Rect2(-3.24, 7.53, 1.65, 2.0)
const EAST_EXIT := Rect2(5.24, 8.14, 1.68, 1.39)
const LOG_POS := Vector3(10.01, TOP, -13.02)
const SWITCH_POS := Vector3(6.42, TOP, -11.87)
const VALVE_POS := Vector3(1.70, 0, 11.05)
const FITTER_POS := Vector3(-3.42, LOW, 10.63)
const ORE_POS := Vector3(6.74, LOW, 10.73)

var _deck := _surface("wood_plank", "bb9467", 0.37)
var _basalt := _surface("stone_wall", "5e7085", 0.48)
var _jade := _surface("", "43858c")
var _cream := _surface("", "f7dfab")
var _water: Array[MeshInstance3D] = []
var _drops: Array[Tween] = [null, null]
var _cut_light := Node3D.new()
var _worker := Sprite3D.new()
var _barriers: Array[Node3D] = []
var _indicator: Array[Node3D] = []

static func walkable(p: Vector2, state: Dictionary) -> bool:
	if p.y < -7.0:
		return UPPER.has_point(p) or RECORDS.has_point(p) or CLIMB.has_point(p) or DESCENT.has_point(p)
	if p.y < 7.5 or not state.pump_drained:
		return false
	return HUB.has_point(p) or (state.shop_dry and (WEST.has_point(p) or WEST_EXIT.has_point(p))) or (state.seam_dry and (EAST.has_point(p) or EAST_EXIT.has_point(p)))

static func floor_y(x: float, z: float) -> float:
	if z < -7.3:
		var along := clampf((x - 3.56) / 2.34, 0., 1.)
		var up := clampf((-z - 7.42) / 2.56, 0., 1.)
		return lerpf(1.65, TOP, minf(along, up))
	if z > 7.5:
		var out := clampf((absf(x - 1.70) - 1.10) / 1.34, 0., 1.)
		var edge := 7.85 if x < 1.70 else 8.40
		return LOW * minf(out, clampf((z-edge)/(9.48-edge), 0., 1.))
	return 0.

func _ready() -> void:
	_build_service_walk()
	_build_sumps()
	_flush(self)
	sync(GameState.ensure_depths_state(), true)

func _planks(box: Rect2, along_x: bool, surface: Material) -> void:
	var pad := 0.14
	var length := box.size.x if along_x else box.size.y
	var width := (box.size.y if along_x else box.size.x) + pad*2.
	var n := ceili(length/0.26)
	var step := length/n
	for i in n:
		var p := box.get_center()
		p[int(not along_x)] += (i+0.5)*step - length/2.
		var size := Vector3(step-0.012,0.18,width) if along_x else Vector3(width,0.18,step-0.012)
		var origin := Vector3(p.x,floor_y(p.x,p.y),p.y)
		_block(origin-Vector3.UP*0.09, size, surface)
		for side: float in [-1.,1.]:
			var edge := origin + (Vector3.BACK if along_x else Vector3.RIGHT)*side*(width*0.5-0.07)
			_block(edge-Vector3.UP*0.19, Vector3(step+0.01,0.29,0.13) if along_x else Vector3(0.13,0.29,step+0.01), metal)
			if i%3 == 1:
				_disc(edge+Vector3.UP*0.012,0.058,0.036,gold,6)

func _build_service_walk() -> void:
	_planks(CLIMB, false, _deck)
	_planks(DESCENT, true, _deck)
	_planks(UPPER, true, timber)
	_block(Vector3(10.18,TOP-0.12,-12.70),Vector3(4.05,0.24,1.47),timber)
	# Trusses, guard cables and the two runs of amber stair lights.
	for x in [6.08, 8.12, 11.87]:
		for z in [-12.0,-9.94]:
			_block(Vector3(x,-0.96,z),Vector3(0.18,6.94,0.18),metal)
			_beam(Vector3(x,0.64,z),Vector3(x,TOP-0.22,-21.94-z),0.14,bronze)
		_block(Vector3(x,TOP-0.34,-10.96),Vector3(0.23,0.29,2.43),bronze)
	for x in [5.85, 7.77, 9.49]:
		_block(Vector3(x,3.03,-9.83),Vector3(0.11,0.96,0.11),metal)
		_disc(Vector3(x,3.54,-9.83),0.11,0.09,gold)
	_swag(Vector3(5.85,3.41,-9.83),Vector3(9.49,3.41,-9.83),0.25,bronze)
	for i in 4:
		var z := -7.65 - i*0.69
		for x in [9.59,11.64]:
			var p := Vector3(x,floor_y(x,z),z)
			_block(p + Vector3.UP*0.16,Vector3(0.16,0.36,0.28),metal)
			_block(p + Vector3.UP*0.36,Vector3(0.14,0.05,0.23),amber)
	# Shift office. Open front keeps the book readable from the default camera.
	for x in [8.24,12.17]:
		_block(Vector3(x,3.90,-13.28),Vector3(0.26,2.75,0.26),timber)
		_beam(Vector3(x,4.4,-13.28), Vector3(10.20,5.12,-13.28),0.16,bronze)
	_block(Vector3(10.20,5.13,-13.28),Vector3(4.40,0.22,0.43),timber)
	_swag(Vector3(8.24,5.03,-13.12),Vector3(12.17,5.03,-13.12),0.36,metal,0.024,5)
	_pennant(Vector3(11.62,4.91,-13.01),0.51,1.43,"a8442c")
	_block(LOG_POS + Vector3.UP*0.38,Vector3(1.63,0.76,0.59),timber)
	_block(LOG_POS + Vector3.UP*0.78,Vector3(1.78,0.08,0.65),bronze)
	for side: float in [-1.,1.]:
		_block(LOG_POS + Vector3(0.17*side,0.86,0.05),Vector3(0.32,0.06,0.42),_cream)
		for row in 4:
			_block(LOG_POS + Vector3(0.17*side,0.894,-0.06+row*0.075),Vector3(0.20,0.01,0.023),metal)
	_lantern(LOG_POS + Vector3(-0.63,1.13,0.),0.92,amber)
	_bulb(LOG_POS + Vector3(-0.6,1.65,0.46),Color("ffce8d"),2.4,4.4)
	_block(SWITCH_POS + Vector3.UP*0.62,Vector3(0.83,1.29,0.36),metal)
	_arc(SWITCH_POS + Vector3(0.,0.82,0.22),0.30,0.065,gold,0.,TAU,false,16)
	_beam(SWITCH_POS + Vector3(0.,0.8,0.27),SWITCH_POS + Vector3(0.22,1.08,0.30),0.10,bronze)
	_swag(SWITCH_POS + Vector3.UP*1.28,Vector3(8.24,4.90,-13.28),0.53,metal,0.05)
	_flush(self)
	_cut_light.name = "Searchlight"
	add_child(_cut_light)
	_lantern(SWITCH_POS+Vector3.UP*1.55,0.96,amber)
	_flush(_cut_light)

static func pool_material(size: Vector2) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/hd2d_water.gdshader")
	m.set_shader_parameter("shallow_color",Color("22515a"))
	m.set_shader_parameter("deep_color",Color("0b273b"))
	m.set_shader_parameter("sky_color",Color("527b8c"))
	m.set_shader_parameter("horizon_color",Color("81b8be"))
	m.set_shader_parameter("wave_scale",1.68)
	m.set_shader_parameter("wave_speed",0.59)
	m.set_shader_parameter("wave_strength",1.31)
	m.set_shader_parameter("shallow_width",0.75)
	m.set_shader_parameter("shore_rect",Vector4(0.,0.,size.x/2.,size.y/2.))
	return m

func _build_sumps() -> void:
	_planks(HUB, false, _deck)
	_planks(WEST, true, _basalt)
	_planks(EAST, true, _basalt)
	_planks(WEST_EXIT, false, metal)
	_planks(EAST_EXIT, false, metal)
	# Divider on the outside lip. The two arms meet behind a single brass handwheel.
	_block(VALVE_POS+Vector3.UP*0.47,Vector3(1.18,0.94,0.42),_jade)
	var hub := VALVE_POS+Vector3(0.,1.05,-0.02)
	_arc(hub,0.48,0.08,gold,0.,TAU,false,20)
	for i in 4:
		var d := Vector3(cos(i*PI/4.),sin(i*PI/4.),0.)*0.46
		_beam(hub-d,hub+d,0.052,bronze)
	_disc(hub,0.11,0.20,bronze,8)
	for i in 2:
		var west := i == 0
		var box := WEST if west else EAST
		var x := -2.42 if west else 6.08
		var sign_x := -1. if west else 1.
		var tint := amber if west else opal
		var edge := 7.85 if west else 8.40
		var head := Vector3(x,0.0,11.35)
		_beam(VALVE_POS+Vector3(0,-0.28,0.30),head-Vector3.UP*0.28,0.13,_jade)
		_beam(head+Vector3.UP*0.4,head-Vector3.UP*2.43,0.18,_jade)
		_lantern(head + Vector3.UP*0.65, 0.91, tint)
		for side: float in [-1.,1.]:
			var p := Vector3(x+side*0.98,0.,edge)
			_block(p,Vector3(0.16,1.4,0.18),_jade)
			_lantern(p+Vector3.UP*0.79,0.7,tint)
		# Catch the light on segmented retaining walls, pipes and survey marks.
		for z in [9.18,11.33]:
			var rail := Vector3(box.get_center().x, LOW-0.28,z)
			_block(rail,Vector3(box.size.x+0.1,0.54,0.18),_basalt)
			if z > 10.:
				_block(rail+Vector3.UP*0.23,Vector3(box.size.x,0.15,0.22),bronze)
		var bank := box.position.x-0.10 if west else box.end.x+0.10
		for depth in [edge,9.48,11.26]:
			var post := Vector3(bank,-0.12,depth)
			_block(post,Vector3(0.22,1.71,0.24),timber)
			_block(post+Vector3.UP*0.49,Vector3(0.31,0.14,0.31),bronze)
		for y in [-0.44,-0.22,0.0,0.22,0.44]:
			_block(Vector3(bank,y,9.63),Vector3(0.21,0.058,0.045),gold)
		_beam(Vector3(bank,0.37,edge),Vector3(bank,0.37,11.3),0.17,_jade)
		# The retaining wall leaves an opening only at the top of each return ramp.
		for interval in [[box.position.x,x-0.96],[x+0.96,box.end.x]]:
			var w: float = interval[1]-interval[0]
			if w > 0.:
				var center := Vector3(interval[0]+w*0.5,-0.49,(edge+9.30)*0.5)
				_block(center,Vector3(w,1.04,9.30-edge),_basalt)
				for step in 5:
					_block(center+Vector3(0.,0.56,(step-2)*0.14),Vector3(w,0.08,0.08),metal)
		for n in 7:
			var p := Vector3(box.position.x+0.2+n*0.67,LOW-1.95,11.23)
			_block(p,Vector3(0.29,3.58,0.3),metal if n%2==0 else _basalt)
		_bulb(Vector3(x,1.40,10.25),Color("ffc683") if west else Color("72e7fc"),1.08,3.50)
		_flush(self)
		var bars := Node3D.new()
		bars.name = "WorkshopGrate" if west else "SeamGrate"
		add_child(bars)
		_barriers.append(bars)
		for n in 7:
			_block(Vector3(x+(n-3)*0.26,0.43,edge),Vector3(0.067,0.96,0.067),metal)
		_block(Vector3(x,0.89,edge),Vector3(1.83,0.086,0.15),bronze)
		_flush(bars)
		var lamps := Node3D.new()
		add_child(lamps)
		_indicator.append(lamps)
		for n in 5:
			_disc(Vector3(1.7+sign_x*(0.42+n*0.19),0.055,10.28),0.071,0.065,tint,8)
		_flush(lamps)
		var plane := PlaneMesh.new()
		plane.size = Vector2(box.size.x,11.29-edge)
		plane.material = pool_material(plane.size)
		var water := MeshInstance3D.new()
		water.mesh = plane
		water.position = Vector3(box.get_center().x,0.11,(edge+11.29)*0.5)
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(water)
		_water.append(water)
	# A rather precarious seat on top of the tool locker.
	_block(FITTER_POS+Vector3.UP*0.32,Vector3(0.56,0.64,0.66),timber)
	_block(FITTER_POS+Vector3.UP*0.65,Vector3(0.61,0.07,0.69),bronze)
	_worker.name = "StrandedFitter"
	_worker.texture = preload("res://assets/sprites/npc_mechanic.png")
	_worker.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_worker.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_worker.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_worker.pixel_size = 1.48 / _worker.texture.get_height()
	_worker.position = FITTER_POS+Vector3.UP*1.40
	add_child(_worker)

func sync(st: Dictionary, instant: bool) -> void:
	_cut_light.visible = not st.lights_cut
	_worker.visible = not st.fitter_safe
	for i in 2:
		var dry: bool = st.shop_dry if i == 0 else st.seam_dry
		_barriers[i].visible = not dry
		_indicator[i].visible = dry
		var level := -1.15 if dry else 0.11
		var sheet := _water[i]
		if instant:
			if _drops[i]: _drops[i].kill()
			sheet.position.y = level
			sheet.visible = not dry
		elif dry and sheet.visible and not (_drops[i] and _drops[i].is_running()):
			_drops[i] = create_tween()
			_drops[i].tween_property(sheet, "position:y",level,0.74).set_trans(Tween.TRANS_SINE)
			_drops[i].tween_callback(sheet.hide)
