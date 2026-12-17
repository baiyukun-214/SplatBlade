extends Node3D
class_name AstralDragon3D

## Articulated glTF shared by the island, the trial and the pact summon.
const MODEL := "res://assets/props/valhara.glb"
const SCALES := preload("res://shaders/valhara.gdshader")

@export var dragon_scale := 1.
@export var hover_height := 2.65
@export var folded := false
@export var facing := 0.22

var _visual_root := Node3D.new()
var _parts: Dictionary[StringName, Node3D] = {}
var _scales := ShaderMaterial.new()
var _heart := OmniLight3D.new()
var _crown_fill := OmniLight3D.new()
var _time := 0.
var _roar_timer := 0.
var _roar_duration := 1.
var _flinch := 0.
var _focus := 0.
var _charging := false
var _fury := 0.
var _second := false
var _stagger := 0.
var _bow := 0.
var _yielding := false
var _cast := 0.

func shift_phase(second:bool) -> void:
	if second and not _second:play_roar(1.1)
	_second=second

func stagger() -> void:
	_stagger=1.
	_charging=false
	_roar_timer=0.

func exhale() -> void:
	play_roar(1.38)
	_cast=1.

func take_oath() -> void:
	_yielding=true
	_charging=false
	_roar_timer=0.
	_stagger=0.
	_cast=0.

func _ready() -> void:
	scale = Vector3.ONE * dragon_scale
	_visual_root.name = "Valhara"
	_visual_root.position.y = hover_height
	add_child(_visual_root)
	var dragon := (load(MODEL) as PackedScene).instantiate()
	_visual_root.add_child(dragon)
	_scales.shader = SCALES
	for node in _visual_root.find_children("*","MeshInstance3D",true,false):
		var part := node as MeshInstance3D
		_parts[part.name] = part
		part.material_override = _scales
		part.extra_cull_margin = .32
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	_heart.position = Vector3(0.0, 0.08, 1.54)
	_heart.light_color = Color("7be8ff")
	_heart.omni_range = 2.35
	_heart.light_energy = .38
	_visual_root.add_child(_heart)
	# A side light keeps the orbital mask in shadow under the brow.
	_crown_fill.position = Vector3(-1.46, 2.86, 2.16)
	_crown_fill.light_color = Color("cde3ff")
	_crown_fill.omni_range = 3.1
	_crown_fill.light_energy = 0.31
	_visual_root.add_child(_crown_fill)
	_pose(0.)

func play_roar(duration := 1.1) -> void:
	_roar_duration = maxf(.35,duration)
	_roar_timer = _roar_duration

func hit_reaction() -> void:
	_flinch = 1.

func set_charging(enabled: bool) -> void:
	_charging = enabled

func mouth_position() -> Vector3:
	return _parts[&"Crown"].to_global(Vector3(0.0, -0.09, 1.12))

func _process(delta: float) -> void:
	_pose(delta)

func _pose(delta: float) -> void:
	_time += delta
	_fury=move_toward(_fury,1. if _second and not _yielding else 0.,delta*1.62)
	_stagger=maxf(0.,_stagger-delta*.89)
	_bow=move_toward(_bow,1. if _yielding else 0.,delta*.84)
	_cast=maxf(0.,_cast-delta*.74)
	var kneel:=smoothstep(.1,.93,_bow)
	var recoil:=sin((1.-_stagger)*PI)*smoothstep(0.,.46,_stagger)
	var jet:=smoothstep(.07,.35,_cast)*(1.-smoothstep(.62,.93,_cast))
	var drop:=kneel*.87+recoil*.74
	_flinch = maxf(0.,_flinch-delta*4.3)
	_focus = move_toward(_focus,1. if _charging else 0.,delta*1.65)
	_roar_timer = maxf(0.,_roar_timer-delta)
	var phase := 1.-_roar_timer/_roar_duration
	var roar := smoothstep(.0,.28,phase)*(1.-smoothstep(.52,1.,phase))
	var breath := sin(_time*1.79)
	var stroke := _time*2.32
	var power := maxf(roar,_focus*.8)
	_visual_root.position.y = hover_height+.095*breath+.086*sin(stroke+.95)+roar*.18-.47*drop+.29*_fury+.19*jet
	_visual_root.rotation = Vector3(.055+.023*breath-.078*_flinch,facing+.044*sin(_time*.94),.024*cos(_time*1.34))
	_parts[&"Throat"].rotation = Vector3(.036*breath-.115*power-.14*_flinch+.36*drop+.21*jet,.12*cos(_time*.86),.044*breath)
	_parts[&"Crown"].rotation = Vector3(.042-.14*roar+.29*drop+.20*jet+.038*sin(_time*1.45),-.08+.088*breath,.055*cos(_time*1.35))
	_parts[&"Jaw"].rotation.x = .095+.036*breath+.52*roar+.10*_focus+.14*jet
	for side: float in [-1.,1.]:
		var suffix := "L" if side<0. else "R"
		# A shorter upstroke leads the trailing edge by a quarter beat.
		var lift := sin(stroke)+.17*sin(stroke*2.)
		var sweep := .115*sin(stroke-.53)+(.40 if folded else .08)-.08*power
		var rise := (.112 if folded else .19)*lift+power*.045-.17*drop+.125*jet+.084*_fury
		sweep+=.19*drop-.21*_fury-.08*jet
		_parts["Frill"+suffix].rotation=Vector3(.032*sin(stroke+.6),side*(.10-.16*_fury-.14*power),side*(.04*breath+.09*power-.10*drop))
		_parts["Barbel"+suffix].rotation=Vector3(.06*sin(stroke-.61)+.09*roar,-side*(.05*breath+.10*roar),side*.04*sin(2.4*_time))
		_parts["Spar"+suffix].rotation = Vector3(-.02,side*sweep,side*rise)
		_parts["Sail"+suffix].rotation = Vector3(.05*sin(stroke-.7),side*((.22 if folded else .0)+.23*drop-.12*_fury),
				side*(.144*sin(stroke-1.08)-.075+power*.125-.18*drop))
		_parts["Arm"+suffix].rotation = Vector3(.072*cos(stroke+side*.4)-power*.24,side*.055,side*(.084*breath+.16*power))
		_parts["Hock"+suffix].rotation.x = -.11+.107*sin(stroke-.9+side*.47)
	for i in 3:
		_parts["Tail"+str(i)].rotation = Vector3(.097*cos(_time*1.58-.51*i),.226*sin(_time*1.37-.72*i),0)
	_scales.set_shader_parameter("charge",power)
	_scales.set_shader_parameter("fury",_fury)
	_heart.light_color=Color("7be8ff").lerp(Color("ff7a3b"),_fury)
	_crown_fill.light_color=Color("cde3ff").lerp(Color("ffd0a6"),_fury)
	_scales.set_shader_parameter("wound",_flinch*_flinch*(.18 if GameState.low_flash else 1.))
	_heart.light_energy = .35+.08*breath+power*(.31 if GameState.low_flash else .71)
