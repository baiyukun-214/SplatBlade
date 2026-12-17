extends Node3D
class_name RiftBellGalleryController

## Explorable Sub-Dungeon Controller: 苍穹裂谷 · 悬钟底层
## - 10s Wind Cycle (0..5.5s tailwind calm window, 5.5..7.5s warning chime, 7.5..10.0s headwind gale)
## - Staying in the North Windbreak Alcove or on the permanent South Windbreak Catwalk grants immunity
## - Reaching the East Winch links the permanent Catwalk & slides open the Bellkeeper Secret Chamber
## - 2x Dragon Scale crystal veins (single-run anti-farm via GameState.harvest_rift_node)
## - One-time Secret Bellkeeper Folio Note -> permanently unlocks entry in PartyJournal.gd (+1 dragon_scale once)
## - One-time Bellkeeper Echo Cache chest + West Sanctuary Checkpoint (rest / save / gear).

@export var hero_path: NodePath
@export var camera_rig_path: NodePath
@export var story_manager_path: NodePath
@export var builder_path: NodePath

const Art := preload("res://scripts/ExpeditionArt.gd")
const Field := preload("res://scripts/FieldHud.gd")
const STORY_FACE := preload("res://assets/fonts/pixel_story.tres")

const WIND_CYCLE_SEC := 10.0
const POS_EXIT_LADDER := Vector3(-12.4, 0.85, 0.4)
const POS_WEST_CP := Vector3(-9.0, 0.85, -1.4)
const POS_EAST_WINCH := Vector3(7.4, 0.45, 0.8)
const POS_SECRET_NOTE := Vector3(9.8, 0.65, -7.8)
const POS_SECRET_CHEST := Vector3(7.8, 0.65, -6.2)

var _hero: Hd2dHeroController
var _camera_rig: Hd2dCameraRig
var _builder: RiftBellGalleryBuilder
var _sfx: SfxManager
var _ui_layer: CanvasLayer
var _field := Field.new()
var _checkpoint_menu: CheckpointMenuOverlay
var _wind_banner: PanelContainer
var _wind_lbl: Label
var _note_overlay: Control

var _veins: Array[Dictionary] = []
var _note_node: Node3D
var _chest_node: Node3D
var _cp_node: AstralCheckpointNode
var _active_action: Dictionary = {}
var _wind_timer: float = 0.0
var _last_wind_mode: String = "calm"
var _crossing := false
var _challenge := false
var _last_pos := Vector3.INF
var _guides: Array[Label3D] = []
var _winch_tag: Label3D
const CROSSING_ID := "rift_tailwind"
const BELL_LEAD := .8
var _busy := false
var _cooldown := 0.0

func _ready() -> void:
	GameState.current_scene = "res://scenes/world/act_rift_bell_gallery.tscn"
	_hero = get_node_or_null(hero_path) as Hd2dHeroController
	_camera_rig = get_node_or_null(camera_rig_path) as Hd2dCameraRig
	_builder = get_node_or_null(builder_path) as RiftBellGalleryBuilder
	_sfx = SfxManager.new()
	add_child(_sfx)

	var st := GameState.ensure_depths_state()
	st["rift_visited"] = true
	_challenge = bool(st.get("rift_secret_note_found",false)) and not GameState.has_harvested_rift_node(CROSSING_ID)

	if _camera_rig != null:
		_camera_rig.set_mode(Hd2dCameraRig.Mode.EXPLORE)

	_spawn_veins()
	_spawn_props()
	_build_ui()
	_place_hero_at_entry()

	if _builder != null:
		_builder.sync_state(true)
		_builder.set_wind_visual("calm")
	if _hero != null:
		_hero.input_enabled = true

	if not MobileTouchOverlay.mobile_active:
		_field.objective("苍穹裂谷 · 悬钟底层", GameState.get_active_objective())

func _place_hero_at_entry() -> void:
	if _hero == null:
		return
	var target := RiftBellGalleryBuilder.safe_landing(Vector3(-11.4, 0.85, 0.4))
	_hero.travel_to_landmark(target)

