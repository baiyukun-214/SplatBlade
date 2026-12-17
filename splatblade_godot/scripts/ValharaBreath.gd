extends Node3D
## A single jet tracks the jaw. Resolve the radial front in increasing cell distance.
const Grid := preload("res://scripts/RedIronMineBuilder.gd")
const STREAM := preload("res://shaders/valhara_stream.gdshader")
var clock:=0.
var impacted:Array[Vector2i]=[]
var _caster:AstralDragon3D
var _tone:Color
var _fury := false
var _quiet := false
var _anchor: Vector2i
var _front: ShaderMaterial
var _splinters: MultiMesh
var _facet: CylinderMesh
var _shock_mesh: TorusMesh
var _eruption: CylinderMesh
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
	mat.set_shader_parameter("fury",_fury)
	mat.set_shader_parameter("quiet",_quiet)
	return mat

func _spawn(mesh:Mesh,mat:ShaderMaterial) -> MeshInstance3D:
	var obj:=MeshInstance3D.new()
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	obj.mesh=mesh
	obj.material_override=mat
	obj.extra_cull_margin=.5
	add_child(obj)
	return obj

func _shell(bottom:float,top:float,mat:ShaderMaterial) -> CylinderMesh:
	var shell:=CylinderMesh.new()
	shell.top_radius=top
	shell.bottom_radius=bottom
	shell.height=1.
	shell.rings=21 if mat==_thrust else 4
	shell.radial_segments=28
	shell.cap_top=false
	shell.cap_bottom=false
	return shell

func _process(delta:float) -> void:
	if not _fire:return
	clock+=delta
	var start:=_caster.mouth_position()
	var t:=smoothstep(.36,.595,clock)
	_orb.global_position=start
	_halo.global_position=start.lerp(_aim,t)
	_orb.scale=Vector3.ONE*(.08+.395*smoothstep(0.,.31,clock)+(.014 if _quiet else .051)*sin(clock*17.))
	_jet.visible=t>.001
	_core.visible=_jet.visible
	if _jet.visible:
		var axis:=start.direction_to(_aim)
		var span:=maxf(.001,start.distance_to(_aim)*t)
		var base:=Basis(Quaternion(Vector3.UP,axis)).scaled_local(Vector3(1.,span,1.))
		_jet.global_transform=Transform3D(base,start+axis*span*.5)
		_core.global_transform=_jet.global_transform
	var strength:=1.-smoothstep(.73,1.08,clock)
	_halo.light_energy=(.52 if _quiet else 2.36)*strength
	_front.set_shader_parameter("clock_time", clock)
	for mat:ShaderMaterial in [_surge,_thrust,_flare]:
		mat.set_shader_parameter("clock_time",clock)
	_thrust.set_shader_parameter("opacity",strength*.64)
	_flare.set_shader_parameter("opacity",strength*.77)

# Give each announced tile its own height and time of arrival. Use a
# shared mesh per pass, including one batch of shards for the whole wave.
func _prepare_front(count:int) -> void:
	_front=_material(3)
	_eruption=_shell(.45,.67,_surge)
	_shock_mesh=TorusMesh.new()
	_shock_mesh.inner_radius=.415
	_shock_mesh.outer_radius=.478
	_shock_mesh.rings=22
	_shock_mesh.ring_segments=5
	_facet=CylinderMesh.new()
	_facet.top_radius=.015
	_facet.bottom_radius=.12
	_facet.height=1.
	_facet.radial_segments=4
	_facet.material=_front
	_splinters=MultiMesh.new()
	_splinters.transform_format=MultiMesh.TRANSFORM_3D
	_splinters.use_custom_data=true
	_splinters.mesh=_facet
	_splinters.instance_count=count*(3 if _quiet else 6)
	_splinters.visible_instance_count=0
	var batch:=MultiMeshInstance3D.new()
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.multimesh=_splinters
	batch.extra_cull_margin=3.
	add_child(batch)

func _strike(cell:Vector2i) -> void:
	impacted.append(cell)
	var foot:=Grid.grid_to_world(cell)+Vector3.UP*.113
	var burst:=_spawn(_eruption,_surge)
	burst.global_position=foot
	burst.scale=Vector3(.19,.08,.19)
	var pulse:=_spawn(_shock_mesh,_surge)
	pulse.global_position=foot
	pulse.scale=Vector3.ONE*.24
	var origin:=cell==_anchor
	var h:=1.76 if origin else (.95 if _fury else .72)
	var tw:=burst.create_tween()
	tw.tween_property(burst,"scale",Vector3(1.,h,1.),.128).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(burst,"position:y",foot.y+h*.46,.128)
	tw.tween_property(burst,"scale",Vector3(1.15,.01,1.15),.24)
	tw.parallel().tween_property(burst,"position:y",foot.y,.24)
	tw.tween_callback(burst.queue_free)
	var shock:=pulse.create_tween()
	shock.tween_property(pulse,"scale",Vector3(1.48,.52,1.48),.18)
	shock.tween_property(pulse,"scale",Vector3(1.65,.01,1.65),.15)
	shock.tween_callback(pulse.queue_free)
	var n:=3 if _quiet else 6
	var first:=_splinters.visible_instance_count
	var axis:=Vector3.RIGHT if cell.y==_anchor.y else Vector3.BACK
	if cell.x<_anchor.x or cell.y<_anchor.y:axis=-axis
	for k in n:
		var i:=first+k
		var angle:=TAU*k/n+cell.x*.57+cell.y*.31
		var v:=Vector3(cos(angle),0.,sin(angle))
		var length:=.33+.16*sin(angle*3.4)
		var dir:=(Vector3.UP+v*.48+axis*(0. if origin else .43)).normalized()
		var basis:=Basis(Quaternion(Vector3.UP,dir)).scaled_local(Vector3(.52,length,.52))
		_splinters.set_instance_transform(i,Transform3D(basis,foot+v*.19))
		_splinters.set_instance_custom_data(i,Color(clock,1. if origin else .56,cos(angle)*.5+.5,sin(angle)*.5+.5))
	_splinters.visible_instance_count=first+n

func fire(dragon:AstralDragon3D,anchor:Vector2i,cells:Array[Vector2i],fury:bool,hit:Callable) -> void:
	_caster=dragon
	_fury=fury
	_anchor=anchor
	_quiet=GameState.low_flash
	_tone=Color("ff621c") if fury else Color("48beff")
	_aim=Grid.grid_to_world(anchor)+Vector3.UP*.38
	_thrust=_material(0)
	_surge=_material(1)
	_flare=_material(2)
	_prepare_front(cells.size())
	_jet=_spawn(_shell(.108,.65,_thrust),_thrust)
	_core=_spawn(_shell(.058,.185,_flare),_flare)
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
