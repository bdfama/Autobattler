class_name RelicHits
extends RefCounted
## What the relics of RelicRules do after a hit landed, for the hero that hit or was hit.
## State of the fight stays in RelicRules.


static func _hero_hit(relics: RelicRules, sim: BattleSim, source: BattleUnit, target: BattleUnit, removed: int, blocked: int, basic: bool, element: int) -> void:
	if not sim.is_reacting():
		var dark := relics.has(&"umbral_mercy") and element == CardData.Element.DARK
		var mercy := relics.val(&"umbral_mercy", "heal") * (2.0 if StatusRules.is_poisoned(target) else 1.0) if dark else 0.0
		var steal := source.bonus_of("leech") + mercy
		if source.is_commander or source.companion:
			steal *= RelicRules.YOU_STEAL
		var leech_from := relics._as(sim, &"umbral_mercy")
		if not dark:
			sim.use_relic(relics._stat_relic.get("leech"))
		if removed > 0:
			_leech(relics, sim, source, steal)
		sim.restore_source(leech_from)
		if relics.has(&"mana_vampire") and basic and source.max_mana > 0:
			var drained := mini(target.mana, GameRules.charge_share(int(relics.val(&"mana_vampire", "drain"))))
			target.mana -= drained
			sim.add_mana(source, maxi(int(drained * 0.5), 1))
	if not target.is_alive() or sim.finished:
		return
	if basic:
		NeutralRelics.after_basic(sim, relics, source, target)
		if not target.is_alive() or sim.finished:
			return
	if relics.has(&"bounty") and not source.is_commander and source.data.unit_class == UnitData.UnitClass.ASSASSIN \
			and target.hp < target.max_hp * relics.val(&"bounty", "execute") / (200.0 if target.is_boss else 100.0):
		var as_bounty := relics._as(sim, &"bounty")
		sim.lose_hp(target, target.hp, "Execute", source)
		relics.add_timed(sim, source, "speed", relics.val(&"bounty", "attacks"), 1.0)
		sim.restore_source(as_bounty)
		relics._flash(sim, &"bounty")
		return
	if element == CardData.Element.LIGHT:
		if relics.has(&"superconductor") and target.get_status(BattleUnit.Status.BURN) in range(1, 10):
			var as_superconductor := relics._as(sim, &"superconductor")
			sim.add_status(target, BattleUnit.Status.BURN, 1)
			sim.restore_source(as_superconductor)
		if relics.has(&"overcharge") and not basic and blocked > 0:
			var as_overcharge := relics._as(sim, &"overcharge")
			sim.lose_hp(target, roundi(blocked * relics.val(&"overcharge", "shield") / 100.0), "Overcharge", source)
			sim.restore_source(as_overcharge)
	relics.elements.after_hit(sim, relics, source, target, removed, element)


## What a companion leeches is for You.
static func _leech(relics: RelicRules, sim: BattleSim, unit: BattleUnit, amount: float) -> void:
	if unit.companion:
		unit = sim.commander
	var stored: float = unit.flags.get("leech", 0.0) + amount
	var whole := int(stored + 0.0001)
	unit.flags["leech"] = stored - whole
	if whole > 0 and unit.is_alive() and sim.wants_heal(unit):
		relics.leeching = true
		sim.heal(unit, whole, unit)
		relics.leeching = false


static func _hero_was_hit(relics: RelicRules, sim: BattleSim, source: BattleUnit, target: BattleUnit, removed: int, blocked: int, basic: bool) -> void:
	if target.flags.get("glass", false) and target.block <= 0:
		target.flags["glass"] = false
		target.flags["no_block"] = relics.val(&"glass_shield", "cost_no_block") > 0.0
		var as_glass := relics._as(sim, &"glass_shield")
		_blast(relics, sim, target, relics.val(&"glass_shield", "blast"), target.element, 1)
		sim.restore_source(as_glass)
		relics._flash(sim, &"glass_shield")
	if relics.has(&"karma") and removed + blocked > target.max_hp * relics.val(&"karma", "limit") / 100.0 and source.is_alive():
		sim.add_status(source, BattleUnit.Status.WEAK, 1)
		var as_karma := relics._as(sim, &"karma")
		sim.lose_hp(source, roundi((removed + blocked) * relics.val(&"karma", "damage") / 100.0), "Karma", target)
		sim.restore_source(as_karma)
		relics._flash(sim, &"karma")
	if relics.has(&"thorn_converter") and target.data.unit_class == UnitData.UnitClass.SENTINEL and source.is_alive():
		if blocked > 0:
			var as_thorn_converter := relics._as(sim, &"thorn_converter")
			sim.lose_hp(source, maxi(roundi(blocked * relics.val(&"thorn_converter", "reflect") / 100.0), 1), "Thorn Armor", target)
			sim.restore_source(as_thorn_converter)
	if not target.is_alive() or sim.finished:
		return
	if relics.has(&"nanobloom") and not basic and blocked <= 0 and relics._ready_for(sim, "nano" + target.id, relics.val(&"nanobloom", "every")):
		var as_nanobloom := relics._as(sim, &"nanobloom")
		sim.gain_block(target)
		sim.restore_source(as_nanobloom)
	if relics.has(&"last_stand") and target.hp < target.max_hp * relics.val(&"last_stand", "limit") / 100.0 and relics._ready_for(sim, "last_stand", -1.0):
		relics.add_timed(sim, target, "block", relics.val(&"last_stand", "block"), relics.val(&"last_stand", "turns"))
		var as_last_stand := relics._as(sim, &"last_stand")
		relics.add_timed(sim, target, "mend", relics.val(&"last_stand", "regen"), relics.val(&"last_stand", "turns"))
		sim.restore_source(as_last_stand)
		relics._flash(sim, &"last_stand")


## Damage around a hero, as damage of that hero.
static func _blast(relics: RelicRules, sim: BattleSim, unit: BattleUnit, amount: float, element: int, reach: int) -> void:
	if amount < 0.5:
		return
	for foe in relics._near(sim, unit, reach):
		sim.relic_damage(unit, foe, roundi(amount), element)
