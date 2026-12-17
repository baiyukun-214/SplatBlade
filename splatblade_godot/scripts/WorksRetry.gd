extends Control
## Local retry keeps quest state, equipment and the number of crews who reached the valves.
const Art:=preload("res://scripts/ExpeditionArt.gd")
var board:=Control.new()
var again:Button
var retreat:Button
var job:=""
var fallback:="res://scenes/world/act1_red_iron_town.tscn"
var locked:=false
signal stayed

func present(encounter:String,round_number:int,hint:String,ice:=false, voluntary:=false) -> void:
	name="Retry" if encounter=="rift" else "WorksRetry"
	job=encounter
	var return_to_gate := not GameState.battle_return_scene.is_empty()
	if job=="rift":
		add_to_group("exploration_modal")
		fallback="res://scenes/world/act_wilderness_frontier.tscn"
	elif return_to_gate:
		fallback = GameState.battle_return_scene
	elif ice:
		fallback = "res://scenes/world/act2_frostlake_village.tscn"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(board)
	board.size=Vector2(862,375)
	board.draw.connect(func():
		Art.plate(board,Rect2(Vector2.ZERO,board.size),Color("0d1c2bfc"),Art.BRASS,24.)
		Art.compass(board,Vector2(78,80),38.,Art.BRASS)
		Art.star(board,Vector2(78,80),21.,Art.GOLD)
		var title := "星铁号未到站" if job=="act1_ore_run" else "旅团撤退"
		if voluntary:title = "撤出战斗？" if job=="rift" else "离开冰湖？"
		Art.caption(board,title,Rect2(136,34,408,82),43,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
		Art.caption(board,"第 %d 回合"%round_number,Rect2(598,34,210,82),26,Art.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
		Art.wash(board,Rect2(44,129,774,2),Art.BRASS,Color("be975b15"))
		Art.caption(board,hint,Rect2(40,143,782,79),26,Art.MINT)
	)
	again=Art.button(board,Rect2(44,241,375,98),"继续战斗" if voluntary else "重新挑战",29)
	var retreat_txt := ("退回候船点" if ice else "退回门前") if return_to_gate else ("返回冰湖渡口" if ice else "返回红铁镇")
	if job=="rift":
		retreat_txt = "退回祭坛" if GameState.wilderness_encounter_mode=="dragon_boss" else "返回裂谷"
	retreat=Art.button(board,Rect2(443,241,375,98),retreat_txt,27)
	if voluntary:
		again.pressed.connect(func():
			if locked:return
			locked = true
			stayed.emit()
			queue_free()
		)
	else:
		again.pressed.connect(_resolve.bind(true))
	retreat.pressed.connect(_resolve.bind(false))
	resized.connect(_layout)
	_layout()
	if not MobileTouchOverlay.mobile_active: again.grab_focus()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("060e1bbb"))

func _layout() -> void:
	var origin:=Vector2(MobileTouchOverlay._pad_left,0)
	var safe:=size-origin-Vector2(MobileTouchOverlay._pad_right,MobileTouchOverlay._pad_bottom)
	var k:=minf(1.15,minf(safe.x/914.,safe.y/450.))
	board.scale=Vector2.ONE*k
	board.position=origin+(safe-board.size*k)*.5

func _resolve(restart:bool) -> void:
	if locked:return
	locked=true
	if job=="rift":
		GameState.returning_to_rift = not restart
	elif restart and job!="": GameState.pending_act1_battle=job
	elif not restart and not GameState.battle_return_scene.is_empty():
		if not GameState.battle_return_entry.is_empty():
			GameState.depths_entry_point = GameState.battle_return_entry
		GameState.clear_battle_return()
	var destination:=get_tree().current_scene.scene_file_path if restart else fallback
	if not restart and fallback.ends_with("act2_frostlake_village.tscn"):
		GameState.queue_pier_arrival(true)
	SceneTransition.change_scene(destination,"重返战场" if restart else retreat.text,restart)
