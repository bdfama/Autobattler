class_name ElementRelics
extends RefCounted
## The relics that make a deck of one element (data/relics/set), part of RelicRules:
## Fire (scorched, hellmouth), Water (frozen_tide), Earth (challenger), Dark (restless),
## Light (halo_bridge, path_of_light: TeamMult), Lightning (storm_engine, chain_conductor).
## The start relics of an element act on every card played from your hand (before_card / after_card):
## phoenix, tidal_rain, thorn_crown, conductor and dark_storm. A card that goes off again counts once.
## endless_fuse, wild_deck and weightless work in TeamMult and BattleSim.

## Rules that need the burning ground or the taunt of HeroMoves.
const WITH_MOVES: Array[StringName] = [&"scorched", &"challenger"]

## Challenger's Mark: the hero all enemies attack. Stays until you choose another.
var marked: BattleUnit = null
## Phoenix Feather: the enemies the card that resolves now hits, filled by BattleSim.deal_damage.
var tracking := false
var card_hits: Dictionary = {}
## Tidal Pearl: percent more Water damage.
var rain := 0.0
## Dark cards played this fight.
var dark_cards := 0
var _fight_lightning := 0
var _lightning_cards := 0
var _turn := -1
var _repeating := false
var _jumping := false


static func needs_moves(rules: RelicRules) -> bool:
	return WITH_MOVES.any(func(rule: StringName) -> bool: return rules.has(rule))


func on_start(sim: BattleSim, rules: RelicRules) -> void:
	sim.mult.bridge_pays = rules.has(&"halo_bridge")
	sim.mult.bridge_element = CardData.Element.LIGHT if rules.has(&"path_of_light") else -1
	sim.mult.detonate_keeps = rules.has(&"endless_fuse")
	sim.mult.wild = rules.has(&"wild_deck")
	sim.mult.damage_share = 1.0 - rules.val_or(&"wild_deck", "cost_dealt") / 100.0
	draw_enemies(sim, rules)


# ---------------------------------------------------------------- Challenger's Mark

func _heroes(sim: BattleSim) -> Array[BattleUnit]:
	var list: Array[BattleUnit] = []
	list.assign(sim.living(BattleSim.Team.PLAYER).filter(func(u: BattleUnit) -> bool: return not u.is_totem() and not u.summoned))
	return list


## All enemies attack the marked hero this turn; without a choice the one with the most Thorns, then HP.
func draw_enemies(sim: BattleSim, rules: RelicRules) -> void:
	if not rules.has(&"challenger") or sim.fusion_rules == null or sim.finished:
		return
	var team := _heroes(sim)
	if not team.has(marked):
		marked = null
		for unit in team:
			if marked == null or _toughness(unit) > _toughness(marked):
				marked = unit
	if marked != null:
		sim.fusion_rules.moves.taunt(sim, marked, sim.living(BattleSim.Team.ENEMY))


static func _toughness(unit: BattleUnit) -> int:
	return unit.get_status(BattleUnit.Status.THORNS) * 10000 + unit.hp


## Your choice for this turn and the next ones, while planning.
func choose(sim: BattleSim, rules: RelicRules, unit: BattleUnit) -> bool:
	if not rules.has(&"challenger") or not sim.planning or not _heroes(sim).has(unit):
		return false
	marked = unit
	sim.command_log.append({"tick": sim.tick, "turn": sim.turn, "mark": unit.id})
	draw_enemies(sim, rules)
	return true


## The hero after the marked one.
func choose_next(sim: BattleSim, rules: RelicRules) -> bool:
	var team := _heroes(sim)
	return not team.is_empty() and choose(sim, rules, team[(team.find(marked) + 1) % team.size()])


# ---------------------------------------------------------------- cards and skills

