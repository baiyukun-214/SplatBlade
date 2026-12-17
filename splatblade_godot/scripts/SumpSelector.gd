extends Control

## At the central platform the player can see which side has already drained.
signal chosen(channel: String)
const Art := preload("res://scripts/ExpeditionArt.gd")
const CARD := Vector2(1096, 408)
var panel := Control.new()
var west: Button
var east: Button
var cancel: Button

func _ready() -> void:
	name = "SumpSelector"
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	add_child(panel)
	panel.size = CARD
	panel.draw.connect(_backdrop)
	Art.label(panel, Rect2(47,20,600,62),36,Art.GOLD,"南泵房   /   分流阀")
	Art.label(panel, Rect2(47,82,998,50),26,Art.IVORY,"一次只能抽干一侧。沿出口回到这里，还能再开另一侧。")
	cancel = Art.button(panel, Rect2(876,20,186,90),"先不动",28)
	cancel.pressed.connect(_select.bind(""))
	west = _choice(true)
	east = _choice(false)
	resized.connect(_layout)
	GameState.register_exploration_modal(self)

func _choice(is_west: bool) -> Button:
	var b := Art.button(panel,Rect2(38 if is_west else 558,155,500,218),"")
	b.name = "Workshop" if is_west else "OreSump"
	var tint := Art.GOLD if is_west else Art.MINT
	var icon := TextureRect.new()
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.texture = preload("res://assets/sprites/npc_mechanic.png") if is_west else preload("res://assets/icons/bag_star_iron.png")
	icon.texture_filter = TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.position = Vector2(25,16)
	icon.size = Vector2(115,109)
	b.add_child(icon)
	Art.label(b, Rect2(153,17,320,52),32,tint,"西侧 · 工具间" if is_west else "东侧 · 矿床")
	Art.label(b, Rect2(153,72,330,47),25,Art.IVORY,"救出被困的维修工" if is_west else "星陨铁 ×3，回镇刷新")
	var note := "架起便桥，提前靠近南笼" if is_west else "可在装备页抵扣强化费用"
	if is_west and GameState.flags.get("mine_cleared",false):
		note = "接他上岸，补记夜班手记"
	var line := Art.label(b, Rect2(10,142,480,52),27,tint,note)
	line.name = "Outcome"
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.pressed.connect(_select.bind("shop_dry" if is_west else "seam_dry"))
	return b

func open() -> void:
	var st := GameState.ensure_depths_state()
	west.disabled = st.shop_dry
	east.disabled = st.seam_dry
	for b in [west,east]:
		if b.disabled:
			b.modulate.a = 0.66
			b.get_node("Outcome").text = "水已排空 · 近道开放"
	show()
	_layout()
	if not MobileTouchOverlay.mobile_active:
		cancel.grab_focus()

func _select(channel: String) -> void:
	if not visible:
		return
	hide()
	chosen.emit(channel)

func _input(event: InputEvent) -> void:
	if not visible: return
	if event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
		get_viewport().set_input_as_handled()
		_select("")

func _layout() -> void:
	var safe := Rect2(Vector2.ZERO,size)
	if MobileTouchOverlay.mobile_active:
		safe.position.x += MobileTouchOverlay._pad_left
		safe.size -= Vector2(MobileTouchOverlay._pad_left+MobileTouchOverlay._pad_right, MobileTouchOverlay._pad_bottom)
	var k := clampf(minf((safe.size.x-28.)/CARD.x,(safe.size.y-28.)/CARD.y),0.1,1.14)
	panel.scale = Vector2.ONE*k
	panel.position = (safe.position+(safe.size-CARD*k)*0.5).round()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("030a10b4"))

func _backdrop() -> void:
	Art.plate(panel,Rect2(Vector2.ZERO,CARD),Color("0c1f2efa"),Art.BRASS,20.)
