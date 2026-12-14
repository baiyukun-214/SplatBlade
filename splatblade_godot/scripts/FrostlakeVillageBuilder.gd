extends "res://scripts/FrostlakeGeometry.gd"
class_name FrostlakeVillageBuilder

## The shore, lookout and pier share these footprints with the party controller.
const STREET := Rect2(-15.4, -0.35, 29.6, 4.0)
const LOOKOUT := Rect2(1.5, -3.4, 6.9, 3.81)
const PIER := Rect2(9.3, -8.4, 4.4, 9.01)
const TOWER := Vector3(6.35, 0, -24.0)

static func is_walkable(pos: Vector3) -> bool:
	var point := Vector2(pos.x, pos.z)
	return STREET.has_point(point) or LOOKOUT.has_point(point) or PIER.has_point(point)

var causeway := preload("res://scripts/SunkenCauseway.gd").new()
var _occluders: Array[Dictionary] = []

func _ready() -> void:
	_prepare_lake(8041)
	_horizon()
	_shore()
	_observatory(TOWER)
	add_child(causeway)
	causeway.install(_ice)
	_ice.set_shader_parameter("bay",true)
	_docks()
	var detail := preload("res://scripts/LakeRemains.gd").new()
	add_child(detail)
	detail.shore()
	_flush(self)
	_cottage(Vector3(-4.48,0,-3.13), 4.55, 2.85, true)
	_cottage(Vector3(-10.66,0,-3.96), 5.45, 3.52, false)
	_cottage(Vector3(17.7,0,-2.14), 5.3, 3.18, true)
	for tree: Vector3 in [Vector3(-1.06,4.15,-3.33),Vector3(.29,2.56,-2.38),
			Vector3(-7.63,5.6,-2.14),Vector3(-8.34,2.55,-1.21),Vector3(-14.05,4.6,-2.0),
			Vector3(-15.26,6.1,-1.0),Vector3(15.28,3.38,1.25),Vector3(16.74,2.91,2.58),
			Vector3(-16.38,5.43,2.1),Vector3(-17.48,3.02,4.6),Vector3(8.46,1.84,-2.3)]:
		_fir(Vector3(tree.x,0,tree.z),tree.y)
		_group(Vector3(tree.x,0,tree.z),0.85)
	for i in 65:
		var x := _rng.randf_range(-28.0,28.0)
		_fir(Vector3(x,-0.24,_rng.randf_range(9.2,15.1)),_rng.randf_range(3.2,7.0))
	for side: float in [-1.0,1.0]:
		for i in 28:
			_fir(Vector3(side*_rng.randf_range(18.8,25.4),-0.14,_rng.randf_range(-6.1,8.42)),_rng.randf_range(2.4,7.1))
	_group(Vector3(0,0,11),24.0)

func _group(center: Vector3, radius: float) -> void:
	# Each batch is in world space. Cut away only geometry between the camera
	# and the party during free orbit, keeping the silhouettes on either side.
	var root := Node3D.new()
	add_child(root)
	_flush(root)
	_occluders.append({"node":root,"center":center,"radius":radius})

func _process(delta: float) -> void:
	_animate_lake(delta)
	var cam := get_viewport().get_camera_3d()
	if not cam: return
	var forward := -cam.global_basis.z
	var focus_distance := cam.global_position.distance_to(_hero.global_position)
	for batch in _occluders:
		var group: Node3D = batch.node
		var center: Vector3 = batch.center
		var radius: float = batch.radius
		var offset := center - cam.global_position
		if radius > 20.0:
			group.visible = forward.z > -0.18
		else:
			var projected := offset.dot(forward)
			group.visible = projected < -radius or absf(offset.dot(cam.global_basis.x)) > radius + 1.0 or projected > focus_distance - 0.3

@onready var _hero: Node3D = $"../Party/HeroAsh"

