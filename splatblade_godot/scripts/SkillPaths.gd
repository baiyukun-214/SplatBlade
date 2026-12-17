extends RefCounted
## Only a per-hero choice is serialized. The party, previews and combat snapshots
## all derive mastery from permanent events, including events from older saves.
const Sword := preload("res://scripts/SwordPaths.gd")
const TREES := {
	"ash": Sword.IDS,
	"lyra": ["bolt","chain","brand"],
	"mia": ["heal","rescue","ward"],
	"baldo": ["hammer","breach","rally"],
	"luna": ["arrow","snipe","bind"]
}
const HEADINGS := {"ash":"剑术传承","lyra":"引雷术式","mia":"星灯祷文","baldo":"锻炉战法","luna":"雪鸮箭术"}
const ULT_HINTS := {
	"ash":"跃空重击，击退主目标并溅射周围敌人",
	"lyra":"召唤落雷，逐个命中战场上的敌人",
	"mia":"恢复全队生命，每人回复 1 SP",
	"baldo":"轰击最近敌人与周围两格，击退目标",
	"luna":"霜羽落向所有敌人，冰湖可碎冰"
}

static func unlocked(hero: String, id: String) -> bool:
	if not TREES.has(hero) or id not in TREES[hero]: return false
	return id == TREES[hero][0] or GameState.flags.get("prologue_won", false) or GameState.trial_session

static func current(hero: String) -> String:
	if hero == "ash": return Sword.current()
	if not TREES.has(hero): return ""
	var id := str(GameState.party.get(hero,{}).get("battle_path",""))
	return id if unlocked(hero,id) else TREES[hero][0]

# A specialization replaces its parent action. Switching back clears only the
# selected technique, never the exploration flags that strengthen either form.
const FORMS := {
	"gale":"orbit", "ember":"hearth", "chain":"storm", "brand":"glyph",
	"rescue":"beacon", "ward":"veil", "breach":"fault", "rally":"bastion",
	"snipe":"pierce", "bind":"rime"
}

static func advanced() -> bool:
	return GameState.flags.get("mine_cleared",false) or GameState.trial_session

static func active_form(hero: String) -> String:
	var id := current(hero)
	if not advanced() or not FORMS.has(id): return ""
	var saved := str(GameState.party.get(hero,{}).get("specialization",""))
	return saved if saved == FORMS[id] else ""

static func can_prepare(hero: String) -> bool:
	if GameState.party.get(hero,{}).get("recruited",false):return true
	# The ranger fights as a guest before joining permanently at the pier.
	return hero=="luna" and GameState.flags.get("luna_met",false) and GameState.current_scene.get_file() in ["act2_frostlake_village.tscn","act2_frostlake_underbridge.tscn"]

static func select(hero: String, id: String, specialize := false) -> bool:
	if not unlocked(hero,id) or not can_prepare(hero):
		return false
	if specialize and (not advanced() or not FORMS.has(id)): return false
	var choice: String = FORMS[id] if specialize else ""
	if current(hero)==id and active_form(hero)==choice: return false
	var hero_data: Dictionary = GameState.party[hero]
	hero_data["sword_path" if hero=="ash" else "battle_path"] = id
	if specialize: hero_data.specialization = choice
	else: hero_data.erase("specialization")
	GameState.auto_save("战技专精" if specialize else "转职",true)
	return true

