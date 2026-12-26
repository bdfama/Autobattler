class_name ElementSurges
extends RefCounted
## One big effect per element, once per fight, when its count gets high enough (David only). The counts are
## those of FightCounts; the thresholds are never shown. check() runs once per tick and per card or SKILL
## played; what one surge causes is seen by the next check, never by the same one. No rng.

const RULES := {
	CardData.Element.FIRE: {"id": &"firestorm", "name": "Firestorm", "at": BattleUnit.BURN_DOUBLE_CAP}, # Burn on one enemy.
	CardData.Element.EARTH: {"id": &"overgrowth", "name": "Overgrowth", "at": 60}, # Thorns on your side.
	CardData.Element.WATER: {"id": &"deep_freeze", "name": "Deep Freeze", "at": 6, "turns": 1.0}, # Block on your side.
	CardData.Element.LIGHT: {"id": &"sunrise", "name": "Sunrise", "at": 150}, # HP healed.
	CardData.Element.DARK: {"id": &"soul_rush", "name": "Soul Rush", "at": 2}, # Enemies that Dark damage finished off, or that died Poisoned.
	CardData.Element.LIGHTNING: {"id": &"thunderhead", "name": "Thunderhead", "at": 6, # Cards in one turn.
		"damage": 24, "energy": 2, "draw": 2},
}

## Off: nothing surges (Gwyn). RunState.prepare_sim() turns it on.
var active: bool = false
var _done: Dictionary = {} ## Element -> true.
var _save_armed: bool = false ## Sunrise waits for a hero that would fall.
var _sim: WeakRef ## The sim owns this.


func _init(sim: BattleSim) -> void:
	_sim = weakref(sim)


func done(element: int) -> bool:
	return _done.has(element)


## 0..1, how near the surge of `element` is; 0 once it is done.
func closeness(element: int) -> float:
	if not active or done(element) or not RULES.has(element):
		return 0.0
	return clampf(_count(element) / float(RULES[element]["at"]), 0.0, 1.0)


func check() -> void:
	var sim: BattleSim = _sim.get_ref()
	if not active or sim.finished:
		return
	# Decided before any of them fires, so one surge never sets off another here.
	var ready := RULES.keys().filter(func(element: int) -> bool:
		return not done(element) and _count(element) >= RULES[element]["at"])
	for element: int in ready:
		if not sim.finished:
			_fire(sim, element)


## Sunrise: the hero that would fall stays, with full HP. False when it is not waiting.
func save(target: BattleUnit) -> bool:
	if not _save_armed or target.summoned or target.companion or target.is_totem():
		return false
	_save_armed = false
	var sim: BattleSim = _sim.get_ref()
	target.hp = target.max_hp
	sim.report_hp(target, RULES[CardData.Element.LIGHT]["name"], target.max_hp)
	return true


func _count(element: int) -> float:
	var sim: BattleSim = _sim.get_ref()
	var counts := sim.counts
	match element:
		CardData.Element.FIRE:
			return counts.of(FightCounts.Kind.BURN, sim, _most_burning(sim))
		CardData.Element.EARTH:
			return counts.of(FightCounts.Kind.THORNS, sim, null)
		CardData.Element.WATER:
			return counts.of(FightCounts.Kind.BLOCK, sim, null)
		CardData.Element.LIGHT:
			return counts.of(FightCounts.Kind.HEALED, sim, null)
		CardData.Element.DARK:
			return counts.dark_kills
		CardData.Element.LIGHTNING:
			return counts.of(FightCounts.Kind.CARDS, sim, null)
	return 0.0


func _most_burning(sim: BattleSim) -> BattleUnit:
	var best: BattleUnit = null
	for foe in sim.living(BattleSim.Team.ENEMY):
		if best == null or foe.get_status(BattleUnit.Status.BURN) > best.get_status(BattleUnit.Status.BURN):
			best = foe
	return best


func _fire(sim: BattleSim, element: int) -> void:
	_done[element] = true
	var rule: Dictionary = RULES[element]
	var foes := sim.living(BattleSim.Team.ENEMY)
	var source_of_burn: BattleUnit = null
	if element == CardData.Element.FIRE:
		source_of_burn = _most_burning(sim)
		foes.erase(source_of_burn)
	var targets: Array[BattleUnit] = foes
	if element == CardData.Element.LIGHT or element == CardData.Element.DARK:
		targets = sim.living(BattleSim.Team.PLAYER).filter(func(u: BattleUnit) -> bool: return not u.is_totem())
	sim._emit("surge", {"element": element, "name": rule["name"],
		"targets": targets.map(func(u: BattleUnit) -> String: return u.id)})
	var previous := [sim._source, sim._caster]
	sim._source = FightSources.source(&"surge", rule["id"], rule["name"], sim.commander)
	sim._caster = sim.commander
	match element:
		CardData.Element.FIRE:
			var burn := source_of_burn.get_status(BattleUnit.Status.BURN)
			for foe in foes:
				sim.add_status(foe, BattleUnit.Status.BURN, burn)
		CardData.Element.EARTH:
			var thorns := int(_count(element)) * BattleUnit.THORNS_POWER
			for foe in foes:
				sim.relic_damage(sim.commander, foe, WorldGrowth.dot(sim, foe, thorns), element)
		CardData.Element.WATER:
			for foe in foes:
				sim.stun(foe, sim.ticks(rule["turns"])) # stun() halves it for bosses.
		CardData.Element.LIGHT:
			_save_armed = true
		CardData.Element.DARK:
			for hero in sim.skill_rules.callable_heroes(sim):
				sim.skill_rules.ready_skill(sim, hero)
		CardData.Element.LIGHTNING:
			for foe in foes:
				sim.relic_damage(sim.commander, foe, roundi(rule["damage"] * sim.card_power), element)
			sim.request_energy(rule["energy"])
			sim.request_draw(rule["draw"])
	sim._source = previous[0]
	sim._caster = previous[1]
