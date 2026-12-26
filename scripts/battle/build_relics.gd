class_name BuildRelics
extends RefCounted
## Relics for builds that miss something; RelicRules and the rules around the sim call these.
## State of the fight is in RelicRules.build_state. No rng. Thin Ice and Grave Dust are flat
## points (RelicPoints), Blank Page is in RecipeRules. Sticky Fingers is the one that rolls sim.rng.

const SPIRIT_CALL := "res://data/hero_moves/spirit_call.tres"


static func on_start(sim: BattleSim, relics: RelicRules) -> void:
	_empty_chair(sim, relics)
	if relics.has(&"spirit_bell"):
		_spirit_bell(sim, relics)


static func _empty_chair(sim: BattleSim, relics: RelicRules) -> void:
	if not relics.has(&"empty_chair"):
		return
	var places := int(sim.counts.of(FightCounts.Kind.OPEN_PLACES, sim, null))
	if places <= 0:
		return
	var previous := sim.use_relic(relics.relic_of(&"empty_chair"))
	for i in places:
		sim.gain_block(sim.commander)
	for unit in _heroes(sim):
		relics.add_timed(sim, unit, "str", places * relics.val(&"empty_chair", "strength"), -1.0)
	sim.restore_source(previous)
	relics.flash(sim, &"empty_chair")


static func _spirit_bell(sim: BattleSim, relics: RelicRules) -> void:
	var heroes := _heroes(sim).filter(func(u: BattleUnit) -> bool: return u.is_alive())
	if heroes.is_empty() or sim.fusion_rules == null:
		return
	var previous := sim.use_relic(relics.relic_of(&"spirit_bell"))
	sim.fusion_rules.moves.call_spirits(sim.fusion_rules, sim, heroes[0], load(SPIRIT_CALL),
		int(relics.val(&"spirit_bell", "count")))
	sim.restore_source(previous)
	relics.flash(sim, &"spirit_bell")


## Turns a Spirit stays on top of its own.
static func spirit_turns(sim: BattleSim) -> int:
	var relics := sim.relic_rules
	return int(relics.val_or(&"spirit_bell", "turns")) if relics != null else 0


## Smoke Screen: the first Burn your side gives an enemy each turn.
static func on_burn(sim: BattleSim, target: BattleUnit) -> void:
	var relics := sim.relic_rules
	if relics == null or not relics.has(&"smoke_screen") or target.team != BattleSim.Team.ENEMY \
			or (sim._caster != null and sim._caster.team != BattleSim.Team.PLAYER) \
			or relics.build_state.get("smoke", 0) == sim.turn:
		return
	relics.build_state["smoke"] = sim.turn
	_you_shield(sim, relics, &"smoke_screen")


## Rain Gauge and Encore: every SKILL of a hero.
static func on_cast(sim: BattleSim, relics: RelicRules, unit: BattleUnit) -> void:
	if unit.is_commander:
		return
	if relics.has(&"rain_gauge"):
		_you_shield(sim, relics, &"rain_gauge")
	if relics.has(&"encore"):
		relics.build_state["encore"] = minf(relics.build_state.get("encore", 0.0) + relics.val(&"encore", "damage"),
			relics.val(&"encore", "max"))
		relics.flash(sim, &"encore")


## Static Cloak: after a card was counted in FightCounts.cards_this_turn.
static func on_card(sim: BattleSim) -> void:
	var relics := sim.relic_rules
	if relics == null or not relics.has(&"static_cloak") \
			or sim.counts.cards_this_turn % maxi(int(relics.val(&"static_cloak", "every")), 1) != 0:
		return
	var previous := sim.use_relic(relics.relic_of(&"static_cloak"))
	sim.gain_block(sim.commander)
	sim.restore_source(previous)
	relics.flash(sim, &"static_cloak")


## Cooling Valve: the Rage of a unit was counted down to nothing.
static func on_rage_over(sim: BattleSim, unit: BattleUnit) -> void:
	var relics := sim.relic_rules
	if relics == null or not relics.has(&"cooling_valve") or not _is_hero(unit):
		return
	var previous := sim.use_relic(relics.relic_of(&"cooling_valve"))
	sim.gain_block(unit)
	sim.restore_source(previous)
	relics.flash(sim, &"cooling_valve")


