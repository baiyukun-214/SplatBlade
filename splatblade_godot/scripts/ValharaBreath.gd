extends Node3D
## A single jet tracks the jaw. Resolve the radial front in increasing cell distance.
const Grid := preload("res://scripts/RedIronMineBuilder.gd")
const STREAM := preload("res://shaders/valhara_stream.gdshader")
var clock:=0.
var impacted:Array[Vector2i]=[]
var _caster:AstralDragon3D
var _tone:Color
var _aim:Vector3
var _jet:MeshInstance3D
var _core:MeshInstance3D
var _orb:MeshInstance3D
var _halo:OmniLight3D
var _fire:=false
var _surge:ShaderMaterial
var _thrust:ShaderMaterial
var _flare:ShaderMaterial

func _material(kind:int) -> ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=STREAM
	mat.set_shader_parameter("tone",_tone)
	mat.set_shader_parameter("form",kind)
	return mat

func _spawn(mesh:Mesh,mat:ShaderMaterial) -> MeshInstance3D:
	var obj:=MeshInstance3D.new()
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	obj.mesh=mesh
	obj.material_override=mat
	obj.extra_cull_margin=.5
	add_child(obj)
	return obj

func _shell(bottom:float,top:float,mat:ShaderMaterial) -> MeshInstance3D:
	var shell:=CylinderMesh.new()
	shell.top_radius=top
	shell.bottom_radius=bottom
	shell.height=1.
	shell.rings=21 if mat==_thrust else 4
	shell.radial_segments=28
	shell.cap_top=false
	shell.cap_bottom=false
	return _spawn(shell,mat)

func _process(delta:float) -> void:
	if not _fire:return
	clock+=delta
	var start:=_caster.mouth_position()
	var t:=smoothstep(.36,.595,clock)
	_orb.global_position=start
	_halo.global_position=start.lerp(_aim,t)
	_orb.scale=Vector3.ONE*(.08+.395*smoothstep(0.,.31,clock)+.058*sin(clock*41.))
	_jet.visible=t>.001
	_core.visible=_jet.visible
	if _jet.visible:
		var axis:=start.direction_to(_aim)
		var span:=maxf(.001,start.distance_to(_aim)*t)
		var base:=Basis(Quaternion(Vector3.UP,axis)).scaled_local(Vector3(1.,span,1.))
		_jet.global_transform=Transform3D(base,start+axis*span*.5)
		_core.global_transform=_jet.global_transform
	var strength:=1.-smoothstep(.73,1.08,clock)
	_halo.light_energy=2.6*strength
	for mat:ShaderMaterial in [_surge,_thrust,_flare]:
		mat.set_shader_parameter("clock_time",clock)
	_thrust.set_shader_parameter("opacity",strength*.64)
	_flare.set_shader_parameter("opacity",strength*.77)

func _strike(cell:Vector2i) -> void:
	impacted.append(cell)
	var foot:=Grid.grid_to_world(cell)+Vector3.UP*.075
	var burst:=_shell(.41,.69,_surge)
	burst.global_position=foot
	burst.scale=Vector3(.19,.08,.19)
	var ring:=TorusMesh.new()
	ring.inner_radius=.403
	ring.outer_radius=.489
	ring.rings=26
	ring.ring_segments=6
	var pulse:=_spawn(ring,_surge)
	pulse.global_position=foot
	pulse.scale=Vector3.ONE*.24
	var tw:=burst.create_tween()
	tw.tween_property(burst,"scale",Vector3(1.,1.69,1.),.128).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(burst,"position:y",foot.y+.75,.128)
	tw.tween_property(burst,"scale",Vector3(1.28,.01,1.28),.27)
	tw.parallel().tween_property(burst,"position:y",foot.y,.27)
	tw.tween_callback(burst.queue_free)
	var shock:=pulse.create_tween()
	shock.tween_property(pulse,"scale",Vector3(1.57,.52,1.57),.19)
	shock.tween_property(pulse,"scale",Vector3(1.7,.01,1.7),.14)
	shock.tween_callback(pulse.queue_free)

func fire(dragon:AstralDragon3D,anchor:Vector2i,cells:Array[Vector2i],fury:bool,hit:Callable) -> void:
	_caster=dragon
	_tone=Color("ff621c") if fury else Color("48beff")
	_aim=Grid.grid_to_world(anchor)+Vector3.UP*.38
	_thrust=_material(0)
	_surge=_material(1)
	_flare=_material(2)
	_jet=_shell(.108,.65,_thrust)
	_core=_shell(.058,.185,_flare)
	_jet.hide()
	_core.hide()
	_orb=_spawn(SphereMesh.new(),_flare)
	_orb.global_position=_caster.mouth_position()
	_orb.scale=Vector3.ONE*.05
	_halo=OmniLight3D.new()
	_halo.light_color=_tone
	_halo.omni_range=4.
	add_child(_halo)
	_fire=true
	var pending:=cells.duplicate()
	while not pending.is_empty() or clock<1.14:
		await get_tree().process_frame
		for i in range(pending.size()-1,-1,-1):
			var cell:Vector2i=pending[i]
			if clock<.595+cell.distance_to(anchor)*.048:continue
			pending.remove_at(i)
			_strike(cell)
			hit.call(cell)
	await get_tree().create_timer(.34).timeout
	_fire=false
	queue_free()