func _shore() -> void:
	# A packed path through snow banks, interrupted by a timber landing.
	_block(Vector3(0,-0.5,7.43),Vector3(50,0.98,17.1),_road)
	_block(Vector3(-20.7,-0.54,-3.5),Vector3(9.8,1.04,5.24),_road)
	_block(Vector3(-7.68,-0.54,-3.54),Vector3(16.92,1.05,5.28),_road)
	_block(Vector3(19.52,-0.54,-3.45),Vector3(10.0,1.05,5.1),_road)
	_block(Vector3(5.02,-0.46,-2.47),Vector3(7.68,0.89,2.97),_road)
	for i in 74:
		var x := -17.0 + i * 0.47
		var z := (4.52 + sin(x*1.34)*0.32) if i%2 == 0 else -0.98
		if z < 0.0 and (x > 1.14 and x < 14.25): continue
		var radius := _rng.randf_range(0.92,2.14)
		_snow(Vector3(x,-0.11,z),Vector3(radius,0.36+radius*0.12,radius*0.85))
	# Offset paving, snow between the joints and occasional exposed edges.
	for i in 56:
		var x := -15.32+i*.54
		for j in 4:
			if _rng.randf() < .13: continue
			var z := 1.21+.38*j+.16*sin(x*.78)
			var top := _rng.randf_range(-.024,-.007)
			var pose := Basis(Vector3.UP,_rng.randf_range(-.05,.05)).scaled_local(Vector3(.495,.046,.34))
			_add(_blue,Transform3D(pose,Vector3(x+.265*(j%2),top-.023,z)))
	for i in 72:
		var x := _rng.randf_range(-16.2,15.7)
		var z := 4.53+_rng.randf_range(-.45,1.7)
		var base := Vector3(x,.03,z)
		for j in 5:
			var d := Vector3(_rng.randf_range(-.23,.23),_rng.randf_range(.14,.56),_rng.randf_range(-.16,.16))
			_beam(base,base+d,.018,_timber)
			if j%3==0: _beam(base+d*.78,base+d,.035,_brass)
	for i in 15:
		var x := 1.44+i*0.51
		_rock(Vector3(x,-0.77,-4.05),Vector3(0.53,_rng.randf_range(0.62,0.82),0.54))
		_snow(Vector3(x,0.0,-3.85),Vector3(1.04,0.29,0.71))
	for i in 4:
		_fence(Vector3(1.61+i*1.75,0,-3.78),Vector3(3.36+i*1.75,0,-3.78))
	for i in 16:
		var x := -16.4+2.14*i
		_fence(Vector3(x,0,5.25),Vector3(x+2.14,0,5.25))
	for i in 28:
		var x := _rng.randf_range(-17.,17.)
		var z := _rng.randf_range(7.73,10.63)
		var h := _rng.randf_range(.11,.45)
		_rock(Vector3(x,-.44,z),Vector3(.84,h+.15,.68))
		_snow(Vector3(x,h-.24,z),Vector3(_rng.randf_range(2.8,5.52),.56,2.61))
	for x: float in [-13.8,-7.37,4.93,13.98]:
		_fir(Vector3(x,-.54,7.91),_rng.randf_range(2.35,3.49))
	for x: float in [-12.9,-1.31,14.25]:
		_lamp_post(Vector3(x,0,-0.72),-1.0 if x>0.0 else 1.0)

func _fence(a: Vector3, b: Vector3) -> void:
	for post in [a,b]:
		_block(post+Vector3.UP*0.27,Vector3(0.145,0.88,0.145),_timber)
		_block(post+Vector3.UP*0.57,Vector3(0.18,0.11,0.18),_iron)
		_snow(post+Vector3.UP*0.71,Vector3(.26,.11,.26))
	var last := a + Vector3.UP*0.53
	for i in range(1,7):
		var t := float(i)/6
		var end := a.lerp(b,t) + Vector3.UP*(0.53 - 0.21*sin(t*PI))
		_beam(last,end,0.044,_dark)
		last = end

func _lamp_post(p: Vector3, side: float) -> void:
	_block(p+Vector3.UP*1.26,Vector3(0.15,2.52,0.15),_timber)
	_block(p+Vector3(0.22*side,2.34,0),Vector3(0.98,0.135,0.15),_oak)
	_beam(p+Vector3.UP*1.89,p+Vector3(0.44*side,2.33,0),0.084,_dark)
	_snow(p+Vector3(0.22*side,2.44,0),Vector3(1.12,0.14,0.24))
	for h: float in [0.24,0.35,1.83,2.37]:
		_block(p+Vector3.UP*h,Vector3(0.18,0.062,0.18),_iron)
	_lamp(p + Vector3(0.58*side,1.79,0))