static func form(id: String) -> Dictionary:
	var path := describe(id)
	var trained := bool(path.trained)
	var art: String = FORMS[id]
	var amount := 0
	var title := ""
	var reach := int(path.range)
	var trade := ""
	var effect := ""
	match art:
		"orbit":
			title = "回月轮"
			reach = 2
			amount = 12 if trained else 9
			trade = "射程缩短 1 格"
			effect = "扫中目标邻格的敌人，各受 %d 伤害"%amount
		"hearth":
			title = "炉心壁"
			amount = 20 if trained else 14
			trade = "放弃自疗"
			effect = "为自己挡下次直击，减伤 %d"%amount
		"storm":
			title = "奔雷网"
			amount = 10 if trained else 7
			trade = "每跳伤害降低"
			effect = "每跳最远 3 格，最多 3 跳，各伤 %d"%amount
		"glyph":
			title = "群星雷篆"
			amount = 10 if trained else 7
			trade = "单枚雷印减弱"
			effect = "目标与邻敌各挂雷印，下击 +%d"%amount
		"beacon":
			title = "长明灯"
			amount = 18 if trained else 14
			trade = "放弃半血急救"
			effect = "治疗后护住目标，直击减伤 %d"%amount
		"veil":
			title = "天幕祷歌"
			amount = 9 if trained else 6
			trade = "护盾变薄"
			effect = "目标周围 2 格同护，直击减伤 %d"%amount
		"fault":
			title = "断层锤"
			amount = 10 if trained else 8
			trade = "破甲只生效一次"
			effect = "目标与邻敌同时破甲，下击 +%d"%amount
		"bastion":
			title = "连城盾"
			amount = 10 if trained else 7
			trade = "放弃嘲讽"
			effect = "自己与身边队友直击减伤 %d"%amount
		"pierce":
			title = "贯日箭"
			amount = 18 if trained else 14
			trade = "放弃远射加成"
			effect = "贯穿同一直线的后排，追加 %d 伤害"%amount
		"rime":
			title = "霜棘丛"
			reach = 3
			trade = "射程缩短 1 格"
			effect = "目标与邻敌禁移一轮，保留冰面"
	path.merge({"name":title, "range":reach, "amount":amount, "trade":trade,
		"desc":effect, "icon":"res://assets/icons/path_"+art+".png"},true)
	return path

static func describe(id: String) -> Dictionary:
	var shaft := GameState.depths_state
	match id:
		"bolt":
			return {"name":"苍雷术","role":"元素术师","icon":"res://assets/icons/skill_lyra_bolt.webp",
				"desc":"4 格 · 单体重雷","mastery":"冰湖可击碎目标脚下的冰","trained":true}
		"chain":
			var trained := bool(shaft.get("pipe_answered",false)) or bool(GameState.flags.get("mine_cleared",false))
			return {"name":"弧光链","role":"传电术师","icon":"res://assets/icons/path_chain.png",
				"desc":"4 格 · 跳向两名近敌","mastery":"每跳 14 伤害 · 强化" if trained else "回敲铜管 · 每跳 10→14",
				"trained":trained,"amount":14 if trained else 10,"range":4}
		"brand":
			var trained := bool(shaft.get("vent_ladder_dropped",false))
			return {"name":"蓄雷印","role":"刻印术师","icon":"res://assets/icons/path_brand.png",
				"desc":"3 格 · 下次直击 +%d" % (16 if trained else 12),
				"mastery":"通风井梯已放下 · 强化" if trained else "放下通风井梯 · 增伤 +4",
				"trained":trained,"amount":16 if trained else 12,"range":3}
		"heal":
			return {"name":"星光愈合","role":"星光咏者","icon":"res://assets/icons/skill_lyra_heal.webp",
				"desc":"3 格 · 单体强效治疗","mastery":"治疗不消耗专注","trained":true}
		"rescue":
			var trained := bool(shaft.get("tool_chest_opened",false))
			return {"name":"续命灯","role":"巡灯医师","icon":"res://assets/icons/path_rescue.png",
				"desc":"4 格 · 半血及以下 +%d" % (30 if trained else 24),
				"mastery":"工具箱已开 · 强化" if trained else "开泵房工具箱 · 急救 +6",
				"trained":trained,"amount":30 if trained else 24,"range":4}
		"ward":
			var trained := bool(shaft.get("bridge_lowered",false))
			return {"name":"护星阵","role":"守灯祭司","icon":"res://assets/icons/path_ward.png",
				"desc":"3 格 · 邻格同护 −%d" % (14 if trained else 10),
				"mastery":"吊桥已放下 · 强化" if trained else "放下井下吊桥 · 减伤 +4",
				"trained":trained,"amount":14 if trained else 10,"range":3}
		"hammer":
			return {"name":"裂地重锤","role":"锻造盾卫","icon":"res://assets/icons/skill_bram_knock.webp",
				"desc":"1 格 · 重击并击退","mastery":"击退可触发坠落","trained":true}
		"breach":
			var trained := bool(shaft.get("patrol_mastery",false) or shaft.get("lights_cut",false) or shaft.get("patrol_diverted",false))
			return {"name":"裂甲锤","role":"破阵铁卫","icon":"res://assets/icons/path_breach.png",
				"desc":"1 格 · 后两击各 +%d" % (8 if trained else 6),
				"mastery":"已学会破甲 · 强化" if trained else "推车或熄灯 · 破甲 +2",
				"trained":trained,"amount":8 if trained else 6,"range":1}
		"rally":
			var trained := bool(shaft.get("pump_drained",false))
			return {"name":"挑阵盾","role":"壁垒守卫","icon":"res://assets/icons/path_rally.png",
				"desc":"2 格 · 嘲讽并自护 %d" % (14 if trained else 10),
				"mastery":"泵房已排水 · 强化" if trained else "泵房排水 · 自护 +4",
				"trained":trained,"amount":14 if trained else 10,"range":2}
		"arrow":
			return {"name":"贯霜长箭","role":"苍风游侠","icon":"res://assets/icons/skill_kael_shot.webp",
				"desc":"4 格 · 单体强射","mastery":"冰湖可击碎目标脚下的冰","trained":true}
		"snipe":
			var trained := bool(shaft.get("frost_lantern_lit",false) or GameState.flags.get("causeway_lit",false))
			return {"name":"穿云矢","role":"雪鸮神射","icon":"res://assets/icons/path_snipe.png",
				"desc":"5 格 · 4 格起威力+%d" % (16 if trained else 12),
				"mastery":"航灯已亮 · 强化" if trained else "点亮航灯 · 威力 +4",
				"trained":trained,"amount":16 if trained else 12,"range":5}
		"bind":
			var trained := bool(shaft.get("frost_sluice_lowered",false))
			return {"name":"霜缚箭","role":"冰痕猎手","icon":"res://assets/icons/path_bind.png",
				"desc":"4 格 · 禁移不碎冰",
				"mastery":"冰洞已露出 · 威力 +6" if trained else "降下水闸 · 威力 +6",
				"trained":trained,"amount":6 if trained else 0,"range":4}
	return Sword.describe(id)

