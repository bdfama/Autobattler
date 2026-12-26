class_name StatusRules
extends RefCounted
## Unit flag: the most Burn an add may leave (add_burn_capped()).
const BURN_CEILING := "burn_ceiling"

## Block, healing, statuses, stat mods, stun and cleansing.
## Static functions on the state of BattleSim; other scripts call them through it.

## Key in BattleUnit.flags: {"adds", "left"} of a Silence that Dark hits make longer.
const DARK_SILENCE := "dark_silence"


## Stuns for a number of ticks (bosses: half). Ignored while stunned or just recovered,
## and on the player.
static func stun(sim: BattleSim, target: BattleUnit, ticks: int) -> void:
	if sim.skill_rules.mirrors(sim, target):
		sim.skill_rules.note_back([&"stun", 0, float(ticks)])
		return
	if sim.finished or not target.is_alive() or target.is_commander or target.companion or target.stun_ticks > 0 or target.stun_immune_ticks > 0 \
			or target.mod_of("unstoppable") > 0.0 or target.flags.has("ashes") \
			or UnitPassives.refuse(sim, target, BattleUnit.Status.STUN):
		return
	if target.is_boss:
		ticks = int(round(ticks / 2.0))
	if ticks <= 0:
		return
	target.stun_ticks = ticks
	target.statuses[BattleUnit.Status.STUN] = ceili(ticks / float(sim.turn_ticks()))
	sim._emit("status", {"target": target.id, "status": BattleUnit.STATUS_NAMES[BattleUnit.Status.STUN],
		"stacks": ticks / float(sim.turn_ticks()),
		"text": target.status_text()})


static func _end_stun(sim: BattleSim, unit: BattleUnit) -> void:
	var left := unit.get_status(BattleUnit.Status.STUN)
	unit.statuses.erase(BattleUnit.Status.STUN)
	unit.stun_immune_ticks = BattleSim.STUN_IMMUNITY_TICKS
	sim._emit("status", {"target": unit.id, "status": BattleUnit.STATUS_NAMES[BattleUnit.Status.STUN], "stacks": -left,
		"text": unit.status_text()})


## Every source gives 1 Block at a time, up to rules.max_block.
static func gain_block(sim: BattleSim, target: BattleUnit) -> void:
	if target.companion or target.block >= sim.rules.max_block \
			or (sim.relic_rules != null and not sim.relic_rules.may_gain_block(sim, sim._caster, target)):
		return
	const amount := 1
	target.block += amount
	var giver := sim._caster if sim._caster != null else target
	giver.stats["shield"] += amount
	if giver.team == BattleSim.Team.PLAYER:
		sim._booked(giver)["shield"] += amount
	sim._emit("block", {"target": target.id, "amount": amount, "block": target.block})
	sim.legends.shared.on_block(sim, target)
	if sim.hero_rules != null:
		sim.hero_rules.share_buff(sim, target, sim.gain_block)


## Returns what did not fit (overheal).
static func heal(sim: BattleSim, target: BattleUnit, amount: int, source: BattleUnit = null) -> int:
	var tick := sim.legends.shared.take_skip()
	if target.companion or is_poisoned(target):
		return 0
	amount = sim._scaled(amount)
	if source == null:
		source = sim._caster if sim._caster != null else target
	if sim.relic_rules != null:
		amount = sim.relic_rules.heal_amount(sim, source, target, amount)
	amount = FlatHits.healed(target, amount)
	var swarm := sim.fusion_rules.swarm(target) if sim.fusion_rules != null else {}
	if not swarm.is_empty():
		amount *= 2
	var before := target.hp
	target.hp = mini(target.hp + amount, target.max_hp)
	source.stats["healing"] += target.hp - before
	if source.team == BattleSim.Team.PLAYER:
		sim._booked(source)["healing"] += target.hp - before
	sim._emit("heal", {"target": target.id, "amount": target.hp - before, "hp": target.hp})
	if not tick:
		sim.legends.shared.on_heal(sim, target, amount)
	BuildRelics.on_healed(sim, target, target.hp - before)
	var over := maxi(amount - (target.hp - before), 0)
	if sim.hero_rules != null and not sim.finished:
		sim.hero_rules.on_heal(sim, target, over, sim._ticking)
	if over > 0 and not swarm.is_empty():
		sim.fusion_rules.overheal_block(sim, swarm, target)
		return 0
	BuildRelics.on_overheal(sim, target, over)
	return over


