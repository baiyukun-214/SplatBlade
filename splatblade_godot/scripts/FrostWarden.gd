extends Node3D
## The keeper's stance is planted on two independent boots. In a stagger
## each knee flexes forwards while the ankle counter-rotates under the shin.
const MODEL := "res://assets/props/frost_warden.glb"
const ARMOR := preload("res://shaders/frost_warden.gdshader")
var joints: Dictionary[StringName,Node3D] = {}
var _mat := ShaderMaterial.new()
var _time := 0.
var _breathe := 0.
var _recoil := 0.
var _broken := false
var _bow := 0.
var _cast := 0.
var _raising := false
var _falling := false
var _disappear := 0.
var _turn := 0.
var _spent: ShaderMaterial
var _unit: Dictionary = {}
var _sprite_mode := false
var _base_rim_color := Vector3(1.0, 0.45, 0.18)
var _base_rim_strength := 0.92
@export var use_pixel_sprite := true

static func sprite_mode_requested() -> bool:
	var env := OS.get_environment("SPLAT_WARDEN_SPRITE")
	if env == "0":
		return false
	if env == "1":
		return true
	return true

func attach(unit:Dictionary) -> void:
	name="FrostWarden"
	unit.node.add_child(self)
	_unit=unit
	var sprite:=unit.node.get_node("Sprite3D") as Sprite3D
	_spent=sprite.material_override as ShaderMaterial
	_spent.set_shader_parameter("spent_dim",0.)
	var env := OS.get_environment("SPLAT_WARDEN_SPRITE")
	_sprite_mode = false if env == "0" else (true if env == "1" else use_pixel_sprite)
	if _sprite_mode:
		var rc:Variant=_spent.get_shader_parameter(&"rim_color")
		if rc is Vector3: _base_rim_color=rc
		var rs:Variant=_spent.get_shader_parameter(&"rim_strength")
		if rs is float: _base_rim_strength=rs
		sprite.show()
		sprite.position.y=1.09
		unit.hp_bar.position.y=2.34
		set_process(false)
		return
	# The shared target picker reads the center of this hidden anchor.
	sprite.hide()
	sprite.position.y=1.14
	unit.hp_bar.position.y=2.44
	var statue:Node3D=(load(MODEL) as PackedScene).instantiate()
	_mat.shader=ARMOR
	add_child(statue)
	for part:MeshInstance3D in statue.find_children("*","MeshInstance3D",true,false):
		joints[part.name]=part
		part.material_override=_mat
		part.extra_cull_margin=.57
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	scale=Vector3.ONE*.94
	rotation.y=.53
	_pose()

func charge(tone:String) -> void:
	_broken=false
	_raising=true
	if _sprite_mode:
		if _spent:
			var tint := Vector3(0.39, 1.0, 0.76) if tone=="harbor" else (Vector3(0.90, 0.64, 1.0) if tone=="echo" else Vector3(0.41, 0.90, 1.0))
			_spent.set_shader_parameter(&"rim_color", tint)
			_spent.set_shader_parameter(&"rim_strength", 1.25)
		return
	_mat.set_shader_parameter("current",Color("63ffc2") if tone=="harbor" else (Color("e5a4ff") if tone=="echo" else Color("68e6ff")))

func cast(vertical:bool) -> void:
	_cast=1.
	_turn=-1. if vertical else 1.
	_raising=false
	if _sprite_mode and _spent:
		_spent.set_shader_parameter(&"rim_color", _base_rim_color)
		_spent.set_shader_parameter(&"rim_strength", _base_rim_strength)

func hit(interrupted:bool) -> void:
	_recoil=1.
	if interrupted:
		_broken=true
		_raising=false
		_cast=0.
	if _sprite_mode:
		if interrupted and _spent:
			_spent.set_shader_parameter(&"rim_color", _base_rim_color)
			_spent.set_shader_parameter(&"rim_strength", _base_rim_strength)
		var anim:Variant=_unit.get("animator")
		if anim != null and anim.has_method(&"play_hurt"):
			anim.play_hurt(0.36 if interrupted else 0.24)
		return

func sink() -> void:
	_falling=true
	hit(true)
	if _sprite_mode and _spent:
		var node:Node3D=_unit.get("node")
		if node:
			var tw:=node.create_tween()
			tw.tween_method(func(amount:float):
				_spent.set_shader_parameter(&"cinder_fade",amount)
			,0.,1.,.38)
		return

func _process(delta:float) -> void:
	_time+=delta
	_recoil=maxf(0.,_recoil-delta*3.94)
	_cast=maxf(0.,_cast-delta*1.28)
	_breathe=move_toward(_breathe,1. if _raising else 0.,delta*2.82)
	_bow=move_toward(_bow,1. if _broken else .0,delta*(2.83 if _broken else 1.7))
	if _falling:
		_disappear=minf(1.,_disappear+delta*1.96)
		_mat.set_shader_parameter("vanish",_disappear)
		if _disappear>=1.:
			hide()
			set_process(false)
	_pose()

func _pose() -> void:
	var rise:=sin(_time*2.7)
	var down:=smoothstep(0.,1.,_bow)
	var slam:=sin(pow(1.-_cast,.58)*PI) if _cast>0. else 0.
	var reach:=_breathe*.69+_cast*.25
	_mat.set_shader_parameter("power",minf(1.,_breathe*.74+slam*.68))
	_mat.set_shader_parameter("wound",_recoil*_recoil)
	_mat.set_shader_parameter("fracture",down)
	_mat.set_shader_parameter("spent",float(_spent.get_shader_parameter("spent_dim")))
	var hips:=joints[&"Foundation"]
	var chest:=joints[&"Cuirass"]
	var visor:=joints[&"Visor"]
	chest.rotation=Vector3(.022*rise+.41*down+.29*slam-.24*_recoil-.085*reach,-.17+_turn*slam*.39,.045*rise-.12*down)
	visor.rotation=Vector3(-.07+.032*rise+.36*down+.15*slam,-.054+.12*sin(_time*.91),.024*rise)
	# Upper and lower leg rest vectors have unequal lengths and opposite
	# z offsets. Choose the ankle angle that preserves the foot's world z.
	var bend:=-.68*down-.23*slam-.06*_recoil
	var length:=Vector2(.328,.119).length()
	var ankle:=asin(clampf((-.02-.381*sin(bend)+.139*cos(bend))/length,-1.,1.))-atan2(.119,.328)
	var ankle_delta:=-.381*sin(bend)+.139*cos(bend)-.328*sin(ankle)-.119*cos(ankle)
	var hip_drop:=.709-.381*cos(bend)-.139*sin(bend)-.328*cos(ankle)+.119*sin(ankle)
	hips.position=Vector3(0,-hip_drop,.02-ankle_delta)
	for side in ["L","R"]:
		var s:float=1. if side=="R" else -1.
		joints["Thigh"+side].rotation.x=bend
		joints["Greave"+side].rotation.x=ankle-bend
		joints["Foot"+side].rotation.x=-ankle
		joints["Shoulder"+side].rotation=Vector3(-reach*.47+.21*down+.53*slam,.1*s,s*(.09+.042*rise+reach*.89+.09*_recoil))
		joints["Gauntlet"+side].rotation=Vector3(-.26-reach*.61+.32*slam,-s*.17,s*.051)
		joints["Hand"+side].rotation=Vector3(-.04+.19*rise,-s*reach*.24,.16*s)
		joints["Mantle"+side].rotation.x=.04*rise+.15*slam-.21*down
