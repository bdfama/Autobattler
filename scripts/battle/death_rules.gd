class_name DeathRules
extends RefCounted
## HP running out: floors and saves, dying and coming back.
## Static functions on the state of BattleSim; other scripts call them through it.


## Takes HP down to the floor of what can't die now.
static func _drop_hp(sim: BattleSim, target: BattleUnit, loss: int) -> void:
	if loss > 0 and loss >= target.hp:
		sim.ultimates.note_save(sim, target)
	sim.blows.note(sim, target, loss)
	target.hp = maxi(target.hp - loss, _hp_floor(sim, target))


static func _hp_floor(sim: BattleSim, target: BattleUnit) -> int:
	var lowest := sim.blows.floor_of(target)
	if sim.ultimates.undying(sim, target):
		return maxi(lowest, 1)
	if (sim.fusion_rules != null and sim.fusion_rules.undying(target)) or (sim.perk_rules != null and sim.perk_rules.standing(target)):
		return maxi(lowest, 1)
	return maxi(lowest, 1) if target.mod_of("undying") > 0.0 else lowest


## Once per fight a relic keeps a falling hero on its feet.
static func _cheat_death(sim: BattleSim, target: BattleUnit) -> void:
	_saves(sim, target)
	if sim.perk_rules != null:
		sim.perk_rules.save(sim, target)


static func _saves(sim: BattleSim, target: BattleUnit) -> void:
	if target.is_alive() or target.team != BattleSim.Team.PLAYER or target.is_commander:
		return
	# A card held on this hero goes first: the saves for any hero are kept for the others.
	if target.flags.has(RiseEffect.FLAG):
		target.hp = clampi(target.flags[RiseEffect.FLAG], 1, target.max_hp)
		target.flags.erase(RiseEffect.FLAG)
		sim.report_hp(target, "Rise", target.hp)
		return
	if sim.surges.save(target):
		return
	if sim.relic_rules != null and sim.relic_rules.save(sim, target):
		return
	if sim._cheated_death:
		return
	for relic in sim.relics:
		for effect in relic.effects:
			var hp := effect.cheat_death_hp(sim.world) if effect != null else 0
			if hp > 0:
				sim._cheated_death = true
				target.hp = mini(hp, target.max_hp)
				sim.report_relic(relic)
				return


static func _check_half_hp(sim: BattleSim, target: BattleUnit) -> void:
	UnitPassives.on_hurt(sim, target)
	if target.team != BattleSim.Team.PLAYER or target.is_totem() or target.was_below_half or not target.is_alive() or target.hp * 2 >= target.max_hp:
		return
	target.was_below_half = true
	sim._relic_hook(func(effect: RelicEffect) -> bool: return effect.on_half_hp(sim, target))


## Remembers what last took HP from a hero, for its "died" event: who ("" = nobody on the other side) and
## the name of the skill, status, card or floor, and its HP (overkill too).
static func note_blow(target: BattleUnit, source: BattleUnit, cause: String, amount: int) -> void:
	var by := source.display_name if source != null and source.team != target.team else ""
	target.flags["blow"] = {"by": by, "cause": cause, "amount": amount}