## Whether healing this unit does anything now.
static func wants_heal(sim: BattleSim, unit: BattleUnit) -> bool:
	return not is_poisoned(unit) and (unit.hp < unit.max_hp or BuildRelics.takes_overheal(sim, unit) \
		or (sim.fusion_rules != null and not sim.fusion_rules.swarm(unit).is_empty()))


## A Poisoned unit gains no HP from anything.
static func is_poisoned(unit: BattleUnit) -> bool:
	return unit.get_status(BattleUnit.Status.POISON) > 0


## Burn that never takes `unit` above `ceiling`, whatever bonuses add to it.
static func add_burn_capped(sim: BattleSim, unit: BattleUnit, stacks: int, ceiling: int) -> void:
	unit.flags[BURN_CEILING] = ceiling
	sim.add_status(unit, BattleUnit.Status.BURN, stacks)
	unit.flags.erase(BURN_CEILING)


## `extra` Burn from a doubling effect: never above the cap, and what is above it stays.
static func double_burn(sim: BattleSim, unit: BattleUnit, extra: int) -> void:
	add_burn_capped(sim, unit, extra, maxi(BattleUnit.BURN_DOUBLE_CAP, unit.get_status(BattleUnit.Status.BURN)))


static func add_status(sim: BattleSim, target: BattleUnit, status: BattleUnit.Status, stacks: int) -> void:
	# Numbers of retired statuses do nothing.
	if target.companion or not BattleUnit.STATUS_NAMES.has(status):
		return
	# Before Block: a refused status uses none.
	if stacks > 0 and UnitPassives.refuse(sim, target, status):
		return
	if stacks > 0 and status in BattleSim.DEBUFF_STATUSES and sim.skill_rules.mirrors(sim, target):
		sim.skill_rules.note_back([&"status", status, float(stacks)])
		return
	if stacks > 0 and status in BattleSim.DEBUFF_STATUSES and sim._debuff_stopped(target):
		return
	if status == BattleUnit.Status.STUN and stacks <= 0:
		cleanse(sim, target, 0, [status] as Array[int])
		return
	# Heroes are never silenced by enemies; it weakens them instead.
	if status == BattleUnit.Status.SILENCE and stacks > 0 and target.team == BattleSim.Team.PLAYER \
			and sim._caster != null and sim._caster.team == BattleSim.Team.ENEMY:
		status = BattleUnit.Status.WEAK
	stacks = sim._scaled(stacks)
	if stacks > 0 and _immune(sim, target, status):
		return
	if sim.relic_rules != null and stacks > 0:
		stacks = sim.relic_rules.status_stacks(sim, sim._caster, target, status, stacks, sim._current_element)
		if stacks <= 0:
			return
	if stacks > 0 and (status == BattleUnit.Status.POISON
			or status == BattleUnit.Status.BURN and target.flags.has(BURN_CEILING)):
		var ceiling: int = sim.rules.max_poison if status == BattleUnit.Status.POISON else target.flags[BURN_CEILING]
		stacks = mini(stacks, ceiling - target.get_status(status))
		if stacks <= 0:
			return
	if status == BattleUnit.Status.STUN:
		stun(sim, target, stacks * sim.turn_ticks() / 2)
		return
	# Rage, Slow and Blind never add up: a second one keeps the longest.
	if stacks > 0 and status in ApplyStatusEffect.LONGEST:
		stacks = maxi(stacks - target.get_status(status), 0)
		if stacks == 0:
			return
	if stacks > 0 and status == BattleUnit.Status.SILENCE and target.get_status(status) <= 0:
		target.flags.erase(DARK_SILENCE) # Of a Silence that is over.
	target.change_status(status, stacks)
	if stacks > 0:
		if sim._caster != null:
			target.status_sources[status] = sim._caster.id
		else:
			target.status_sources.erase(status)
		if sim._source.is_empty():
			target.status_rows.erase(status)
		else:
			target.status_rows[status] = sim._source
	sim._emit("status", {"target": target.id, "status": BattleUnit.STATUS_NAMES[status], "stacks": stacks,
		"text": target.status_text()})
	sim.legends.shared.on_status(sim, target, status, stacks)
	if stacks > 0 and status == BattleUnit.Status.BURN:
		BuildRelics.on_burn(sim, target)
	elif status == BattleUnit.Status.REGEN:
		BuildRelics.on_regen(sim, target)
	if sim.hero_rules != null and stacks > 0 and not status in BattleSim.DEBUFF_STATUSES:
		sim.hero_rules.share_buff(sim, target, func(unit: BattleUnit) -> void: add_status(sim, unit, status, stacks))