func _cottage(p: Vector3, w: float, eave: float, loft: bool) -> void:
	var front := p+Vector3.BACK*1.76
	_block(p+Vector3.UP*eave*.5,Vector3(w,eave,3.52),_wall)
	_block(p+Vector3.UP*.28,Vector3(w+.12,.56,3.65),_rock_mat)
	for level: float in [.54,eave-.23,eave]:
		_block(p+Vector3.UP*level,Vector3(w+.24,.16,3.72),_timber)
	for side: float in [-1.0,1.0]:
		for k: float in [-1.0,1.0]:
			_block(p+Vector3(side*(w*.5-.03),eave*.5,1.74*k),Vector3(.21,eave,.23),_dark)
		var post := front+Vector3(side*.67,eave*.5,.06)
		_block(post,Vector3(.14,eave,.16),_timber)
		_beam(post + Vector3.UP*(eave*.5-.8), front + Vector3(side*1.34,eave-.24,.06),.127,_dark)
		_window_frame(front+Vector3(side*w*.32,1.49,.014), 1.0)
		var tilt := -side*.746
		var ridge := p+Vector3.UP*(eave+w*.463)
		var length := w*.71+.5
		var center := ridge+Vector3(cos(tilt)*side,sin(tilt)*side,0)*length*.5
		var basis := Basis(Vector3.BACK,tilt)
		_add(_timber,Transform3D(basis.scaled_local(Vector3(length,.28,4.48)),center))
		_add(_powder,Transform3D(basis.scaled_local(Vector3(length+.08,.24,4.52)),center+Vector3.UP*.22))
		_beam(ridge+Vector3.BACK*2.28, (center*2-ridge)+Vector3.BACK*2.28,.17,_dark)
		for j in 13:
			var edge := (center*2-ridge)+Vector3(0,.14,j*.35-2.1)
			_snow(edge,Vector3(.49,_rng.randf_range(.18,.41),.73))
			if j%3==1: _cylinder(edge-Vector3.UP*.28,.01,.6,_blue,5.,6)
		_add(_powder,Transform3D(basis.scaled_local(Vector3(length+.17,.22,.34)),center+Vector3(0,.23,2.25)))
	# Close the gable with horizontal boards and a projecting attic window.
	for i in 16:
		_block(p+Vector3.UP*(eave+(i+.5)*w*.029),Vector3(w*(16-i)/16.0,w*.0295,3.51),_timber if i%3 else _oak)
	_window_frame(front+Vector3(0,eave+.74,.06),.76)
	_block(front+Vector3(0,1.02,.1),Vector3(1.19,2.08,.26),_dark)
	for i in 6:
		_block(front+Vector3((i-2.5)*.165,.97,.254),Vector3(.158,1.88,.05),_oak)
	for h: float in [.34,1.61]:
		_block(front+Vector3(0,h,.302),Vector3(1.0,.084,.056),_iron)
	_block(front+Vector3(.33,1,.325),Vector3.ONE*.114,_brass)
	_block(front+Vector3(0,2.18,.36),Vector3(1.82,.18,.98),_dark)
	_snow(front+Vector3(0,2.29,.46),Vector3(2.1,.26,1.13))
	for k in 2:
		_block(front+Vector3(0,.14-k*.104,.38+k*.32),Vector3(1.62,.18,.374),_rock_mat)
	_lamp(front+Vector3(.81,1.76,.56))
	var chimney := p+Vector3(-w*.27,eave+w*.342,-.61)
	_block(chimney,Vector3(.56,2.18,.61),_wall)
	_block(chimney+Vector3.UP*1.04,Vector3(.76,.17,.78),_rock_mat)
	_snow(chimney+Vector3.UP*1.14,Vector3(1.05,.24,1.05))
	if loft:
		var balcony := front + Vector3(0,eave+.12,.45)
		_block(balcony,Vector3(2.37,.14,.85),_oak)
		for i in 9:
			_block(balcony+Vector3((i-4)*.27,.36,.38),Vector3(.054,.69,.067),_dark)
		_block(balcony+Vector3(0,.7,.38),Vector3(2.32,.074,.098),_oak)
		_block(balcony+Vector3(0,.76,.38),Vector3(2.34,.064,.122),_powder)
	_group(p, w*.55)

func _window_frame(p: Vector3, size: float) -> void:
	_block(p,Vector3(1.18,1.37,.22)*size,_dark)
	_block(p+Vector3.BACK*.122*size,Vector3(.96,1.11,.058)*size,_window)
	for side: float in [-1.0,1.0]:
		_block(p+Vector3(.172*side,0,.17)*size,Vector3(.048,1.16,.053)*size,_dark)
		_block(p+Vector3(0,.21*side,.17)*size,Vector3(1.01,.05,.051)*size,_dark)
		_block(p+Vector3(.676*side,0,.113)*size,Vector3(.2,1.28,.12)*size,_timber)
	_block(p+Vector3(0,-.68,.123)*size,Vector3(1.55,.13,.32)*size,_oak)
	_snow(p+Vector3(0,-.61,.21)*size,Vector3(1.51,.15,.36)*size)

