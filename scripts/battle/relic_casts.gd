class_name RelicCasts
extends RefCounted
## What the relics of RelicRules do after a hero cast a skill, echoes included.
## State of the fight stays in RelicRules.


## After a hero cast a skill; `foes` are the enemies it hit.
static func on_cast(relics: RelicRules, sim: BattleSim, unit: BattleUnit, skill: Dictionary, foes: Array[BattleUnit], power: float) -> void:
	if sim.finished:
		return
	relics.elements.on_skill(sim, relics, unit, skill)
	NeutralRelics.on_cast(sim, relics, unit)
	BuildRelics.on_cast(sim, relics, unit)
	if sim.finished:
		return
	var element: int = (skill["unit"] as UnitData).element
	if relics.has(&"tidal_heart") and element == CardData.Element.WATER:
		var weakest := sim.get_targets(unit, Effect.Target.WEAKEST_ALLY)
		if not weakest.is_empty():
			var as_tidal_heart := relics._as(sim, &"tidal_heart")
			sim.heal(weakest[0], maxi(roundi(relics.val(&"tidal_heart", "heal")), 1), unit)
			sim.restore_source(as_tidal_heart)
	if relics.has(&"photosynthesis") and element == CardData.Element.LIGHT:
		var as_photosynthesis := relics._as(sim, &"photosynthesis")
		for hero in relics._heroes(sim):
			if relics.is_type(hero, UnitData.HeroType.NATURE) and relics._ready_for(sim, "photo" + hero.id, 1.0):
				relics.add_timed(sim, hero, "mend", relics.val(&"photosynthesis", "regen"), 1.0)
				relics.add_timed(sim, hero, "mregen", relics.val(&"photosynthesis", "mana"), 1.0)
		sim.restore_source(as_photosynthesis)
		relics._flash(sim, &"photosynthesis")
	if relics.has(&"thief") and not foes.is_empty() and foes[0].is_alive():
		unit.flags["thief"] = int(foes[0].element)
		unit.flags["thief_foe"] = foes[0].id
		unit.flags["thief_until"] = sim.tick + sim.ticks(relics.val(&"thief", "turns"))
		if relics._ready_for(sim, "thief" + unit.id, relics.val(&"thief", "turns")):
			relics.add_timed(sim, unit, "hurt", relics.val(&"thief", "cost_taken"), relics.val(&"thief", "turns"))
		relics._flash(sim, &"thief")
	if relics.has(&"turret"):
		var goal: BattleUnit = null
		for foe in sim.living(BattleSim.Team.ENEMY):
			if goal == null or foe.cell.y > goal.cell.y:
				goal = foe
		for hero in relics._heroes(sim):
			if hero.data.unit_class == UnitData.UnitClass.RANGER and goal != null and goal.is_alive() and not sim.finished:
				var as_turret := relics._as(sim, &"turret")
				sim.relic_damage(hero, goal, maxi(roundi(hero.attack * relics.val(&"turret", "damage") / 100.0), 1), CardData.Element.NEUTRAL)
				sim.restore_source(as_turret)
		relics._flash(sim, &"turret")
	if relics._busy:
		return
	if relics.has(&"hourglass") and relics._ready_for(sim, "echo" + unit.id, -1.0):
		_echo(relics, sim, unit, skill, relics.val(&"hourglass", "power") / 100.0, &"hourglass")
	if relics.has(&"blood_mana") and unit.is_alive():
		# Every SKILL goes off twice; the pair costs HP once and never kills.
		var before := unit.hp
		unit.hp = maxi(unit.hp - roundi(relics.val(&"blood_mana", "price")), 1)
		sim.report_hp(unit, "Blood", unit.hp - before)
		_echo(relics, sim, unit, skill, 1.0, &"blood_mana")
	if relics.has(&"debt") and relics._ready_for(sim, "debt" + unit.id, -1.0) and relics.val(&"debt", "cost_mana") > 0.0:
		relics.add_timed(sim, unit, "mregen", -relics.val(&"debt", "cost_mana"), relics.val(&"debt", "cost_turns"))


## Casts `skill` of `unit` once more a moment later; that cast sets off no echo of its own.
static func _echo(relics: RelicRules, sim: BattleSim, unit: BattleUnit, skill: Dictionary, strength: float, rule: StringName) -> void:
	relics._echoes.append({"tick": sim.tick + sim.ticks(0.4), "unit": unit, "skill": skill, "strength": strength, "rule": rule,
		"blow": sim.blows.snapshot()})
