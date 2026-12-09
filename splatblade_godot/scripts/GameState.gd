extends Node

# Persistent Global RPG State, Quest Tracker & Auto-Save / Manual Save Manager for SplatBlade (碎星远征)
# Registered as Autoload "GameState" in project.godot.

signal autosave_completed(reason: String, timestamp: String)

const SAVE_PATH: String = "user://splatblade_save.json"
const AUTOSAVE_PATH: String = "user://splatblade_autosave.json"
const AUTOSAVE_INTERVAL_SEC: float = 60.0
const AUTOSAVE_COOLDOWN_SEC: float = 2.0

const SCENE_LABELS: Dictionary = {
	"m0_border_bridge.tscn": "边境石桥",
	"act1_red_iron_town.tscn": "红铁镇",
	"act1_town_interior.tscn": "红铁镇室内",
	"act1_red_iron_mine.tscn": "红铁下层矿道",
	"act1_furnace_boss.tscn": "红铁熔炉核心",
	"act2_frostlake_village.tscn": "霜冻之湖渡口",
	"act2_frostlake_battle.tscn": "霜冻之湖冰原",
	"act_wilderness_frontier.tscn": "苍穹裂谷·野外",
	"act_wilderness_battle.tscn": "苍穹裂谷·野战",
}

var gold: int = 240
var current_scene: String = "res://scenes/world/m0_border_bridge.tscn"
var interior_id: String = ""
var town_return_pos: Vector3 = Vector3(0.6, 0.0, 2.2)
var pending_act1_battle: String = "act1_mine_rescue"
var wilderness_encounter_mode: String = "mob" # "mob" | "dragon_boss"
var wilderness_return_pos: Vector3 = Vector3(0.0, 0.0, 4.0)
var saved_hero_pos: Vector3 = Vector3.ZERO
var has_saved_hero_pos: bool = false
var autosave_enabled: bool = true
var last_autosave_time: String = ""
var _autosave_timer: float = 0.0
var _last_autosave_msec: int = -99999
var _last_tracked_scene: String = ""
var _session_started: bool = false
var pending_prologue_intro: bool = false

const ITEM_CATALOG: Dictionary = {
	"star_iron": {
		"name": "星陨铁",
		"category": "material",
		"rarity": "rare",
		"icon": "res://assets/icons/ach_perfect_forge.webp",
		"sell_price": 35,
		"desc": "红铁镇与苍穹裂谷出产的核心锻造主材，用于强化旅团武器与熔炉工艺。",
	},
	"dragon_scale": {
		"name": "古龙晶鳞",
		"category": "material",
		"rarity": "epic",
		"icon": "res://assets/icons/spell_chain_lightning.webp",
		"sell_price": 90,
		"desc": "苍穹星龙瓦尔哈拉褪落的星辉鳞片。消耗龙鳞可在背包或龙坛提升【龙契降临】等级。",
	},
	"frost_core": {
		"name": "裂谷霜晶核",
		"category": "material",
		"rarity": "rare",
		"icon": "res://assets/icons/skill_silas_chill.webp",
		"sell_price": 55,
		"desc": "凝结了极地星光的冰晶核心，可高价出售换取星币或用于高阶冰霜锻造。",
	},
	"molten_core": {
		"name": "星蚀熔核",
		"category": "material",
		"rarity": "epic",
		"icon": "res://assets/icons/skill_bram_quake.webp",
		"sell_price": 120,
		"desc": "击败精英魔物【星蚀熔岩巨像】掉落的高纯度赤铁熔核，蕴含沸腾星火，是顶级锻造与换取重金的珍稀核心。",
	},
	"stardew_vial": {
		"name": "星露回复瓶",
		"category": "consumable",
		"rarity": "common",
		"icon": "res://assets/icons/relic_stardew_vial.webp",
		"sell_price": 25,
		"desc": "米娅调配的清冽星露药剂。使用后立即恢复全队 HP 与 SP 至满状态。",
	},
	"starlight_tea": {
		"name": "星光暖茶",
		"category": "consumable",
		"rarity": "common",
		"icon": "res://assets/icons/meal_starlight_tea.webp",
		"sell_price": 20,
		"desc": "以红铁镇星莓冲泡的旅途热茶，使用后为全队恢复元气并获得 40 点旅团经验。",
	},
	"forge_roast": {
		"name": "余烬秘制烤肉",
		"category": "consumable",
		"rarity": "rare",
		"icon": "res://assets/icons/forge_roast.webp",
		"sell_price": 40,
		"desc": "大熔炉余温炙烤的厚切烤肉，使用后恢复全队状态并获得 80 点旅团经验。",
	},
	"starberry": {
		"name": "霜露星莓",
		"category": "material",
		"rarity": "common",
		"icon": "res://assets/icons/ing_starberry.webp",
		"sell_price": 15,
		"desc": "生长在边境与南岸枫林的微光浆果，微甜回甘，是旅店炖汤与炼药的常备素材。",
	},
	"astral_compass": {
		"name": "碎星远征罗盘",
		"category": "key",
		"rarity": "epic",
		"icon": "res://assets/icons/starlight_astrolabe.webp",
		"sell_price": 0,
		"desc": "艾什随身携带的古老星盘信物，能感应星辉检查点与古龙共鸣的方位。",
	},
	"red_iron_map": {
		"name": "红铁镇手绘舆图",
		"category": "key",
		"rarity": "rare",
		"icon": "res://assets/icons/ach_perfect_forge.webp",
		"sell_price": 0,
		"desc": "老铁匠巴尔多赠予的羊皮卷手绘街区图，标有红铁镇四大街区、可入室内建筑与快速传送坐标。",
	},
}