## A card from your hand is played.
func on_card(sim: BattleSim, rules: RelicRules, element: int) -> void:
	if not rules.has(&"storm_engine") or element != CardData.Element.LIGHTNING:
		return
	if _turn != sim.turn:
		_turn = sim.turn
		_lightning_cards = 0
	_lightning_cards += 1
	if _lightning_cards % int(rules.val(&"storm_engine", "every")) == 0:
		sim.request_energy(int(rules.val(&"storm_engine", "energy")))
		sim.request_draw(int(rules.val(&"storm_engine", "draw")))
		rules._flash(sim, &"storm_engine")


## The card from your hand starts to resolve.
func before_card(rules: RelicRules) -> void:
	tracking = rules.has(&"phoenix")
	card_hits.clear()


## The card from your hand did its work. True when it goes off once more (Storm Conductor).
func repeats_card(sim: BattleSim, rules: RelicRules, element: int) -> bool:
	if element != CardData.Element.LIGHTNING or not rules.has(&"conductor") or sim.finished:
		return false
	_fight_lightning += 1
	if _fight_lightning % int(rules.val(&"conductor", "every")) != 0:
		return false
	rules._flash(sim, &"conductor")
	return true


## What a card of an element adds once it is done.
func after_card(sim: BattleSim, rules: RelicRules, element: int) -> void:
	tracking = false
	if sim.finished:
		return
	match element:
		CardData.Element.FIRE:
			_phoenix(sim, rules)
		CardData.Element.WATER:
			_rain(sim, rules)
		CardData.Element.EARTH:
			_thorns(sim, rules)
		CardData.Element.DARK:
			if rules.has(&"dark_storm"):
				dark_cards += 1
				rules._flash(sim, &"dark_storm")


func _phoenix(sim: BattleSim, rules: RelicRules) -> void:
	if not rules.has(&"phoenix"):
		return
	var targets: Array = card_hits.keys()
	if targets.is_empty():
		var foes := sim.living(BattleSim.Team.ENEMY)
		if not foes.is_empty():
			targets = [sim._closest_to_source(sim.commander, foes)]
	var previous := rules._as(sim, &"phoenix")
	var caster := sim._caster
	sim._caster = sim.commander
	for foe: BattleUnit in targets:
		if foe.is_alive():
			sim.add_status(foe, BattleUnit.Status.BURN, int(rules.val(&"phoenix", "burn")))
	sim._caster = caster
	sim.restore_source(previous)
	rules._flash(sim, &"phoenix")


func _rain(sim: BattleSim, rules: RelicRules) -> void:
	if not rules.has(&"tidal_rain"):
		return
	rain = minf(rain + rules.val(&"tidal_rain", "damage"), rules.val(&"tidal_rain", "max"))
	var previous := rules._as(sim, &"tidal_rain")
	for unit in _heroes(sim) + ([sim.commander] as Array[BattleUnit]):
		if unit.is_alive() and sim.wants_heal(unit):
			sim.heal(unit, maxi(roundi(unit.max_hp * rules.val(&"tidal_rain", "heal") / 100.0), 1), unit)
	sim.restore_source(previous)
	rules._flash(sim, &"tidal_rain")


func _thorns(sim: BattleSim, rules: RelicRules) -> void:
	if not rules.has(&"thorn_crown"):
		return
	var previous := rules._as(sim, &"thorn_crown")
	for unit in _heroes(sim) + ([sim.commander] as Array[BattleUnit]):
		if unit.is_alive():
			sim.add_status(unit, BattleUnit.Status.THORNS, int(rules.val(&"thorn_crown", "thorns")))
	sim.restore_source(previous)
	rules._flash(sim, &"thorn_crown")


## Damage of the dark storm on every enemy when a turn ends, before the Mult.
func storm_damage(sim: BattleSim, rules: RelicRules) -> int:
	return roundi(rules.val_or(&"dark_storm", "growth") * dark_cards * sim.card_power)


