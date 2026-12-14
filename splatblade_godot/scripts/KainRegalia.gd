extends Node3D
## Separate rigid plates sit behind Kain's animated silhouette. The stream
## stays fixed to the furnace until a hit breaks the seal.
const FLOW := preload("res://shaders/kain_siphon.gdshader")
const DARK := Color("261b30")
const BRONZE := Color("985037")
const GOLD := Color("edaa55")
const LIP := Color("ffe8aa")
const WINE := Color("cf3451")
const FIRE := Color("ffbf81")
var _metal := StandardMaterial3D.new()
var _wheels: Array[MeshInstance3D] = []
var _plates: Array[MeshInstance3D] = []
var _link := MeshInstance3D.new()
var _clock := 0.0
var _open := 0.0
var _heat := 0.0
var _fracture := 0.0
var _motion: Tween
var _tool := SurfaceTool.new()

func _ready() -> void:
	name = "Eclipse"
	hide()
	set_process(false)
	_metal.vertex_color_use_as_albedo = true
	_metal.vertex_color_is_srgb = true
	_metal.cull_mode = BaseMaterial3D.CULL_DISABLED
	_metal.roughness = 0.37
	_metal.metallic = 0.32
	_metal.emission_enabled = true
	_metal.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	_metal.emission = Color("ffd2ab")
	for side in [-1, 1]:
		_start()
		for sector in 3:
			var start := -69.0 + sector * 52.0
			for j in 12:
				var a := deg_to_rad(start + j * 3.84)
				var b := a + deg_to_rad(3.84)
				_band(a,b,0.645,0.754,0,DARK)
				_band(a,b,0.735,0.77,0.025,GOLD if j%3 else LIP)
				_band(a,b,0.669,0.697,0.028,FIRE)
				_band(a,b,0.585,0.598,0.012,GOLD)
				if j%3 == 0:
					_band(a,a+0.026,0.771,0.84,0.012,LIP)
			_jewel(deg_to_rad(start + 22.0), 0.715, 0.195, 0.102)
		_jewel(deg_to_rad(77.0), 0.785, 0.34, 0.083)
		_wheels.append(_finish(side))
		for i in 3:
			_start()
			_feather(1.15 - i * 0.11, 0.125 - i * 0.012)
			_plates.append(_finish(side))
	add_child(_link)
	_link.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = FLOW
	_link.material_override = mat
	_link.hide()

func _start() -> void:
	_tool.clear()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tool.set_smooth_group(-1)

func _finish(side: int) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	_tool.generate_normals()
	_tool.set_material(_metal)
	piece.mesh = _tool.commit()
	piece.scale.x = side
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)
	return piece

