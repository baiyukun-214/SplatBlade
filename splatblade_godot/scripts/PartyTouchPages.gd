extends RefCounted

## Landscape layout. Coordinates are safe-area units, 690 high, 1120–1640 wide.
## The view is rebuilt for each selection. State and all transactions stay on the overlay.
const Paths := preload("res://scripts/SkillPaths.gd")
const Focus := preload("res://scripts/CombatFocus.gd")
const Journal := preload("res://scripts/PartyJournal.gd")
const SUN := Color("ffd389")
const PAPER := Color("fff5df")
const SUB := Color("b8cdd6")
const MINT := Color("90edd2")
const LOSS := Color("ff9981")
const RULE := Color("71869770")
const NIGHT := Color("091923ef")
const DEEP := Color("102536eb")
var host
var page: Control
var w: float
var hid: String
var hero: Dictionary
var accent: Color

func _init(overlay) -> void:
	host = overlay
	page = host._page
	w = page.size.x
	hid = host._equip_hero_id
	hero = GameState.party[hid]
	accent = host._hero_accent(hid)

func render(heroes: Array[String], message: String) -> void:
	host._card(page, Rect2(0, 6, w, 678), NIGHT, RULE, Color.TRANSPARENT, 14)
	_header(message)
	if host._active_tab == "bag":
		_bag()
		return
	var team_power := 0
	var stride := floorf(minf(205., (w - 280.) / 5.))
	for i in heroes.size():
		var id := heroes[i]
		var chosen := id == hid
		var pick: Button = host._button(page, "Hero_" + id, "", Rect2(14 + stride*i, 105, stride-9, 90),
			host._select_hero.bind(id), "selected" if chosen else "plain")
		host._portrait_image(pick, host._portrait(id), Rect2(6, 7, 76, 76), false)
		host._text(pick, GameState.party[id].name, Rect2(85, 0, stride-98, 90), 26, SUN if chosen else SUB)
		team_power += GameState.get_hero_power(id)
	if host._active_tab == "equip":
		_gear()
	else:
		if host._active_tab == "skills" and Paths.TREES.has(hid):
			host._button(page,"FormToggle","‹  返回转职" if host._show_forms else "战技专精  ›",
				Rect2(w-252,105,232,90),host._toggle_forms,"action",29)
		else:
			host._text(page, "旅团战力   %d" % team_power, Rect2(w-272,105,244,90), 26, SUN, HORIZONTAL_ALIGNMENT_RIGHT)
		if host._active_tab == "party":
			_journal()
		else:
			_skills()

func _header(message: String) -> void:
	var stride := floorf(clampf(w * 0.112, 116., 170.))
	var x := 12.
	for id: String in host.TABS:
		var active: bool = id == host._active_tab
		var tab: Button = host._button(page, "Tab_" + id, host.TABS[id], Rect2(x, 7, stride-6, 87),
			host.open_tab.bind(id), "plain", 32)
		if active:
			tab.add_theme_color_override("font_color", SUN)
			host._gradient(tab, Rect2(0, 2, stride-6, 84), Color("f0b76300"), Color("f0b76333"), true)
			host._line(tab, 10, 83, stride-26, 4, SUN)
		x += stride
	host._line(page, 15, 95, w-30, 1, RULE)
	host._masthead = host._text(page, "", Rect2(x+10, 10, w-x-432, 80), 26, SUN, HORIZONTAL_ALIGNMENT_CENTER, true)
	host._show_notice(host._notice)
	host._status_lbl = host._text(page, message, host._masthead.get_rect(), 24, MINT, HORIZONTAL_ALIGNMENT_CENTER, true)
	if not message.is_empty() and host._notice.is_empty():
		host._masthead.hide()
	else:
		host._status_lbl.hide()
	host._text(page, "%d 星币" % GameState.gold, Rect2(w-417,7,164,87), 26, SUN, HORIZONTAL_ALIGNMENT_RIGHT)
	host._image(page, host._load_bag_item_icon(GameState.ITEM_CATALOG.star_iron), Rect2(w-235,29,44,44))
	host._text(page, "×%d" % GameState.get_item_count("star_iron"), Rect2(w-188,7,70,87), 26, PAPER)
	host._button(page, "Close", "返回", Rect2(w-118, 7, 106, 87), host.toggle_menu, "plain", 28)