var dragon_pact_level: int = 0
var materials: Dictionary = {
	"star_iron": 2,
	"dragon_scale": 0,
	"frost_core": 0,
	"molten_core": 0,
}
var bag_items: Dictionary = {
	"stardew_vial": 3,
	"starlight_tea": 2,
	"forge_roast": 1,
	"starberry": 2,
	"astral_compass": 1,
}

var flags: Dictionary = {
	"prologue_won": false,
	"baldo_met": false,
	"red_iron_map_unlocked": false,
	"spy_ambush_cleared": false,
	"vent_swarm_cleared": false,
	"colossus_bounty_cleared": false,
	"mine_cleared": false,
	"act1_boss_cleared": false,
	"luna_met": false,
	"act2_frostlake_cleared": false,
	"dragon_pact_unlocked": false,
	"wild_dragon_defeated": false,
}

# Quest states: "available" | "active" | "ready" | "completed"
var quests: Dictionary = {}
var party: Dictionary = {}

# Subtle corner Auto-Save Toast UI
var _toast_layer: CanvasLayer
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_tween: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	reset_new_game(false)
	_build_autosave_toast()

func _process(delta: float) -> void:
	var cur: Node = get_tree().current_scene
	if cur == null:
		return
	var sf: String = cur.scene_file_path
	if sf == "":
		return

	# Detect scene changes & auto-save on entering any non-title scene
	if sf == "res://scenes/title/title_screen.tscn":
		_last_tracked_scene = sf
		_autosave_timer = 0.0
		return
	if sf != _last_tracked_scene:
		_last_tracked_scene = sf
		if sf != "res://scenes/world/m0_border_bridge.tscn":
			_session_started = true
			if _is_safe_resume_scene(sf):
				current_scene = sf
			call_deferred("_apply_saved_hero_pos_if_needed")
			call_deferred("auto_save", "切换场景")
		_autosave_timer = 0.0

	# Periodic background auto-save during active gameplay
	if autosave_enabled and _session_started:
		_autosave_timer += delta
		if _autosave_timer >= AUTOSAVE_INTERVAL_SEC:
			_autosave_timer = 0.0
			auto_save("定时自动存档")

func _is_safe_resume_scene(sf: String) -> bool:
	return sf in [
		"res://scenes/world/m0_border_bridge.tscn",
		"res://scenes/world/act1_red_iron_town.tscn",
		"res://scenes/world/act2_frostlake_village.tscn",
		"res://scenes/world/act_wilderness_frontier.tscn",
	]

func get_safe_resume_scene() -> String:
	if _is_safe_resume_scene(current_scene) and ResourceLoader.exists(current_scene):
		return current_scene
	if current_scene.contains("frostlake"):
		return "res://scenes/world/act2_frostlake_village.tscn"
	if current_scene.contains("wilderness"):
		return "res://scenes/world/act_wilderness_frontier.tscn"
	if current_scene.contains("act1"):
		return "res://scenes/world/act1_red_iron_town.tscn"
	return "res://scenes/world/m0_border_bridge.tscn"

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if autosave_enabled and _session_started:
			_capture_live_hero_pos()
			_write_save_file(AUTOSAVE_PATH, "退出自动存档", false)

