class_name RelicDeaths
extends RefCounted
## What the relics of RelicRules do when an enemy or a hero dies.
## State of the fight stays in RelicRules.


static func _enemy_died(relics: RelicRules, sim: BattleSim, unit: BattleUnit, killer: BattleUnit) -> void:
	if killer != null and not killer.is_commander and killer.team == BattleSim.Team.PLAYER and relics.has(&"predator") \
			and killer.data.unit_class == UnitData.UnitClass.ASSASSIN:
		sim.add_mana(killer, int(killer.max_mana * relics.val(&"predator", "mana") / 100.0))
		relics._flash(sim, &"predator")
	if relics.has(&"first_blood") and relics._ready_for(sim, "first_blood", -1.0):
		for hero in relics._heroes(sim):
			relics.add_timed(sim, hero, "speed", relics.val(&"first_blood", "attacks"), relics.val(&"first_blood", "turns"))
			sim.add_mana(hero, GameRules.charge_share(int(relics.val(&"first_blood", "mana"))))
		relics._flash(sim, &"first_blood")
	if relics.has(&"adrenaline") and relics.is_opening(sim):
		if not relics._once.has("opening_kill"):
			for hero in relics._heroes(sim):
				relics.add_timed(sim, hero, "speed", relics.val(&"adrenaline", "attacks"), -1.0)
		relics._once["opening_kill"] = RelicRules.NEVER
		var limit := sim.ticks(BattleSim.OPENING_TURNS + relics.val(&"adrenaline", "max"))
		relics.opening_end = mini(relics.opening_end + sim.ticks(relics.val(&"adrenaline", "turns")), limit)
		relics._flash(sim, &"adrenaline")
	var next := relics._nearest(sim, unit, BattleSim.Team.ENEMY)
	var poison := unit.get_status(BattleUnit.Status.POISON)
	if relics.has(&"compost") and poison > 0:
		var as_compost := relics._as(sim, &"compost")
		var weakest := sim.get_targets(sim.commander, Effect.Target.WEAKEST_ALLY)
		if not weakest.is_empty():
			sim.heal(weakest[0], roundi(relics.val(&"compost", "heal")), weakest[0])
		if next != null:
			sim.add_status(next, BattleUnit.Status.POISON, poison)
		sim.restore_source(as_compost)
		relics._flash(sim, &"compost")
	if relics.has(&"plague_bearer") and next != null:
		for status: BattleUnit.Status in [BattleUnit.Status.POISON, BattleUnit.Status.BURN]:
			if unit.get_status(status) > 0:
				var as_plague_bearer := relics._as(sim, &"plague_bearer")
				sim.add_status(next, status, unit.get_status(status))
				sim.restore_source(as_plague_bearer)
				relics._flash(sim, &"plague_bearer")


static func _hero_died(relics: RelicRules, sim: BattleSim, unit: BattleUnit) -> void:
	relics._deaths += 1
	var team := relics._heroes(sim)
	if relics.has(&"scrap") and relics.is_type(unit, UnitData.HeroType.MECH):
		for hero in team:
			if relics.is_type(hero, UnitData.HeroType.MECH):
				relics.add_timed(sim, hero, "block", relics.val(&"scrap", "block"), -1.0)
				sim.add_mana(hero, int(unit.mana * relics.val(&"scrap", "share") / 100.0))
			else:
				relics.add_timed(sim, hero, "extra_heal", -relics.val(&"scrap", "cost_healed"), 1.0)
		relics._flash(sim, &"scrap")
	if relics.has(&"martyr"):
		relics.refresh(sim)
		relics._flash(sim, &"martyr")
	if relics.has(&"overgrowth") and relics.is_type(unit, UnitData.HeroType.NATURE):
		var as_overgrowth := relics._as(sim, &"overgrowth")
		for foe in relics._near(sim, unit, 2):
			sim.relic_damage(unit, foe, roundi(relics.val(&"overgrowth", "damage")), CardData.Element.EARTH)
			if foe.is_alive() and not sim.finished:
				sim.add_status(foe, BattleUnit.Status.STUN, GameRules.stun_units(HeroSkill.STUN_TURNS))
				sim.add_status(foe, BattleUnit.Status.POISON, int(relics.val(&"overgrowth", "poison")))
		sim.restore_source(as_overgrowth)
		relics._flash(sim, &"overgrowth")
	if relics.has(&"tether") and unit.id == String(relics._once.get("strong", "")):
		var weak := sim.find_unit(String(relics._once["weak"]))
		if weak != null and weak.is_alive():
			sim.add_status(weak, BattleUnit.Status.WEAK, int(relics.val(&"tether", "cost_turns")))