static func equipped(hero: String) -> Dictionary:
	var path := describe(current(hero)) if active_form(hero).is_empty() else form(current(hero))
	return {"name":path.name, "cost":"2◆", "icon":path.icon, "desc":path.desc}

static func prepare(unit: Dictionary) -> void:
	if unit.team != "player" or not TREES.has(unit.id): return
	var id := current(unit.id)
	if id == TREES[unit.id][0]: return
	var animator := unit.get("animator") as TacticsSpriteAnimator
	if animator: animator.equip_job(unit.id, id)
	var spec := active_form(unit.id)
	# SwordPaths already set the chapter-specific sword power and animation.
	if unit.id=="ash":
		if spec.is_empty(): return
		unit.restore = 0
	var skill := form(id) if not spec.is_empty() else describe(id)
	unit.knockback = false
	unit.spell = spec if not spec.is_empty() else id
	unit.spell_amount = skill.amount
	unit.role = skill.role
	unit.skill_name = skill.name
	unit.skill_range = skill.range
	unit.path_icon = load(skill.icon)
	# Preserve chapter-specific scaling. Each specialist trades some of the
	# original single-target power for reach or a conditional effect.
	match id:
		"chain": unit.skill_pow = maxi(1,unit.skill_pow-9)
		"brand": unit.skill_pow = maxi(1,unit.skill_pow-5)
		"rescue": unit.skill_pow = maxi(1,unit.skill_pow-10)
		"ward": unit.skill_pow = ceili(unit.skill_pow*0.5)
		"breach": unit.skill_pow = maxi(1,unit.skill_pow-5)
		"rally": unit.skill_pow = maxi(1,unit.skill_pow-8)
		"snipe": unit.skill_pow = maxi(1,unit.skill_pow-8)
		"bind": unit.skill_pow = maxi(1,unit.skill_pow-22+describe(id).amount)