## Overflowing Cup: whether healing a full `unit` still does something.
static func takes_overheal(sim: BattleSim, unit: BattleUnit) -> bool:
	return sim.relic_rules != null and sim.relic_rules.has(&"overflowing_cup") \
		and (unit.is_commander or _is_hero(unit))


## `over` is the part of a heal that did not fit.
static func on_overheal(sim: BattleSim, target: BattleUnit, over: int) -> void:
	if over <= 0 or sim.finished or not takes_overheal(sim, target):
		return
	_shield(sim, sim.relic_rules, &"overflowing_cup", target, over)


## Deep Roots: Strength for the Regen a hero holds now (part of the relic stats).
static func stats(relics: RelicRules, unit: BattleUnit, total: Dictionary) -> void:
	if relics.has(&"deep_roots") and _is_hero(unit):
		total["str"] = float(total.get("str", 0.0)) \
			+ unit.get_status(BattleUnit.Status.REGEN) * relics.val(&"deep_roots", "strength")


static func on_regen(sim: BattleSim, unit: BattleUnit) -> void:
	var relics := sim.relic_rules
	if relics == null or not relics.has(&"deep_roots") or not _is_hero(unit):
		return
	relics.refresh(sim)
	relics.flash(sim, &"deep_roots")


## Cold Iron: Block of `target` stopped the skill that resolves now.
static func on_blocked(sim: BattleSim, target: BattleUnit) -> void:
	var relics := sim.relic_rules
	var foe := sim._caster
	if relics == null or not relics.has(&"cold_iron") or target.team != BattleSim.Team.PLAYER \
			or foe == null or foe.team != BattleSim.Team.ENEMY or not foe.is_alive():
		return
	var previous := sim.use_relic(relics.relic_of(&"cold_iron"))
	sim._caster = sim.commander
	# Statuses count down when the turn ends, so one more than it lasts.
	sim.add_status(foe, BattleUnit.Status.SLOW, int(relics.val(&"cold_iron", "turns")) + 1)
	sim._caster = foe
	sim.restore_source(previous)
	relics.flash(sim, &"cold_iron")


## Red Ledger: a card took HP of You.
static func on_hp_cost(sim: BattleSim) -> void:
	var relics := sim.relic_rules
	if relics == null or not relics.has(&"red_ledger") or sim._source.get("kind", &"") != &"spell":
		return
	var previous := sim.use_relic(relics.relic_of(&"red_ledger"))
	for unit in _heroes(sim):
		relics.add_timed(sim, unit, "str", relics.val(&"red_ledger", "strength"), -1.0)
	sim.restore_source(previous)
	relics.flash(sim, &"red_ledger")


## An enemy died, its statuses still on it: Frozen Assets pays, Avalanche and Restless Soil are only
## noted (flush()).
static func on_died(sim: BattleSim, unit: BattleUnit) -> void:
	var relics := sim.relic_rules
	if relics == null or unit.team != BattleSim.Team.ENEMY:
		return
	if relics.has(&"restless_soil") and not unit.flags.has(CallRules.CALLED):
		relics.build_state["soil"] = int(relics.build_state.get("soil", 0)) + 1
	if unit.get_status(BattleUnit.Status.SLOW) <= 0:
		return
	if relics.has(&"avalanche"):
		relics.build_state["avalanche"] = int(relics.build_state.get("avalanche", 0)) + 1
	if relics.has(&"frozen_assets") and GoldRules.pays(unit):
		_steal(sim, relics, &"frozen_assets", unit)


## A summoned unit died or faded. Last Whisper notes a Spirit once (flush()), not when the fight is over.
static func on_spirit_gone(sim: BattleSim, unit: BattleUnit) -> void:
	if not unit.flags.erase(HeroMoves.SPIRIT):
		return
	var relics := sim.relic_rules
	if relics == null or sim.finished or not relics.has(&"last_whisper"):
		return
	var whispers: Array = relics.build_state.get_or_add("whispers", [])
	whispers.append(unit.cell)