## A heal by an effect, with the level bonuses of a healing spell.
static func spell_heal(sim: BattleSim, target: BattleUnit, amount: int) -> void:
	var level := sim._spell_level(CardData.SpellGroup.HEALING)
	if level >= 2 and target.hp * 2 < target.max_hp:
		amount += CardData.LEVEL_LOW_HEAL
	var first: bool = level > 0 and not sim._spell["healed"].has(target)
	if first:
		sim._spell["healed"].append(target)
		if level >= 4:
			cleanse(sim, target, 1)
	var over := heal(sim, target, amount)
	if level >= 4 and over > 0 and not target.flags.has("overheal_block"):
		# 1 Block, once per turn.
		target.flags["overheal_block"] = true
		gain_block(sim, target)
	if first and level >= 3:
		add_mod(sim, target, "level:regen", {"mend": CardData.LEVEL_MEND}, 1.0)


## Key under which an effect's stat change is renewed.
static func mod_key(sim: BattleSim, effect: Effect) -> String:
	if sim._spell.is_empty():
		return "effect:%d" % effect.get_instance_id()
	return "%s#%d" % [sim._spell["card"], sim._spell.get("index", sim._spell["effects"].find(effect))]


## A stat change for `turns` (0 = the rest of the fight). The same key only renews it.
static func add_mod(sim: BattleSim, target: BattleUnit, key: String, stats: Dictionary,
		turns: float, when: int = StatModEffect.When.ALWAYS) -> void:
	if sim.finished or not target.is_alive() or target.companion:
		return
	var harmful := false
	for stat: String in stats:
		harmful = harmful or StatModEffect.is_harmful(stat, stats[stat])
	if harmful and sim.skill_rules.mirrors(sim, target):
		sim.skill_rules.note_back([&"mod", key, stats, turns, when])
		return
	if harmful and sim._debuff_stopped(target):
		return
	var length := sim.ticks(turns)
	var entry := {"key": key, "source": sim._source, "card": sim._spell.get("card", ""), "stats": stats.duplicate(), "ticks": length,
		"until": sim.tick + length if length > 0 else BattleSim.NEVER, "when": when,
		"renew": target.team == BattleSim.Team.PLAYER and sim._spell_level(CardData.SpellGroup.BUFF) >= 4}
	var index := -1
	for i in target.mods.size():
		if target.mods[i]["key"] == key:
			index = i
	if index < 0:
		target.mods.append(entry)
		sim._emit("buff", {"target": target.id, "text": StatModEffect.stat_text(stats)})
	else:
		target.mods[index] = entry
	_refresh_mods(sim, target)
	if sim.hero_rules != null and not harmful:
		sim.hero_rules.share_buff(sim, target, func(unit: BattleUnit) -> void: add_mod(sim, unit, key, stats, turns, when))
	if harmful and not key.begins_with("level:"):
		_note_debuff(sim, target, -1, turns if turns > 0.0 else -1.0)


## Called for every status an effect applies, for the level bonuses of debuff spells.
static func note_status(sim: BattleSim, target: BattleUnit, status: int, stacks: int) -> void:
	if status in BattleSim.DEBUFF_STATUSES and target.get_status(status as BattleUnit.Status) > 0:
		var turns := float(stacks) # Timed statuses: turns.
		if status == BattleUnit.Status.STUN:
			turns = stacks / 2.0
		elif status == BattleUnit.Status.BURN:
			turns = 1.0
		_note_debuff(sim, target, status, turns)


