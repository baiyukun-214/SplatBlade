extends Node3D
## Follow the actual animated muzzle. The head of each ribbon arrives on the
## same tick as the hit callback. Neither the shader nor the trail deals damage.
const FX := preload("res://shaders/rift_pact.gdshader")
var _dragon: AstralDragon3D
var _age := 0.
var _ends: Array[Vector3]
var _streams: Array[ShaderMaterial]=[]
var _layers: Array[ShaderMaterial]=[]
var _flare := false

func _layer(mesh: Mesh, at: Vector3, kind: int, delay: float) -> ShaderMaterial:
	var part:=MeshInstance3D.new()
	part.mesh=mesh
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink:=ShaderMaterial.new()
	ink.shader=FX
	ink.set_shader_parameter("kind",kind)
	ink.set_shader_parameter("delay",delay)
	ink.set_shader_parameter("flare",_flare)
	ink.set_shader_parameter("quiet",GameState.low_flash)
	part.material_override=ink
	add_child(part)
	part.global_position=at
	_layers.append(ink)
	return ink

func play(dragon: AstralDragon3D, foes: Array[Vector3], allies: Array[Vector3], flare: bool) -> void:
	_dragon=dragon
	_flare=flare
	_ends=foes
	name="FlarePact" if flare else "LanternPact"
	var path:=PlaneMesh.new()
	path.size=Vector2.ONE
	path.subdivide_width=39
	var seal:=PlaneMesh.new()
	seal.size=Vector2.ONE*(3.25 if flare else 2.84)
	var crest:=CylinderMesh.new()
	crest.radial_segments=32
	crest.rings=6
	crest.cap_top=false
	crest.cap_bottom=false
	crest.top_radius=1.46 if flare else .94
	crest.bottom_radius=.34 if flare else .87
	crest.height=2.3 if flare else 2.
	for i in foes.size():
		var ink:=_layer(path,foes[i],0,.46+i*.10)
		var piece:=get_child(-1) as MeshInstance3D
		piece.extra_cull_margin=22.
		_streams.append(ink)
	var targets:=foes if flare else allies
	for i in targets.size():
		var delay:=.46+i*.1 if flare else .46
		_layer(seal,targets[i]+Vector3.UP*.093,1,delay)
		_layer(crest,targets[i]+Vector3.UP*(crest.height*.5+.07),2,delay)
	_update()

func impact(index: int) -> void:
	_streams[index].set_shader_parameter("arrival",_age)

func _process(delta: float) -> void:
	_age+=delta
	if _age>1.65+.10*_ends.size():
		queue_free()
		return
	_update()

func _update() -> void:
	for ink in _layers: ink.set_shader_parameter("age",_age)
	if not is_instance_valid(_dragon) or _age>1.2:return
	var mouth:=_dragon.mouth_position()
	for i in _streams.size():
		if _age<.19+i*.10:continue
		_streams[i].set_shader_parameter("origin",mouth-_ends[i])
