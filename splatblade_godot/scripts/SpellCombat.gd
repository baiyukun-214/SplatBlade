extends RefCounted

## Previews are pure. The target list is frozen before the first hit so a kill,
## stagger, ice fracture or broken dragon link cannot reroute the remaining arcs.
const Vfx := preload("res://scripts/SpellVfx.gd")

static func power(actor: Dictionary, target: Dictionary) -> int:
	var base := int(actor.skill_pow)
	if actor.get("spell") == "rescue" and target.hp*2 <= target.max_hp:
		base += int(actor.spell_amount)
	if actor.get("spell") == "snipe" and _distance(actor,target)>=4:
		base += int(actor.spell_amount)
	return base

static func _distance(a: Dictionary, b: Dictionary) -> int:
	var delta: Vector2i = (a.cell-b.cell).abs()
	return delta.x+delta.y

static func resists_control(target: Dictionary) -> bool:
	return target.get("is_boss",false) or target.get("is_dragon",false) or target.id=="warden"

# Control expires on the victim's next normal turn. A fallen guard must never
# leave the enemy without a target. Boss scripts do not need a special AI path.
static func take_control(unit: Dictionary, units: Array) -> Dictionary:
	var intent := {"target":{},"rooted":unit.has("frozen_feet")}
	if unit.has("challenge"):
		for hero: Dictionary in units:
			if hero.id==unit.challenge and hero.alive:
				intent.target = hero
				break
	unit.erase("challenge")
	unit.erase("frozen_feet")
	return intent

const RELAY := ["chain","storm"]
const ECHO := ["chain","storm","orbit","pierce"]

static func _echo(foe: Dictionary, amount: int, trial: Node) -> Dictionary:
	if trial != null and foe.get("is_dragon",false):
		amount = trial.absorb(amount)
	var hp := int(foe.hp)-int(foe.get("locked_min_hp",0))
	return {"unit":foe,"amount":clampi(amount,0,maxi(0,hp))}

static func plan(actor: Dictionary, target: Dictionary, units: Array, trial: Node = null, reach_override := -1) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not actor.has("spell") or not target.get("alive",false) or (actor.is_heal != (actor.team==target.team)):
		return result
	var amount := int(actor.spell_amount)
	result.append({"unit":target,"amount":amount})
	if actor.spell in RELAY:
		var seen := [target.id]
		var last := target
		var reach := 3 if actor.spell=="storm" else 2
		for hop in reach:
			var nearest := {}
			var best := reach+1
			for other: Dictionary in units:
				if not other.alive or other.team==actor.team or other.id in seen: continue
				var distance := _distance(last,other)
				# Spawn order breaks ties identically during preview and release.
				if distance < best:
					best = distance
					nearest = other
			if nearest.is_empty(): break
			seen.append(nearest.id)
			result.append(_echo(nearest,amount,trial))
			last = nearest
	elif actor.spell=="pierce":
		# A ray through both cell centres, including diagonals. Only cells
		# strictly beyond the aim point and inside the shot's range qualify.
		var ray: Vector2i = target.cell-actor.cell
		var limit := reach_override if reach_override>=0 else int(actor.skill_range)
		for foe: Dictionary in units:
			if not foe.alive or foe.team==actor.team or _distance(foe,actor)>limit: continue
			var tail: Vector2i = foe.cell-target.cell
			if ray.x*tail.y==ray.y*tail.x and ray.x*tail.x+ray.y*tail.y>0:
				result.append(_echo(foe,amount,trial))
		# The story's spawn order can put the farthest enemy first.
		result.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
			return _distance(actor,a.unit) < _distance(actor,b.unit)
		)
	elif actor.spell in ["hearth","bastion"]:
		result.append({"unit":actor,"amount":amount})
		if actor.spell=="bastion":
			for ally: Dictionary in units:
				if ally.alive and ally.team==actor.team and _distance(actor,ally)==1:
					result.append({"unit":ally,"amount":amount})
	elif actor.spell in ["ward","veil","glyph","fault","orbit","rime"]:
		var radius := 2 if actor.spell=="veil" else 1
		for other: Dictionary in units:
			if not other.alive or other.team!=target.team or other.id==target.id: continue
			if _distance(other,target)>radius: continue
			if actor.spell=="rime" and resists_control(other): continue
			result.append(_echo(other,amount,trial) if actor.spell=="orbit" else {"unit":other,"amount":amount})
	return result