## Level 3 of a debuff spell cuts healing while it lasts, level 4 remembers what moves on death.
static func _note_debuff(sim: BattleSim, target: BattleUnit, status: int, turns: float) -> void:
	var level := sim._spell_level(CardData.SpellGroup.DEBUFF)
	if level < 3 or target.team != BattleSim.Team.ENEMY or not target.is_alive():
		return
	var key := "level:healed:%s" % sim._spell["card"]
	var until := BattleSim.NEVER if turns < 0.0 else sim.tick + sim.ticks(turns)
	for entry in target.mods:
		if entry["key"] == key:
			until = maxi(until, entry["until"])
	add_mod(sim, target, key, {"extra_heal": -CardData.LEVEL_HEAL_CUT}, 0.0 if until == BattleSim.NEVER else float(until - sim.tick) / sim.turn_ticks())
	if level < 4:
		return
	if target.spread.get("card", "") != sim._spell["card"]:
		target.spread = {"card": sim._spell["card"], "statuses": []}
	if status >= 0 and not target.spread["statuses"].has(status):
		target.spread["statuses"].append(status)


## The card's debuffs that are still on a dying enemy jump to the nearest one, once.
static func _spread_debuffs(sim: BattleSim, unit: BattleUnit) -> void:
	if unit.spread.is_empty():
		return
	var info := unit.spread
	unit.spread = {}
	var next: BattleUnit = null
	for other in sim.living(unit.team):
		if next == null or BattleSim._distance(other.cell, unit.cell) < BattleSim._distance(next.cell, unit.cell):
			next = other
	if next == null:
		return
	# Not part of whatever killed the unit.
	var previous := [sim._reacting, sim._caster, sim._spell, sim._source]
	sim._reacting = false
	sim._caster = sim.commander
	sim._spell = {}
	for status: int in info["statuses"]:
		var stacks := unit.get_status(status as BattleUnit.Status)
		if stacks > 0:
			sim._source = unit.status_rows.get(status, {})
			add_status(sim, next, status as BattleUnit.Status, stacks)
	for entry in unit.mods:
		if entry["card"] == info["card"] and sim.tick < entry["until"]:
			next.mods = next.mods.filter(func(m: Dictionary) -> bool: return m["key"] != entry["key"])
			next.mods.append(entry.duplicate(true))
			sim._emit("buff", {"target": next.id, "text": StatModEffect.stat_text(entry["stats"])})
	_refresh_mods(sim, next)
	sim._reacting = previous[0]
	sim._caster = previous[1]
	sim._spell = previous[2]
	sim._source = previous[3]


## Level 4 of a buff spell: a kill by a buffed unit starts its duration again for everyone.
static func _renew_on_kill(sim: BattleSim, killer: BattleUnit) -> void:
	if killer == null:
		return
	var cards: Array[String] = []
	for entry in killer.mods:
		if entry["renew"]:
			cards.append(entry["card"])
	if cards.is_empty():
		return
	for unit in sim.units + ([sim.commander] as Array[BattleUnit]):
		for entry in unit.mods:
			if entry["renew"] and entry["card"] in cards and entry["ticks"] > 0:
				entry["until"] = sim.tick + entry["ticks"]


## Drops changes that ran out; a change made before step n lasts exactly its ticks.
static func _tick_mods(sim: BattleSim) -> void:
	for unit in sim.units:
		if not unit.mods.is_empty():
			_expire_mods(sim, unit)
	if not sim.commander.mods.is_empty():
		_expire_mods(sim, sim.commander)


static func _expire_mods(sim: BattleSim, unit: BattleUnit) -> void:
	unit.mods = unit.mods.filter(func(m: Dictionary) -> bool: return sim.tick <= m["until"])
	_refresh_mods(sim, unit)


