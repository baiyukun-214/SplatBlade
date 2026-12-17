extends Node3D
## Reserve complete rows/columns when the tell appears. Movement never retargets it.
const Passage := preload("res://scripts/IcePassage.gd")
const Arena:=preload("res://scripts/FrostlakeBattleBuilder.gd")
const Film:=preload("res://shaders/lake_tide.gdshader")
const Owl:=preload("res://scripts/SnowOwl.gd")
const DAMAGE:=20
const REFLECT:=28
const HEAL:=12
const NONE:=Vector2i(-1,-1)
var haven:=NONE
var cells:Array[Vector2i]=[]
var tone:=""
var number:=0
var broken:=false
var _marks:=Node3D.new()
var _crown:=Node3D.new()
var _shards:Array[MeshInstance3D]=[]
var _ticks:=0.
var _ice:=StandardMaterial3D.new()
var _spike:Mesh

func install(node:Node3D) -> void:
	add_child(_marks)
	_ice.albedo_color=Color.WHITE
	_ice.vertex_color_use_as_albedo=true
	_ice.vertex_color_is_srgb=true
	_ice.cull_mode=BaseMaterial3D.CULL_DISABLED
	_ice.emission_enabled=true
	_ice.emission=Color("26bfff")
	_ice.emission_energy_multiplier=.19
	_ice.metallic=.32
	_ice.roughness=.21
	_spike=_crystal()
	node.add_child(_crown)
	_crown.position=Vector3(0,1.37,-.18)
	for i in 9:
		var jewel:=MeshInstance3D.new()
		jewel.mesh=_spike
		_crown.add_child(jewel)
		_shards.append(jewel)
	_crown.hide()

func _crystal() -> Mesh:
	var facets:=SurfaceTool.new()
	facets.begin(Mesh.PRIMITIVE_TRIANGLES)
	facets.set_material(_ice)
	facets.set_smooth_group(-1)
	for side in 6:
		var a:=TAU*side/6.
		var b:=TAU*(side+1)/6.
		var p:=Vector3(.106*cos(a),-.089,.093*sin(a))
		var q:=Vector3(.106*cos(b),-.089,.093*sin(b))
		var tip:=Vector3(.012,.385,-.016)
		var base:=Vector3(-.011,-.314,.008)
		facets.set_color([Color("98eafa"),Color("429dcc"),Color("e1ffff")][side%3])
		for v:Vector3 in [p,q,tip]:facets.add_vertex(v)
		facets.set_color([Color("144787"),Color("347eaf"),Color("68d5d6")][side%3])
		for v:Vector3 in [q,p,base]:facets.add_vertex(v)
		facets.set_color(Color("e7ffff"))
		for v:Vector3 in [p,p.lerp(q,.09)+p.normalized()*.003,tip]:facets.add_vertex(v)
	facets.generate_normals()
	return facets.commit()

func _process(delta:float) -> void:
	if not is_instance_valid(_crown) or not _crown.visible:return
	_ticks+=delta
	var cam:=get_viewport().get_camera_3d()
	if cam:
		_crown.global_basis=Basis(Vector3.UP,cam.global_rotation.y)
	for i in _shards.size():
		var theta:=PI*.5+(i-4)*.435+.062*sin(_ticks*2.27)
		var v:=Vector3(cos(theta),sin(theta),0)
		var size:=.78 if i%2==0 else .48
		_shards[i].position=v*(1.092+.067*sin(_ticks*3.34+i)) + Vector3.FORWARD*.37
		_shards[i].rotation=Vector3(.12,_ticks*1.76+i*.86,theta-PI*.5)
		_shards[i].scale=Vector3(1.,size,1.)