func _docks() -> void:
	var center := Vector3(11.5,0,-4.35)
	for i in 29:
		var p := center+Vector3(0,-.086,(i-14)*.308)
		_block(p,Vector3(_rng.randf_range(4.78,4.96),.168,.299),_oak if i%4==1 else _timber)
		for side: float in [-1.,1.]:
			_block(p+Vector3(side*2.0,.083,0),Vector3(.047,.017,.047),_iron)
			if i%4==0:
				_block(p+Vector3(side*2.32,-.14,0),Vector3(.23,1.67,.23),_dark)
				_block(p+Vector3(side*2.32,.55,0),Vector3(.28,.09,.28),_brass)
				_snow(p+Vector3(side*2.32,.71,0),Vector3(.41,.17,.41))
			if i%3==0:
				_snow(p+Vector3(side*2.24,.069,0),Vector3(_rng.randf_range(.43,.94),.18,1.32))
	_lamp_post(Vector3(9.16,0,-7.6),1)
	_lamp_post(Vector3(13.85,0,-3.15),-1)
	_boat(Vector3(7.62,-.43,-7.51),1.02)
	_boat(Vector3(15.57,-.43,-9.08),1.35)
	for j in 3:
		var p := Vector3(13.26-j*.32,.03,-1.38-j*.63)
		_cylinder(p+Vector3.UP*.42,.345,.84,_oak,1.07,10)
		for y: float in [.11,.66,.84]:
			_cylinder(p+Vector3.UP*y,.382,.057,_iron)
		_snow(p+Vector3.UP*.89,Vector3(.847,.158,.868))

func _boat(p: Vector3, k: float) -> void:
	# Tapered clinker sides, cross benches and a furled sail.
	for i in 12:
		var a := float(i)/12
		var b := float(i+1)/12
		for side: float in [-1.,1.]:
			for j in 4:
				var ra := (.43+.072*j)*pow(sin(a*PI),.62)
				var rb := (.43+.072*j)*pow(sin(b*PI),.62)
				var l := Vector3(side*ra,j*.121+pow(2*a-1,2)*.33,(a-.5)*4.5)
				var r := Vector3(side*rb,j*.121+pow(2*b-1,2)*.33,(b-.5)*4.5)
				_beam(p+l*k,p+r*k,.15*k,_oak if j==3 else _timber)
		var span := sin((a+.043)*PI)
		_block(p+Vector3(0,.07,(a-.457)*4.5)*k,Vector3(span,.14,.389)*k,_dark)
	for z: float in [-1.,0.,1.]:
		_block(p+Vector3(0,.33,z)*k,Vector3(1.06,.081,.28)*k,_oak)
	var mast := p + Vector3(0,2.86,-.45)*k
	_beam(p,mast,.078*k,_timber)
	for sign_z: float in [-1.,1.]:
		_beam(mast,p+Vector3(0,.67,2.2*sign_z)*k,.019,_dark)
	_beam(mast+Vector3(-.11,-.12,0)*k,mast+Vector3(-.11,-1.94,0)*k,.172*k,_blue)
	_block(mast+Vector3(.29,-.08,0),Vector3(.61,.18,.053),_brass)

func make_chest(parent: Node3D, opened: bool) -> Node3D:
	_block(Vector3(0,.232,0),Vector3(.94,.432,.614),_oak)
	for x: float in [-.37,.37]:
		_block(Vector3(x,.24,0),Vector3(.085,.45,.653),_iron)
	for y: float in [.086,.427]:
		_block(Vector3(0,y,0),Vector3(1.01,.058,.665),_brass)
	_block(Vector3(0,.456,0),Vector3(.82,.016,.52),_dark)
	_flush(parent)
	var lid := Node3D.new()
	parent.add_child(lid)
	lid.name = "Lid"
	lid.position = Vector3(0,.45,-.32)
	_block(Vector3(0,.079,.32),Vector3(.965,.159,.644),_timber)
	for x: float in [-.38,.38]:
		_block(Vector3(x,.09,.32),Vector3(.086,.18,.667),_iron)
	_block(Vector3(0,-.03,.668),Vector3(.18,.21,.055),_brass)
	_block(Vector3(0,-.03,.7),Vector3(.084,.105,.025),_ice_light)
	_snow(Vector3(-.04,.163,.22),Vector3(.81,.083,.41))
	_flush(lid)
	if opened: lid.rotation.x = -1.96
	return lid