## Adds up the working changes and puts the difference into the unit's fields.
static func _refresh_mods(sim: BattleSim, unit: BattleUnit) -> void:
	var total := {}
	var opening := sim.is_opening()
	for entry in unit.mods:
		if (entry["when"] == StatModEffect.When.OPENING and not opening) or (entry["when"] == StatModEffect.When.LATE and opening):
			continue
		for stat: String in entry["stats"]:
			total[stat] = float(total.get(stat, 0.0)) + float(entry["stats"][stat])
	for stat: String in ["dodge", "miss"]:
		if total.has(stat):
			total[stat] = clampf(total[stat], 0.0, 60.0)
	if total.has("taken"):
		total["taken"] = maxf(total["taken"], -60.0)
	unit.mod = total
	unit.strength += _mod_change(sim, unit, "strength", total.get("strength", 0.0))
	unit.crit_chance += _mod_change(sim, unit, "crit", total.get("crit", 0.0))


static func _mod_change(_sim: BattleSim, unit: BattleUnit, stat: String, amount: float) -> int:
	var value := int(round(amount))
	var change := value - int(unit.mod_applied.get(stat, 0))
	unit.mod_applied[stat] = value
	return change


static func _immune(_sim: BattleSim, target: BattleUnit, status: BattleUnit.Status) -> bool:
	if target.flags.has("ashes") or UnitPassives.stops(target, status):
		return true
	return target.mod_of("unstoppable") > 0.0 and status == BattleUnit.Status.STUN


static func drain_mana(sim: BattleSim, unit: BattleUnit, amount: int) -> void:
	if sim.skill_rules.mirrors(sim, unit):
		sim.skill_rules.note_back([&"drain", 0, float(amount)])
		return
	if unit.companion or unit.max_mana <= 0 or sim.finished or amount <= 0 or sim._debuff_stopped(unit):
		return
	unit.mana = maxi(unit.mana - amount, 0)
	sim._emit("mana", {"unit": unit.id, "mana": unit.mana, "max_mana": unit.max_mana})
	# A bar that is no longer full takes its skill card along.
	if sim._held.has(unit) and unit.mana < unit.max_mana:
		sim._remove_card(unit, false)


## Removes up to `count` debuffs (0 = all): statuses in `only`, or every debuff status and
## the harmful part of stat changes.
static func cleanse(sim: BattleSim, unit: BattleUnit, count: int = 0, only: Array[int] = []) -> void:
	var removed := 0
	for status: int in BattleSim.DEBUFF_STATUSES if only.is_empty() else only:
		if (count > 0 and removed >= count) \
				or unit.get_status(status as BattleUnit.Status) <= 0:
			continue
		if status == BattleUnit.Status.STUN:
			unit.stun_ticks = 0
			_end_stun(sim, unit)
		else:
			add_status(sim, unit, status as BattleUnit.Status, -unit.get_status(status as BattleUnit.Status))
		removed += 1
	if only.is_empty():
		removed += _strip_mods(sim, unit, true, count - removed if count > 0 else 0, count > 0 and removed >= count)
	if removed > 0:
		sim._emit("cleanse", {"target": unit.id, "count": removed})


## Takes the harmful (or helpful) stats out of up to `count` changes (0 = all).
static func _strip_mods(sim: BattleSim, unit: BattleUnit, harmful: bool, count: int, done: bool = false) -> int:
	var removed := 0
	for entry in unit.mods.duplicate():
		if done or (count > 0 and removed >= count):
			break
		# Gear cannot be taken away.
		if String(entry["key"]).begins_with("gear:"):
			continue
		var stats: Dictionary = entry["stats"]
		var drop := stats.keys().filter(func(stat: String) -> bool:
			return StatModEffect.is_harmful(stat, stats[stat]) == harmful and float(stats[stat]) != 0.0)
		if drop.is_empty():
			continue
		for stat: String in drop:
			stats.erase(stat)
		if stats.is_empty():
			unit.mods.erase(entry)
		removed += 1
	if removed > 0:
		_refresh_mods(sim, unit)
	return removed


