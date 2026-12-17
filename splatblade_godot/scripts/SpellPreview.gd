extends Node2D
## Project onto the same viewport as the tactical board. The HUD layer draws
## above these rings and the preview never participates in touch picking.
const Spells := preload("res://scripts/SpellCombat.gd")
const FONT := preload("res://assets/fonts/pixel_ui.tres")
const INK := Color("09152af2")
const ARC := Color("83e9ff")
const SUN := Color("ffce77")
const LEAF := Color("95ffd0")
var kind := ""
var links: Array[Dictionary] = []
var marked: Array[Dictionary] = []

func _ready() -> void:
	set_process(false)

func _has_status(unit: Dictionary) -> bool:
	return unit.has("star_ward") or unit.has("thunder_mark") or unit.has("breach_hits") or unit.has("challenge") or unit.has("frozen_feet")

func refresh(units: Array) -> void:
	marked.clear()
	for unit: Dictionary in units:
		if unit.alive and _has_status(unit): marked.append(unit)
	_sync()

func clear() -> void:
	if links.is_empty(): return
	links = []
	kind = ""
	_sync()

func aim(actor: Dictionary, targets: Array[Dictionary]) -> void:
	if targets.is_empty(): return
	kind = actor.spell
	links = targets
	if kind in Spells.ECHO:
		for i in range(1,links.size()):
			var foe: Dictionary = links[i].unit
			if foe.get("hp_bar") != null:
				foe.hp_bar.set_preview_hp(foe.hp-links[i].amount,foe.max_hp)
	_sync()

func _sync() -> void:
	set_process(not links.is_empty() or not marked.is_empty())
	queue_redraw()

func _process(_delta: float) -> void:
	# Straight hits and hazards can expire a marker between spell casts.
	for i in range(marked.size()-1,-1,-1):
		var unit: Dictionary = marked[i]
		if not unit.alive or not is_instance_valid(unit.node) or not _has_status(unit):
			marked.remove_at(i)
	if marked.is_empty() and links.is_empty(): set_process(false)
	queue_redraw()

func _badge(p: Vector2, text: String, color: Color) -> void:
	var width := FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x + 16.
	var rect := Rect2((p-Vector2(width*0.5,15)).round(),Vector2(width,30))
	draw_rect(rect,INK)
	draw_rect(rect,color,false,1.5)
	draw_string(FONT,rect.position+Vector2(0.,22.),text,HORIZONTAL_ALIGNMENT_CENTER,width,21,color)

func _draw() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam==null: return
	for u: Dictionary in marked:
		if not u.alive or not is_instance_valid(u.node) or not u.node.is_visible_in_tree(): continue
		var bar := u.get("hp_bar") as Node3D
		if not bar or cam.is_position_behind(bar.global_position): continue
		var pos := cam.unproject_position(bar.global_position)-Vector2(0,26)
		if not bar.is_visible_in_tree():
			if not u.get("is_dragon",false): continue
			pos = cam.unproject_position(u.node.global_position)+Vector2(0,24)
		var effects := PackedStringArray()
		if u.has("star_ward"): effects.append("护 %d"%u.star_ward)
		if u.has("thunder_mark"): effects.append("雷 +%d"%u.thunder_mark)
		if u.has("breach_hits"): effects.append("破 +%d×%d"%[u.breach_bonus,u.breach_hits])
		if u.has("challenge"): effects.append("嘲讽")
		if u.has("frozen_feet"): effects.append("禁移")
		if not effects.is_empty(): _badge(pos," ".join(effects),LEAF if u.team=="player" else SUN)
	var prev := Vector2.ZERO
	var tint := ARC if kind in ["chain","bind","storm","rime","orbit"] else (LEAF if kind in ["ward","rescue","veil","beacon"] else SUN)
	for i in links.size():
		var u: Dictionary = links[i].unit
		if not u.alive or not is_instance_valid(u.node) or cam.is_position_behind(u.node.global_position): continue
		var at: Vector2 = cam.unproject_position(u.node.global_position+Vector3.UP*0.08)
		if kind in ["hearth","bastion"] and i>0: tint = LEAF
		if i>0:
			var dir := prev.direction_to(at)
			var start := prev+dir*21.
			var end := at-dir*21.
			draw_line(start,end,INK,6.,true)
			draw_line(start,end,tint,3.,true)
		if i==0 or kind in Spells.RELAY or (i==1 and kind=="bastion"): prev = at
		var ring := PackedVector2Array()
		for j in 25:
			var rad := j*TAU/24.
			ring.append(at+Vector2(cos(rad)*31.,sin(rad)*16.))
		draw_polyline(ring,INK,7.,true)
		draw_polyline(ring,tint,3.,true)
		if kind in Spells.ECHO and i>0: _badge(at+Vector2(0,26),"−%d"%links[i].amount,tint)
