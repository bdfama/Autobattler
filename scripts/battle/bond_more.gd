class_name BondMore
extends RefCounted
## The second batch of bond skills, a helper of BondRules: only static functions; the state stays
## in the BondRules that is passed in (lasting effects in `_active`, High Tide's `record`).

const KINDS: Array[StringName] = [&"spare", &"cold", &"waltz", &"minds", &"throttle", &"breath", &"fox", &"blind", &"tall"]
const THROTTLE_CAP := 150.0
const FOX_GAP := BattleSim.TICKS_PER_SECOND


static func cast(bonds: BondRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var data: BondData = made["data"]
	var seconds := data.value("seconds")
	match data.id:
		&"bloom_engine":
			_spare_parts(bonds, sim, made)
		&"cryo_frame":
			bonds._announce(sim, made, [unit], [unit.cell], seconds)
			bonds._last(sim, made, &"cold", seconds)["frozen"] = {}
		&"gloomorchid":
			_waltz(bonds, sim, made)
		&"gravemind_unit":
			_two_minds(bonds, sim, made)
		&"hellcoil":
			bonds._announce(sim, made, [unit], [unit.cell], seconds)
			bonds._last(sim, made, &"throttle", seconds)["stacks"] = 0
		&"lumenleaf":
			_ovation(bonds, sim, made)
		&"nightivy":
			_one_breath(bonds, sim, made)
		&"sporeveil":
			bonds._announce(sim, made, [unit], [unit.cell], seconds)
			var fox := bonds._last(sim, made, &"fox", seconds)
			fox["left"] = int(data.value("count"))
			fox["queue"] = []
			fox["struck"] = {} ## Enemy id -> tick of its last charge.
		&"stormpiercer":
			bonds._announce(sim, made, [unit], [unit.cell], seconds)
			bonds._last(sim, made, &"blind", seconds)
		&"tidebloom":
			_high_tide(bonds, sim, made)
		&"titan_relay":
			_stand_tall(bonds, sim, made)
		&"voltstrider":
			bonds._announce(sim, made, [unit], [unit.cell], 0.0)
			sim.request_draw(int(data.value("cards")))
			sim.request_energy(int(data.value("energy")))


static func _spare_parts(bonds: BondRules, sim: BattleSim, made: Dictionary) -> void:
	var seconds: float = made["data"].value("seconds")
	var heroes := sim.living(BattleSim.Team.PLAYER)
	bonds._announce(sim, made, heroes, bonds._cells(heroes), seconds)
	var holders: Array[BattleUnit] = heroes.duplicate()
	holders.append(sim.commander)
	var given: Dictionary = {}
	for holder in holders:
		var before := holder.block
		sim.gain_block(holder, bonds._amount(made, "shield_power"))
		given[holder] = holder.block - before
	bonds._last(sim, made, &"spare", seconds)["given"] = given


static func _waltz(bonds: BondRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var foes := bonds._strongest(sim, 1)
	var seconds: float = made["data"].value("seconds")
	if not foes.is_empty() and foes[0].is_boss:
		seconds /= 2.0
	bonds._announce(sim, made, foes, bonds._cells(foes), seconds)
	var effect := bonds._last(sim, made, &"waltz", 0.0 if foes.is_empty() else seconds)
	effect["foe"] = null if foes.is_empty() else foes[0]
	if foes.is_empty():
		return
	for dancer: BattleUnit in [unit, foes[0]]:
		dancer.flags["wake"] = effect["until"]
		dancer.target = null


static func _two_minds(bonds: BondRules, sim: BattleSim, made: Dictionary) -> void:
	var seconds: float = made["data"].value("seconds")
	var foes := bonds._strongest(sim, 2)
	bonds._announce(sim, made, foes, bonds._cells(foes), seconds)
	var effect := bonds._last(sim, made, &"minds", seconds)
	var minds: Dictionary = {} ## Enemy -> tick it is itself again.
	var last := sim.tick
	for foe in foes:
		var length := seconds / 2.0 if foe.is_boss else seconds
		minds[foe] = sim.tick + int(round(length * BattleSim.TICKS_PER_SECOND))
		last = maxi(last, minds[foe])
	effect["minds"] = minds
	effect["until"] = last


static func _ovation(bonds: BondRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var percent: float = made["data"].value("mana")
	var filled: Array[BattleUnit] = []
	for hero in sim.living(BattleSim.Team.PLAYER):
		if hero != unit and hero.max_mana > 0 and hero.mana < hero.max_mana and not sim.is_holding(hero):
			filled.append(hero)
	bonds._announce(sim, made, filled, bonds._cells(filled), 0.0)
	for hero in filled:
		var amount := int(round(hero.max_mana * percent / 100.0))
		# Held skill cards may fill up; else the bar stops just short, so nothing casts here.
		if sim.hold_skills and hero.mana + amount >= hero.max_mana and not sim.next_cast(hero).is_empty():
			sim.gain_mana(hero, hero.max_mana - hero.mana)
			if sim.is_holding(hero):
				continue
		sim.add_mana(hero, amount)


static func _one_breath(bonds: BondRules, sim: BattleSim, made: Dictionary) -> void:
	var seconds: float = made["data"].value("seconds")
	var foes := bonds._open_foes(sim)
	bonds._announce(sim, made, foes, bonds._cells(foes), seconds)
	var effect := bonds._last(sim, made, &"breath", seconds)
	effect["start"] = sim.tick
	effect["fired"] = 0
	for foe in foes:
		sim.stun(foe, int(round(seconds * BattleSim.TICKS_PER_SECOND)))


static func _high_tide(bonds: BondRules, sim: BattleSim, made: Dictionary) -> void:
	var heroes := sim.living(BattleSim.Team.PLAYER)
	bonds._announce(sim, made, heroes, bonds._cells(heroes), 0.0)
	var from := sim.tick - int(round(made["data"].value("seconds") * BattleSim.TICKS_PER_SECOND))
	var holders: Array[BattleUnit] = heroes.duplicate()
	holders.append(sim.commander)
	for holder in holders:
		var best := holder.hp
		for sample: Array in bonds.record.get(holder, []):
			if sample[0] >= from:
				best = maxi(best, sample[1])
		best = mini(best, holder.max_hp)
		if best > holder.hp:
			sim.heal(holder, best - holder.hp, made["unit"])


static func _stand_tall(bonds: BondRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var seconds: float = made["data"].value("seconds")
	var more: float = made["data"].value("more")
	bonds._announce(sim, made, [unit], [unit.cell], seconds)
	var effect := bonds._last(sim, made, &"tall", seconds)
	effect["added"] = int(round(unit.attack * more / 100.0))
	unit.attack += int(effect["added"])
	sim._emit("buff", {"target": unit.id, "text": "+%d%% Attack" % int(more)})


## High Tide: the HP of your side once per second.
static func note(bonds: BondRules, sim: BattleSim) -> void:
	var holders: Array[BattleUnit] = sim.living(BattleSim.Team.PLAYER)
	holders.append(sim.commander)
	for holder in holders:
		var samples: Array = bonds.record.get_or_add(holder, [])
		samples.append([sim.tick, holder.hp])
		if samples.size() > bonds.record_size:
			samples.pop_front()


## One tick of a lasting effect of this batch.
static func tick(bonds: BondRules, sim: BattleSim, effect: Dictionary) -> void:
	match effect["kind"]:
		&"minds":
			if sim.tick >= effect["next"]:
				effect["next"] += BattleSim.TICKS_PER_SECOND
				_quarrel(bonds, sim, effect)
			var minds: Dictionary = effect["minds"]
			if not minds.keys().any(func(u: BattleUnit) -> bool: return u.is_alive()):
				bonds._end(sim, effect)
		&"breath":
			_arrows(bonds, sim, effect)
		&"fox":
			_foxes(bonds, sim, effect)
			if effect["left"] <= 0 and effect["queue"].is_empty():
				bonds._end(sim, effect)
	if sim.tick >= effect["until"]:
		bonds._end(sim, effect)


static func _quarrel(bonds: BondRules, sim: BattleSim, effect: Dictionary) -> void:
	var made: Dictionary = effect["cast"]
	var minds: Dictionary = effect["minds"]
	var percent: float = made["data"].value("percent")
	# All amounts first, so both hit at the same time.
	var hits: Array = []
	for foe: BattleUnit in minds:
		if not foe.is_alive() or sim.tick > minds[foe] or foe.flags.has("wake"):
			continue
		var other := foe
		for partner: BattleUnit in minds:
			if partner != foe and partner.is_alive():
				other = partner
		hits.append([foe, maxi(int(round(other.attack * percent / 100.0)), 1), int(other.element)])
	if hits.is_empty():
		return
	var targets := hits.map(func(h: Array) -> BattleUnit: return h[0])
	var previous := bonds._enter(sim, made)
	bonds._strike(sim, made, targets, bonds._cells(targets))
	for hit: Array in hits:
		made["reacted"] = sim.isolated_hit(made["unit"], hit[0], hit[1], hit[2], false, made["source"],
			made["reacted"], false)
	bonds._leave(sim, previous)


static func _arrows(bonds: BondRules, sim: BattleSim, effect: Dictionary) -> void:
	var made: Dictionary = effect["cast"]
	var count := int(made["data"].value("arrows"))
	var length: int = effect["until"] - effect["start"]
	while effect["fired"] < count and not sim.finished \
			and sim.tick >= effect["start"] + (effect["fired"] + 1) * length / count:
		effect["fired"] += 1
		var prey: BattleUnit = null
		for foe in bonds._open_foes(sim):
			if prey == null or foe.hp < prey.hp:
				prey = foe
		if prey == null:
			continue
		var previous := bonds._enter(sim, made)
		bonds._strike(sim, made, [prey], [prey.cell])
		bonds._hit(sim, made, [prey], bonds._amount(made, "damage_power"))
		bonds._leave(sim, previous)


## The queued strikes of Fox Fire: one tick after the hit, so nothing nests.
static func _foxes(bonds: BondRules, sim: BattleSim, effect: Dictionary) -> void:
	var made: Dictionary = effect["cast"]
	var queue: Array = effect["queue"]
	while not queue.is_empty() and not sim.finished:
		var foe: BattleUnit = queue.pop_front()
		if not foe.is_alive() or foe.flags.has("wake"):
			continue
		var previous := bonds._enter(sim, made)
		bonds._strike(sim, made, [foe], [foe.cell])
		bonds._hit(sim, made, [foe], bonds._amount(made, "damage_power"))
		bonds._leave(sim, previous)


## An effect of this batch is over (or its hero fell); `bond_end` follows.
static func end(bonds: BondRules, sim: BattleSim, effect: Dictionary) -> void:
	var made: Dictionary = effect["cast"]
	var unit: BattleUnit = effect["unit"]
	match effect["kind"]:
		&"spare":
			var given: Dictionary = effect["given"]
			for holder: BattleUnit in given:
				var left := mini(holder.block, given[holder])
				if not holder.is_alive() or left <= 0:
					continue
				holder.block -= left
				sim._emit("block", {"target": holder.id, "amount": -left, "block": holder.block})
				sim.heal(holder, left, unit)
		&"waltz":
			var foe: BattleUnit = effect["foe"]
			if foe == null:
				return
			for dancer: BattleUnit in [unit, foe]:
				if int(dancer.flags.get("wake", 0)) <= effect["until"]:
					dancer.flags.erase("wake")
			if foe.is_alive():
				bonds._strike(sim, made, [foe], [foe.cell])
				bonds._hit(sim, made, [foe], bonds._amount(made, "damage_power"))
		&"tall":
			unit.attack -= int(effect["added"])


## Whether Two Minds keeps this enemy busy: it does not move, attack your side or gain mana.
static func entranced(bonds: BondRules, sim: BattleSim, unit: BattleUnit) -> bool:
	var effect := bonds._of(&"minds")
	return not effect.is_empty() and sim.tick < int(effect["minds"].get(unit, 0))


## An enemy hits You or a hero: Cold Front and Fox Fire answer.
static func struck(bonds: BondRules, sim: BattleSim, source: BattleUnit) -> void:
	if not source.is_alive():
		return
	var cold := bonds._of(&"cold")
	if not cold.is_empty() and not cold["frozen"].has(source):
		var made: Dictionary = cold["cast"]
		sim.stun(source, int(round(made["data"].value("freeze") * BattleSim.TICKS_PER_SECOND)))
		if source.stun_ticks > 0:
			cold["frozen"][source] = true
			bonds._strike(sim, made, [source], [source.cell])
	var fox := bonds._of(&"fox")
	if not fox.is_empty() and fox["left"] > 0 and sim.tick - int(fox["struck"].get(source.id, -FOX_GAP)) >= FOX_GAP:
		fox["struck"][source.id] = sim.tick
		fox["left"] -= 1
		fox["queue"].append(source)


## Cover My Blind Side: its basic attacks always crit.
static func crits(bonds: BondRules, source: BattleUnit) -> bool:
	var blind := bonds._of(&"blind")
	return not blind.is_empty() and blind["unit"] == source


## A basic attack of the hero landed: Full Throttle, Cover My Blind Side, Stand Tall.
static func after_attack(bonds: BondRules, sim: BattleSim, unit: BattleUnit, foe: BattleUnit, strength: int) -> void:
	var throttle := bonds._of(&"throttle")
	if not throttle.is_empty() and throttle["unit"] == unit:
		throttle["stacks"] += 1
		var faster := minf(throttle["stacks"] * throttle["cast"]["data"].value("step"), THROTTLE_CAP)
		unit.attack_cooldown = mini(unit.attack_cooldown,
			maxi(int(round(sim._attack_interval(unit) / (1.0 + faster / 100.0))), 1))
	var blind := bonds._of(&"blind")
	if not blind.is_empty() and blind["unit"] == unit:
		var other: BattleUnit = null
		for enemy in bonds._open_foes(sim):
			if enemy != foe and (other == null
					or BattleSim.cells_apart(enemy.cell, foe.cell) < BattleSim.cells_apart(other.cell, foe.cell)):
				other = enemy
		if other != null:
			var share: float = blind["cast"]["data"].value("share")
			_also_hit(bonds, sim, blind["cast"], [other], maxi(int(round(strength * share / 100.0)), 1))
	var tall := bonds._of(&"tall")
	if not tall.is_empty() and tall["unit"] == unit:
		var near := bonds._open_foes(sim).filter(func(u: BattleUnit) -> bool:
			return u != foe and BattleSim.cells_apart(u.cell, foe.cell) <= 1)
		if not near.is_empty():
			_also_hit(bonds, sim, tall["cast"], near, strength)


## Extra physical shots like a basic attack, credited to the bond; one reaction per cast.
static func _also_hit(bonds: BondRules, sim: BattleSim, made: Dictionary, foes: Array, amount: int) -> void:
	if sim.finished:
		return
	var previous := bonds._enter(sim, made)
	var reacting := [sim._in_hero_skill, sim._skill_reacted]
	sim._magic = false
	sim._current_element = -1
	sim._in_hero_skill = true
	sim._skill_reacted = made["reacted"]
	bonds._strike(sim, made, foes, bonds._cells(foes))
	for foe: BattleUnit in foes:
		if not sim.finished:
			sim.deal_damage(made["unit"], foe, amount, true)
	made["reacted"] = sim._skill_reacted
	sim._in_hero_skill = reacting[0]
	sim._skill_reacted = reacting[1]
	bonds._leave(sim, previous)