func _spawn_veins() -> void:
	var defs := [
		{"id": "rift_vein_gallery", "name": "悬廊晶鳞簇", "pos": Vector3(-0.2, 0.30, -2.9), "gains": {"dragon_scale": 1, "star_iron": 1}},
		{"id": "rift_vein_chime", "name": "悬钟晶鳞脉", "pos": Vector3(11.4, 0.45, 0.6), "gains": {"dragon_scale": 1, "frost_core": 1}},
	]
	for d: Dictionary in defs:
		var root := Node3D.new()
		root.name = "Vein_" + str(d.id)
		root.position = d.pos
		add_child(root)
		var harvested := GameState.has_harvested_rift_node(str(d.id))
		var crystal := MeshInstance3D.new()
		var prism := CylinderMesh.new()
		prism.top_radius = 0.04
		prism.bottom_radius = 0.26
		prism.height = 0.96
		prism.radial_segments = 6
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("545e70") if harvested else Color("6ca4bc")
		mat.emission_enabled = true
		mat.emission = Color("8edcff")
		mat.emission_energy_multiplier = 0.08 if harvested else 0.38
		prism.material = mat
		crystal.mesh = prism
		crystal.position = Vector3(0.0, 0.48, 0.0)
		root.add_child(crystal)
		for side: float in [-0.22, 0.24]:
			var sub := MeshInstance3D.new()
			var sm := CylinderMesh.new()
			sm.top_radius = 0.03
			sm.bottom_radius = 0.14
			sm.height = 0.56
			sm.radial_segments = 6
			sm.material = mat
			sub.mesh = sm
			sub.position = Vector3(side, 0.28, side * 0.4)
			sub.rotation.z = -side * 0.85
			root.add_child(sub)
		_builder.fit_shards(root)
		var lbl := _make_world_tag("已采集" if harvested else "古龙晶鳞簇", Color("9aa6b8") if harvested else Color("e6f4ff"), 1.28)
		root.add_child(lbl)
		_veins.append({
			"id": str(d.id),
			"name": str(d.name),
			"pos": d.pos,
			"gains": d.gains,
			"root": root,
			"mat": mat,
			"label": lbl,
		})

func _spawn_props() -> void:
	# West Sanctuary Checkpoint (passive_trigger = false)
	_cp_node = AstralCheckpointNode.new()
	_cp_node.passive_trigger = false
	_cp_node.setup(_hero, "悬钟检修廊 · 星辉石碑", POS_WEST_CP)
	add_child(_cp_node)
	if _cp_node._label != null:
		_cp_node._label.text = "存档 · 回复"
		_cp_node._label.font_size = 24
		_cp_node._label.pixel_size = 0.0085

	# Secret Bellkeeper Folio Note on lectern
	var found := bool(GameState.ensure_depths_state().get("rift_secret_note_found", false))
	_note_node = Node3D.new()
	_note_node.name = "BellkeeperNote"
	_note_node.position = Vector3(9.8, 1.72, -8.4)
	add_child(_note_node)
	var page := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.46, 0.04, 0.34)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color("f6e4ba")
	pmat.emission_enabled = true
	pmat.emission = Color("ffd47b")
	pmat.emission_energy_multiplier = 0.22 if found else 0.88
	pm.material = pmat
	page.mesh = pm
	page.rotation.x = 0.22
	_note_node.add_child(page)
	var nlbl := _make_world_tag("已收录" if found else "守钟人残页", Color("d2c6a6") if found else Color("ffe59c"), 0.58)
	nlbl.name = "Tag"
	_note_node.add_child(nlbl)

	# Secret Echo Cache Chest
	var opened := bool(GameState.ensure_depths_state().get("rift_bell_cache_opened", false))
	_chest_node = Node3D.new()
	_chest_node.name = "BellEchoChest"
	_chest_node.position = POS_SECRET_CHEST
	add_child(_chest_node)
	_builder.fit_echo_chest(_chest_node,opened)
	var clbl := _make_world_tag("已开启残响箱" if opened else "秘室残响箱", Color("9aa6b8") if opened else Color("ffe098"), 0.94)
	clbl.name = "Tag"
	_chest_node.add_child(clbl)

	# World guide labels
	var t_exit := _make_world_tag("上层", Color("d4e6f8"), 0.0)
	t_exit.position = POS_EXIT_LADDER + Vector3(-0.6, 2.35, -0.5)
	add_child(t_exit)
	var t_shelter := _make_world_tag("避风处", Color("9ef0d8"), 0.0)
	t_shelter.position = Vector3(-.54, 2.18, -3.55)
	add_child(t_shelter)
	_winch_tag = _make_world_tag("绞轮已接通" if RiftBellGalleryBuilder.is_catwalk_linked() else "东绞轮", Color("ffe098"), 0.)
	_winch_tag.position = POS_EAST_WINCH + Vector3(0.,1.65,0.)
	add_child(_winch_tag)
	var north := _make_world_tag("背风道", Color("ffde99"), 0.)
	north.position = Vector3(-7.08, 1.72, -3.79)
	add_child(north)
	var bridge := _make_world_tag("风桥",Color("91e4f2"),0.)
	bridge.position = Vector3(-4.57,1.02,1.48)
	add_child(bridge)