static func corrupt(sim: BattleSim, target: BattleUnit, weak_turns: int) -> void:
	if sim.skill_rules.mirrors(sim, target):
		sim.skill_rules.note_back([&"corrupt", 0, float(weak_turns)])
		return
	var kinds := 0
	for status: BattleUnit.Status in [BattleUnit.Status.STRENGTH, BattleUnit.Status.REGEN, BattleUnit.Status.THORNS,
			BattleUnit.Status.RAGE]:
		if target.get_status(status) > 0:
			add_status(sim, target, status, -target.get_status(status))
			kinds += 1
	if target.block > 0:
		sim._emit("block", {"target": target.id, "amount": -target.block, "block": 0})
		target.block = 0
		kinds += 1
	if _strip_mods(sim, target, false, 0) > 0:
		kinds += 1
	if kinds > 0 and weak_turns > 0:
		add_status(sim, target, BattleUnit.Status.WEAK, kinds * weak_turns)
		note_status(sim, target, BattleUnit.Status.WEAK, kinds * weak_turns)


## Only takes the buffs away: no Weak, Shield goes too, and what gear and perks give stays. Block is one of
## the buffs, so it does not stop this.
static func strip(sim: BattleSim, target: BattleUnit) -> void:
	if sim.skill_rules.mirrors(sim, target):
		sim.skill_rules.note_back([&"corrupt", 0, 0.0])
		return
	# Timed buffs of hero skills first, so that running out later takes nothing a second time.
	for buff in target.buffs.duplicate():
		if buff["amount"] > 0:
			target.change_stat(buff["stat"], -buff["amount"])
			target.buffs.erase(buff)
	for status: BattleUnit.Status in [BattleUnit.Status.STRENGTH, BattleUnit.Status.REGEN, BattleUnit.Status.THORNS,
			BattleUnit.Status.RAGE]:
		var more := target.get_status(status) - int(target.own_statuses.get(status, 0))
		if more > 0:
			target.change_status(status, -more)
			sim._emit("status", {"target": target.id, "status": BattleUnit.STATUS_NAMES[status], "stacks": -more,
				"text": target.status_text()})
	if target.block > 0:
		sim._emit("block", {"target": target.id, "amount": -target.block, "block": 0})
		target.block = 0
	if target.shield > 0:
		sim._emit("shield", {"target": target.id, "amount": -target.shield, "shield": 0})
		target.shield = 0
	_strip_mods(sim, target, false, 0)


## The "leech" stat, HP per hit that takes HP; "leech_both" per hit given or taken that takes HP or
## Shield. You get a third of what you give or take, like of relics.
static func _mod_leech(sim: BattleSim, source: BattleUnit, target: BattleUnit, removed: int, shielded: int = 0) -> void:
	if sim._reacting or source.team == target.team or removed + shielded <= 0:
		return
	if removed > 0:
		_leech(sim, source, "leech")
	_leech(sim, source, "leech_both")
	_leech(sim, target, "leech_both")


static func _leech(sim: BattleSim, unit: BattleUnit, stat: String) -> void:
	var points := unit.mod_of(stat)
	if points <= 0.0 or not unit.is_alive():
		return
	var share := RelicRules.YOU_STEAL if unit.is_commander else 1.0
	var stored: float = unit.flags.get("mod_leech", 0.0) + points * share
	var whole := int(stored + 0.0001)
	unit.flags["mod_leech"] = stored - whole
	if whole > 0 and wants_heal(sim, unit):
		var previous_source := sim._source
		sim._source = sim._mod_source(unit, stat)
		heal(sim, unit, whole, unit)
		sim._source = previous_source


## A Dark hit of your side makes a Silence with `dark_adds` longer, as long as it lasts.
static func dark_hit(sim: BattleSim, target: BattleUnit) -> void:
	if not target.is_alive() or not target.flags.has(DARK_SILENCE) or target.get_status(BattleUnit.Status.SILENCE) <= 0:
		return
	var entry: Dictionary = target.flags[DARK_SILENCE]
	var adds: int = mini(entry["adds"], entry["left"])
	if adds <= 0:
		return
	entry["left"] -= adds
	target.change_status(BattleUnit.Status.SILENCE, adds)
	sim._emit("status", {"target": target.id, "status": BattleUnit.STATUS_NAMES[BattleUnit.Status.SILENCE], "stacks": adds,
		"text": target.status_text()})


