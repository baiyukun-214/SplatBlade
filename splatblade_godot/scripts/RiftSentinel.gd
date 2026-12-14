extends Node3D
## Both guards animate below the logical unit. The hit area and path stay on the grid.
var bird := false
var joints: Dictionary[StringName,Node3D] = {}
var _time := 0.
var _step := 0.
var _stride := 0.
var _motion := false
var _yaw := .85
var _strike := -1.
var _recoil := 0.
var _fading := false
var _dissolve := 0.
var _linked := false
var _armor := ShaderMaterial.new()

func attach(root: Node3D, ranged: bool) -> void:
	bird=ranged
	name="StarOwl" if bird else "EmberHound"
	root.add_child(self)
	var model := load("res://assets/props/rift_owl.glb" if bird else "res://assets/props/rift_hound.glb") as PackedScene
	var statue:=model.instantiate() as Node3D
	add_child(statue)
	_armor.shader=preload("res://shaders/frost_warden.gdshader")
	_armor.set_shader_parameter("current",Color("ac99ff") if bird else Color("ff8d39"))
	for part:MeshInstance3D in statue.find_children("*","MeshInstance3D",true,false):
		joints[part.name]=part
		part.material_override=_armor
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	_yaw=.89 if not bird else 1.22
	rotation.y=_yaw
	scale=Vector3.ONE*(.9 if bird else 1.)
	_process(0.)

func link(on: bool) -> void:
	_linked=on
	_armor.set_shader_parameter("fracture",0. if on else .64)

func face(dir: Vector3) -> void:
	_yaw=atan2(dir.x,dir.z)
	_motion=true

func rest() -> void:
	_motion=false

func strike(dir: Vector3) -> void:
	_yaw=atan2(dir.x,dir.z)
	_motion=false
	_strike=0.

func hit() -> void:
	_recoil=1.

func fall() -> void:
	_fading=true
	_motion=false

func _process(delta:float) -> void:
	_time+=delta
	_stride=move_toward(_stride,1. if _motion else 0.,delta*12.)
	_step+=delta*(5.+_stride*16.)
	rotation.y=lerp_angle(rotation.y,_yaw,1.-exp(-delta*18.))
	if _strike>=0.:
		_strike+=delta
		if _strike>.49: _strike=-1.
	var charge:=smoothstep(.0,.16,_strike)*(1.-smoothstep(.16,.24,_strike))
	var pounce:=smoothstep(.16,.24,_strike)*(1.-smoothstep(.24,.48,_strike))
	_recoil=maxf(0.,_recoil-delta*3.6)
	_armor.set_shader_parameter("wound",_recoil*_recoil*.55)
	_armor.set_shader_parameter("power",charge+.47*float(_linked))
	if _fading:
		_dissolve=minf(1.,_dissolve+delta*2.6)
		_armor.set_shader_parameter("vanish",_dissolve)
		if _dissolve>=1.:
			get_parent().hide()
			set_process(false)
			return
	var lean:=pounce*.31-charge*.23-_recoil*.14
	var travel:=pounce*(.16 if bird else .58)-charge*.15-_recoil*.18
	position=Vector3(sin(rotation.y)*travel,-_dissolve*_dissolve*.46,cos(rotation.y)*travel)
	var heart:Node3D=joints[&"Heart"]
	var head:Node3D=joints[&"Mask"]
	head.rotation.y=sin(_time*1.75)*.118*(1.-pounce)
	heart.rotation.x=lean
	if bird:
		position.y+=.105+.066*sin(_time*5.)+.18*charge
		var beat:=sin(_time*5.+_step*.52)*(.39+.32*_stride)+charge*.71-pounce*.53
		for side in [-1,1]:
			var wing:Node3D=joints[&"WingL" if side>0 else &"WingR"]
			wing.rotation=Vector3(.06+.33*_stride,side*(.32+.44*pounce),side*beat)
		head.rotation.x=-.19+.117*sin(_time*3.1)-lean*.42
	else:
		var swing:=sin(_step)*_stride
		position.y+=.081*absf(swing)+.18*pounce
		joints[&"Tail"].rotation.y=sin(_time*4.)*.41
		head.rotation.x=-.18+.047*sin(_time*2.7)-lean*.61
		joints[&"Jaw"].rotation.x=.05+.49*charge+.32*pounce+.05*sin(_time*3.2)
		for side in [-1,1]:
			var fore:Node3D=joints[&"ForeL" if side>0 else &"ForeR"]
			var hind:Node3D=joints[&"HindL" if side>0 else &"HindR"]
			fore.rotation.x=side*swing*.83-pounce*.74+charge*.31
			hind.rotation.x=-side*swing*.69+pounce*.42
