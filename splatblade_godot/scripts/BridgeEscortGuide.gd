extends Control
## Contextual hints are drawn over the board without grabbing a single touch.
## All destinations come from the active turn's own reachability calculation.
const Art := preload("res://scripts/TacticsArt.gd")
const NONE := Vector2i(-1,-1)
var battle: Node
var tile := NONE
var caption := ""
var task := ""
var tint := Art.SKY
var _phase := 0.
var _last := ""
var _landmark := false
var _ring_button: Button

func _ready() -> void:
	name = "EscortGuide"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _process(delta: float) -> void:
	var b := battle
	if not MobileTouchOverlay.mobile_active or not is_visible_in_tree() or not b._hud_root.visible:
		return
	var active: Dictionary = b._active_unit
	var show_tip: bool = b.state in [b.BattleState.PLAYER_COMMAND,b.BattleState.PLAYER_TARGET] and not active.is_empty() and not b._ash_result_active and not b._turn_header.intel.visible and not b._tutorial_panel.visible and not b._forecast_panel.visible
	if not show_tip:
		if _last!="":
			_last = ""
			caption = ""
			queue_redraw()
		return
	var signature := str([active.id,active.cell,active.sp,b.state,b._active_skill_mode,b._breach_open,b._round_num,b._reachable_cells.size()])
	if _last!=signature:
		_last = signature
		_suggest(active)
	_phase += delta
	queue_redraw()

func _suggest(active: Dictionary) -> void:
	var b := battle
	tile = NONE
	caption = ""
	_ring_button = null
	_landmark = false
	tint = Art.SKY
	var moved: bool = b._has_unit_moved(active)
	var escape: Vector2i = b.ESCAPE_CELL
	if b.state==b.BattleState.PLAYER_TARGET:
		task = "选目标"
		tint = Art.MINT if active.is_heal else Art.CORAL
		caption = "点绿格队友看预报，再确认治疗" if active.is_heal else "点红格敌人看预报，再确认出手"
		if active.id=="ash" and not b._breach_open:
			for unit: Dictionary in b._units:
				if unit.alive and unit.id.begins_with("heavy_") and unit.cell in b._targetable_cells:
					tile = unit.cell
					break
			if tile==NONE:caption = "还够不到重卫，再点技能取消选敌"
		return
	if b._breach_open:
		tint = Art.MINT
		task = "护送"
		if active.id!="mia":
			if not b._acted_ids.has("mia"):
				caption = "缺口已开，点米娅让她先走"
			elif b._round_num<=2:
				caption = "守住缺口，下一回合再让米娅前进"
			return
		if moved:
			caption = "可以治疗或待机，点撤销能重走" if b._can_undo() else "可以治疗或待机"
			return
		var dist: int = b._cell_distance(active.cell,escape)
		for cell: Vector2i in b._reachable_cells:
			var d: int = b._cell_distance(cell,escape)
			if d<dist:
				dist = d
				tile = cell
		if tile==escape:
			_landmark = true
			caption = "点亮起的撤离格，带米娅过桥"
		elif tile!=NONE:caption = "沿标记向缺口走，下一回合继续"
		else:caption = "去路被堵，先让队友让开或击退敌人"
		return
	if active.id=="ash":
		task = "破阵"
		if int(active.sp)<2:
			caption = "普攻击倒重卫也能打开缺口"
			return
		var closest := 99
		var spot := NONE
		for unit: Dictionary in b._units:
			if not unit.alive or not unit.id.begins_with("heavy_"):continue
			var candidate: Vector2i = b._strike_cell_for(unit,"skill")
			if candidate==NONE or b._push_destination(candidate,unit)==unit.cell:continue
			var steps: int = b._cell_distance(active.cell,candidate)
			if steps<closest:
				closest = steps
				spot = candidate
		if closest==0:
			tint = Art.GOLD
			_ring_button = b._btn_skill
			caption = "用碎星斩击退重卫，走错可撤销" if b._can_undo() else "用碎星斩击退重卫"
		elif spot!=NONE:
			tile = spot
			caption = "点标记青格移动，出手前可撤销"
		elif b._can_undo():
			_ring_button = b._btn_undo
			caption = "离重卫太远，点撤销重新走位"
		else:caption = "靠近重卫，用碎星斩推开防线"
	elif active.id=="mia":
		task = "支援"
		caption = "先治疗队友，重卫退开后再撤离"
	elif b._round_num==1:
		task = "掩护"
		caption = "鸣钟延长射程，苍雷术能打到重卫" if active.skill_range==5 else "先靠近重卫，再用苍雷术掩护"

func _draw() -> void:
	if caption.is_empty() or not MobileTouchOverlay.mobile_active:return
	var left := MobileTouchOverlay._pad_left
	var usable := size.x-left-MobileTouchOverlay._pad_right
	var k := clampf(usable/1400.,.55,1.)
	var panel_size := Vector2(620,58)*k
	var top: float = battle._dock.actor_card.position.y-panel_size.y-12.*k
	var panel := Rect2(Vector2(left,top),panel_size)
	Art.plate(self,panel,Art.SHADOW,Color(tint,.78),13.*k)
	Art.diamond(self,panel.position+Vector2(22,29)*k,9.*k,tint)
	Art.caption(self,task,Rect2(panel.position+Vector2(37,0)*k,Vector2(91,58)*k),roundi(25*k),tint,HORIZONTAL_ALIGNMENT_LEFT)
	Art.caption(self,caption,Rect2(panel.position+Vector2(135,0)*k,Vector2(473,58)*k),roundi(26*k),Art.IVORY,HORIZONTAL_ALIGNMENT_LEFT)
	var pulse := .5+.5*sin(_phase*4.4)
	if _ring_button!=null:
		var box := _ring_button.get_global_rect()
		draw_rect(box.grow(3.*k),Color(tint,.66+.3*pulse),false,2.*k)
	if tile==NONE:return
	var cam := get_viewport().get_camera_3d()
	if not cam:return
	var goal: Vector3 = battle._grid_to_world(tile)+Vector3.UP*.08
	if cam.is_position_behind(goal):return
	var r := .48+.061*pulse
	for x: float in [-1.,1.]:
		for z: float in [-1.,1.]:
			var corner := goal+Vector3(x*r,0,z*r)
			var edge := PackedVector2Array([cam.unproject_position(corner-Vector3.RIGHT*x*.32),cam.unproject_position(corner),cam.unproject_position(corner-Vector3.BACK*z*.32)])
			draw_polyline(edge,Art.SHADOW,k*8.,true)
			draw_polyline(edge,tint if _landmark else Art.GOLD,k*4.,true)
	if battle.state==battle.BattleState.PLAYER_COMMAND and not _landmark:
		var center := cam.unproject_position(goal)
		Art.diamond(self,center,k*19.,Art.SHADOW)
		Art.diamond(self,center,k*13.,Art.GOLD)