func plan(units:Array) -> void:
	clear()
	number+=1
	broken=false
	tone=str(GameState.flags.get("lake_tone","")) if number==1 else ""
	var scores:=[]
	scores.resize(Arena.GRID_H if number%2==1 else Arena.GRID_W)
	scores.fill(0)
	for u in units:
		if u.team=="player" and u.alive:
			scores[u.cell.y if number%2==1 else u.cell.x]+=1
	var index:=scores.find(scores.max())
	# The mooring line guides the second surge away from the densest group.
	if number==2 and Passage.choice()=="escort":
		index = Passage.TIDE_COLUMN
	var count:=Arena.GRID_W if number%2==1 else Arena.GRID_H
	for j in count:
		cells.append(Vector2i(j,index) if number%2==1 else Vector2i(index,j))
	if GameState.flags.get("causeway_lit",false) and tone!="harbor":
		# Reserve a fixed position for the whole wave. Prefer a free spot near
		# the landing, or shelter an ally when every tile is occupied.
		var priority:=999.
		for c in cells:
			var cost:=absf(float(c.x)-6.) if number%2 else absf(float(c.y)-3.)
			for u in units:
				if u.alive and u.cell==c: cost+=10. if u.team=="player" else 100.
			if cost<priority:
				haven=c
				priority=cost
	var plane:=PlaneMesh.new()
	plane.size=Vector2.ONE*Arena.CELL_SIZE
	var mat:=ShaderMaterial.new()
	mat.shader=Film
	mat.set_shader_parameter("vertical",number%2==0)
	mat.set_shader_parameter("harbor",tone=="harbor")
	mat.set_shader_parameter("dye",Color("42ffd3") if tone=="harbor" else Color("ff4231"))
	mat.render_priority=9
	plane.material=mat
	for cell in cells:
		var tile:=MeshInstance3D.new()
		tile.mesh=plane
		if cell==haven:
			var light:=mat.duplicate() as ShaderMaterial
			light.set_shader_parameter("shelter",true)
			light.set_shader_parameter("dye",Color("ffca57"))
			tile.material_override=light
		tile.position=Arena.grid_to_world(cell)+Vector3.UP*.105
		tile.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_marks.add_child(tile)
	_crown.show()
	_marks.show()

func clear() -> void:
	haven=NONE
	cells.clear()
	_crown.hide()
	_marks.hide()
	for mark in _marks.get_children():mark.queue_free()

func cancel() -> void:
	broken=true
	clear()

func surge() -> void:
	var start:=Arena.grid_to_world(cells.front())
	var finish:=Arena.grid_to_world(cells.back())
	if tone!="":
		var bird:=Owl.new()
		add_child(bird)
		bird.scale=Vector3.ONE*1.29
		bird.rotation.y=PI*.46 if number%2==1 else 0.
		bird.position=start+Vector3(-1.,1.6,0)
		bird.flutter(1.1)
		var flight:=bird.create_tween()
		flight.tween_method(func(t:float):
			bird.position=(start-Vector3.RIGHT*1.9).lerp(finish+Vector3.RIGHT*1.86,t)+Vector3.UP*(1.86-.94*sin(t*PI))
		,0.,1.,1.16)
		flight.tween_property(bird,"scale",Vector3.ONE*.001,.22)
		flight.tween_callback(bird.queue_free)
	for i in cells.size():
		if cells[i]==haven: continue
		var p:=Arena.grid_to_world(cells[i])
		for j in 3:
			var spike:=MeshInstance3D.new()
			spike.mesh=_spike
			spike.position=p+Vector3((j-1)*.359,-.11,(1-j)*.21)
			spike.rotation=Vector3(.13*j,1.75*j,(1-j)*.52)
			spike.scale=Vector3.ONE*.001
			add_child(spike)
			var burst:=spike.create_tween()
			burst.tween_interval(i*.078+.036*j)
			burst.tween_property(spike,"position:y",p.y+.59,.13)
			burst.parallel().tween_property(spike,"scale",Vector3(1.25,1.63 if j==1 else 1.,2.),.13)
			burst.tween_property(spike,"scale",Vector3(.03,.03,.03),.29)
			burst.parallel().tween_property(spike,"position:y",p.y+1.34,.29)
			burst.tween_callback(spike.queue_free)
