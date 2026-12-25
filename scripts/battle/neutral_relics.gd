class_name NeutralRelics
extends RefCounted
## Relics for merged (neutral) heroes; RelicRules calls these from its hooks.


## Grey Ward: every few turns each merged hero gains Block.
static func on_turn_end(sim: BattleSim, relics: RelicRules, team: Array[BattleUnit]) -> void:
	if not relics.has(&"grey_ward") or sim.turn % int(relics.val(&"grey_ward", "every")) != 0:
		return
	var previous := sim.use_relic(relics.relic_of(&"grey_ward"))
	for unit in team:
		if unit.is_merged():
			sim.gain_block(unit)
			relics.flash(sim, &"grey_ward")
	sim.restore_source(previous)


## Twin Current: every few basic attacks a merged hero hits again, in the elements of its
## other half and its own in turn.
static func after_basic(sim: BattleSim, relics: RelicRules, source: BattleUnit, target: BattleUnit) -> void:
	if not relics.has(&"twin_current") or not source.is_merged():
		return
	var every := int(relics.val(&"twin_current", "every"))
	# One attack can land more than one hit; it counts once.
	if source.attacks_made % every != 0 or source.flags.get("twin_current", 0) == source.attacks_made:
		return
	source.flags["twin_current"] = source.attacks_made
	var turn_of_part := floori(float(source.attacks_made) / every) % 2 == 1
	var previous := sim.use_relic(relics.relic_of(&"twin_current"))
	sim.relic_damage(source, target, maxi(roundi(source.attack * relics.val(&"twin_current", "damage") / 100.0), 1),
		source.part_element if turn_of_part else source.element)
	sim.restore_source(previous)
	relics.flash(sim, &"twin_current")


## Two Hearts: a merged hero heals when it uses a SKILL.
static func on_cast(sim: BattleSim, relics: RelicRules, unit: BattleUnit) -> void:
	if not relics.has(&"two_hearts") or not unit.is_merged():
		return
	var previous := sim.use_relic(relics.relic_of(&"two_hearts"))
	sim.heal(unit, maxi(roundi(unit.max_hp * relics.val(&"two_hearts", "heal") / 100.0), 1), unit)
	sim.restore_source(previous)
	relics.flash(sim, &"two_hearts")