func _make_world_tag(text: String, color: Color, y_off: float) -> Label3D:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.position = Vector3(0.0, y_off, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 30
	lbl.outline_size = 7
	lbl.pixel_size = 0.0085
	lbl.modulate = color
	lbl.no_depth_test = true
	if ResourceLoader.exists("res://assets/fonts/pixel_ui.tres"):
		lbl.font = load("res://assets/fonts/pixel_ui.tres") as Font
	_guides.append(lbl)
	return lbl

func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 14
	add_child(_ui_layer)
	_ui_layer.add_child(_field)
	_field.prompt.pressed.connect(_interact)

	# Top-center compact wind status indicator pill
	_wind_banner = PanelContainer.new()
	_field.notice.visibility_changed.connect(_place_wind_banner)
	_wind_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_wind_banner.offset_left = -255
	_wind_banner.offset_right = 255
	_wind_banner.offset_top = 74
	_wind_banner.offset_bottom = 116
	if MobileTouchOverlay.mobile_active:
		_wind_banner.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_wind_banner.offset_left = MobileTouchOverlay._pad_left
		_wind_banner.offset_right = _wind_banner.offset_left + 428
		_wind_banner.offset_top = 181
		_wind_banner.offset_bottom = 237
	_wind_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color("0a1826dc")
	st.border_color = Color("76d8e8aa")
	st.set_border_width_all(1)
	st.set_corner_radius_all(4)
	st.content_margin_left = 14
	st.content_margin_right = 14
	_wind_banner.add_theme_stylebox_override("panel", st)
	_ui_layer.add_child(_wind_banner)

	_wind_lbl = Label.new()
	_wind_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wind_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wind_lbl.add_theme_font_override("font", Art.FACE)
	_wind_lbl.add_theme_font_size_override("font_size", 26 if MobileTouchOverlay.mobile_active else 19)
	_wind_lbl.add_theme_color_override("font_color", Color("a8f0ff"))
	_wind_banner.add_child(_wind_lbl)

	_checkpoint_menu = CheckpointMenuOverlay.new()
	_ui_layer.add_child(_checkpoint_menu)
	_checkpoint_menu.open_party_requested.connect(func() -> void:
		if _hero: _hero.input_enabled = true
		PartyMenuOverlay.open_tab("bag")
	)
	_checkpoint_menu.closed.connect(func() -> void:
		if _hero: _hero.input_enabled = true
	)

func _place_wind_banner() -> void:
	if MobileTouchOverlay.mobile_active:
		# Visibility changes during the touch callback, before the next frame.
		_wind_banner.position.y = 248. if _field.notice.visible else 181.

func get_wind_mode() -> String:
	var t := fmod(_wind_timer, WIND_CYCLE_SEC)
	if t < 5.5:
		return "calm"
	if t < 7.5:
		return "warn"
	return "gale"

func _process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)


	if not _busy and _hero and _hero.input_enabled and not GameState.exploration_blocked():
		_wind_timer = fmod(_wind_timer + delta, WIND_CYCLE_SEC)
		_update_wind_hazard(delta)

	if _busy or _hero == null or not _hero.input_enabled or GameState.exploration_blocked():
		_wind_banner.hide()
		_field.prompt.hide()
		return

	var pos := _hero.global_position
	_builder.cutaway_for(pos)
	var st := GameState.ensure_depths_state()
	for tag in _guides:
		var distance := Vector2(tag.global_position.x-pos.x,tag.global_position.z-pos.z).length()
		var spent := tag.text.begins_with("已") or tag.text.ends_with("已接通")
		var in_chamber := pos.x > 6.75 and pos.z < -3.
		if tag.get_parent() in [_chest_node,_note_node] and not in_chamber: spent = true
		if RiftBellGalleryBuilder.on_north_walk(Vector2(pos.x,pos.z)) and tag.global_position.z > -3.7: spent = true
		tag.visible = not spent and distance > 1.3 and distance < 8.5
	var best := 2.0
	_active_action = {}
	var prompt_txt := ""

	# 1. Return Ladder to Wilderness Frontier
	var d := pos.distance_to(POS_EXIT_LADDER)
	if d < best:
		best = d
		_active_action = {"type": "exit_rift"}
		prompt_txt = "攀回   ·   苍穹裂谷上层"

	# 2. West Sanctuary Checkpoint
	d = pos.distance_to(POS_WEST_CP)
	if d < best:
		best = d
		_active_action = {"type": "checkpoint"}
		prompt_txt = "休整   ·   回复与存档"

	# 3. Dragon Scale Veins
	for v: Dictionary in _veins:
		if GameState.has_harvested_rift_node(str(v.id)):
			continue
		d = pos.distance_to(v.pos)
		if d < best and (str(v.id)!="rift_vein_gallery" or (pos.z < -1.25 and pos.z > -3.6)):
			best = d
			_active_action = {"type": "vein", "data": v}
			prompt_txt = "采集   ·   " + str(v.name)

	# 4. East Bell Winch
	d = pos.distance_to(POS_EAST_WINCH)
	if d < best and not RiftBellGalleryBuilder.is_catwalk_linked():
		best = d
		_active_action = {"type": "winch"}
		prompt_txt = "转绞轮   ·   开门放桥"

	# 5. Bellkeeper Secret Folio Note
	if RiftBellGalleryBuilder.is_catwalk_linked():
		d = pos.distance_to(POS_SECRET_NOTE)
		if d < best:
			best = d
			_active_action = {"type": "secret_note"}
			prompt_txt = "重温   ·   守钟人残页" if bool(st.get("rift_secret_note_found", false)) else "拾取   ·   守钟人残页"

	# 6. Secret Echo Chest
	if pos.x > 6.8 and pos.z < -4.6 and RiftBellGalleryBuilder.is_catwalk_linked() and not bool(st.get("rift_bell_cache_opened", false)):
		d = pos.distance_to(POS_SECRET_CHEST)
		if d < best:
			best = d
			_active_action = {"type": "secret_chest"}
			prompt_txt = "开启   ·   秘室残响箱"

	_field.offer(prompt_txt)

