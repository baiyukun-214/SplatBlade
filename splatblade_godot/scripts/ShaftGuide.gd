extends MultiMeshInstance3D
## Short world-space trail requested from the mobile objective card.
## Probe the actual collision plan only on a tap and only after a map change.
const STEP := 0.4
const AREA := Rect2i(-21,-34,63,79)
var _map := AStarGrid2D.new()
var _layout_key := ""
var _elapsed := 0.
var target := ""
var route := PackedVector3Array()

func _ready() -> void:
	hide()
	set_process(false)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dot := CylinderMesh.new()
	dot.radial_segments = 4
	dot.top_radius = 0.116
	dot.bottom_radius = 0.132
	dot.height = 0.045
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("fff0ac")
	mat.emission_enabled = true
	mat.emission = Color("ffb435")
	mat.emission_energy_multiplier = 1.87
	dot.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = dot
	_map.region = AREA
	_map.cell_size = Vector2.ONE * STEP
	_map.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_map.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_map.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_map.update()

func _rebuild(hero: Hd2dHeroController, st: Dictionary) -> void:
	var key := str([st.bridge_lowered,st.pump_drained,st.shop_dry,st.seam_dry,st.lights_cut,st.patrol_diverted,st.vent_ladder_dropped])
	if key == _layout_key: return
	_layout_key = key
	for z in range(AREA.position.y,AREA.end.y):
		for x in range(AREA.position.x,AREA.end.x):
			var cell := Vector2i(x,z)
			var foot := Vector3(x*STEP,0.,z*STEP)
			var valid := hero._has_ground(foot)
			_map.set_point_solid(cell,not valid)
			if valid:
				var dangerous := RedIronDepthsBuilder.is_in_caldera_bed(foot)
				if not st.patrol_diverted and not st.lights_cut and foot.z > -7.25 and foot.z < -5.1 and foot.x > 0.2 and foot.x < 8.:
					dangerous = true
				_map.set_point_weight_scale(cell, 8. if dangerous else 1.)

func _nearest(world: Vector3) -> Vector2i:
	var center := Vector2(world.x,world.z)
	var origin := Vector2i((center/STEP).round())
	var nearest := AREA.end
	var best := INF
	for x in range(origin.x-4,origin.x+5):
		for y in range(origin.y-4,origin.y+5):
			var id := Vector2i(x,y)
			if not AREA.has_point(id) or _map.is_point_solid(id): continue
			var d := center.distance_squared_to(Vector2(id)*STEP)
			if d < best:
				best = d
				nearest = id
	return nearest

func light_path(hero: Hd2dHeroController, id: String) -> bool:
	clear()
	_rebuild(hero,GameState.ensure_depths_state())
	var begin := _nearest(hero.global_position)
	var goal := _nearest(RedIronDepthsBuilder.POI[id])
	if begin == AREA.end or goal == AREA.end: return false
	var points := _map.get_point_path(begin,goal)
	if points.is_empty(): return false
	target = id
	route.resize(points.size())
	multimesh.instance_count = points.size()
	for i in points.size():
		var p := Vector3(points[i].x,0.,points[i].y)
		p.y = RedIronDepthsBuilder.get_ground_y(p)+0.15
		route[i] = p
		var scale_factor := 1.65 if i == points.size()-1 else (1. if i%3==0 else 0.69)
		multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*scale_factor),p))
	multimesh.visible_instance_count = 1
	_elapsed = 0.
	set_process(true)
	show()
	return true

func clear() -> void:
	set_process(false)
	hide()
	target = ""
	route.clear()

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed > 6.0 or GameState.exploration_blocked():
		clear()
		return
	multimesh.visible_instance_count = mini(route.size(), 4+floori(_elapsed*48.))
