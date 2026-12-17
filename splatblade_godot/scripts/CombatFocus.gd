extends RefCounted
## Per-battle equipment effects. Preview is pure. Only a connected, direct strike
## advances the attacker's focus. Scripted hazards, ultimate attacks and heals bypass it.
static func opening(speed: int) -> int:
	return clampi(speed * 3, 0, 90)

static func gain(critical: int) -> int:
	return clampi(10 + critical, 1, 100)

static func armor(defense: int) -> int:
	return maxi(0, floori(defense / 6.0))

static func prepare(unit: Dictionary) -> void:
	if unit.team != "player" or not GameState.party.has(unit.id): return
	unit.focus = opening(GameState.get_hero_spd(unit.id))
	unit.focus_gain = gain(GameState.get_hero_crit(unit.id))
	unit.armor = armor(GameState.get_hero_def(unit.id))

static func ready(unit: Dictionary) -> bool:
	return unit.has("focus") and unit.focus + unit.focus_gain >= 100

static func direct(unit: Dictionary, target: Dictionary, power: int) -> int:
	if power <= 0 or target.is_empty():
		return power
	var mitigated: int = maxi(1, power - int(target.get("armor", 0)))
	if ready(unit):
		mitigated = maxi(1, roundi(mitigated * 1.35))
	# Direct-hit effects are flat and never multiplied by crit or high ground.
	return maxi(1,mitigated + int(target.get("breach_bonus",0)) + int(target.get("thunder_mark",0)) - int(target.get("star_ward",0)))

static func consume_direct(target: Dictionary) -> void:
	target.erase("thunder_mark")
	target.erase("star_ward")
	if target.has("breach_hits"):
		target.breach_hits -= 1
		if target.breach_hits<=0:
			target.erase("breach_hits")
			target.erase("breach_bonus")

static func connect_hit(unit: Dictionary) -> bool:
	if not unit.has("focus"): return false
	var critical := ready(unit)
	unit.focus = (unit.focus + unit.focus_gain) % 100
	return critical

static func describe(speed: int, critical: int, defense: int) -> String:
	return "开场专注 %d    ·    普攻或攻击战技 +%d    ·    每次直击减伤 %d" % [opening(speed), gain(critical), armor(defense)]
