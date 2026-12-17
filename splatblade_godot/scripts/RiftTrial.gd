extends Node3D
## Lock the attack footprint before the first hero acts. Movement shaders and the
## targeting cursor can change independently without erasing a warning.
const Grid := preload("res://scripts/RedIronMineBuilder.gd")
const SIGIL := preload("res://shaders/rift_intent.gdshader")
var cells: Array[Vector2i] = []
var phase := 1
var knocks := 0
var strike := 0
var anchor := Vector2i.ZERO
var marks: Array[MeshInstance3D] = []
var chimes:Array[Vector2i]=[]
var _plates:Array[MeshInstance3D]=[]
var chime_used:=false

# One lit station each side of the middle line. Never put a gold station over
# a dangerous cell. Both consume the same charge and vanish on interruption.
func _light_stations() -> void:
	var plane:=PlaneMesh.new()
	plane.size=Vector2.ONE*(Grid.CELL_SIZE-.11)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/rift_chime.gdshader")
	mat.render_priority=3
	plane.material=mat
	for choices:Array in [[Vector2i(6,1),Vector2i(5,0),Vector2i(4,2)],[Vector2i(5,4),Vector2i(6,5),Vector2i(4,3)]]:
		for c:Vector2i in choices:
			if c in cells:continue
			var plate:=MeshInstance3D.new()
			plate.mesh=plane
			plate.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			plate.position=Grid.grid_to_world(c)+Vector3.UP*.101
			add_child(plate)
			_plates.append(plate)
			chimes.append(c)
			break

func _extinguish() -> void:
	for plate in _plates:
		plate.hide()
		plate.queue_free()
	chimes.clear()
	_plates.clear()

func resonate(c:Vector2i,boss:Dictionary) -> bool:
	if not responding or chime_used or c not in chimes:return false
	chime_used=true
	_extinguish()
	answer(boss)
	return true
var voice := ""
var broken := false
var responding := false

const LINK_PERCENT := 20
var links := {}
var sealed := false

func absorb(amount: int) -> int:
	return maxi(1,roundi(amount*(1.-links.size()*LINK_PERCENT*.01)))

func _connect_guard(guard: Dictionary, boss: Dictionary) -> void:
	var beam := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.radial_segments=16
	shape.top_radius=.082
	shape.bottom_radius=.082
	shape.cap_top=false
	shape.cap_bottom=false
	var mat := ShaderMaterial.new()
	mat.shader=preload("res://shaders/rift_tether.gdshader")
	shape.material=mat
	var foot: Vector3=guard.node.global_position+Vector3.UP*.93
	var crest: Vector3=boss.node.global_position+Vector3.UP*2.42+Vector3.RIGHT*.52
	shape.height=foot.distance_to(crest)
	beam.mesh=shape
	beam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.transform=Transform3D(Basis(Quaternion(Vector3.UP,foot.direction_to(crest))),(foot+crest)*.5)
	add_child(beam)
	links[guard.id]=beam

func forecast_knocks(target: Dictionary, chain: Array[Dictionary]) -> int:
	if not responding: return 0
	var gain := int(target.get("is_dragon",false) or links.has(target.id))
	for i in range(1,chain.size()):
		var foe: Dictionary = chain[i].unit
		if foe.is_dragon or links.has(foe.id): gain += 1
	return mini(3-knocks,gain)

func sever(id: String, struck := false) -> void:
	if not links.has(id): return
	var beam := links[id] as MeshInstance3D
	links.erase(id)
	if not struck:
		beam.hide()
		beam.queue_free()
		return
	# Resolve damage immediately. Only the cut ends remain for a few frames.
	var mat := beam.mesh.material as ShaderMaterial
	mat.set_shader_parameter("quiet",GameState.low_flash)
	var fade := beam.create_tween()
	fade.tween_method(func(value: float): mat.set_shader_parameter("cut",value),.01,1.,.28)
	fade.tween_callback(beam.queue_free)

func plan(boss: Dictionary, units: Array[Dictionary], round_number: int) -> void:
	clear()
	broken = false
	chime_used=false
	sealed=round_number==1 and GameState.flags.get("rift_aligned",false)
	if not sealed:
		for guard in units:
			if guard.alive and guard.id in ["drake_1","drake_2"]: _connect_guard(guard,boss)
	voice = str(GameState.flags.get("rift_answer",""))
	phase = 2 if boss.hp*2<=boss.max_hp else 1
	knocks = 1 if voice=="lantern" else 0
	strike = 39 if phase==2 else 30
	if round_number==1:
		match GameState.flags.get("rift_skiff",""):
			"veil":strike-=12
			"chime":knocks+=1
	# Prefer the densest occupied lane. Rotate ties so a wounded ally isn't
	# permanently chased. The second phase locks the intersecting column too.
	var best := -1
	for i in units.size():
		var u: Dictionary = units[(round_number-1+i)%units.size()]
		if u.team!="player" or not u.alive: continue
		var count := 0
		for other in units:
			if other.team=="player" and other.alive and _covers(u.cell,other.cell): count+=1
		if count>best:
			anchor=u.cell
			best=count
	for x in Grid.GRID_W:
		for y in Grid.GRID_H:
			var c := Vector2i(x,y)
			if _covers(anchor,c) and c!=boss.cell: cells.append(c)
	var material := ShaderMaterial.new()
	material.shader=SIGIL
	material.set_shader_parameter("fury",phase==2)
	var plane := PlaneMesh.new()
	plane.size=Vector2.ONE*(Grid.CELL_SIZE-.13)
	for c in cells:
		var mark := MeshInstance3D.new()
		mark.mesh=plane
		mark.material_override=material
		mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mark.position=Grid.grid_to_world(c)+Vector3.UP*.085
		marks.append(mark)
		add_child(mark)
	_light_stations()
	responding=true
	boss.dragon_3d.shift_phase(phase==2)
	boss.dragon_3d.set_charging(true)

func _covers(center: Vector2i, cell: Vector2i) -> bool:
	return center.y==cell.y or (phase==2 and center.x==cell.x)

func answer(boss: Dictionary) -> void:
	if not responding or broken: return
	knocks+=1
	if knocks>=3:
		broken=true
		boss.dragon_3d.stagger()
		clear()

func clear() -> void:
	_extinguish()
	for id: String in links.keys(): sever(id)
	for mark in marks:
		mark.hide()
		mark.queue_free()
	marks.clear()
	cells.clear()
	responding=false