func mark_session_started() -> void:
	_session_started = true

func _build_autosave_toast() -> void:
	_toast_layer = CanvasLayer.new()
	_toast_layer.layer = 40
	add_child(_toast_layer)

	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_toast_panel.offset_left = -330
	_toast_panel.offset_right = -24
	_toast_panel.offset_top = -62
	_toast_panel.offset_bottom = -20
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.05, 0.10, 0.88)
	st.border_color = Color(0.95, 0.80, 0.44, 0.84)
	st.set_border_width_all(1)
	st.set_corner_radius_all(4)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 6
	st.content_margin_bottom = 6
	_toast_panel.add_theme_stylebox_override("panel", st)
	_toast_panel.visible = false
	_toast_layer.add_child(_toast_panel)

	_toast_lbl = Label.new()
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.56, 1.0))
	_toast_lbl.add_theme_font_size_override("font_size", 15)
	if ResourceLoader.exists("res://assets/fonts/classical_serif.tres"):
		_toast_lbl.add_theme_font_override("font", load("res://assets/fonts/classical_serif.tres") as Font)
	_toast_panel.add_child(_toast_lbl)

func _show_autosave_toast(msg: String) -> void:
	if _toast_panel == null or not is_instance_valid(_toast_panel):
		return
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_lbl.text = msg
	_toast_panel.visible = true
	_toast_panel.modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.20)
	_toast_tween.tween_interval(1.65)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.35)
	_toast_tween.tween_callback(_toast_panel.hide)

func _capture_live_hero_pos() -> void:
	var cur: Node = get_tree().current_scene
	if cur == null or not _is_safe_resume_scene(cur.scene_file_path):
		has_saved_hero_pos = false
		return
	var hero: Node3D = cur.get_node_or_null("Party/HeroAsh") as Node3D
	if hero != null:
		saved_hero_pos = hero.global_position
		has_saved_hero_pos = true
	else:
		has_saved_hero_pos = false

func _apply_saved_hero_pos_if_needed() -> void:
	if not has_saved_hero_pos or interior_id != "":
		return
	var cur: Node = get_tree().current_scene
	if cur == null or not _is_safe_resume_scene(cur.scene_file_path):
		has_saved_hero_pos = false
		return
	var hero: Hd2dHeroController = cur.get_node_or_null("Party/HeroAsh") as Hd2dHeroController
	if hero != null:
		var bx: Vector2 = hero.bridge_bounds_x
		var bz: Vector2 = hero.bridge_bounds_z
		hero.global_position = Vector3(
			clampf(saved_hero_pos.x, bx.x + 0.5, bx.y - 0.5),
			0.0,
			clampf(saved_hero_pos.z, bz.x + 0.5, bz.y - 0.5)
		)
	has_saved_hero_pos = false