static func summary(actor: Dictionary, targets: Array[Dictionary]) -> String:
	if targets.is_empty(): return ""
	match actor.spell:
		"orbit": return "回旋 %d 人"%targets.size()
		"pierce": return "贯穿 %d 人"%targets.size() if targets.size()>1 else "无后排"
		"hearth","beacon": return "护盾 −%d"%actor.spell_amount
		"bastion": return "护%d人 −%d"%[targets.size()-1,actor.spell_amount]
		"glyph": return "%d印 +%d"%[targets.size(),actor.spell_amount]
		"fault": return "破%d人 +%d"%[targets.size(),actor.spell_amount]
		"rime":
			var immune := resists_control(targets[0].unit)
			return ("主免 " if immune else "")+"禁移%d人"%(targets.size()-int(immune))
		"chain","storm": return "连锁 %d 人" % targets.size() if targets.size()>1 else "无近邻"
		"breach": return "破甲 +%d×2" % actor.spell_amount
		"rally": return ("免嘲讽" if resists_control(targets[0].unit) else "嘲讽")+" 护%d"%actor.spell_amount
		"snipe": return "远射 +%d"%actor.spell_amount if _distance(actor,targets[0].unit)>=4 else "近距无加成"
		"bind": return "免禁移" if resists_control(targets[0].unit) else "禁移 1 轮"
		"brand": return "下击 +%d" % actor.spell_amount
		"ward","veil": return "护%d人 −%d" % [targets.size(),actor.spell_amount]
		"rescue":
			if power(actor,targets[0].unit)>actor.skill_pow: return "急救"
	return ""

static func apply(battle: Node, actor: Dictionary, targets: Array[Dictionary]) -> void:
	if targets.is_empty(): return
	var first: Dictionary = targets[0].unit
	match actor.spell:
		"orbit","pierce":
			var start: Vector3 = first.node.global_position
			for i in range(1,targets.size()):
				var foe: Dictionary = targets[i].unit
				if not foe.alive: continue
				var goal: Vector3 = foe.node.global_position
				if actor.spell=="pierce":
					await Vfx.Sun.fire(battle._vfx,start,goal,true)
				Vfx.echo(battle._vfx,actor.spell,start,goal)
				battle._spell_echo(actor,foe,targets[i].amount)
				if actor.spell=="pierce": start = goal
		"chain","storm":
			var from: Vector3 = first.node.global_position
			for i in range(1,targets.size()):
				var foe: Dictionary = targets[i].unit
				if not foe.alive: continue
				var feet: Vector3 = foe.node.global_position
				if actor.spell=="storm": Vfx.relay(battle._vfx,from,feet)
				else: Vfx.jump(battle._vfx,from,feet)
				await battle.get_tree().create_timer(0.085).timeout
				battle._spell_echo(actor,foe,targets[i].amount)
				from = feet
		"breach","fault","bind","rime","brand","glyph":
			for link: Dictionary in targets:
				var foe: Dictionary = link.unit
				if not foe.alive: continue
				match actor.spell:
					"breach","fault":
						foe.breach_hits = 2 if actor.spell=="breach" else 1
						foe.breach_bonus = actor.spell_amount
					"bind","rime":
						if not resists_control(foe): foe.frozen_feet = true
					"brand","glyph":
						foe.thunder_mark = actor.spell_amount
				if foe.id!=first.id:
					Vfx.echo(battle._vfx,actor.spell,first.node.global_position,foe.node.global_position)
		"rally":
			if first.alive and not resists_control(first): first.challenge = actor.id
			actor.star_ward = maxi(int(actor.get("star_ward",0)),int(actor.spell_amount))
			Vfx.shield(battle._vfx,actor.node.global_position)
		"ward","veil","beacon","hearth","bastion":
			for link: Dictionary in targets:
				var ally: Dictionary = link.unit
				if ally.team!=actor.team: continue
				ally.star_ward = maxi(link.amount,int(ally.get("star_ward",0)))
				Vfx.shield(battle._vfx,ally.node.global_position,actor.spell)
	battle._spell_view.refresh(battle._units)