func _update_wind_hazard(delta: float) -> void:
	var mode := get_wind_mode()
	var t := fmod(_wind_timer, WIND_CYCLE_SEC)
	var pos := _hero.global_position
	var center := RiftBellGalleryBuilder.is_in_wind_corridor(pos)
	var visual := "warn" if mode=="calm" and t>=5.5-BELL_LEAD else mode
	if _builder and visual!=_builder._wind_phase_mode:
		_builder.set_wind_visual(visual)
	_track_crossing(pos,center,mode)

	if mode != _last_wind_mode:
		_last_wind_mode = mode
		if mode == "warn":
			_sfx.play_turn_chime()
		elif mode == "gale":
			_sfx.play_rail_signal()

	if _wind_lbl:
		var text := ""
		var color := Color("adf2dc")
		var p := Vector2(pos.x,pos.z)
		if RiftBellGalleryBuilder.on_north_walk(p):
			text = "北道   ·   沿灯火去东台"
		elif RiftBellGalleryBuilder.SHELTER_ALCOVE.has_point(p):
			text = "石壁避风   ·   %.1f 秒" % (10.-t) if mode!="calm" else "石壁避风   ·   顺风已至"
		elif RiftBellGalleryBuilder.CATWALK_BYPASS.has_point(p):
			text = "南栈桥   ·   向西回上层"
		elif center or RiftBellGalleryBuilder.WEST_DECK.has_point(p):
			if mode=="calm":
				color = Color("9beeff")
				text = "顺风东行   %.1f 秒" % (5.5-t)
				if _challenge:
					text = "试炼   ·   %.1f 秒内直达东台" % (5.5-t) if not center or _crossing else "试炼中止   ·   西台可再试"
			elif mode=="warn":
				color = Color("ffd97d")
				text = "逆风将至   %.1f 秒   ·   避风" % (7.5-t)
			else:
				color = Color("ff9e85")
				text = "向西逆风   %.1f 秒   ·   暂避" % (10.-t)
		_wind_lbl.text = text
		_wind_lbl.add_theme_color_override("font_color",color)
		_wind_banner.visible = not text.is_empty()

	if mode == "gale" and center:
		var pushed := pos + Vector3(-5.8 * delta, 0.0, 0.0)
		pushed.x = maxf(pushed.x,-6.3)
		if RiftBellGalleryBuilder.is_walkable(pushed):
			pushed.y = RiftBellGalleryBuilder.get_ground_y(pushed)
			_hero.global_position = pushed

