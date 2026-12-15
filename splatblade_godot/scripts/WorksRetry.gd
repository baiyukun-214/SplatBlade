extends Control
## Local retry keeps quest state, equipment and the number of crews who reached the valves.
const Art:=preload("res://scripts/ExpeditionArt.gd")
var board:=Control.new()
var again:Button
var retreat:Button
var job:=""
var fallback:="res://scenes/world/act1_red_iron_town.tscn"
var locked:=false

func present(encounter:String,round_number:int,hint:String,ice:=false) -> void:
	name="WorksRetry"
	job=encounter
	var return_to_gate := not GameState.battle_return_scene.is_empty()
	if return_to_gate:
		fallback = GameState.battle_return_scene
	elif ice:
		fallback = "res://scenes/world/act2_frostlake_village.tscn"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(board)
	board.size=Vector2(862,355)
	board.draw.connect(func():
		Art.plate(board,Rect2(Vector2.ZERO,board.size),Color("0d1c2bfc"),Art.BRASS,24.)
		Art.compass(board,Vector2(78,80),38.,Art.BRASS)
		Art.star(board,Vector2(78,80),21.,Art.GOLD)
		Art.caption(board,"旅团撤退",Rect2(136,34,408,82),43,Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
		Art.caption(board,"第 %d 回合"%round_number,Rect2(598,34,210,82),26,Art.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
		Art.wash(board,Rect2(44,129,774,2),Art.BRASS,Color("be975b15"))
		Art.caption(board,hint,Rect2(40,143,782,79),26,Art.MINT)
	)
	again=Art.button(board,Rect2(44,241,375,79),"重新挑战",29)
	var retreat_txt := ("退回候船点" if ice else "退回门前") if return_to_gate else ("返回冰湖渡口" if ice else "返回红铁镇")
	retreat=Art.button(board,Rect2(443,241,375,79),retreat_txt,27)
	again.pressed.connect(_resolve.bind(true))
	retreat.pressed.connect(_resolve.bind(false))
	resized.connect(_layout)
	_layout()
	if not MobileTouchOverlay.mobile_active: again.grab_focus()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("060e1bbb"))

func _layout() -> void:
	var k:=minf(1.,minf(size.x/944.,size.y/502.))
	board.scale=Vector2.ONE*k
	board.position=(size-board.size*k)*.5

func _resolve(restart:bool) -> void:
	if locked:return
	locked=true
	if restart and job!="": GameState.pending_act1_battle=job
	if not restart and not GameState.battle_return_scene.is_empty():
		if not GameState.battle_return_entry.is_empty():
			GameState.depths_entry_point = GameState.battle_return_entry
		GameState.clear_battle_return()
	var destination:=get_tree().current_scene.scene_file_path if restart else fallback
	SceneTransition.change_scene(destination,"重返战场" if restart else retreat.text,restart)