func _pager(x: float, y: float, index: int, pages: int, turn: Callable) -> void:
	if pages <= 1:
		return
	host._button(page, "Previous", "‹", Rect2(x,y,88,88), turn.bind(-1), "action", 42)
	host._text(page, "%d/%d" % [index+1,pages], Rect2(x+88,y,80,88), 24, SUB, HORIZONTAL_ALIGNMENT_CENTER)
	host._button(page, "Next", "›", Rect2(x+168,y,88,88), turn.bind(1), "action", 42)

func _gear() -> void:
	var listing: Dictionary = host._gear_listing()
	var options: Array = listing.options
	var chosen: String = host._gear_id
	var split := floorf(w * 0.426)
	_pager(w-270, 106, host._equip_page, listing.pages, host._turn_gear_page)
	var stride := floorf((split-20.)/3.)
	for index in host.SLOTS.size():
		var slot: String = host.SLOTS[index]
		var active: bool = host._equip_slot == slot
		var button: Button = host._button(page, "Slot_" + slot, host._slot_label(slot), Rect2(14+index*stride,206,stride-8,86),
			host._choose_slot.bind(slot), "tab_active" if active else "tab", 26)
		if active:
			host._line(button, 14, 80, stride-36, 3, SUN)
	for i in options.size():
		var eid: String = options[i]
		var meta: Dictionary = GameState.EQUIPMENT_CATALOG[eid]
		var owner := GameState.get_equipment_owner(eid)
		var tint: Color = host._rarity_color(meta.rarity)
		var row: Button = host._button(page, "Gear_" + eid, "", Rect2(14,300+i*94,split-28,88),
			host._choose_gear.bind(eid), "selected" if chosen == eid else "row")
		host._line(row, 0, 15, 4, 58, tint)
		host._image(row, host._load_icon(meta.icon), Rect2(10,7,74,74))
		host._text(row, meta.name, Rect2(90,0,split-248,88), 27, PAPER)
		var status := "空闲" if owner == "" else ("已装备" if owner == hid else str(GameState.party[owner].name))
		host._text(row, status, Rect2(split-167,0,118,88), 24, SUN if owner == hid else SUB, HORIZONTAL_ALIGNMENT_RIGHT)
	var rw := w - split - 16.
	host._card(page, Rect2(split,206,rw,461), DEEP, RULE)
	if chosen.is_empty():
		host._text(page, "暂无这类装备", Rect2(split,210,rw,428), 32, SUB, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var item: Dictionary = GameState.EQUIPMENT_CATALOG[chosen]
	var owner := GameState.get_equipment_owner(chosen)
	var center := split + 22.
	var span := rw - 44.
	host._image(page, host._load_icon(item.icon), Rect2(center,221,92,92))
	host._text(page, item.name, Rect2(center+105,215,span-210,56), 36, PAPER)
	host._text(page, host._rarity_label(item.rarity), Rect2(center+span-110,215,110,56), 24, host._rarity_color(item.rarity), HORIZONTAL_ALIGNMENT_RIGHT)
	host._text(page, host._format_equip_stats(item), Rect2(center+105,271,span-105,42), 24, SUN)
	var note: String = item.desc
	if owner != "" and owner != hid:
		note = "换装后，%s将卸下这件装备。" % GameState.party[owner].name
	host._text(page, note, Rect2(center,311,span,73), 25, LOSS if owner != "" and owner != hid else SUB, HORIZONTAL_ALIGNMENT_LEFT, true)
	_stats(Rect2(center,388,span,117), GameState.preview_equip_delta(hid, chosen))
	var caption := "装备给" + str(hero.name) if owner == "" else ("已装备" if owner == hid else "调配给" + str(hero.name))
	var action: Button = host._button(page, "Apply", caption, Rect2(split+rw-210,566,198,90), host._equip.bind(chosen), "primary", 27)
	action.disabled = owner == hid
	_forge_row(split+12, 566, rw-232)

func _stats(rect: Rect2, change := {}) -> void:
	var current := {"hp":GameState.get_hero_max_hp(hid), "atk":GameState.get_hero_atk(hid),
		"def":GameState.get_hero_def(hid), "spd":GameState.get_hero_spd(hid), "crit":GameState.get_hero_crit(hid)}
	var stride := rect.size.x / 5.
	var x := rect.position.x
	var y := rect.position.y
	host._line(page, x, y, rect.size.x, 1, RULE)
	for key: String in host.STATS:
		var value := int(current[key]) + int(change.get(key, 0))
		if key == "crit":
			value = clampi(value, 0, 95)
		var delta := value - int(current[key])
		host._text(page, host.STATS[key], Rect2(x,y+4,stride,36), 24, SUB, HORIZONTAL_ALIGNMENT_CENTER)
		host._text(page, str(value), Rect2(x,y+39,stride,42), 34, MINT if delta > 0 else (LOSS if delta < 0 else PAPER), HORIZONTAL_ALIGNMENT_CENTER)
		if delta != 0:
			host._text(page, "%+d" % delta, Rect2(x,y+80,stride,34), 25, MINT if delta > 0 else LOSS, HORIZONTAL_ALIGNMENT_CENTER)
		x += stride
	if change.is_empty():
		return
	var before := [Focus.opening(current.spd), Focus.gain(current.crit), Focus.armor(current.def)]
	var after := [Focus.opening(current.spd + change.spd), Focus.gain(clampi(current.crit + change.crit, 0, 95)), Focus.armor(current.def + change.def)]
	var effects := PackedStringArray()
	for i in 3:
		var value := str(after[i]) if before[i] == after[i] else "%d→%d" % [before[i],after[i]]
		effects.append(["开场", "每击", "减伤"][i] + value)
	host._text(page, "   ".join(effects), Rect2(rect.position.x,rect.end.y,rect.size.x,46),24,MINT,HORIZONTAL_ALIGNMENT_CENTER).name = "FocusDelta"

func _forge_row(x: float, y: float, width: float) -> void:
	var plan := GameState.get_forge_iron_plan(hid)
	var iron := int(hero.weapon_level) < 5 and int(plan.iron_use) > 0
	var auto_w := 96. if iron else minf(185., width * 0.42)
	host._button(page, "Auto", "配装" if iron else "一键配装", Rect2(x,y,auto_w,90), host._auto_equip, "action", 26)
	var remaining := width - auto_w - 8.
	var start := x + auto_w + 8.
	if not iron:
		host._forge_button(page, hid, Rect2(start,y,remaining,90))
		return
	var each := floorf((remaining-8.) * 0.5)
	for i in 2:
		var cost := int(plan.full_gold) if i == 0 else int(plan.gold_cost)
		var b: Button = host._button(page, ("Forge_" if i == 0 else "IronForge_")+hid, "", Rect2(start+i*(each+8),y,each,90),
			host._forge.bind(hid,i == 1), "action")
		host._text(b, "强化" if i == 0 else "星铁强化", Rect2(0,5,each,41), 24, PAPER, HORIZONTAL_ALIGNMENT_CENTER)
		host._text(b, "%d币" % cost if i == 0 else "%d币 %d铁" % [cost,plan.iron_use], Rect2(0,46,each,37), 22, SUN, HORIZONTAL_ALIGNMENT_CENTER)
		b.disabled = GameState.gold < cost
		if b.disabled: b.modulate.a = 0.55

func _hero_art(width: float, mood := "") -> void:
	var sheet: Texture2D
	if host._active_tab=="skills" and Paths.TREES.has(hid):
		var job := Paths.current(hid)
		if job!=Paths.TREES[hid][0]:
			sheet=TacticsSpriteAnimator.job_sheet(hid,job)
	if sheet:
		host._dial(page,Vector2(width*.5,351),minf(width-28.,260.),accent)
		var preview:=preload("res://scripts/JobActionPreview.gd").new(sheet,accent)
		host._place(page,preview,Rect2(8.,204.,width-16.,339.))
		preview.mouse_filter=Control.MOUSE_FILTER_STOP
	else:
		var portrait: Texture2D = host._portrait(hid)
		if not mood.is_empty() and hid != "luna":
			var expression: Texture2D = host._load_icon("res://assets/portraits/portrait_%s_%s.png" % [hid, mood])
			if expression: portrait = expression
		var side := minf(width-16, 345)
		host._dial(page, Vector2(width/2., 390), side, accent)
		var art: TextureRect = host._portrait_image(page, portrait, Rect2((width-side)/2., 555-side, side, side), true)
		art.name = "JournalPortrait"
		host._gradient(page, Rect2(15,490,width-28,96), Color("08192300"), Color("081923ff"), true)
	host._text(page, hero.name, Rect2(30,546,width-154,69), 40, PAPER)
	host._text(page, "Lv. %d" % hero.level, Rect2(width-145,555,118,53), 30, SUN, HORIZONTAL_ALIGNMENT_RIGHT)
	host._text(page, Paths.describe(Paths.current(hid)).role if Paths.TREES.has(hid) else hero.role, Rect2(30,614,width-58,48), 26, accent)

func _journal() -> void:
	host._notes = Journal.entries(hid)
	host._note_index = host._notes.size()-1 if host._note_index < 0 else mini(host._note_index, host._notes.size()-1)
	var entry: Dictionary = host._notes[host._note_index]
	var split := floorf(w * 0.315)
	var rw := w-split-24
	_hero_art(split, entry.mood)
	_stats(Rect2(split,211,rw,85))
	host._line(page, split, 302, rw, 1, RULE)
	host._text(page, entry.title, Rect2(split,309,rw-260,82), 32, SUN).name = "JournalTitle"
	_pager(w-275,305, host._note_index,host._notes.size(),host._turn_note)
	var body: Label = host._text(page,entry.body, Rect2(split,402,rw,140), 28,PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	body.name = "JournalBody"
	body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	body.add_theme_constant_override("line_spacing", 4)
	host._text(page,"战力 %d    经验 %d / %d" % [GameState.get_hero_power(hid), hero.exp, int(hero.level)*120],
		Rect2(split,531,rw/2.+50,42), 24, SUB)
	var meta: Dictionary = GameState.EQUIPMENT_CATALOG.get(GameState.get_hero_equipped_id(hid,"weapon"), {})
	host._text(page,"%s  +%d" % [meta.get("name","未装备"),hero.weapon_level],Rect2(split+rw/2.,531,rw/2.,42), 24,SUN,HORIZONTAL_ALIGNMENT_RIGHT)
	var stride := floorf((rw+10.)/3.)
	host._forge_button(page,hid,Rect2(split,579,stride-10,88))
	host._button(page,"Skills_"+hid,"查看战技",Rect2(split+stride,579,stride-10,88),host.open_tab.bind("skills"),"action",28)
	host._button(page,"Loadout_"+hid,"查看装备",Rect2(split+2*stride,579,stride-10,88),host.open_tab.bind("equip"),"primary",28)

func _form_tree(split: float, rw: float) -> void:
	var unlocked := Paths.advanced() and Paths.unlocked(hid,Paths.TREES[hid][1])
	var note := "免费切换 · 可回退原招" if unlocked else "完成双笼救援后开放"
	host._text(page,"战技专精",Rect2(split,201,190,58),32,SUN)
	host._text(page,note,Rect2(split+192,201,rw-192,58),25,SUB,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 2:
		var id: String = Paths.TREES[hid][i+1]
		var root := Paths.describe(id)
		var child := Paths.form(id)
		var chosen: bool = Paths.active_form(hid)==Paths.FORMS[id]
		var y := 262.+i*151.
		var ink := Color("83e3ff") if i==0 else Color("ffad75")
		host._card(page,Rect2(split,y,rw,142),Color("17374a") if chosen else DEEP,ink if chosen else RULE,ink)
		host._image(page,host._load_icon(root.icon),Rect2(split+14,y+12,52,52))
		host._line(page,split+39,y+63,3,16,ink)
		host._image(page,host._load_icon(child.icon),Rect2(split+10,y+76,60,60))
		var left := split+88
		host._text(page,"%s  ›  %s   ·   %d 格" % [root.name,child.name,child.range],Rect2(left,y+2,rw-267,48),28,ink)
		host._text(page,child.desc,Rect2(left,y+49,rw-262,46),24,PAPER)
		host._text(page,root.role+"   ·   "+child.trade,Rect2(left,y+92,rw-262,44),23,SUB)
		var title := "还原" if chosen else ("专精" if unlocked else "未解锁")
		var button: Button = host._button(page,"Form_"+id,title,Rect2(split+rw-161,y+20,147,102),
			host._switch_path.bind(id,not chosen),"selected" if chosen else "action",26)
		button.disabled = not unlocked

func _skill_tree(split: float, rw: float, rift: bool) -> void:
	if host._show_forms: _form_tree(split,rw)
	else: _class_tree(split,rw)
	_ultimate(split,rw,rift)

func _class_tree(split: float, rw: float) -> void:
	var current := Paths.current(hid)
	var info := "通过石桥后可转职" if not Paths.unlocked(hid,Paths.TREES[hid][1]) else "可免费转职 · 下场战斗生效"
	if not Paths.active_form(hid).is_empty():
		info = "已专精   ·   "+Paths.form(current).name
	host._text(page,Paths.HEADINGS[hid],Rect2(split,201,218,63),32,SUN)
	host._text(page,info,Rect2(split+218,201,rw-218,63),25,SUB,HORIZONTAL_ALIGNMENT_RIGHT)
	# One shared trunk, two branches. Each row shows the exact effect before committing.
	var stem := split+26
	host._line(page,stem,308,3,193,RULE)
	for i: int in Paths.TREES[hid].size():
		var id: String = Paths.TREES[hid][i]
		var chosen := current == id
		var special := chosen and not Paths.active_form(hid).is_empty()
		var branch := Paths.describe(id)
		var ink: Color = [SUN,Color("83e3ff"),Color("ffad75")][i]
		var y := 263. + i * 96.
		var x := split if i == 0 else split+54
		if i > 0:
			host._line(page,stem,y+44,28,3,ink if chosen else RULE)
		var width := split+rw-x
		host._card(page,Rect2(x,y,width,89),Color("17374a") if chosen else DEEP,ink if chosen else RULE,ink)
		host._image(page,host._load_icon(branch.icon),Rect2(x+12,y+9,70,70))
		host._text(page,branch.name,Rect2(x+92,y+1,145,47),30,ink)
		host._text(page,branch.role,Rect2(x+92,y+44,151,41),23,SUB)
		host._text(page,branch.desc,Rect2(x+245,y+1,width-425,47),25,PAPER)
		host._text(page,branch.mastery,Rect2(x+245,y+44,width-425,41),23,MINT if branch.trained else SUB)
		var enabled := Paths.unlocked(hid,id)
		var title := "已装备" if chosen else ("转职" if enabled else "未解锁")
		if special: title = "还原"
		var button: Button = host._button(page,"Path_"+id,title,Rect2(split+rw-167,y,167,89),
			host._switch_path.bind(id),"action" if enabled else "plain",26)
		button.disabled = (chosen and not special) or not enabled
		if chosen:
			button.add_theme_color_override("font_disabled_color",ink)

func _ultimate(split: float, rw: float, rift: bool) -> void:
	var ultimate := GameState.get_hero_skills(hid)[1]
	var caption := "战技 2 SP      ·      奥义  %s   3 SP" % ultimate.name
	var hint: String = Paths.ULT_HINTS[hid]
	var icon: String = ultimate.icon
	if rift:
		icon = "res://assets/icons/bag_dragon_scale.png"
		caption = "战技 2 SP    ·    龙契替代奥义"
		hint = "缔结龙契后，任意一人可召唤古龙"
		if GameState.flags.get("dragon_pact_unlocked",false):
			caption = "战技 2 SP    ·    龙契 2 SP    每战一次"
			hint = GameState.pact_description()
	host._line(page,split,569,rw,1,RULE)
	host._image(page,host._load_icon(icon),Rect2(split+4,579,82,82))
	host._text(page,caption,Rect2(split+102,575,rw-104,47),26,SUN)
	var tip: Label = host._text(page,hint,Rect2(split+102,620,rw-104,47),24,SUB)
	if rift: tip.name = "RiftPact"

func _skills() -> void:
	var split := floorf(w * 0.285)
	var rw := w-split-20.
	_hero_art(split)
	var scene: Node = page.get_tree().current_scene
	var rift := scene.scene_file_path.ends_with("act_wilderness_frontier.tscn")
	if Paths.TREES.has(hid):
		_skill_tree(split,rw,rift)
		return
	host._text(page,Focus.describe(GameState.get_hero_spd(hid),GameState.get_hero_crit(hid),GameState.get_hero_def(hid)),
		Rect2(split,201,rw,53), 25,MINT)
	var y := 255
	for skill: Dictionary in GameState.get_hero_skills(hid):
		var ult := str(skill.cost).contains("奥义")
		var ink := SUN if ult else MINT
		host._card(page, Rect2(split,y,rw,148), DEEP, RULE, ink)
		host._image(page,host._load_icon(skill.icon), Rect2(split+18,y+19,110,110))
		host._text(page, skill.name,Rect2(split+145,y+7,rw-407,56),32,PAPER)
		host._text(page, "裂谷中不可用" if rift and ult else skill.cost, Rect2(w-265,y+8,220,54),26,ink,HORIZONTAL_ALIGNMENT_RIGHT)
		host._text(page,skill.desc, Rect2(split+145,y+61,rw-166,81),25,SUB,HORIZONTAL_ALIGNMENT_LEFT,true)
		y += 159
	var caption := "积满 100 点专注，下次攻击伤害增加 35%。治疗、奥义与龙契保留专注。"
	if rift:
		caption = "龙契代替个人奥义。缔结后，每战可由一名队员消耗 2 SP 召唤古龙。"
		if GameState.flags.get("dragon_pact_unlocked",false):
			caption = "龙契每战一次，消耗 2 SP。全队回复 %d 生命、1 SP 并获得龙威。" % (40 if GameState.flags.get("rift_beacon","")=="lantern" else 25)
	var tip: Label = host._text(page,caption,Rect2(split,577,rw,91),26,SUN,HORIZONTAL_ALIGNMENT_LEFT,true)
	if rift: tip.name = "RiftPact"

func _bag() -> void:
	var listing: Dictionary = host._bag_listing(9)
	var stride := floorf((w-295.)/4.)
	var x := 15.
	for category: String in host.CATEGORIES:
		var active: bool = host._bag_category == category
		host._button(page,"Filter_"+category,host.CATEGORIES[category],Rect2(x,106,stride-9,88),
			host._filter_bag.bind(category),"tab_active" if active else "tab",28)
		x += stride
	if listing.pages > 1:
		_pager(w-275,106,host._bag_page,listing.pages,host._turn_bag_page.bind(listing.pages))
	else:
		host._text(page,"%d 种   %d 件" % [listing.items.size(),listing.total],Rect2(w-273,106,240,88),26,SUB,HORIZONTAL_ALIGNMENT_RIGHT)
	if listing.visible.is_empty():
		host._image(page, host._load_icon("res://assets/ui/hud_icon_bag.png"), Rect2(w/2.-68,285,136,136))
		host._text(page,"暂未收集这类物品", Rect2(20,432,w-40,65),32,SUB,HORIZONTAL_ALIGNMENT_CENTER)
		return
	var split := floorf(w*0.444)
	stride = floorf((split-22.)/3.)
	for i in listing.visible.size():
		var id: String = listing.visible[i]
		var item: Dictionary = GameState.ITEM_CATALOG[id]
		var picked: bool = id == host._selected_item_id
		var cell := Rect2(15 + (i%3)*stride,207 + floorf(float(i)/3.)*155, stride-9,145)
		var b: Button = host._button(page,"Item_"+id,"",cell,host._select_item.bind(id),"selected" if picked else "row")
		host._image(b,host._load_bag_item_icon(item),Rect2(cell.size.x/2.-50,11,88,88))
		host._text(b,"×%d" % GameState.get_item_count(id),Rect2(cell.size.x-81,6,72,35),24,SUN,HORIZONTAL_ALIGNMENT_RIGHT)
		host._text(b,item.name,Rect2(3,99,cell.size.x-6,42),24,PAPER if picked else host._rarity_color(item.rarity), HORIZONTAL_ALIGNMENT_CENTER)
	var meta: Dictionary = GameState.ITEM_CATALOG[host._selected_item_id]
	var rw := w-split-15.
	var tint: Color = host._rarity_color(meta.rarity)
	host._card(page,Rect2(split,207,rw,455),DEEP,RULE,tint)
	host._image(page,host._load_bag_item_icon(meta),Rect2(split+16,217,100,100))
	host._text(page,meta.name,Rect2(split+130,214,rw-276,57),34,PAPER)
	host._text(page,host._rarity_label(meta.rarity),Rect2(w-159,214,119,57),24,tint,HORIZONTAL_ALIGNMENT_RIGHT)
	host._text(page,meta.epithet,Rect2(split+130,269,rw-144,46),24,SUN)
	host._text(page,meta.desc,Rect2(split+20,320,rw-40,99),24,PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	host._line(page,split+22,426,rw-44,1,RULE)
	for i in 2:
		var y := 430+i*65
		host._text(page,"用途" if i==0 else "来源",Rect2(split+20,y,66,64),24,SUN)
		host._text(page,meta.usage_short if i==0 else meta.obtain_short,Rect2(split+97,y,rw-113,64),23,SUB,HORIZONTAL_ALIGNMENT_LEFT,true)
	host._item_actions(page, Rect2(split+14,564,rw-28,88))
