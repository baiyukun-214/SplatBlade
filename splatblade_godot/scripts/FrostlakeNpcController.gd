extends Node3D
class_name FrostlakeNpcController

## Conversations, supplies and the crossing to the ice field.
@onready var _village: FrostlakeVillageBuilder = $"../FrostlakeEnvironment"
var _destination: Node3D
var _marker: Node3D
var _luna_data: Dictionary
var _luna: Node3D
const Passage := preload("res://scripts/IcePassage.gd")
const ListeningPost:=preload("res://scripts/IceListeningPost.gd")
var _post:=ListeningPost.new()
const Road := preload("res://scripts/SunkenCauseway.gd")
var _can_light:=false
var _can_tune:=false
var _cooldown := 0.0

@export var hero_path: NodePath
@export var camera_rig_path: NodePath
@export var story_manager_path: NodePath
@export var font_resource: Font

var _hero: Hd2dHeroController
var _camera_rig: Hd2dCameraRig
var _story_mgr: StoryDialogueManager
var _sfx: SfxManager
var _volume_shader: Shader
var _shadow_shader: Shader

var _npcs: Array[Dictionary] = []
var _chests: Array[Dictionary] = []
var _nearest_npc: Dictionary = {}
var _nearest_chest: Dictionary = {}
var _near_departure: bool = false
var _departure_pos: Vector3 = Vector3(11.5, 0.0, -7.8)
var _near_underbridge: bool = false
const UNDERBRIDGE_ENTRY := Vector3(12.2, 0.0, -1.5)
var _talking: bool = false
var _time: float = 0.0

var _ui_layer: CanvasLayer
const Field := preload("res://scripts/FieldHud.gd")
var _field := Field.new()
var _prompt := _field.prompt

func _ready() -> void:
	_hero = get_node_or_null(hero_path) as Hd2dHeroController
	_camera_rig = get_node_or_null(camera_rig_path) as Hd2dCameraRig
	_story_mgr = get_node_or_null(story_manager_path) as StoryDialogueManager
	_sfx = SfxManager.new()
	add_child(_sfx)

	if font_resource == null and ResourceLoader.exists("res://assets/fonts/classical_serif.tres"):
		font_resource = load("res://assets/fonts/classical_serif.tres") as Font
	_volume_shader = load("res://shaders/hd2d_sprite_volume.gdshader") as Shader
	_shadow_shader = load("res://shaders/hd2d_contact_shadow.gdshader") as Shader

	if _camera_rig != null:
		_camera_rig.set_mode(Hd2dCameraRig.Mode.EXPLORE)

	GameState.current_scene = "res://scenes/world/act2_frostlake_village.tscn"
	if GameState.quests.has("mq_frostlake") and str(GameState.quests["mq_frostlake"]["status"]) == "available":
		GameState.quests["mq_frostlake"]["status"] = "active"
	# GameState writes the arrival checkpoint after restoring the party position.

	if _story_mgr:
		_story_mgr.dialogue_fx_requested.connect(_on_story_shot)
	_spawn_npcs()
	_spawn_chests()
	add_child(_post)
	if not GameState.flags.get("luna_met",false): _post.perch(_luna)
	_spawn_pier_departure_marker()
	_spawn_underbridge_entry_beacon()
	var cp: AstralCheckpointNode = AstralCheckpointNode.new()
	cp.setup(_hero, "霜冻之湖·星辉石碑", Vector3(-6.63, 0.0, 0.05))
	add_child(cp)
	_build_hud()
	call_deferred("_play_arrival_if_needed")

func _spawn_npcs() -> void:
	_add_npc("luna", "苍风游侠 露娜", Vector3(4.5, 0.0, -1.8), "res://assets/sprites/hero_luna.png", Color(0.55, 0.92, 1.0), "res://data/story/act2_luna.json", true)
	_add_npc("torin", "老渡夫 托林", Vector3(10.14, 0.0, -3.74), "res://assets/sprites/npc_gareth.png", Color(0.75, 0.85, 1.0), "res://data/story/act2_torin.json", false)
	_add_npc("baldo_camp", "熔火盾卫 巴尔多", Vector3(-4.45, 0.0, -0.24), "res://assets/sprites/hero_baldo.png", Color(1.0, 0.72, 0.36), "res://data/story/act2_baldo.json", false)