func _track_crossing(pos: Vector3, center: bool, mode: String) -> void:
	# Optional return run. The player must leave the west deck and reach
	# east on the same tailwind. Taking shelter cancels only this attempt.
	if not _challenge: return
	if mode!="calm":
		_crossing = false
	elif center:
		if _last_pos.x < -6.: _crossing = true
	elif _crossing:
		_crossing = false
		if pos.x >= 6.2:
			_challenge = false
			var loot := GameState.harvest_rift_node(CROSSING_ID,{"dragon_scale":1})
			if loot!="": _field.objective("一风渡桥   ·   试炼达成",loot+"   ·   每趟一次")
	_last_pos = pos

func _unhandled_input(event: InputEvent) -> void:
	if _busy or GameState.exploration_blocked():
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and (ke.physical_keycode == KEY_F or ke.physical_keycode == KEY_SPACE):
			_interact()

func _interact() -> void:
	if _cooldown > 0.0 or _busy or _active_action.is_empty() or not _hero.input_enabled or GameState.exploration_blocked():
		return
	_cooldown = 0.25
	var t := str(_active_action.get("type", ""))
	match t:
		"exit_rift":
			_sfx.play_ui_confirm()
			_busy = true
			GameState.returning_to_rift = true
			GameState.wilderness_return_pos = Vector3(6.6, 0.0, 2.3)
			GameState.auto_save("返回苍穹裂谷", true)
			SceneTransition.change_scene("res://scenes/world/act_wilderness_frontier.tscn", "返回苍穹裂谷上层")
		"checkpoint":
			_open_checkpoint()
		"vein":
			_harvest_vein(_active_action["data"] as Dictionary)
		"winch":
			_trigger_winch()
		"secret_note":
			_open_secret_note()
		"secret_chest":
			_open_secret_chest()

func _open_checkpoint() -> void:
	_sfx.play_ui_confirm()
	if _hero:
		_hero.input_enabled = false
	_checkpoint_menu.open("悬钟上廊 · 星辉石碑", false, "上廊背靠浮岛岩体，不受裂谷逆风侵袭。采得的【古龙晶鳞】可在背包中直接强化【龙契降临】。")

func _harvest_vein(v: Dictionary) -> void:
	var got := GameState.harvest_rift_node(str(v.id), v.gains as Dictionary)
	if got.is_empty():
		return
	_sfx.play_anvil_forge()
	var mat := v.mat as StandardMaterial3D
	if mat:
		mat.albedo_color = Color("545e70")
		mat.emission_energy_multiplier = 0.08
	var lbl := v.label as Label3D
	if lbl:
		lbl.text = "已采集"
		lbl.modulate = Color("9aa6b8")
	_field.objective("采得龙鳞 · " + str(v.name), got + "  ·  本趟不再重复刷新")

func _trigger_winch() -> void:
	var st := GameState.ensure_depths_state()
	if RiftBellGalleryBuilder.is_catwalk_linked(): return
	st["rift_catwalk_linked"] = true
	_winch_tag.text = "绞轮已接通"
	_sfx.play_rail_signal()
	if _builder:
		_builder.sync_state(false)
	GameState.auto_save("接通悬钟防风栈桥", true)
	_field.objective("悬钟防风栈桥接通", "向北进秘室   ·   南栈桥可回西台")

