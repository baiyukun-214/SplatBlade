extends "res://scripts/MineCombatVfx.gd"

const FRACTURE := preload("res://shaders/ice_fault.gdshader")
const Board := preload("res://scripts/FrostlakeBattleBuilder.gd")
var faults:Dictionary[Vector2i,MeshInstance3D]={}

const ICE := Color("71f5ff")
const RIME := Color("c6faff")

func landing(feet: Vector3) -> void:
	_spawn_3d_shockwave_ring(feet, ICE, .09, .82, .24)
	_spawn_debris(feet, Color("58bada"), RIME, 8)
	_spawn_ground_crack(feet, ICE, 1.46, .56)

func defeat(feet: Vector3) -> void:
	_spawn_rising_aura_particles(feet, ICE, RIME, 17, .49)

func shatter(feet: Vector3) -> void:
	_spawn_ground_crack(feet, ICE, 2.46, 1.46)
	_spawn_debris(feet, Color("73e3ff"), RIME, 12)
	_spawn_3d_shockwave_ring(feet, ICE, .1, 1.21, .4)
	_flash(feet, ICE, 2.3, 2.8)

func mark(feet: Vector3) -> void:
	_spawn_3d_rune_circle(feet, ICE, 1.63, .88, 38.0)

func launch(feet: Vector3) -> void:
	# Fan out above Luna before the camera pulls back to show every target.
	for i in range(-2,3):
		var spread := Vector3(i*.95, 7.-absf(i)*.55, -.49)
		fire(feet + Vector3(-.38,1.01,0), feet+spread, Strike.FROST)
	_spawn_3d_shockwave_ring(feet, ICE, .24, 1.42, .42)

func starfall(feet: Vector3) -> void:
	# The last streak owns the moment of impact.
	var sky := feet + Vector3(1.72, 6.1, -.85)
	for side: float in [-1.,1.]:
		var offset := Vector3(.44,.0,.14)*side
		fire(sky+offset*1.71,feet+offset,Strike.FROST)
	await fire(sky,feet,Strike.FROST)
	_sparks(feet+Vector3.UP*.81, Vector3.DOWN, RIME, 9)
	_spawn_3d_light_pillar(feet, ICE, .093, 2.71, .29)

func fracture(cell:Vector2i) -> void:
	if faults.has(cell):return
	var decal:=MeshInstance3D.new()
	var surface:=PlaneMesh.new()
	surface.size=Vector2.ONE*Board.CELL_SIZE
	decal.mesh=surface
	var mat:=ShaderMaterial.new()
	mat.shader=FRACTURE
	mat.render_priority=11
	mat.set_shader_parameter("spin",cell.x*.86+cell.y*1.01)
	decal.material_override=mat
	decal.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(decal)
	decal.position=Board.grid_to_world(cell)+Vector3.UP*.119
	faults[cell]=decal
	var burst:=decal.create_tween()
	burst.tween_method(func(p:float):mat.set_shader_parameter("bloom",p),.01,1.,.31)
	_splinters(decal.position,7,.72)

func rupture(cell:Vector2i) -> void:
	var decal:=faults[cell]
	faults.erase(cell)
	var mat:=decal.material_override as ShaderMaterial
	_splinters(decal.position,13,1.19)
	_spawn_3d_shockwave_ring(decal.position,Color("ffca7d"),.15,1.14,.27)
	var fade:=decal.create_tween()
	fade.tween_method(func(p:float):mat.set_shader_parameter("release",p),0.,1.,.28)
	fade.tween_callback(decal.queue_free)

func _splinters(point:Vector3,count:int,force:float) -> void:
	# Cast glass wedges out of the centre. Height and gravity are shared so
	# even fragments on the low shelf come back down on their original tile.
	var mesh:=PrismMesh.new()
	mesh.size=Vector3(.13,.29,.089)
	var ice:=StandardMaterial3D.new()
	ice.albedo_color=Color("8beeff")
	ice.emission_enabled=true
	ice.emission=Color("277ba2")
	ice.roughness=.22
	mesh.material=ice
	for j in count:
		var angle:=j*2.4
		var axis:=Vector3(cos(angle),0,sin(angle))
		var start:=point+axis*.255
		var chip:=MeshInstance3D.new()
		chip.mesh=mesh
		chip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(chip)
		chip.position=start
		var speed:=force*(2.44+.342*(j%5))
		var duration:=2.*speed/13.
		var spin:=chip.create_tween()
		spin.tween_method(func(t:float):
			chip.position=start+axis*.53*t+Vector3.UP*(speed*t-6.5*t*t)
			chip.rotation=Vector3(angle+t*8.,angle,t*11.)
			chip.scale=Vector3.ONE*force*(1.-smoothstep(duration*.71,duration,t))
		,0.,duration,duration)
		spin.tween_callback(chip.queue_free)