func reset_new_game(save_after: bool = false) -> void:
	gold = 240
	current_scene = "res://scenes/world/m0_border_bridge.tscn"
	interior_id = ""
	has_saved_hero_pos = false
	dragon_pact_level = 0
	materials = {
		"star_iron": 2,
		"dragon_scale": 0,
		"frost_core": 0,
	}
	bag_items = {
		"stardew_vial": 3,
		"starlight_tea": 2,
		"forge_roast": 1,
		"starberry": 2,
		"astral_compass": 1,
	}
	flags = {
		"prologue_won": false,
		"baldo_met": false,
		"mine_cleared": false,
		"act1_boss_cleared": false,
		"luna_met": false,
		"act2_frostlake_cleared": false,
	}
	quests = {
		"mq_mine": {
			"type": "main",
			"title": "主线 · 封锁的红铁矿道",
			"desc": "与大熔炉旁的老铁匠巴尔多交谈，随后按 [F3] 潜入下层矿道击退王庭监矿官。",
			"status": "active",
			"reward_gold": 350,
			"reward_exp": 260,
		},
		"mq_boss": {
			"type": "main",
			"title": "主线 · 熔炉深处的猎星队长",
			"desc": "矿道已通！按 [F4] 深入红铁熔炉核心，迎战王庭禁卫第一剑客【猎星队长 凯恩】。",
			"status": "available",
			"reward_gold": 600,
			"reward_exp": 420,
		},
		"mq_frostlake": {
			"type": "main",
			"title": "第二章主线 · 霜冻之湖的守林人",
			"desc": "抵达极光笼罩的霜冻之湖，与苍风游侠【露娜】会合，击退冰面上的星蚀冰灵。",
			"status": "available",
			"reward_gold": 520,
			"reward_exp": 380,
		},
		"sq_valve": {
			"type": "side",
			"title": "支线 · 遗落的黄铜气压阀",
			"desc": "帮蒸汽工匠加雷斯在西侧铁匠铺木箱旁找回掉落的黄铜气压阀。",
			"status": "available",
			"reward_gold": 150,
			"reward_exp": 80,
		},
		"sq_berry": {
			"type": "side",
			"title": "支线 · 余烬炖汤的星莓",
			"desc": "替旅店老板娘玛莎在广场西南花丛采摘一篮新鲜的霜露星莓。",
			"status": "available",
			"reward_gold": 120,
			"reward_exp": 60,
		},
		"sq_spy": {
			"type": "side",
			"title": "支线 · 王都密探的密函",
			"desc": "替铁腕统帅瓦格纳在东侧旅店木桶后搜出王都密探藏匿的蜡封密函。",
			"status": "available",
			"reward_gold": 220,
			"reward_exp": 120,
		},
	}
	party = {
		"ash": {
			"id": "ash",
			"name": "艾什",
			"role": "碎星剑士",
			"recruited": true,
			"level": 1,
			"exp": 0,
			"base_hp": 68,
			"base_atk": 18,
			"weapon_name": "碎星残剑",
			"weapon_icon": "res://assets/icons/warden_emberblade.webp",
			"weapon_level": 0,
			"relic_name": "边境护符",
			"skill_desc": "碎星斩(击退) · 奥义：星陨断空斩",
		},
		"lyra": {
			"id": "lyra",
			"name": "莱拉",
			"role": "元素术师",
			"recruited": true,
			"level": 1,
			"exp": 0,
			"base_hp": 48,
			"base_atk": 14,
			"weapon_name": "苍穹星杖",
			"weapon_icon": "res://assets/icons/starlight_astrolabe.webp",
			"weapon_level": 0,
			"relic_name": "晨星纹章",
			"skill_desc": "苍雷术(远程) · 奥义：天穹极雷葬",
		},
		"mia": {
			"id": "mia",
			"name": "米娅",
			"role": "星光咏者",
			"recruited": true,
			"level": 1,
			"exp": 0,
			"base_hp": 46,
			"base_atk": 10,
			"weapon_name": "余烬星灯",
			"weapon_icon": "res://assets/icons/relic_star_lantern_charm.webp",
			"weapon_level": 0,
			"relic_name": "星露瓶",
			"skill_desc": "星光愈合 · 奥义：星穹圣光降临",
		},
		"baldo": {
			"id": "baldo",
			"name": "巴尔多",
			"role": "重装锻造盾卫",
			"recruited": false,
			"level": 2,
			"exp": 0,
			"base_hp": 92,
			"base_atk": 17,
			"weapon_name": "红铁战锤",
			"weapon_icon": "res://assets/icons/bram_warhammer.webp",
			"weapon_level": 0,
			"relic_name": "熔炉重盾",
			"skill_desc": "裂地重锤(击退) · 奥义：熔岩锻魂破",
		},
		"luna": {
			"id": "luna",
			"name": "露娜",
			"role": "苍风游侠",
			"recruited": false,
			"level": 3,
			"exp": 0,
			"base_hp": 58,
			"base_atk": 19,
			"weapon_name": "霜林苍弓",
			"weapon_icon": "res://assets/icons/skill_lyra_bolt.webp",
			"weapon_level": 0,
			"relic_name": "雪鸮羽坠",
			"skill_desc": "贯霜长箭(远程狙击) · 奥义：苍风雪鸮星雨",
		},
	}
	if save_after:
		_session_started = true
		save_game()
		auto_save("新的远征")

func get_quest_status(qid: String) -> String:
	if not quests.has(qid):
		return "available"
	return str(quests[qid].get("status", "available"))

func set_quest_status(qid: String, new_status: String) -> void:
	if quests.has(qid):
		quests[qid]["status"] = new_status
		auto_save("任务进度")

