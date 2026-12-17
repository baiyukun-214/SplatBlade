extends RefCounted
## Persist only the path id. Mastery follows permanent discoveries in the shaft.
## A combatant takes one snapshot on spawn, shared by aiming, damage and VFX.
const IDS := ["star", "gale", "ember"]
const GALE_ICON := preload("res://assets/icons/skill_silas_step.webp")
const EMBER_ICON := preload("res://assets/icons/warden_emberblade.webp")

static func unlocked(id: String) -> bool:
	return id == "star" or (id in IDS and (GameState.flags.get("prologue_won", false) or GameState.trial_session))

static func current() -> String:
	var id := str(GameState.party.get("ash", {}).get("sword_path", "star"))
	return id if unlocked(id) else "star"

static func select(id: String) -> bool:
	if not unlocked(id) or current() == id or not GameState.party.has("ash"):
		return false
	GameState.party.ash.sword_path = id
	GameState.party.ash.erase("specialization")
	GameState.auto_save("转职", true)
	return true

static func describe(id: String) -> Dictionary:
	var shaft := GameState.depths_state
	match id:
		"gale":
			var trained := bool(shaft.get("roster_read", false))
			return {"role":"逐风剑客", "name":"弦月斩", "icon":GALE_ICON.resource_path,
				"desc":"射程 3 格 · 剑气不击退", "mastery":"已读班表 · 威力 +4" if trained else "查阅井下班表 · 威力 +4",
				"range":3, "bonus":4 if trained else 0, "restore":0, "trained":trained}
		"ember":
			var trained := bool(shaft.get("fitter_safe", false))
			return {"role":"守炉骑士", "name":"薪火斩", "icon":EMBER_ICON.resource_path,
				"desc":"近战不击退 · 自疗 %d" % (16 if trained else 10), "mastery":"已救修工 · 自疗 +6" if trained else "救出修工 · 自疗 +6",
				"range":1, "bonus":4, "restore":16 if trained else 10, "trained":trained}
	return {"role":"碎星剑士", "name":"碎星斩", "icon":"res://assets/icons/skill_ash_slash.webp",
		"desc":"近战重击 · 击退 1 格", "mastery":"推开凯恩可破印", "trained":true}

static func prepare(unit: Dictionary) -> void:
	if unit.id != "ash" or unit.team != "player":
		return
	var id := current()
	if id == "star":
		return
	var branch := describe(id)
	unit.sword_path = id
	unit.role = branch.role
	unit.skill_name = branch.name
	unit.skill_range = branch.range
	unit.skill_pow = int(unit.atk_dmg) + int(branch.bonus)
	unit.knockback = false
	unit.restore = branch.restore
	unit.path_icon = GALE_ICON if id == "gale" else EMBER_ICON

static func recovery(unit: Dictionary) -> int:
	return clampi(int(unit.get("restore", 0)), 0, maxi(0, int(unit.max_hp) - int(unit.hp)))

static func forecast(unit: Dictionary) -> String:
	return "自疗 +%d" % recovery(unit) if unit.get("restore",0) > 0 else ""

static func on_hit(battle: Node, unit: Dictionary) -> void:
	var heal := recovery(unit)
	if heal > 0:
		unit.hp += heal
		battle._update_hp_bar(unit)
		battle._spawn_floating_text(unit.node.global_position + Vector3.UP*1.72, "+%d" % heal, Color("87ffbd"))