## What waits since a death: Avalanche, Last Whisper and Restless Soil, one at a time and never inside
## the handling of a death. What one of them kills or lets fade waits its turn in the same loop, which
## ends because every round needs a new death of an enemy or a Spirit, and Spirits only rise from enemies here.
static func flush(sim: BattleSim) -> void:
	var relics := sim.relic_rules
	if relics == null or relics.build_state.has("sliding") or not _is_waiting(relics):
		return
	relics.build_state["sliding"] = true
	var caster := sim._caster
	sim._caster = sim.commander
	sim.blows.open(sim)
	while _is_waiting(relics) and not sim.finished:
		if int(relics.build_state.get("avalanche", 0)) > 0:
			_slide(sim, relics)
		elif not (relics.build_state.get("whispers", []) as Array).is_empty():
			_whisper(sim, relics, (relics.build_state["whispers"] as Array).pop_front())
		else:
			_rise(sim, relics)
	sim.blows.close(sim)
	sim._caster = caster
	relics.build_state.erase("sliding")


static func _is_waiting(relics: RelicRules) -> bool:
	return int(relics.build_state.get("avalanche", 0)) > 0 or int(relics.build_state.get("soil", 0)) > 0 \
		or not (relics.build_state.get("whispers", []) as Array).is_empty()


static func _slide(sim: BattleSim, relics: RelicRules) -> void:
	relics.build_state["avalanche"] -= 1
	var slowed := sim.living(BattleSim.Team.ENEMY).filter(
		func(u: BattleUnit) -> bool: return u.get_status(BattleUnit.Status.SLOW) > 0)
	if slowed.is_empty():
		return
	var previous := sim.use_relic(relics.relic_of(&"avalanche"))
	relics.flash(sim, &"avalanche")
	for foe: BattleUnit in slowed:
		sim.relic_damage(sim.commander, foe, roundi(relics.val(&"avalanche", "damage")), CardData.Element.NEUTRAL)
	sim.restore_source(previous)


## Last Whisper: the enemy nearest to where the Spirit was.
static func _whisper(sim: BattleSim, relics: RelicRules, cell: Vector2i) -> void:
	var nearest: BattleUnit = null
	for foe in sim.living(BattleSim.Team.ENEMY):
		if not foe.flags.has("wake") \
				and (nearest == null or BattleSim._distance_sq(cell, foe.cell) < BattleSim._distance_sq(cell, nearest.cell)):
			nearest = foe
	if nearest == null:
		return
	var previous := sim.use_relic(relics.relic_of(&"last_whisper"))
	relics.flash(sim, &"last_whisper")
	sim.relic_damage(sim.commander, nearest, roundi(relics.val(&"last_whisper", "damage")), CardData.Element.NEUTRAL)
	sim.restore_source(previous)


## Restless Soil: one Spirit for one dead enemy.
static func _rise(sim: BattleSim, relics: RelicRules) -> void:
	relics.build_state["soil"] -= 1
	var previous := sim.use_relic(relics.relic_of(&"restless_soil"))
	relics.flash(sim, &"restless_soil")
	SpiritEffect.new().summon(sim, 0, sim.current_source(), CardData.Element.EARTH)
	sim.restore_source(previous)


## Sticky Fingers: a hit of your side that took HP or was stopped by Shield.
static func on_foe_hit(sim: BattleSim, source: BattleUnit, target: BattleUnit) -> void:
	var relics := sim.relic_rules
	if relics == null or not relics.has(&"sticky_fingers") or source.team != BattleSim.Team.PLAYER \
			or target.get_status(BattleUnit.Status.BLIND) <= 0 or not GoldRules.pays(target):
		return
	if not _steal(sim, relics, &"sticky_fingers", target):
		return
	if sim.rng.randi_range(1, 100) <= int(relics.val(&"sticky_fingers", "chance")):
		sim.counts.stolen_items += 1
		sim._emit("stolen_item", {"unit": target.id})