func complete_side_quest(qid: String) -> Array[String]:
	if not quests.has(qid):
		return []
	if str(quests[qid]["status"]) == "completed":
		return []
	quests[qid]["status"] = "completed"
	var g: int = int(quests[qid].get("reward_gold", 100))
	var e: int = int(quests[qid].get("reward_exp", 50))
	return grant_battle_rewards(e, g, false)

func get_hero_max_hp(id: String) -> int:
	if not party.has(id):
		return 50
	var h: Dictionary = party[id]
	var lv: int = int(h["level"])
	var wlv: int = int(h["weapon_level"])
	return int(h["base_hp"]) + (lv - 1) * 8 + wlv * 8

func get_hero_atk(id: String) -> int:
	if not party.has(id):
		return 12
	var h: Dictionary = party[id]
	var lv: int = int(h["level"])
	var wlv: int = int(h["weapon_level"])
	return int(h["base_atk"]) + (lv - 1) * 3 + wlv * 4

func get_forge_cost(id: String) -> int:
	if not party.has(id):
		return 999
	var wlv: int = int(party[id]["weapon_level"])
	return 100 + wlv * 80

func forge_upgrade_weapon(id: String) -> bool:
	if not party.has(id):
		return false
	var wlv: int = int(party[id]["weapon_level"])
	if wlv >= 5:
		return false
	var cost: int = get_forge_cost(id)
	if gold < cost:
		return false
	gold -= cost
	party[id]["weapon_level"] = wlv + 1
	auto_save("武器锻造")
	return true

func grant_battle_rewards(exp_gain: int, gold_gain: int, recruit_baldo: bool = false, recruit_luna: bool = false) -> Array[String]:
	gold += gold_gain
	if recruit_baldo and party.has("baldo"):
		party["baldo"]["recruited"] = true
		if quests.has("mq_mine"):
			quests["mq_mine"]["status"] = "completed"
		if quests.has("mq_boss") and str(quests["mq_boss"]["status"]) == "available":
			quests["mq_boss"]["status"] = "active"
	if recruit_luna and party.has("luna"):
		party["luna"]["recruited"] = true
		if quests.has("mq_frostlake"):
			quests["mq_frostlake"]["status"] = "completed"
	var level_ups: Array[String] = []
	for id: String in party.keys():
		var h: Dictionary = party[id]
		if not bool(h["recruited"]):
			continue
		h["exp"] = int(h["exp"]) + exp_gain
		while int(h["exp"]) >= int(h["level"]) * 120:
			h["exp"] = int(h["exp"]) - int(h["level"]) * 120
			h["level"] = int(h["level"]) + 1
			level_ups.append(str(h["name"]) + " Lv." + str(h["level"]))
	auto_save("战果结算")
	return level_ups

func get_active_objective() -> String:
	if bool(flags.get("act2_frostlake_cleared", false)):
		return "第二章阶段达成：已净除霜冻之湖冰灵并招募苍风游侠露娜！可继续探索三境与强化装备。"
	if bool(flags.get("act1_boss_cleared", false)):
		return "第二章主线：按 [F5] 前往【霜冻之湖】，寻找苍风游侠露娜并调查冰湖古塔（按 [F6] 进入冰湖战棋）。"
	if bool(flags.get("mine_cleared", false)):
		return "第一幕终章：按 [F4] 深入红铁熔炉核心，迎战王庭【猎星队长 凯恩】！"
	if bool(flags.get("baldo_met", false)):
		return "主线：按 [F3] 随老铁匠巴尔多潜入红铁下层矿道，夺取高地击败王庭监矿官！"
	if bool(flags.get("prologue_won", false)):
		return "主线：前往红铁镇大熔炉旁与老铁匠巴尔多交谈（也可探索镇上支线委托）。"
	return "序章：沿边境石桥向西前进，击退王庭暗铁卫伏兵（按 B 可立即开战）。"

func get_scene_label(scene_path: String = "") -> String:
	var target: String = scene_path if scene_path != "" else current_scene
	return str(SCENE_LABELS.get(target.get_file(), "艾瑟兰大陆"))

func has_save() -> bool:
	return FileAccess.file_exists(AUTOSAVE_PATH) or FileAccess.file_exists(SAVE_PATH)

func get_latest_save_summary() -> String:
	var latest_path: String = _pick_latest_save_path()
	if latest_path == "":
		return ""
	var raw: String = FileAccess.get_file_as_string(latest_path)
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return ""
	var d: Dictionary = parsed as Dictionary
	var sc: String = str(d.get("current_scene", ""))
	var label: String = get_scene_label(sc)
	var tag: String = "自动" if latest_path == AUTOSAVE_PATH else "手动"
	return label + " · " + tag

