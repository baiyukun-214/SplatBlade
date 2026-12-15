extends RefCounted

## Ink, brass and star charts shared by exploration, dialogue and travel.
const FACE := preload("res://assets/fonts/pixel_ui.tres")
const STORY_FACE := preload("res://assets/fonts/pixel_story.tres")
const INK := Color("0c1929")
const GOLD := Color("f0cc8a")
const IVORY := Color("fff3dc")
const MINT := Color("98e5d8")
const MUTED := Color("cfe0e9")
const BRASS := Color("c69c62")

static func label(parent: Node, bounds: Rect2, px: int, color: Color, caption := "") -> Label:
	var l := Label.new()
	l.text = caption
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", FACE)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = bounds.position
	l.size = bounds.size
	parent.add_child(l)
	return l

static func button(parent: Node, bounds: Rect2, caption: String, px := 25) -> Button:
	var b := Button.new()
	b.text = caption
	b.position = bounds.position
	b.size = bounds.size
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", FACE)
	b.add_theme_font_size_override("font_size", px)
	for state: String in ["normal","hover","pressed","focus","hover_pressed","disabled"]:
		var st := StyleBoxFlat.new()
		var lit := state in ["hover","focus","pressed","hover_pressed"]
		st.bg_color = Color("264659f7") if lit else Color("112636ee")
		if state == "disabled":
			st.bg_color = Color("0d1a24b8")
		if state=="focus": st.draw_center = false
		st.set_corner_radius_all(7)
		st.set_border_width_all(2 if lit else 1)
		st.border_width_bottom = 3 if lit else 2
		st.border_color = GOLD if lit else (Color("6f848c66") if state == "disabled" else Color("cfa86ecc"))
		if state not in ["focus", "disabled"]:
			st.shadow_color = Color("02081078")
			st.shadow_size = 4
			st.shadow_offset = Vector2(0, 2)
		b.add_theme_stylebox_override(state,st)
		b.add_theme_color_override("font_"+state+"_color",IVORY if lit else (Color("8da0a8") if state == "disabled" else GOLD))
	b.add_theme_color_override("font_color", GOLD)
	parent.add_child(b)
	return b

static func wash(c: CanvasItem, r: Rect2, a: Color, b: Color, vertical := false) -> void:
	var pts := PackedVector2Array([r.position, Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)])
	c.draw_polygon(pts, PackedColorArray([a,a,b,b] if vertical else [a,b,b,a]))

static func star(c: CanvasItem, center: Vector2, r: float, col := GOLD) -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var reach := (r if i%4==0 else r*.52) if i%2==0 else r*.21
		pts.append(center+Vector2.from_angle(i*PI/8.)*reach)
	c.draw_colored_polygon(pts,col)

static func compass(c: CanvasItem, center: Vector2, r: float, col: Color) -> void:
	for radius: float in [r*.65,r*.89,r]:
		c.draw_arc(center, radius, 0, TAU, 128, col, 1.5,true)
	for i in 48:
		var d := Vector2.from_angle(i*TAU/48.)
		c.draw_line(center+d*r,center+d*r*(.83 if i%4==0 else .95),col,1.5,true)
		if i%6==0:
			var p := center + d*r*.89
			var a := center + d.orthogonal()*r*.12
			c.draw_polyline(PackedVector2Array([a,p,center*2.-a]),col,1.5,true)

static func outline(r: Rect2, k: float) -> PackedVector2Array:
	var p := r.position
	var q := r.end
	return PackedVector2Array([p+Vector2(k,0),Vector2(q.x-k,p.y),Vector2(q.x,p.y+k),
		q-Vector2(0,k),q-Vector2(k,0),Vector2(p.x+k,q.y),Vector2(p.x,q.y-k),p+Vector2(0,k),p+Vector2(k,0)])

static func plate(c: CanvasItem, r: Rect2, tint := INK, trim := BRASS, k := 15.) -> void:
	var path := outline(r,k)
	c.draw_colored_polygon(outline(r.grow(4),k+2),Color("070f18ad"))
	c.draw_colored_polygon(path,tint)
	wash(c,r.grow(-k*.51),Color("73b9c619"),Color("15373f00"),true)
	c.draw_polyline(path,trim,2.,true)
	c.draw_polyline(outline(r.grow(-6.),maxf(2.,k-3.)),Color(trim,.32),1.,true)

static func caption(c: CanvasItem, text: String, rect: Rect2, px: int, color: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	while px > 17 and FACE.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > rect.size.x:
		px -= 1
	var base := Vector2(rect.position.x,rect.get_center().y+FACE.get_ascent(px)-FACE.get_height(px)*.5).round()
	c.draw_string(FACE,base,text,align,rect.size.x,px,color)