func _add_npc(id: String, uname: String, pos: Vector3, sprite_path: String, rim_tint: Color, story_file: String, is_main: bool) -> void:
	var root: Node3D = Node3D.new()
	root.name = "Npc_" + id
	root.position = pos
	add_child(root)

	var sh: MeshInstance3D = MeshInstance3D.new()
	var sh_m: PlaneMesh = PlaneMesh.new()
	sh_m.size = Vector2(1.0, 0.70)
	var sh_mat: ShaderMaterial = ShaderMaterial.new()
	sh_mat.shader = _shadow_shader
	sh_m.material = sh_mat
	sh.mesh = sh_m
	sh.position = Vector3(0.0, 0.025, 0.0)
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sh)

	var sp: Sprite3D = Sprite3D.new()
	sp.position = Vector3(0.0, 0.72, 0.0)
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.shaded = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if ResourceLoader.exists(sprite_path):
		var tex: Texture2D = load(sprite_path) as Texture2D
		sp.texture = tex
		sp.pixel_size = 1.48 / float(maxi(tex.get_height(), 64))
		if _volume_shader != null:
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = _volume_shader
			mat.set_shader_parameter("sprite_tex", tex)
			mat.set_shader_parameter("frame_count", 1.0)
			mat.set_shader_parameter("rim_color", Vector3(rim_tint.r, rim_tint.g, rim_tint.b))
			mat.set_shader_parameter("rim_strength", 0.36)
			sp.material_override = mat
	root.add_child(sp)

	_npcs.append({
		"id": id,
		"name": uname,
		"node": root,
		"sprite": sp,
		"story_file": story_file,
		"phase": randf() * 6.0,
	})

	if is_main:
		_luna = root
		_luna_data = _npcs.back()

func _spawn_chests() -> void:
	_add_chest("chest_frost_pier", "冰湖渡口补给箱", Vector3(12.95, 0.0, -5.45), 180, 70)
	_add_chest("chest_frost_pine", "雪松林遗迹箱", Vector3(-13.8, 0.0, 0.49), 220, 90)

func _add_chest(cid: String, cname: String, pos: Vector3, reward_g: int, reward_e: int) -> void:
	var root: Node3D = Node3D.new()
	root.name = "Chest_" + cid
	root.position = pos
	add_child(root)

	var opened: bool = bool(GameState.flags.get(cid, false))
	var lid := _village.make_chest(root, opened)
	_chests.append({"id": cid, "name": cname, "node": root, "lid": lid, "gold": reward_g, "exp": reward_e, "opened": opened})

func _spawn_pier_departure_marker() -> void:
	_destination = Node3D.new()
	_destination.name = "FrostlakeDepartureMarker"
	_destination.position = _departure_pos
	add_child(_destination)
	_marker = Node3D.new()
	_marker.name = "NorthStar"
	add_child(_marker)
	for i in 2:
		var mark := MeshInstance3D.new()
		var shape := PrismMesh.new()
		shape.size = Vector3(.39,.28,.09) if i == 0 else Vector3(.22,.16,.1)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color("182440") if i == 0 else Color("ffe59c")
		shape.material = mat
		mark.mesh = shape
		mark.rotation.z = PI
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_marker.add_child(mark)