func auto_save(reason: String = "自动存档") -> void:
	if not autosave_enabled:
		return
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_autosave_msec < int(AUTOSAVE_COOLDOWN_SEC * 1000.0):
		return
	_last_autosave_msec = now_ms
	_capture_live_hero_pos()
	_write_save_file(AUTOSAVE_PATH, reason, true)

func save_game() -> void:
	_capture_live_hero_pos()
	_write_save_file(SAVE_PATH, "手动存档", false)

func restore_full_party_status(checkpoint_name: String = "星辉检查点") -> void:
	for id: String in party.keys():
		var h: Dictionary = party[id]
		h["cur_hp"] = get_hero_max_hp(id)
		h["cur_sp"] = 4
	_capture_live_hero_pos()
	_last_autosave_msec = -99999
	_write_save_file(AUTOSAVE_PATH, "检查点：" + checkpoint_name, false)
	_show_autosave_toast("✦ " + checkpoint_name + " · 全队 HP/SP 全满 + 自动存档完成")

func get_item_count(item_id: String) -> int:
	if materials.has(item_id):
		return int(materials.get(item_id, 0))
	return int(bag_items.get(item_id, 0))

func set_item_count(item_id: String, amt: int) -> void:
	var clamped: int = maxi(0, amt)
	if materials.has(item_id):
		materials[item_id] = clamped
	else:
		bag_items[item_id] = clamped

func add_materials(gains: Dictionary) -> String:
	var parts: Array[String] = []
	for k: String in gains.keys():
		var amt: int = int(gains[k])
		if amt <= 0:
			continue
		set_item_count(k, get_item_count(k) + amt)
		var label: String = str(ITEM_CATALOG.get(k, {}).get("name", k))
		parts.append(label + "×" + str(amt))
	auto_save("素材收获")
	return "、".join(parts)

func use_bag_item(item_id: String) -> String:
	var count: int = get_item_count(item_id)
	if count <= 0:
		return "数量不足"
	if item_id == "stardew_vial":
		set_item_count(item_id, count - 1)
		restore_full_party_status("使用星露回复瓶")
		return "✓ 使用了【星露回复瓶】，全队 HP / SP 已恢复至满状态！"
	elif item_id == "starlight_tea":
		set_item_count(item_id, count - 1)
		var ups: Array[String] = grant_battle_rewards(40, 0, false, false)
		return "✓ 饮用【星光暖茶】，全队获得 +40 EXP" + ("（升级：" + "、".join(ups) + "）" if not ups.is_empty() else "！")
	elif item_id == "forge_roast":
		set_item_count(item_id, count - 1)
		restore_full_party_status("享用余烬烤肉")
		var ups: Array[String] = grant_battle_rewards(80, 0, false, false)
		return "✓ 享用【余烬秘制烤肉】，全队状态回满并获得 +80 EXP" + ("（升级：" + "、".join(ups) + "）" if not ups.is_empty() else "！")
	elif item_id == "dragon_scale":
		if upgrade_dragon_pact():
			return "🐉 消耗古龙晶鳞，【龙契降临】已强化至 Lv." + str(dragon_pact_level) + "！"
		if not bool(flags.get("dragon_pact_unlocked", false)):
			return "需先在苍穹裂谷击败苍穹星龙解锁【龙契降临】"
		var need: int = dragon_pact_level * 2
		return "龙契强化需要古龙晶鳞×" + str(need) + "（最高 Lv.5）"
	return "该物品无法直接使用"

func sell_bag_item(item_id: String) -> String:
	var meta: Dictionary = ITEM_CATALOG.get(item_id, {}) as Dictionary
	var price: int = int(meta.get("sell_price", 0))
	if price <= 0 or get_item_count(item_id) <= 0:
		return "该物品不可出售"
	set_item_count(item_id, get_item_count(item_id) - 1)
	gold += price
	auto_save("背包出售")
	return "✓ 出售【" + str(meta.get("name", item_id)) + "】×1，获得 +" + str(price) + " G！"

func unlock_dragon_pact() -> void:
	flags["dragon_pact_unlocked"] = true
	if dragon_pact_level < 1:
		dragon_pact_level = 1
	restore_full_party_status("古龙共鸣")