func _tri(a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
	_tool.set_color(tint)
	for p: Vector3 in [a,b,c]:
		_tool.add_vertex(p)

func _polar(angle: float,radius: float,z: float) -> Vector3:
	return Vector3(cos(angle)*radius,sin(angle)*radius,z)

func _band(a: float,b: float,r: float,s: float,z: float,tint: Color) -> void:
	var p := _polar(a,r,z)
	var q := _polar(b,s,z)
	_tri(p,_polar(b,r,z),q,tint)
	_tri(p,q,_polar(a,s,z),tint)
	if z == 0.0:
		_tri(q,_polar(b,s,-0.067),_polar(a,s,z),BRONZE)
		_tri(_polar(a,s,z),_polar(b,s,-0.067),_polar(a,s,-0.067),DARK)

func _jewel(a: float,r: float,length: float,width: float) -> void:
	var base := _polar(a,r,0.052)
	var axis := _polar(a,length,0)
	var wing := _polar(a+PI*0.5,width,0)
	var peak := base + Vector3.BACK*0.09
	_tri(base-axis,base+wing,peak,BRONZE)
	_tri(base+wing,base+axis,peak,LIP)
	_tri(base+axis,base-wing,peak,GOLD)
	_tri(base-wing,base-axis,peak,WINE)
	_tri(base+axis*0.5,peak,base-wing*0.58,FIRE)

func _feather(length: float,width: float) -> void:
	var heel := Vector3(0,0,0)
	var high := Vector3(length*0.28,width,0.016)
	var low := Vector3(length*0.35,-width,0)
	var tip := Vector3(length,width*1.42,-0.115)
	var crest := Vector3(length*0.32,0,0.112)
	var spine := crest.lerp(tip,0.64)
	_tri(heel,high,crest,GOLD)
	_tri(heel,crest,low,BRONZE)
	_tri(crest,high,tip,DARK)
	_tri(crest,tip,low,WINE)
	_tri(high,heel,low,DARK)
	_tri(low,tip,high,BRONZE)
	_tri(high,high.lerp(crest,0.27),tip,LIP)
	_tri(crest,crest.lerp(low,0.23),spine,FIRE)
	_tri(low,low.lerp(crest,0.23),tip,GOLD)
	_tri(heel,crest,high.lerp(crest,0.6),LIP)
	var ridge := crest + Vector3.BACK * 0.006
	var inlay := high.lerp(crest,0.58)+Vector3.BACK*0.006
	_tri(ridge,inlay,tip.lerp(ridge,0.18),GOLD)
	_tri(inlay,high.lerp(crest,0.42)+Vector3.BACK*0.006,spine,LIP)
	_tri(heel+Vector3.BACK*0.006,ridge,low.lerp(crest,0.55)+Vector3.BACK*0.006,WINE)

func awaken() -> void:
	show()
	set_process(true)
	_motion = create_tween()
	_motion.tween_property(self,"_open",1.0,0.81).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func lock(core: Vector3) -> void:
	_motion.kill()
	_motion = create_tween()
	_motion.tween_property(self,"_heat",1.0,0.32)
	# Only the locked pose has a tether. Its end points are fixed until a
	# release or interruption. Use a lifted curve to clear the board.
	_start()
	var a := to_local(core)
	var b := Vector3(0,1.86,-0.39)
	for j in 41:
		var u := j / 40.0
		var point := a.lerp(b,u) + Vector3.UP * (4.8*u*(1.0-u))
		for k in 2:
			_tool.set_uv(Vector2(u,k))
			_tool.add_vertex(point + Vector3.UP * (k-0.5)*0.23)
		if j == 0: continue
		for index in [0,1,2,2,1,3]:
			_tool.add_index((j-1)*2+index)
	_link.mesh = _tool.commit()
	_link.show()

func release(broken: bool) -> void:
	_link.hide()
	if not _motion: return
	_motion.kill()
	_motion = create_tween()
	_motion.tween_property(self,"_heat",0.0,0.16)
	if broken:
		_motion.parallel().tween_property(self,"_fracture",1.0,0.21).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_motion.tween_property(self,"_fracture",0.0,0.52).set_delay(0.19)

func withdraw() -> void:
	_link.hide()
	if not _motion: return
	_motion.kill()
	_motion = create_tween()
	_motion.tween_property(self,"_open",0.0,0.42)
	_motion.tween_callback(hide)
	_motion.tween_callback(set_process.bind(false))

func _process(delta: float) -> void:
	_clock += delta
	var pulse := sin(_clock * 3.1)
	var opening := maxf(_open,0.001)
	var spread := 0.035 + 0.036*_heat + 0.39*_fracture
	_metal.emission_energy_multiplier = 0.84 + _heat * (1.28+0.44*pulse)
	for j in 2:
		var side := j*2 - 1
		var wheel := _wheels[j]
		wheel.position = Vector3(side*spread,1.21+0.026*pulse-0.31*_fracture,-0.39)
		wheel.rotation.z = side*(0.05*pulse - _fracture*0.68 + (1.0-opening)*1.2)
		wheel.scale = Vector3(side,1,1) * opening * (1.0-0.73*_fracture)
		for k in 3:
			var vane := _plates[j*3+k]
			var drift := sin(_clock*2.35+k*0.68)
			vane.position = Vector3(side*(0.36 + spread),1.23-k*0.19+0.045*drift,-0.27 + 0.06*k)
			vane.rotation.z = side*(0.67-k*0.58+0.078*drift + 0.21*_heat - 1.65*(_fracture + 1.0-opening))
			vane.scale = Vector3(side,1,1)*opening*(0.92+0.14*_heat-0.42*_fracture)