## HP regeneration and buffs that run out, when the turn ends.
static func _tick_regen(sim: BattleSim, unit: BattleUnit) -> void:
	for buff in unit.buffs.duplicate():
		if sim.tick >= buff["until"]:
			unit.change_stat(buff["stat"], -buff["amount"])
			unit.buffs.erase(buff)
	if not unit.is_alive() or sim.finished:
		return
	var mend := unit.mod_of("mend")
	if mend > 0.0 and wants_heal(sim, unit):
		var previous_source := sim._source
		sim._source = sim._mod_source(unit, "mend")
		heal(sim, unit, maxi(roundi(mend), 1), unit)
		sim._source = previous_source
	# Regeneration in percent of max HP, then the relic points of "mend".
	var share := unit.hp_regen * maxf(1.0 + unit.bonus_of("regenp") / 100.0, 0.0)
	for entry: Array in [[maxi(int(round(unit.max_hp * share / 100.0)), 1) if share > 0.0 else 0, "regenp"],
			[roundi(unit.bonus_of("mend")), "mend"]]:
		if entry[0] > 0 and unit.is_alive() and wants_heal(sim, unit):
			var previous_source := sim._source
			sim._source = {}
			if sim.relic_rules != null and unit.bonus_of(entry[1]) != 0.0:
				sim._source = sim.relic_rules.stat_source(sim, unit, [entry[1]] as Array[String])
			heal(sim, unit, entry[0], unit)
			sim._source = previous_source


## Poison, Weak, Shock, Silence, Rage, Slow and Blind last whole turns.
static func _count_down_statuses(sim: BattleSim) -> void:
	for unit in sim._all_living():
		for timed: BattleUnit.Status in [BattleUnit.Status.WEAK, BattleUnit.Status.SHOCK, BattleUnit.Status.SILENCE,
				BattleUnit.Status.RAGE, BattleUnit.Status.SLOW, BattleUnit.Status.BLIND, BattleUnit.Status.POISON]:
			if unit.get_status(timed) > 0:
				unit.change_status(timed, -1)
				if timed == BattleUnit.Status.RAGE and unit.get_status(timed) <= 0:
					BuildRelics.on_rage_over(sim, unit)
		if unit.get_status(BattleUnit.Status.SILENCE) <= 0:
			unit.flags.erase(DARK_SILENCE)


static func is_silenced(_sim: BattleSim, unit: BattleUnit) -> bool:
	return unit.get_status(BattleUnit.Status.SILENCE) > 0


## Burn and Regen work once, when a turn ends.
static func _turn_statuses(sim: BattleSim, unit: BattleUnit) -> void:
	if not unit.is_alive() or sim.finished:
		return
	# The player is hit softer than heroes, also by damage over time.
	var factor := sim.damage_taken if unit.is_commander else 1.0
	var burn := unit.get_status(BattleUnit.Status.BURN)
	if burn > 0 and not UnitPassives.holds_burn(sim, unit):
		sim._source = unit.status_rows.get(BattleUnit.Status.BURN, {})
		sim.lose_hp(unit, WorldGrowth.dot(sim, unit, maxi(int(round(burn * BattleUnit.BURN_POWER * factor)), 1)), "Burn", sim._status_source(unit, BattleUnit.Status.BURN))
		sim._source = {}
		if unit.mod_of("endless_burn") <= 0.0 and not (sim.hero_rules != null and sim.hero_rules.burn_stays(sim, unit)):
			unit.change_status(BattleUnit.Status.BURN, -burn)
	var regen := unit.get_status(BattleUnit.Status.REGEN)
	if regen > 0 and unit.is_alive():
		sim._source = unit.status_rows.get(BattleUnit.Status.REGEN, {})
		sim.legends.shared.skip_next_heal()
		heal(sim, unit, regen * BattleUnit.REGEN_POWER, sim._status_source(unit, BattleUnit.Status.REGEN))
		sim._source = {}
		unit.change_status(BattleUnit.Status.REGEN, -1)