## Gold of `rule` from `unit`, up to its "max" per fight; false when that is reached.
static func _steal(sim: BattleSim, relics: RelicRules, rule: StringName, unit: BattleUnit) -> bool:
	var taken: int = relics.build_state.get(rule, 0)
	var amount := mini(int(relics.val(rule, "gold")), int(relics.val(rule, "max")) - taken)
	if amount <= 0:
		return false
	relics.build_state[rule] = taken + amount
	var previous := sim.use_relic(relics.relic_of(rule))
	sim.gold_rules.pay_relic(unit.id, amount)
	sim.restore_source(previous)
	relics.flash(sim, rule)
	return true


## Wellspring: a Water card gave a hero HP, once per hero per card.
static func on_healed(sim: BattleSim, target: BattleUnit, gained: int) -> void:
	var relics := sim.relic_rules
	if relics == null or not relics.has(&"wellspring") or gained <= 0 or sim._spell.is_empty() \
			or sim._current_element != CardData.Element.WATER or sim._source.get("kind", &"") != &"spell" \
			or not _is_hero(target):
		return
	var done: Array = sim._spell.get_or_add("welled", [])
	if done.has(target):
		return
	done.append(target)
	var previous := sim.use_relic(relics.relic_of(&"wellspring"))
	sim.add_status(target, BattleUnit.Status.REGEN, int(relics.val(&"wellspring", "regen")))
	sim.restore_source(previous)
	relics.flash(sim, &"wellspring")


## The turn ends: Shield made from here on waits until the old Shield is gone.
static func turn_ends(sim: BattleSim) -> void:
	if sim.relic_rules != null:
		sim.relic_rules.build_state["waiting"] = []


## The next turn starts: the waiting Shield is given, and Third Eye draws on top of the new hand.
static func on_turn_start(sim: BattleSim) -> void:
	var relics := sim.relic_rules
	if relics == null:
		return
	var waiting: Array = relics.build_state.get("waiting", [])
	relics.build_state.erase("waiting")
	for entry: Array in waiting:
		_shield(sim, relics, entry[0], entry[1], entry[2])
	if not relics.has(&"third_eye"):
		return
	# Crits since the last turn start: once per turn by itself.
	var crits: int = sim.counts.crits - int(relics.build_state.get("crits", 0))
	relics.build_state["crits"] = sim.counts.crits
	if crits >= int(relics.val(&"third_eye", "crits")):
		var previous := sim.use_relic(relics.relic_of(&"third_eye"))
		sim.request_draw(int(relics.val(&"third_eye", "draw")))
		sim.restore_source(previous)
		relics.flash(sim, &"third_eye")


static func _you_shield(sim: BattleSim, relics: RelicRules, rule: StringName) -> void:
	_shield(sim, relics, rule, sim.commander, PlayerHp.to_points(int(relics.val(rule, "shield"))))


## `points` are fight points: the amount is what lands, also during a reaction or a repeat.
static func _shield(sim: BattleSim, relics: RelicRules, rule: StringName, target: BattleUnit, points: int) -> void:
	if relics.build_state.has("waiting"):
		relics.build_state["waiting"].append([rule, target, points])
		return
	var reacting := sim._reacting
	var repeat := sim._repeat_factor
	sim._reacting = false
	sim._repeat_factor = 1.0
	var previous := sim.use_relic(relics.relic_of(rule))
	ShieldRules.give(sim, target, points)
	sim.restore_source(previous)
	sim._reacting = reacting
	sim._repeat_factor = repeat
	relics.flash(sim, rule)


static func _is_hero(unit: BattleUnit) -> bool:
	return unit.team == BattleSim.Team.PLAYER and not unit.is_commander and not unit.summoned \
		and not unit.companion and not unit.is_totem()


## Every hero of the fight, fallen ones too.
static func _heroes(sim: BattleSim) -> Array[BattleUnit]:
	return sim.units.filter(func(u: BattleUnit) -> bool: return _is_hero(u))
