extends Node

# Persistent Global RPG State, Quest Tracker & Save/Load Manager for SplatBlade (碎星远征)
# Registered as Autoload "GameState" in project.godot.

const SAVE_PATH: String = "user://splatblade_save.json"

var gold: int = 240
var current_scene: String = "res://scenes/world/m0_border_bridge.tscn"
var interior_id: String = ""
var town_return_pos: Vector3 = Vector3(0.6, 0.0, 2.2)
var flags: Dictionary = {
	"prologue_won": false,
	"baldo_met": false,
	"mine_cleared": false,
}

# Quest states: "available" | "active" | "ready" | "completed"
var quests: Dictionary = {}
var party: Dictionary = {}

func _ready() -> void:
	reset_new_game(false)

func reset_new_game(save_after: bool = false) -> void:
	gold = 240
	current_scene = "res://scenes/world/m0_border_bridge.tscn"
	flags = {
		"prologue_won": false,
		"baldo_met": false,
		"mine_cleared": false,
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
	}
	if save_after:
		save_game()

func get_quest_status(qid: String) -> String:
	if not quests.has(qid):
		return "available"
	return str(quests[qid].get("status", "available"))

func set_quest_status(qid: String, new_status: String) -> void:
	if quests.has(qid):
		quests[qid]["status"] = new_status
		save_game()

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
	save_game()
	return true

func grant_battle_rewards(exp_gain: int, gold_gain: int, recruit_baldo: bool = false) -> Array[String]:
	gold += gold_gain
	if recruit_baldo and party.has("baldo"):
		party["baldo"]["recruited"] = true
		if quests.has("mq_mine"):
			quests["mq_mine"]["status"] = "completed"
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
	save_game()
	return level_ups

func get_active_objective() -> String:
	if bool(flags.get("mine_cleared", false)):
		return "第一幕阶段达成：已夺回红铁下层矿道并招募巴尔多！可继续完成红铁镇支线与熔炉强化。"
	if bool(flags.get("baldo_met", false)):
		return "主线：按 [F3] 随老铁匠巴尔多潜入红铁下层矿道，夺取高地击败王庭监矿官！"
	if bool(flags.get("prologue_won", false)):
		return "主线：前往红铁镇大熔炉旁与老铁匠巴尔多交谈（也可探索镇上支线委托）。"
	return "序章：沿边境石桥向西前进，击退王庭暗铁卫伏兵（按 B 可立即开战）。"

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func save_game() -> void:
	var payload: Dictionary = {
		"gold": gold,
		"current_scene": current_scene,
		"flags": flags,
		"quests": quests,
		"party": party,
	}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var raw: String = FileAccess.get_file_as_string(SAVE_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = parsed as Dictionary
	gold = int(d.get("gold", 240))
	current_scene = str(d.get("current_scene", "res://scenes/world/m0_border_bridge.tscn"))
	if d.has("flags") and typeof(d["flags"]) == TYPE_DICTIONARY:
		flags = d["flags"]
	if d.has("quests") and typeof(d["quests"]) == TYPE_DICTIONARY:
		for qk: String in d["quests"].keys():
			if quests.has(qk):
				quests[qk] = d["quests"][qk]
	if d.has("party") and typeof(d["party"]) == TYPE_DICTIONARY:
		party = d["party"]
	return true