static func _on_died(sim: BattleSim, unit: BattleUnit, killer: BattleUnit = null) -> void:
	var died := {"unit": unit.id}
	if unit.team == BattleSim.Team.PLAYER and not unit.summoned:
		died.merge(unit.flags.get("blow", {"by": "", "cause": "", "amount": 0}))
	sim._emit("died", died)
	if unit.summoned:
		unit.target = null
		BuildRelics.on_spirit_gone(sim, unit)
		return
	sim.counts.on_died(unit, sim.mult.is_detonating(), sim.mult.prism)
	UnitPassives.on_died(sim, unit)
	sim.legends.army.note(unit)
	sim.legends.shared.on_died(sim, unit)
	if unit.team == BattleSim.Team.ENEMY:
		sim.ultimates.on_enemy_died(sim, unit)
	if unit.team == BattleSim.Team.PLAYER and not unit.is_commander:
		sim._fallen.append(unit)
	# Before _check_end(): what the boss forbids and the leader does is over, its bombs too.
	if sim.ban_rules != null:
		sim.ban_rules.on_died(sim, unit)
	if sim.trick_rules != null:
		sim.trick_rules.on_died(sim, unit)
	sim.gold_rules.on_died(unit, killer) # Before _check_end(): the last kill pays.
	BuildRelics.on_died(sim, unit)
	if sim.fusion_rules != null:
		sim.fusion_rules.on_died(sim, unit)
	if sim.perk_rules != null:
		sim.perk_rules.on_died(sim, unit, killer)
	if sim.hero_rules != null:
		sim.hero_rules.on_died(sim, unit, killer)
	if sim.totem_rules != null:
		sim.totem_rules.on_died(unit)
	sim._check_end(false)
	if not sim.finished:
		if unit.team == BattleSim.Team.ENEMY:
			StatusRules._renew_on_kill(sim, killer)
		StatusRules._spread_debuffs(sim, unit)
	if sim.relic_rules != null and not unit.is_commander:
		sim.relic_rules.on_died(sim, unit, killer)
	if unit.team == BattleSim.Team.ENEMY:
		sim._relic_hook(func(effect: RelicEffect) -> bool: return effect.on_enemy_died(sim))
	# Last, so relics that pass on a fallen hero's mana still see it.
	if sim._held.has(unit) and not unit.is_alive():
		SkillHand._drop_card(sim, unit)
	if not unit.is_alive():
		sim._casting.erase(unit) # The cast is lost.
	for hunter in sim.units:
		if hunter.flags.get("prey", "") == unit.id and not hunter.flags.has("jump_at"):
			hunter.flags["jump_at"] = sim.tick + BattleSim.JUMP_DELAY_TICKS
		if not unit.is_alive() and hunter.flags.get(BattleSim.ORDER, "") == unit.id:
			hunter.flags.erase(BattleSim.ORDER)


## Brings back the first fallen hero at `hp_percent` of its HP, or at `hp` points; null when there is none.
static func revive(sim: BattleSim, team: int, hp_percent: int, hp: int = 0) -> BattleUnit:
	if team != BattleSim.Team.PLAYER or sim.finished or sim.wisphalo.ending >= 100:
		return null
	while not sim._fallen.is_empty():
		var unit: BattleUnit = sim._fallen.pop_front()
		if unit.is_alive():
			continue
		var cell := _free_cell(sim, Vector2(unit.cell), unit)
		unit.mods = unit.mods.filter(func(m: Dictionary) -> bool: return String(m["key"]).begins_with("gear:"))
		sim._refresh_mods(unit)
		unit.statuses.clear()
		unit.status_sources.clear()
		unit.status_rows.clear()
		unit.block = 0
		unit.shield = 0
		unit.mark = CardData.Element.NEUTRAL
		unit.stun_ticks = 0
		unit.attack_cooldown = 0
		unit.move_cooldown = 0
		unit.target = null
		for flag in ["wake", "sleep", "pod", "phoenix"]:
			unit.flags.erase(flag)
		unit.cell = cell
		unit.hp = clampi(hp if hp > 0 else roundi(unit.max_hp * hp_percent / 100.0), 1, unit.max_hp)
		sim._emit("revived", {"unit": unit.id, "cell": cell, "hp": unit.hp})
		if sim._spell_level(CardData.SpellGroup.HEALING) >= 3:
			sim.add_mod(unit, "level:regen", {"mend": CardData.LEVEL_MEND}, 1.0)
		return unit
	return null


## The free cell (or the one `unit` stands on) nearest to `center`.
static func _free_cell(sim: BattleSim, center: Vector2, unit: BattleUnit) -> Vector2i:
	var best := unit.cell
	var best_distance := INF
	for y in BattleSim.BOARD_HEIGHT:
		for x in BattleSim.BOARD_WIDTH:
			var cell := Vector2i(x, y)
			if not sim.layout.has_cell(cell):
				continue
			var there := sim.unit_at(cell)
			var distance := center.distance_squared_to(Vector2(cell))
			if (there == null or there == unit) and distance < best_distance:
				best = cell
				best_distance = distance
	return best