func _open_secret_chest() -> void:
	var st := GameState.ensure_depths_state()
	if bool(st.get("rift_bell_cache_opened", false)):
		return
	st["rift_bell_cache_opened"] = true
	var lid := _chest_node.get_node("Cover") as Node3D
	lid.create_tween().tween_property(lid,"rotation:x",-1.36,.32)
	_sfx.play_ui_confirm()
	var loot := GameState.add_materials({"star_iron": 2, "stardew_vial": 1})
	GameState.gold += 200
	GameState.auto_save("秘室残响箱", true)
	var lbl := _chest_node.get_node_or_null("Tag") as Label3D
	if lbl:
		lbl.text = "已开启残响箱"
		lbl.modulate = Color("9aa6b8")
	_field.objective("秘室残响箱", loot + " · +200 星币")

func _open_secret_note() -> void:
	var st := GameState.ensure_depths_state()
	var first_time := not bool(st.get("rift_secret_note_found", false))
	var bonus_line := ""
	if first_time:
		st["rift_secret_note_found"] = true
		GameState.flags["rift_bell_note_found"] = true
		var loot := GameState.add_materials({"dragon_scale": 1})
		bonus_line = "已收入旅团手记    ·    " + loot
		GameState.auto_save("守钟人残页", true)
		var lbl := _note_node.get_node_or_null("Tag") as Label3D
		if lbl:
			lbl.text = "已收录"
			lbl.modulate = Color("d2c6a6")
	else:
		bonus_line = "已收入旅团手记    ·    可在队伍菜单重读"

	if _note_overlay != null and is_instance_valid(_note_overlay):
		_note_overlay.queue_free()
	_busy = true
	if _hero:
		_hero.input_enabled = false
	_sfx.play_turn_chime()

	var overlay := Control.new()
	overlay.name = "BellkeeperNoteOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.draw.connect(func() -> void:
		overlay.draw_rect(Rect2(Vector2.ZERO, overlay.size), Color("050b16c8"))
	)
	GameState.register_exploration_modal(overlay)
	_ui_layer.add_child(overlay)
	_note_overlay = overlay

	var card := Control.new()
	card.size = Vector2(760.0, 460.0)
	card.draw.connect(func() -> void:
		Art.plate(card, Rect2(Vector2.ZERO, card.size), Color("101c2afc"), Art.GOLD, 22.0)
		Art.caption(card, "守钟人残页 · 悬钟底层秘室", Rect2(40, 26, 680, 46), 30, Art.GOLD, HORIZONTAL_ALIGNMENT_LEFT)
		Art.wash(card, Rect2(40, 82, 680, 2), Art.BRASS, Color("be975b20"))
	)
	overlay.add_child(card)

	var lines := [
		["那年断桥，我敲了两声。第三声从风里传来。", Art.IVORY],
		["学徒没回来。他的灯还挂在北道。", Art.IVORY],
		["三响破息    ·    同一轮内凑齐三响，古龙停息。", Art.GOLD],
		["踏上金星格选「鸣星」加一响，全队每轮一次。", Art.IVORY],
		["击中古龙，或打断晶卫连线，各加一响。", Art.IVORY],
		[bonus_line, Art.MINT],
	]
	for i in lines.size():
		var row := Label.new()
		row.position = Vector2(42,95+i*44+(12 if i>=2 else 0))
		row.size = Vector2(676,39)
		row.add_theme_font_override("font", STORY_FACE if i<2 else Art.FACE)
		row.add_theme_font_size_override("font_size",26 if i!=5 else 24)
		row.add_theme_color_override("font_color",lines[i][1])
		row.text = lines[i][0]
		card.add_child(row)
	var btn_close := Art.button(card, Rect2(218, 379, 324, 66), "收好残页", 27)
	btn_close.name = "CloseBellNote"
	btn_close.pressed.connect(func() -> void:
		if _note_overlay != null and is_instance_valid(_note_overlay):
			_note_overlay.hide()
			_note_overlay.queue_free()
			_note_overlay = null
		_busy = false
		if _hero:
			_hero.input_enabled = true
	)

	var layout := func() -> void:
		var k := minf(1.0, minf((overlay.size.x - 48.0) / 760.0, (overlay.size.y - 44.0) / 460.0))
		card.scale = Vector2.ONE * maxf(0.1, k)
		card.position = ((overlay.size - card.size * k) * 0.5).round()
	overlay.resized.connect(layout)
	layout.call()
	btn_close.grab_focus()