func _spawn_underbridge_entry_beacon() -> void:
	var root := Node3D.new()
	root.name = "UnderbridgeEntryPost"
	root.position = UNDERBRIDGE_ENTRY
	add_child(root)
	var post := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.11
	cyl.height = 1.45
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color("3a4d63")
	cyl.material = pmat
	post.mesh = cyl
	post.position = Vector3(0.0, 0.72, 0.0)
	root.add_child(post)
	var lantern := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.16
	sph.height = 0.32
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color("8af0ff")
	lmat.emission_enabled = true
	lmat.emission = Color("6ae6ff")
	lmat.emission_energy_multiplier = 0.95
	sph.material = lmat
	lantern.mesh = sph
	lantern.position = Vector3(0.0, 1.56, 0.0)
	root.add_child(lantern)
	var lbl := Label3D.new()
	lbl.text = "沉桥下层 · 冰洞阶梯"
	lbl.position = Vector3(0.0, 2.02, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 24
	lbl.outline_size = 7
	lbl.pixel_size = 0.0082
	lbl.modulate = Color("9ef2ff")
	lbl.no_depth_test = true
	if font_resource != null:
		lbl.font = font_resource
	root.add_child(lbl)

func _build_hud() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 12
	add_child(_ui_layer)
	_ui_layer.add_child(_field)
	_prompt.pressed.connect(_interact)

func _on_story_shot(shot: String, _speaker: String) -> void:
	if not _camera_rig: return
	match shot:
		"moor":
			_camera_rig.focus_dialogue(Vector3(8.54,.11,-7.18),14.,25.,10.75,35.)
		"road":
			_camera_rig.focus_dialogue(Vector3(5.73,2.68,-15.2),-13.,13.5,21.9,41.)
		"watch":
			_camera_rig.focus_dialogue(FrostlakeVillageBuilder.TOWER+Vector3.UP*3.73,-13.,12.,23.9,36.)
		"village":
			_camera_rig.focus_dialogue(Vector3(.42,1.87,1.03),-7.,13.,18.1,36.)
		"ranger":
			_camera_rig.focus_dialogue(_luna.global_position+Vector3.UP*.79,12.,12.5,7.92,33.)
		"post":
			_post.fly_home()
			_camera_rig.focus_dialogue(ListeningPost.SITE+Vector3.UP*1.87,-14.,12.,7.96,34.)
			_post.listen()
		"pier":
			_camera_rig.focus_dialogue(Vector3(11.4,1.04,-4.98),-11.,17.,13.9,36.)

func _play_arrival_if_needed() -> void:
	if not _hero: return
	if not GameState.flags.get("luna_met",false) and not GameState.flags.get("frost_arrived",false) and _story_mgr:
		await _play_story("res://data/story/act2_arrival.json")
		GameState.flags["frost_arrived"] = true
		GameState.auto_save("抵达霜冻之湖", true)
	_hero.input_enabled = true
	if Passage.choice()=="escort" and not GameState.flags.get("act2_frostlake_cleared",false):
		_field.objective("缆绳系好了",Passage.FISHER)
	elif Passage.read_chart() and not GameState.flags.get("act2_frostlake_cleared",false):
		_field.objective("旧钟拓片",Passage.CHART)

func _play_story(path: String) -> void:
	_talking = true
	_prompt.hide()
	_field.notice.hide()
	_marker.hide()
	_hero.input_enabled = false
	_story_mgr.start_story(path)
	await _story_mgr.sequence_finished
	if _camera_rig: _camera_rig.clear_action_focus()
	_hero.input_enabled = true
	_talking = false
	_cooldown = .24

func _process(delta: float) -> void:
	_time += delta
	_cooldown = maxf(0,_cooldown-delta)
	for npc: Dictionary in _npcs:
		npc.sprite.position.y = 0.72 + sin(_time * 2.6 + float(npc.phase)) * 0.014
	if _talking or not _hero or not _hero.input_enabled or GameState.exploration_blocked():
		_prompt.hide()
		_marker.hide()
		return

	var met := bool(GameState.flags.get("luna_met",false))
	_marker.visible = not GameState.flags.get("act2_frostlake_cleared",false)
	_marker.position = (_destination.position if met else _luna.position) + Vector3.UP*((1.13 if met else 1.96)+.063*sin(_time*3.4))
	var camera := get_viewport().get_camera_3d()
	if camera: _marker.global_basis = camera.global_basis
	# Choose the closest available action. A chest must never take over the whole pier.
	_nearest_chest = {}
	_nearest_npc = {}
	_near_departure = false
	var best := 2.2
	var action := ""
	for npc in _npcs:
		var d := _hero.global_position.distance_to(npc.node.global_position)
		if d < best:
			best = d
			_nearest_npc = npc
			action = "交谈   ·   " + str(npc.name)
	for ch in _chests:
		if ch.opened: continue
		var d := _hero.global_position.distance_to(ch.node.global_position)
		if d < minf(best,1.8):
			best = d
			_nearest_npc = {}
			_nearest_chest = ch
			action = "开启   ·   " + str(ch.name)
	if _hero.global_position.distance_to(_departure_pos) < minf(best,1.65):
		_nearest_chest = {}
		_nearest_npc = {}
		best = _hero.global_position.distance_to(_departure_pos)
		_near_departure = true
		action = "出发   ·   踏上冰湖" if met else "会合   ·   呼唤露娜"
		if GameState.flags.get("act2_frostlake_cleared",false):action="再战   ·   寒渊守望者"
	_can_tune=false
	var post_distance:=Vector2(_hero.global_position.x-ListeningPost.SITE.x,_hero.global_position.z-ListeningPost.SITE.z).length()
	if met and post_distance<minf(best,2.14):
		best=post_distance
		_near_departure=false
		_can_tune=true
		_nearest_npc={}
		_nearest_chest={}
		action="调音   ·   听冰台"
		if GameState.flags.has("lake_tone"):
			action="听冰台   ·   "+("归巢" if GameState.flags.lake_tone=="harbor" else "回潮")+"   ·   改调"
		if _awaiting_letter():action="听冰台   ·   取下白羽捎回的纸条"
	_can_light=false
	var d_road:=_hero.global_position.distance_to(Road.SITE)
	if met and d_road < minf(best,1.92):
		_can_tune=false
		best=d_road
		_near_departure=false
		_can_light=true
		_nearest_npc={}
		_nearest_chest={}
		action="沉桥引灯   ·   校准航灯" if not GameState.flags.get("causeway_lit",false) else "沉桥引灯   ·   查看航道"
	_near_underbridge = false
	var d_sub := _hero.global_position.distance_to(UNDERBRIDGE_ENTRY)
	if d_sub < minf(best, 1.85):
		_can_tune = false
		_can_light = false
		_near_departure = false
		_nearest_npc = {}
		_nearest_chest = {}
		_near_underbridge = true
		var sub_st := GameState.ensure_depths_state()
		action = "下探   ·   沉桥下层（霜晶冰洞）" if not bool(sub_st.get("frost_shortcut_open", false)) else "下探   ·   沉桥下层（可走候船捷径）"
	_field.offer(action)

func _unhandled_input(event: InputEvent) -> void:
	if GameState.exploration_blocked():
		return
	if _talking:
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if not OS.is_debug_build() and ke.physical_keycode in [KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7]:
				return
			if ke.physical_keycode == KEY_F1:
				get_tree().change_scene_to_file("res://scenes/world/m0_border_bridge.tscn")
				return
			elif ke.physical_keycode == KEY_F2:
				get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_town.tscn")
				return
			elif ke.physical_keycode == KEY_F3:
				get_tree().change_scene_to_file("res://scenes/world/act1_red_iron_mine.tscn")
				return
			elif ke.physical_keycode == KEY_F4:
				get_tree().change_scene_to_file("res://scenes/world/act1_furnace_boss.tscn")
				return
			elif ke.physical_keycode == KEY_F6:
				get_tree().change_scene_to_file("res://scenes/world/act2_frostlake_battle.tscn")
				return
			elif ke.physical_keycode == KEY_F7:
				get_tree().change_scene_to_file("res://scenes/world/act_wilderness_frontier.tscn")
				return
			if ke.physical_keycode == KEY_F or ke.physical_keycode == KEY_SPACE:
				_interact()

func _interact() -> void:
	if _cooldown > 0 or _talking or not _hero.input_enabled or not _prompt.visible or GameState.exploration_blocked(): return
	_cooldown = .27
	_sfx.play_ui_confirm()
	if _near_underbridge:
		_enter_frost_underbridge()
		return
	if _can_light:
		_light_road()
		return
	if _can_tune:
		_listen()
		return
	if not _nearest_chest.is_empty():
		var ch := _nearest_chest
		if ch.opened: return
		ch.opened = true
		GameState.flags[str(ch.id)] = true
		var tween := create_tween()
		tween.tween_property(ch.lid,"rotation:x",-1.96,.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var levels := GameState.grant_battle_rewards(ch.exp,ch.gold)
		_field.reward(ch.name,ch.gold,ch.exp,levels)
		return
	if _near_departure:
		if not GameState.flags.get("luna_met",false):
			_talk_to_npc(_luna_data)
		else:
			_open_frostlake_boss_prep()
	elif not _nearest_npc.is_empty():
		_talk_to_npc(_nearest_npc)

func _enter_frost_underbridge() -> void:
	var st := GameState.ensure_depths_state()
	var has_short := bool(st.get("frost_shortcut_open", false))
	GameState.begin_frost_underbridge_run("sanctuary" if has_short else "stairs", true)
	GameState.auto_save("进入沉桥下层", true)
	SceneTransition.change_scene("res://scenes/world/act2_frostlake_underbridge.tscn", "霜冻之湖 · 沉桥下层")

func _open_frostlake_boss_prep() -> void:
	var prep := _ui_layer.get_node_or_null("BossPrepOverlay") as BossPrepOverlay
	if prep == null:
		prep = preload("res://scripts/BossPrepOverlay.gd").new()
		_ui_layer.add_child(prep)
		prep.battle_confirmed.connect(func() -> void:
			SceneTransition.change_scene("res://scenes/world/act2_frostlake_battle.tscn", "横渡霜冻之湖")
		)
		prep.closed.connect(func() -> void:
			if _hero: _hero.input_enabled = true
		)
	if _hero:
		_hero.input_enabled = false
	var light_ok := bool(GameState.flags.get("causeway_lit", false))
	var tone := str(GameState.flags.get("lake_tone", ""))
	var tone_txt := "归巢调（护航回血）" if tone == "harbor" else ("回潮调（反震守望者）" if tone == "echo" else "未调音（可先去听冰台）")
	var sup := "沉桥航灯：%s   ·   听冰台：%s" % ["已点亮（生成金格避潮）" if light_ok else "未点亮", tone_txt]
	if not Passage.support().is_empty():sup+="\n"+Passage.support()
	prep.open({
		"ranger": true,
		"title": "寒渊守望者 · 冰原渡口",
		"subtitle": "霜冻之湖东栈桥候船亭",
		"tag": "湖面首领",
		"portrait": "res://assets/sprites/boss_frost_warden.png",
		"hint": "冰潮会锁定整排冰面。用露娜「贯霜长箭」或莱拉「苍雷术」击碎蓝冰可打断冰潮，普攻金色裂痕触发追击。",
		"support": sup,
		"enter_label": "踏上冰湖",
		"save_reason": "霜冻之湖战前",
		"accent": Color("74d8ff"),
	})

func _talk_to_npc(npc: Dictionary) -> void:
	if not _story_mgr: return
	var ranger: bool = npc.id == "luna"
	if ranger and GameState.flags.get("luna_met",false):
		if GameState.flags.has("ash_harbor_followup"):
			_field.say("露娜   ·   灰烬海岸的锁匠还在等我们。整备好了就随时出发。")
		else:
			_field.say("露娜   ·   白羽在东侧栈桥等我们。" if not GameState.flags.get("act2_frostlake_cleared",false) else "露娜   ·   听，冰底终于静下来了。")
		return
	if npc.id=="torin" and not GameState.flags.get("act2_frostlake_cleared",false):
		if Passage.choice()=="escort":
			_field.objective("托林 · 老人把红缆拴好了","第二道潮走右起第二列。别站在绳上！")
			return
		if Passage.read_chart():
			_field.objective("托林 · 这道钟纹我见过","盯住脚下有裂痕的冰灵，普攻能震碎薄冰。")
			return
		if Passage.choice()=="treasure":
			_field.objective("托林 · 船棺里的航图", "沿北洞东壁找铜标，循冰脊去旧钟台拓纹。")
			return
	if npc.id == "torin" and GameState.flags.has("rift_beacon"):
		var f_beacon := str(GameState.flags.get("rift_beacon", ""))
		_field.say("老渡夫 托林   ·   " + ("听说裂谷西边升起了引航火？灰烬港那头老锁匠的手艺，准没错。" if f_beacon == "flare" else "迷航的船借着你们的灯靠岸啦？灰烬港的码头这下安稳多了。"))
		return
	_hero.face_point(npc.node.global_position)
	if _camera_rig:
		_camera_rig.focus_dialogue(npc.node.global_position + Vector3.UP*.87, -12., 14.5, 9.4, 33.)
	await _play_story(npc.story_file)
	if ranger:
		_post.fly_home(true)
		GameState.flags["luna_met"] = true
		GameState.auto_save("与露娜会合", true)
		_field.objective("与露娜会合",GameState.get_active_objective())

func _awaiting_letter() -> bool:
	return GameState.flags.get("act2_frostlake_cleared",false) and not GameState.flags.get("lake_note_claimed",false)

func _listen() -> void:
	if _awaiting_letter():
		if _talking: return
		await _play_story("res://data/story/act2_white_feather.json")
		if not bool(GameState.flags.get("lake_note_claimed", false)):
			GameState.flags["lake_note_claimed"]=true
			var loot:=GameState.add_materials({"dragon_scale":1,"star_iron":1})
			GameState.auto_save("白羽捎来的纸条",true)
			_field.objective("白羽捎来的纸条",loot)
		return
	_talking=true
	_hero.input_enabled=false
	_prompt.hide()
	_marker.hide()
	_field.notice.hide()
	_camera_rig.focus_dialogue(ListeningPost.SITE+Vector3.UP*1.92,-14.,13.5,7.69,32.)
	_post.listen()
	var panel:=preload("res://scripts/IceTuning.gd").new()
	_ui_layer.add_child(panel)
	var tone:String=await panel.chosen
	if not tone.is_empty():
		_post.tune(tone)
		_sfx.play_lake_note(0 if tone=="harbor" else 2)
		GameState.flags["lake_tone"]=tone
		GameState.auto_save("听冰台调音",true)
		_field.objective("归巢   ·   首波护航" if tone=="harbor" else "回潮   ·   首波反击",GameState.get_active_objective())
	_camera_rig.clear_action_focus()
	_talking=false
	_hero.input_enabled=true
	_cooldown=.31

func _light_road() -> void:
	_talking=true
	_hero.input_enabled=false
	_prompt.hide()
	_marker.hide()
	_field.notice.hide()
	var engine:=_village.causeway
	var known:=bool(GameState.flags.get("causeway_lit",false))
	if not known:
		_camera_rig.focus_dialogue(Road.SITE+Vector3.UP*.81,-4.,14.,5.41,33.)
		var party:=_hero.get_parent() as Node3D
		var was_visible:=party.visible
		party.hide()
		var panel:=preload("res://scripts/CausewayPanel.gd").new()
		_ui_layer.add_child(panel)
		panel.rotated.connect(func(indices:Array,index:int):
			engine.set_angles(indices,index<0)
			if index>=0:_sfx.play_lake_note(index)
		)
		var success:bool=await panel.finished
		party.visible=was_visible
		if success:
			GameState.flags["causeway_lit"]=true
			GameState.auto_save("沉桥引灯",true)
		else:
			engine.restore()
	if GameState.flags.get("causeway_lit",false):
		_on_story_shot("road","")
		_field.notice.hide()
		_sfx.play_lake_note(0)
		if not known:
			engine.ignite()
			for j in 2:
				await get_tree().create_timer(.51).timeout
				_sfx.play_lake_note(j+1)
		await get_tree().create_timer(1.42).timeout
		if not known:
			await _play_story("res://data/story/act2_causeway.json")
		_field.objective("沉桥引灯   ·   航道已通","冰潮金格可以避险，归巢调音仍能保护整行队友。")
	_camera_rig.clear_action_focus()
	_talking=false
	_hero.input_enabled=true
	_cooldown=.32