func upgrade_dragon_pact() -> bool:
	if not bool(flags.get("dragon_pact_unlocked", false)):
		return false
	var need: int = dragon_pact_level * 2
	if int(materials.get("dragon_scale", 0)) < need or dragon_pact_level >= 5:
		return false
	materials["dragon_scale"] = int(materials["dragon_scale"]) - need
	dragon_pact_level += 1
	auto_save("龙契强化")
	return true

func _write_save_file(path: String, reason: String, show_toast: bool) -> void:
	var ts_unix: int = int(Time.get_unix_time_from_system())
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	var ts_str: String = "%02d:%02d:%02d" % [int(dt.get("hour", 0)), int(dt.get("minute", 0)), int(dt.get("second", 0))]
	var payload: Dictionary = {
		"saved_at_unix": ts_unix,
		"saved_at_text": ts_str,
		"reason": reason,
		"gold": gold,
		"current_scene": current_scene,
		"hero_pos": [saved_hero_pos.x, saved_hero_pos.y, saved_hero_pos.z] if has_saved_hero_pos else [],
		"dragon_pact_level": dragon_pact_level,
		"materials": materials,
		"bag_items": bag_items,
		"flags": flags,
		"quests": quests,
		"party": party,
	}
	var tmp_path: String = path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()
		DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp_path), ProjectSettings.globalize_path(path))
	else:
		var fb: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if fb != null:
			fb.store_string(JSON.stringify(payload, "\t"))
			fb.close()

	if path == AUTOSAVE_PATH:
		last_autosave_time = ts_str
		autosave_completed.emit(reason, ts_str)
		if show_toast:
			_show_autosave_toast("✦ 自动存档完成（" + get_scene_label() + " · " + reason + "）")

func _pick_latest_save_path() -> String:
	var has_auto: bool = FileAccess.file_exists(AUTOSAVE_PATH)
	var has_manual: bool = FileAccess.file_exists(SAVE_PATH)
	if has_auto and has_manual:
		var t_auto: int = _read_save_unix(AUTOSAVE_PATH)
		var t_manual: int = _read_save_unix(SAVE_PATH)
		return AUTOSAVE_PATH if t_auto >= t_manual else SAVE_PATH
	if has_auto:
		return AUTOSAVE_PATH
	if has_manual:
		return SAVE_PATH
	return ""

func _read_save_unix(path: String) -> int:
	var raw: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) == TYPE_DICTIONARY:
		return int((parsed as Dictionary).get("saved_at_unix", 0))
	return 0

func load_game() -> bool:
	var path: String = _pick_latest_save_path()
	if path == "":
		return false
	var raw: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = parsed as Dictionary
	gold = int(d.get("gold", 240))
	current_scene = str(d.get("current_scene", "res://scenes/world/m0_border_bridge.tscn"))
	dragon_pact_level = int(d.get("dragon_pact_level", 0))
	if d.has("materials") and typeof(d["materials"]) == TYPE_DICTIONARY:
		for mk: String in (d["materials"] as Dictionary).keys():
			materials[mk] = int(d["materials"][mk])
	if d.has("bag_items") and typeof(d["bag_items"]) == TYPE_DICTIONARY:
		for bk: String in (d["bag_items"] as Dictionary).keys():
			bag_items[bk] = int(d["bag_items"][bk])
	if d.has("hero_pos") and typeof(d["hero_pos"]) == TYPE_ARRAY and (d["hero_pos"] as Array).size() == 3:
		var hp: Array = d["hero_pos"] as Array
		saved_hero_pos = Vector3(float(hp[0]), float(hp[1]), float(hp[2]))
		has_saved_hero_pos = true
	else:
		has_saved_hero_pos = false
	if d.has("flags") and typeof(d["flags"]) == TYPE_DICTIONARY:
		for fk: String in (d["flags"] as Dictionary).keys():
			flags[fk] = d["flags"][fk]
	if d.has("quests") and typeof(d["quests"]) == TYPE_DICTIONARY:
		for qk: String in (d["quests"] as Dictionary).keys():
			if quests.has(qk):
				quests[qk] = d["quests"][qk]
	if d.has("party") and typeof(d["party"]) == TYPE_DICTIONARY:
		for pk: String in (d["party"] as Dictionary).keys():
			party[pk] = d["party"][pk]
	_session_started = true
	return true