## Eclipse Battery: the storm of this turn.
func storm(sim: BattleSim, rules: RelicRules) -> void:
	var amount := storm_damage(sim, rules)
	if amount <= 0:
		return
	var previous := rules._as(sim, &"dark_storm")
	for foe in sim.living(BattleSim.Team.ENEMY):
		sim.relic_damage(sim.commander, foe, amount, CardData.Element.DARK)
	sim.restore_source(previous)
	rules._flash(sim, &"dark_storm")


## Endless Fuse: what a Detonate costs You; never the last HP.
func on_detonate(sim: BattleSim, rules: RelicRules) -> void:
	if not rules.has(&"endless_fuse") or not sim.commander.is_alive():
		return
	var you := sim.commander
	var loss := mini(maxi(roundi(you.max_hp * rules.val(&"endless_fuse", "cost_hp") / 100.0), 1), you.hp - 1)
	if loss <= 0:
		return
	var previous := rules._as(sim, &"endless_fuse")
	you.hp -= loss
	sim.report_hp(you, "Endless Fuse", -loss)
	sim.restore_source(previous)
	rules._flash(sim, &"endless_fuse")


## Restless Dead: a Dark SKILL goes off again on random targets, once more for each boss beaten.
func on_skill(sim: BattleSim, rules: RelicRules, unit: BattleUnit, skill: Dictionary) -> void:
	if _repeating or not rules.has(&"restless") or not skill.get("fusion") is HeroMoveData:
		return
	var move: HeroMoveData = skill["fusion"]
	if move.slot != HeroMoveData.Slot.SKILL or move.element_for(unit.element) != CardData.Element.DARK:
		return
	_repeating = true
	var before := sim._chosen
	for i in int(rules.val(&"restless", "times")) + sim._act_number - 1:
		if sim.finished or not unit.is_alive():
			break
		var team := BattleSim.Team.ENEMY if move.pick in [HeroMoveData.Pick.NONE, HeroMoveData.Pick.ENEMY] else BattleSim.Team.PLAYER
		var targets := sim.living(team)
		if targets.is_empty():
			break
		sim._chosen = targets[sim.rng.randi_range(0, targets.size() - 1)]
		sim.fusion_rules.cast(sim, unit, skill, 1.0)
	sim._chosen = before
	_repeating = false
	rules._flash(sim, &"restless")


# ---------------------------------------------------------------- damage and Burn

## After a hit of your side that took `removed` HP.
func after_hit(sim: BattleSim, rules: RelicRules, source: BattleUnit, target: BattleUnit, removed: int, element: int) -> void:
	if removed <= 0 or _jumping:
		return
	if element == CardData.Element.WATER and rules.has(&"frozen_tide") and target.is_alive():
		var chance := rules.val(&"frozen_tide", "boss_chance" if target.is_boss else "chance")
		if sim.rng.randf() * 100.0 < chance:
			sim.stun(target, sim.ticks(rules.val(&"frozen_tide", "turns")))
			rules._flash(sim, &"frozen_tide")
	if element == CardData.Element.LIGHTNING and rules.has(&"chain_conductor"):
		var next: BattleUnit = null
		for foe in sim.living(BattleSim.Team.ENEMY):
			if foe != target and (next == null or BattleSim.cells_apart(foe.cell, target.cell) < BattleSim.cells_apart(next.cell, target.cell)):
				next = foe
		if next != null:
			_jumping = true
			sim.lose_hp(next, maxi(roundi(removed * (1.0 + rules.val(&"chain_conductor", "more") / 100.0)), 1), "Chain Conductor", source, false)
			_jumping = false


## An enemy gets Burn: Scorched Trail sets the ground below it on fire. The ground does not feed itself.
func on_burn(sim: BattleSim, rules: RelicRules, source: BattleUnit, target: BattleUnit) -> void:
	if rules.has(&"scorched") and sim.fusion_rules != null and not sim.fusion_rules.moves.ground_burns:
		sim.fusion_rules.moves.ignite(sim, [target.cell] as Array[Vector2i], source)
