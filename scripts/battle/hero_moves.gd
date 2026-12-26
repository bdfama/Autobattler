class_name HeroMoves
extends FusionSet
## The CARDs and ULTIMATEs of David's heroes and the new SKILLs (HeroMoveData). SKILLs that existed
## as a fusion skill stay in FusionNature. Every amount is a stat of the hero times a value of the move
## (made["power"] is that stat).

const NEVER := 1 << 30
const GROUND_BURN := 4
const FIRE_GROUND_TURNS := 2
const LINE_REACH := 1
const DEFENSE_CAP := 60
## Unit flags: a Spirit that has not left yet, and one that every enemy attacks (Elder Spirit).
const SPIRIT := "spirit"
const DRAWS_ALL := "draws_all"

## Enemy id -> {"unit": the hero it has to attack, "until": tick}.
var _taunts: Dictionary = {}
## Burning cells: Vector2i -> {"until": tick, "zone", "unit"}.
var _ground: Dictionary = {}
## Spirits on your side: {"unit", "until"}.
var _spirits: Array[Dictionary] = []
## Enemies that died this fight, for Spirit Kin: {"data", "hp", "attack", "level", "cell"}.
var _dead: Array[Dictionary] = []
## Heroes whose bar is full again on the next tick (Cut Throat).
var _refills: Array[BattleUnit] = []
## Last card played per element: element -> {"card", "focus"}.
var _last_cards: Dictionary = {}
## Left for the next cards: Shadow Copy, Refract (targets), Prism Split (turn).
var copies_next: int = 0
var refract_next: int = 0
var prism_turn: int = -1
## The Burn that is given now comes from the burning ground.
var ground_burns := false
var _chaining := false
var _replaying := false


func handles(id: StringName) -> bool:
	return has_method("_cast_%s" % id)


## A CARD or ULTIMATE goes off for its hero.
func play(core: FusionRules, sim: BattleSim, unit: BattleUnit, card: CardData) -> void:
	for move in card.moves:
		if unit.is_alive() and not sim.finished:
			core.cast(sim, unit, {"fusion": move, "unit": unit.data, "index": -1, "part": false}, 1.0)


func cast(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var hit: Array[BattleUnit] = []
	var result: Variant = call("_cast_%s" % made["data"].id, core, sim, made)
	if result is Array:
		hit.assign(result)
	return hit


# ---------------------------------------------------------------- what a card needs

## Why the hero card can't be played now; "" when it can.
func refusal(sim: BattleSim, card: CardInstance) -> String:
	var unit := sim.unit_of(card)
	if unit == null:
		return "This hero is not in the fight"
	if unit.stun_ticks > 0:
		return "%s is Stunned" % unit.display_name
	for move in card.data.moves:
		match move.id:
			&"blood_fuel":
				if unit.flags.get("fueled", 0) == sim.turn:
					return "Once per turn"
			&"offering":
				if _own_spirits().is_empty():
					return "There is no spirit"
			&"shield_slam":
				if unit.block <= 0:
					return "Needs Block"
			&"open_grave":
				if not _last_cards.has(CardData.Element.DARK):
					return "No Dark card played yet"
			&"ebb_and_flow":
				if not _last_cards.has(CardData.Element.WATER):
					return "No Water card played yet"
			&"spirit_kin":
				if _dead.is_empty():
					return "No enemy died yet"
	return ""


## Energy on top of the cost of the card.
func extra_cost(sim: BattleSim, card: CardInstance) -> int:
	var unit := sim.unit_of(card)
	if unit == null:
		return 0
	if not card.data.moves[0].is_ultimate() and unit.flags.has("blessed"):
		return -card.data.cost
	if card.data.moves[0].id == &"flash_step" and sim.mult.last_element == CardData.Element.LIGHTNING:
		return -card.data.cost
	return 0


## A card from the hand was played: what waits for the next card, and what remembers the last one.
func note_card(sim: BattleSim, card: CardInstance, focus: BattleUnit) -> void:
	if _replaying:
		return
	var own := card.data.moves.any(func(m: HeroMoveData) -> bool: return m.id in [&"open_grave", &"ebb_and_flow"])
	if not own:
		_last_cards[int(card.data.element)] = {"card": card, "focus": focus}
	var unit := sim.unit_of(card)
	if unit != null and not card.data.moves[0].is_ultimate():
		unit.flags.erase("blessed")
	note_element(sim, int(card.data.element))


## A card or SKILL of `element`: Monsoon.
func note_element(sim: BattleSim, element: int) -> void:
	if element == CardData.Element.WATER:
		for effect in sim.fusion_rules._active:
			if effect["kind"] == &"monsoon":
				effect["more"] += 1


## Extra times a card resolves: {"focus", "element" (-1 = its own)}.
func repeats(sim: BattleSim, card: CardInstance, focus: BattleUnit) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if _replaying:
		return list
	var sets := card.data.moves.map(func(m: HeroMoveData) -> StringName: return m.id)
	if copies_next > 0 and not card.data.moves.is_empty() and not sets.has(&"shadow_copy"):
		copies_next = 0
		list.append({"focus": focus, "element": -1})
	if sim.hero_rules != null and not card.data.moves.is_empty() and sim.hero_rules.doubles(sim.unit_of(card)):
		list.append({"focus": focus, "element": -1})
	if refract_next > 0 and card.data.aims_at_enemies() and not sets.has(&"refract"):
		var rest := sim.living(BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool: return u != focus)
		for i in mini(refract_next, rest.size()):
			list.append({"focus": rest[i], "element": -1})
		refract_next = 0
	if prism_turn == sim.turn and not sets.has(&"lumenleaf"):
		var next := int(card.data.element) % (CardData.Element.size() - 1) + 1
		list.append({"focus": focus, "element": next})
	return list


# ---------------------------------------------------------------- helpers

func _amount(made: Dictionary, key: String) -> int:
	return maxi(roundi(made["power"] * (made["data"] as HeroMoveData).value(key)), 1)


func _foes(sim: BattleSim) -> Array[BattleUnit]:
	return sim.living(BattleSim.Team.ENEMY)


func _team(sim: BattleSim) -> Array[BattleUnit]:
	var team: Array[BattleUnit] = []
	team.assign(sim.living(BattleSim.Team.PLAYER).filter(func(u: BattleUnit) -> bool: return not u.is_totem()))
	return team


## The enemy the player clicked, else the one it fights; null without enemies.
func _target(sim: BattleSim, made: Dictionary) -> BattleUnit:
	var foes := _foes(sim)
	return null if foes.is_empty() else FusionRules.front_foe(sim, made["unit"], foes)


## The hero the player clicked, else the weakest (not the caster itself with `other`).
func _friend(sim: BattleSim, made: Dictionary, other: bool = false) -> BattleUnit:
	var team := _team(sim)
	if other:
		team.erase(made["unit"])
	if team.has(sim.chosen_unit()):
		return sim.chosen_unit()
	return null if team.is_empty() else sim._ranked(team, Effect.Target.WEAKEST_ALLY)


func _near(sim: BattleSim, cell: Vector2i, reach: int) -> Array[BattleUnit]:
	var near: Array[BattleUnit] = []
	near.assign(_foes(sim).filter(func(u: BattleUnit) -> bool: return BattleSim.cells_apart(u.cell, cell) <= reach))
	return near


func _show(core: FusionRules, sim: BattleSim, made: Dictionary, targets: Array, turns: float = 0.0) -> void:
	core._announce(sim, made, targets, targets.map(func(u: BattleUnit) -> Vector2i: return u.cell), turns)


func _line(sim: BattleSim, cell: Vector2i, row: bool) -> Array[BattleUnit]:
	var line: Array[BattleUnit] = []
	line.assign(_foes(sim).filter(func(u: BattleUnit) -> bool: return u.cell.y == cell.y if row else u.cell.x == cell.x))
	return line


## Foes on the straight line between two cells: at most half a cell off it.
func _between(sim: BattleSim, from: Vector2i, to: Vector2i) -> Array[BattleUnit]:
	var line: Array[BattleUnit] = []
	line.assign(_foes(sim).filter(func(u: BattleUnit) -> bool:
		return Geometry2D.get_closest_point_to_segment(u.cell, from, to).distance_to(u.cell) <= 0.5))
	return line


func _cells_of_row(sim: BattleSim, row: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x in BattleSim.BOARD_WIDTH:
		if sim.layout.has_cell(Vector2i(x, row)):
			cells.append(Vector2i(x, row))
	return cells


func taunt(sim: BattleSim, unit: BattleUnit, foes: Array[BattleUnit]) -> void:
	for foe in foes:
		_taunts[foe.id] = {"unit": unit, "until": sim.tick + sim.turn_ticks_left()}
		foe.target = unit


## The hero this enemy has to attack now, or null.
func taunted_by(sim: BattleSim, enemy: BattleUnit) -> BattleUnit:
	var entry: Dictionary = _taunts.get(enemy.id, {})
	if entry.is_empty() or sim.tick > entry["until"] or not entry["unit"].is_alive() or entry["unit"].flags.has("wake"):
		return _newest_elder()
	return entry["unit"]


func _newest_elder() -> BattleUnit:
	for i in range(_spirits.size() - 1, -1, -1):
		var spirit: BattleUnit = _spirits[i]["unit"]
		if spirit.is_alive() and spirit.flags.has(DRAWS_ALL):
			return spirit
	return null


## A new turn: every enemy turns to the Elder Spirits again, the newest one last.
func renew_elders(sim: BattleSim) -> void:
	for entry in _own_spirits():
		if entry["unit"].flags.has(DRAWS_ALL):
			taunt(sim, entry["unit"], _foes(sim))


## HP per hero level, never deadly.
func _pay_hp(sim: BattleSim, unit: BattleUnit, per_level: float, cause: String) -> void:
	var cost := mini(roundi(per_level * unit.level), unit.hp - 1)
	if cost > 0:
		sim.lose_hp(unit, cost, cause, unit)


## Something harmful works on it.
static func has_debuff(unit: BattleUnit) -> bool:
	for status: int in BattleSim.DEBUFF_STATUSES:
		if unit.get_status(status as BattleUnit.Status) > 0:
			return true
	return unit.stun_ticks > 0 or unit.mods.any(func(m: Dictionary) -> bool:
		return m["stats"].keys().any(func(s: String) -> bool: return StatModEffect.is_harmful(s, m["stats"][s])))


func _stun(sim: BattleSim, foe: BattleUnit) -> void:
	if foe.is_alive() and not sim.finished:
		sim.add_status(foe, BattleUnit.Status.STUN, GameRules.stun_units(1.0))


## A burst of basic attacks right now; goes on to the next enemy when one falls.
func _attack_now(sim: BattleSim, unit: BattleUnit, times: int, target: BattleUnit = null) -> void:
	for i in times:
		var foes := _foes(sim)
		if foes.is_empty() or sim.finished or not unit.is_alive():
			return
		if target == null or not target.is_alive():
			target = FusionRules.front_foe(sim, unit, foes)
		sim._attack(unit, target)


# ---------------------------------------------------------------- Fire

func _cast_heatwave(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var front := _target(sim, made)
	if front == null:
		return []
	var hit := _near(sim, front.cell, 1).filter(func(u: BattleUnit) -> bool: return u.cell.y <= front.cell.y)
	_show(core, sim, made, hit)
	for foe: BattleUnit in hit:
		sim.add_status(foe, BattleUnit.Status.BURN, _amount(made, "burn_power"))
	return _typed(hit)


func _typed(list: Array) -> Array[BattleUnit]:
	var units: Array[BattleUnit] = []
	units.assign(list)
	return units


## The clicked enemy, else the one with the most of a status.
func _most(sim: BattleSim, status: BattleUnit.Status) -> BattleUnit:
	if sim.chosen_foe() != null:
		return sim.chosen_foe()
	var best: BattleUnit = null
	for foe in _foes(sim):
		if best == null or foe.get_status(status) > best.get_status(status):
			best = foe
	return best


func _cast_stoke(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var foe := _most(sim, BattleUnit.Status.BURN)
	if foe == null:
		return
	_show(core, sim, made, [foe])
	if foe.get_status(BattleUnit.Status.BURN) > 0:
		StatusRules.double_burn(sim, foe, foe.get_status(BattleUnit.Status.BURN))


func _cast_pyroclast(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var turns: float = made["data"].value("turns")
	_show(core, sim, made, [made["unit"]], turns)
	core._last(sim, made, &"siege", turns, [], {"dies_with": true})


func _cast_burning_charge(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var front := _target(sim, made)
	if front == null:
		return []
	var hit := _line(sim, front.cell, true)
	_show(core, sim, made, hit)
	core.move_near(sim, unit, Vector2(front.cell) + Vector2(0, 1))
	core._hit(sim, made, hit, "damage_power")
	sim.add_mod(unit, "move:burning_charge", {"speed": 1.0}, 1.0)
	return hit


func _cast_raise_the_banner(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, _team(sim))
	for hero in _team(sim):
		sim.add_mod(hero, "move:raise_the_banner", {"speed": made["data"].value("attacks")}, 1.0)


func _cast_wildspark(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var all: Array[BattleUnit] = []
	var last := -1
	for run in int(made["data"].value("runs")):
		var foes := _foes(sim)
		if foes.is_empty() or sim.finished or not unit.is_alive():
			break
		var column := core._fullest_line(sim, foes, unit, false, last)
		last = column
		var line := _line(sim, Vector2i(column, 0), false)
		if run == 0:
			_show(core, sim, made, line)
		else:
			core.step(sim, made, "run", line, line.map(func(u: BattleUnit) -> Vector2i: return u.cell))
		core._hit(sim, made, line, "damage_power")
		all.append_array(line)
		if unit.is_alive() and not sim.finished:
			core.move_near(sim, unit, Vector2(column, BattleSim.PLAYER_FIRST_ROW))
			unit.target = null
		if line.all(func(u: BattleUnit) -> bool: return u.is_alive()):
			break
	return all


func _cast_overdrive(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var foe := _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	_pay_hp(sim, unit, made["data"].value("cost"), "Redline")
	_attack_now(sim, unit, maxi(int(unit.hits_per_turn()), 1), foe)
	return [foe]


func _cast_blood_fuel(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	unit.flags["fueled"] = sim.turn
	_show(core, sim, made, [unit])
	_pay_hp(sim, unit, made["data"].value("cost"), "Blood Fuel")
	sim.request_energy(int(made["data"].value("energy")))


func _cast_hellcoil(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var turns: float = made["data"].value("turns")
	_show(core, sim, made, [unit], turns)
	core._last(sim, made, &"overheat", turns, [],
		{"haste": made["data"].value("haste"), "kills": unit.stats["kills"], "dies_with": true, "undying": true})


func _cast_ember_seed(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	sim.add_status(foe, BattleUnit.Status.BURN, _amount(made, "burn_power"))
	return [foe]


func _cast_wildfire(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := _most(sim, BattleUnit.Status.BURN)
	if foe == null:
		return []
	var near := _near(sim, foe.cell, 1)
	var burn := foe.get_status(BattleUnit.Status.BURN)
	_show(core, sim, made, near)
	core._hit(sim, made, near, "damage_power")
	for other in near:
		if other != foe and burn > 0 and other.is_alive() and not sim.finished:
			sim.add_status(other, BattleUnit.Status.BURN, burn)
	return near


func _cast_emberroot(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	return core._wildfire_seed(sim, made)


# ---------------------------------------------------------------- Water

func _cast_ice_wall(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var near := _near(sim, unit.cell, int(made["data"].value("reach")))
	_show(core, sim, made, [unit])
	sim.gain_block(unit)
	taunt(sim, unit, near)


func _cast_shatter(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	core._dual(sim, made, [foe] as Array[BattleUnit], _amount(made, "damage_power") * (2 if has_debuff(foe) else 1), made["magic"])
	return [foe]


func _cast_cryo_frame(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foes := _foes(sim)
	_show(core, sim, made, foes, 1.0)
	core._last(sim, made, &"zero", 1.0, [], {"ice": {}})
	for foe in foes:
		foe.stun_immune_ticks = 0
		# Bosses halve a stun, but the ice holds them the whole turn too.
		sim.stun(foe, sim.turn_ticks() * (2 if foe.is_boss else 1))
	core._hit(sim, made, foes, "damage_power")
	return foes


## An enemy lost HP to your side. Absolute Zero: it chains to everyone, and the ice can break.
func on_hp_lost(core: FusionRules, sim: BattleSim, source: BattleUnit, target: BattleUnit, amount: int) -> void:
	if _chaining or amount <= 0 or target.team != BattleSim.Team.ENEMY or sim.finished:
		return
	var zero := core._any(&"zero")
	if zero.is_empty():
		return
	_chaining = true
	for foe in _foes(sim):
		if foe != target and not sim.finished:
			sim.lose_hp(foe, amount, "Frost", source, false)
		_crack(sim, zero, foe, amount, source)
	_chaining = false


func _crack(sim: BattleSim, zero: Dictionary, foe: BattleUnit, amount: int, source: BattleUnit) -> void:
	if not foe.is_alive() or sim.finished:
		return
	var data: HeroMoveData = zero["cast"]["data"]
	if not foe.is_boss:
		if foe.hp * 100 < foe.max_hp * int(data.value("below")):
			sim.lose_hp(foe, foe.hp, "Frost", source, false)
		return
	var ice: Dictionary = zero["ice"]
	if ice.get(foe.id, 0) < 0:
		return
	ice[foe.id] = int(ice.get(foe.id, 0)) + amount
	if ice[foe.id] >= int(data.value("ice")):
		ice[foe.id] = -1
		sim.lose_hp(foe, maxi(roundi(foe.hp * data.value("boss") / 100.0), 1), "Frost", source, false)


func _cast_downpour(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var front := _target(sim, made)
	if front == null:
		return []
	var hit := _line(sim, front.cell, false)
	_show(core, sim, made, hit)
	core._hit(sim, made, hit, "damage_power")
	return hit


func _cast_ebb_and_flow(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, [made["unit"]])
	if _last_cards.has(CardData.Element.WATER):
		sim.request_card(_last_cards[CardData.Element.WATER]["card"])


func _cast_raincaller(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, _foes(sim), 1.0)
	core._last(sim, made, &"monsoon", NEVER / 1000.0, [], {"more": 0})


# ---------------------------------------------------------------- Earth

func _cast_repair_bloom(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var friend := _friend(sim, made)
	_show(core, sim, made, [friend])
	sim.heal(friend, _amount(made, "heal_power"), made["unit"])
	sim.add_status(friend, BattleUnit.Status.REGEN, int(made["data"].value("regen")))


func _cast_harvest(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, _team(sim))
	for unit: BattleUnit in _team(sim) + [sim.commander]:
		var regen := unit.get_status(BattleUnit.Status.REGEN)
		if regen > 0:
			sim.heal(unit, regen * BattleUnit.REGEN_POWER, made["unit"])


func _cast_bloom_engine(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var over := 0
	_show(core, sim, made, _team(sim))
	for hero in HealRules.with_you(sim, _team(sim)):
		over += sim.heal(hero, _amount(made, "heal_power"), made["unit"])
	var foes := _foes(sim)
	if over > 0 and not foes.is_empty():
		core.step(sim, made, "swarm", foes, foes.map(func(u: BattleUnit) -> Vector2i: return u.cell))
		core._dual(sim, made, foes, maxi(roundi(float(over) / foes.size()), 1), true)


func _cast_briar_shot(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	return _shoot_row(core, sim, made)


func _shoot_row(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var front := _target(sim, made)
	if front == null:
		return []
	var hit := _line(sim, front.cell, true)
	core._announce(sim, made, hit, _cells_of_row(sim, front.cell.y), 0.0)
	core._hit(sim, made, hit, "damage_power")
	return hit


func _cast_root_snare(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	foe.flags["snared"] = {"unit": made["unit"], "until": sim.tick + sim.turn_ticks_left()}
	_stun(sim, foe)
	core._hit(sim, made, [foe] as Array[BattleUnit], "damage_power")
	return [foe]


func _cast_briarwyn(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var hit := _shoot_row(core, sim, made)
	if not hit.is_empty():
		core._last(sim, made, &"thorns", NEVER / 1000.0, _cells_of_row(sim, hit[0].cell.y))
	return hit


func _cast_bark_up(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	_show(core, sim, made, [unit])
	sim.add_status(unit, BattleUnit.Status.THORNS, _amount(made, "thorns_power"))
	taunt(sim, unit, _near(sim, unit.cell, int(made["data"].value("reach"))))


func _cast_thorn_burst(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var near := _near(sim, unit.cell, int(made["data"].value("reach")))
	var amount := roundi(HeroRules.thorns(unit) * BattleUnit.THORNS_POWER * made["data"].value("times"))
	_show(core, sim, made, near)
	if amount > 0:
		core._dual(sim, made, near, amount, false)
	return near


func _cast_mosswarden(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	_show(core, sim, made, [unit], 1.0)
	core._last(sim, made, &"guard_all", 1.0, [], {"taken": 0, "dies_with": true})
	taunt(sim, unit, _foes(sim))


func _own_spirits() -> Array[Dictionary]:
	return _spirits.filter(func(s: Dictionary) -> bool: return s["unit"].is_alive())


## Spirits on your side that live now.
func spirit_count() -> int:
	return _own_spirits().size()


## A Spirit of a card: `made` needs "unit" (the owner), "data", "turns", "magic", "source", "element" and
## "body" (the element of the Spirit itself, else the owner's). With "elder" every enemy attacks it.
## Null when there is no room.
func summon_spirit(core: FusionRules, sim: BattleSim, made: Dictionary, near: Vector2, hp: int, attack: int) -> BattleUnit:
	var elder: bool = made.get("elder", false)
	var spirit := _add_spirit(core, sim, made, "Elder Spirit" if elder else "Spirit", near, hp, attack, null)
	if spirit != null and elder:
		spirit.flags[DRAWS_ALL] = true
		spirit.data.board_scale = 1.0
		taunt(sim, spirit, _foes(sim))
	return spirit


func _cast_spirit_call(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	_show(core, sim, made, [])
	_add_spirit(core, sim, made, "Spirit", Vector2(unit.cell) + Vector2(0, -1), _amount(made, "hp_power"), _amount(made, "bite_power"), null)


## Spirit Bell: Spirits of Spirit Call for `unit`, without a skill used; booked on the current source.
func call_spirits(core: FusionRules, sim: BattleSim, unit: BattleUnit, data: HeroMoveData, count: int) -> void:
	var made := {"data": data, "unit": unit, "power": float(HeroMoveData.stats_of(unit).get(data.stat, 0)),
		"magic": data.stat == HeroMoveData.MAGIC, "reacted": false, "source": sim.current_source(),
		"element": data.element_for(unit.element), "set": self}
	for i in count:
		_add_spirit(core, sim, made, "Spirit", Vector2(unit.cell) + Vector2(0, -1), _amount(made, "hp_power"),
			_amount(made, "bite_power"), null)


func _add_spirit(core: FusionRules, sim: BattleSim, made: Dictionary, title: String, near: Vector2, hp: int, attack: int,
		look: UnitData) -> BattleUnit:
	var unit: BattleUnit = made["unit"]
	var returned: bool = look != null or made.get("returned", false)
	# The oldest ordinary Spirit fades to make room.
	var crowd := SpiritRules.crowd(sim, _own_spirits(), returned)
	while not crowd.is_empty():
		var ordinary := crowd.filter(func(s: Dictionary) -> bool: return not s["unit"].flags.has(DRAWS_ALL))
		if ordinary.is_empty():
			return null
		_dismiss(core, sim, ordinary[0])
		crowd = SpiritRules.crowd(sim, _own_spirits(), returned)
	var spirit := core.summon(sim, title, made.get("body", unit.element), near, hp, attack)
	if spirit == null:
		return null
	spirit.flags[SPIRIT] = true
	if returned:
		spirit.flags[SpiritRules.RETURNED] = true
	if look != null:
		spirit.attack_range = look.attack_range
	spirit.flags["cast"] = made
	# Called while you plan: this turn counts as the first.
	var turns: int = made["turns"] if made.has("turns") else int(made["data"].value("turns"))
	_spirits.append({"unit": spirit, "until": sim.tick + sim.turn_ticks_left() + sim.turn_ticks() * (turns - 1 + BuildRelics.spirit_turns(sim))})
	core.step(sim, made, "sprout", [spirit], [spirit.cell])
	return spirit


func _dismiss(core: FusionRules, sim: BattleSim, entry: Dictionary) -> void:
	_spirits.erase(entry)
	var spirit: BattleUnit = entry["unit"]
	if spirit.is_alive():
		core.hurt_summon(sim, null, spirit, spirit.hp, "Fades")


func _cast_offering(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var spirits := _own_spirits()
	if spirits.is_empty():
		return
	_show(core, sim, made, [spirits[0]["unit"]])
	_dismiss(core, sim, spirits[0])
	sim.request_draw(int(made["data"].value("cards")))


func _cast_sporeveil(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, [])
	for dead in _dead.slice(-int(made["data"].value("count"))):
		_add_spirit(core, sim, made, dead["data"].display_name, Vector2(dead["cell"]) + Vector2(0, 3), maxi(dead["hp"] / 2, 1),
			dead["attack"] + _amount(made, "bite_power"), dead["data"])


# ---------------------------------------------------------------- Dark

# ---------------------------------------------------------------- SKILLs of items

func _cast_fire_nova(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foes := _foes(sim)
	_show(core, sim, made, foes)
	core._hit(sim, made, foes, "damage_power")
	for foe in foes:
		if foe.is_alive() and not sim.finished:
			sim.add_status(foe, BattleUnit.Status.BURN, int(made["data"].value("burn")))
	return foes


func _cast_frost_shard(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	return _bolt(core, sim, made, BattleUnit.Status.SILENCE, 1)


func _cast_holy_ray(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	return _bolt(core, sim, made, BattleUnit.Status.BLIND, 1)


func _cast_shadow_bolt(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	return _bolt(core, sim, made, BattleUnit.Status.POISON, int(made["data"].value("poison")))


func _bolt(core: FusionRules, sim: BattleSim, made: Dictionary, status: BattleUnit.Status, stacks: int) -> Array[BattleUnit]:
	var foe := _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	core._hit(sim, made, [foe] as Array[BattleUnit], "damage_power")
	if foe.is_alive() and not sim.finished:
		sim.add_status(foe, status, stacks)
	return [foe]


func _cast_night_kiss(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	sim.add_status(foe, BattleUnit.Status.POISON, int(made["data"].value("poison")))
	sim.add_status(foe, BattleUnit.Status.WEAK, int(made["data"].value("weak")))
	return [foe]


func _cast_wither(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := _most(sim, BattleUnit.Status.POISON)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	var amount := _amount(made, "damage_power") * (2 if StatusRules.is_poisoned(foe) else 1)
	core._dual(sim, made, [foe] as Array[BattleUnit], amount, false)
	return [foe]


func _cast_gloomorchid(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := sim.chosen_foe()
	if foe == null:
		for other in _foes(sim):
			if foe == null or other.hp > foe.hp:
				foe = other
	if foe == null:
		return []
	_show(core, sim, made, [foe], 1.0)
	core._last(sim, made, &"kiss", 1.0, [], {"victim": foe, "taken": 0})
	core._hit(sim, made, [foe] as Array[BattleUnit], "damage_power")
	return [foe]


func _cast_soul_drain(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	core._hit(sim, made, [foe] as Array[BattleUnit], "damage_power")
	var team := _team(sim)
	if not team.is_empty() and not sim.finished:
		sim.heal(sim._ranked(team, Effect.Target.WEAKEST_ALLY), _amount(made, "damage_power"), made["unit"])
	return [foe]


func _cast_open_grave(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, [made["unit"]])
	var last: Dictionary = _last_cards.get(CardData.Element.DARK, {})
	if not last.is_empty():
		_replay(sim, last["card"], last["focus"], -1)


## A card resolves again for free, without counting as played.
func _replay(sim: BattleSim, card: CardInstance, focus: BattleUnit, element: int) -> void:
	var outer := _replaying
	_replaying = true
	sim.resolve_again(card, focus if focus != null and focus.is_alive() else null, element)
	_replaying = outer


func _cast_gravemind_unit(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := sim.chosen_foe()
	if foe == null:
		for other in _foes(sim):
			if not other.is_boss and (foe == null or other.attack > foe.attack):
				foe = other
	if foe == null:
		foe = _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	if foe.is_boss:
		core._dual(sim, made, [foe] as Array[BattleUnit], maxi(roundi(foe.attack * made["data"].value("boss")), 1), true)
		return [foe]
	var more := _amount(made, "more_power")
	core.take_over(sim, made, foe, 1.0)
	foe.attack += more
	core.step(sim, made, "takeover", [foe], [foe.cell])
	return [foe]


func _cast_backstab(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	sim.place_behind(made["unit"], foe)
	core._dual(sim, made, [foe] as Array[BattleUnit], _amount(made, "damage_power") * (2 if foe.hp >= foe.max_hp else 1), false)
	return [foe]


func _cast_shadow_copy(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, [made["unit"]])
	copies_next = 1


func _cast_nullwing(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, [made["unit"]], 1.0)
	core._last(sim, made, &"twin", NEVER / 1000.0, [], {"dies_with": true})


# ---------------------------------------------------------------- Light

func _cast_shield_up(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, [made["unit"]])
	sim.gain_block(made["unit"])


func _cast_shield_slam(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var foe := _target(sim, made)
	if foe == null or unit.block <= 0:
		return []
	_show(core, sim, made, [foe])
	var used := unit.block
	unit.block = 0
	sim._emit("block", {"target": unit.id, "amount": -used, "block": 0})
	for i in used:
		core._hit(sim, made, [foe] as Array[BattleUnit], "damage_power")
	return [foe]


func _cast_aegis_01(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, _team(sim), 1.0)
	core._last(sim, made, &"bastion", NEVER / 1000.0)["hits"] = int(made["data"].value("hits"))


func _cast_lightburst(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, _team(sim))
	for hero in _team(sim):
		sim.add_status(hero, BattleUnit.Status.STRENGTH, _amount(made, "strength_power"))


func _cast_refract(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, [made["unit"]])
	refract_next = int(made["data"].value("targets"))


func _cast_lumenleaf(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, [made["unit"]], 1.0)
	prism_turn = sim.turn


func _cast_sunbeam(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var friend := _friend(sim, made)
	var hit := _between(sim, made["unit"].cell, friend.cell)
	_show(core, sim, made, [friend] + hit)
	sim.heal(friend, _amount(made, "heal_power"), made["unit"])
	core._hit(sim, made, hit, "damage_power")
	return hit


func _cast_pride(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var proud := _team(sim).filter(func(u: BattleUnit) -> bool: return u.hp >= u.max_hp and sim.can_act(u))
	_show(core, sim, made, proud)
	for hero: BattleUnit in proud:
		_attack_now(sim, hero, 1)


func _cast_solpetal(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, _team(sim), 1.0)
	core._last(sim, made, &"dawn", 1.0)


# ---------------------------------------------------------------- Lightning

func _cast_chain_arc(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var hit: Array[BattleUnit] = []
	var next := _target(sim, made)
	while next != null and hit.size() < int(made["data"].value("targets")):
		hit.append(next)
		var rest := _foes(sim).filter(func(u: BattleUnit) -> bool: return not hit.has(u))
		next = null if rest.is_empty() else sim._closest_to(_typed(rest), Vector2(hit[-1].cell))
	_show(core, sim, made, hit)
	core._hit(sim, made, hit, "damage_power")
	return hit


func _cast_overcharge(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	_show(core, sim, made, [unit])
	sim.add_mod(unit, "move:overcharge", {"speed": made["data"].value("attacks")}, 1.0)
	unit.flags["overcharged"] = sim.tick + sim.turn_ticks_left()


func _cast_stormpiercer(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foes := _foes(sim)
	if foes.is_empty():
		return foes
	core._last(sim, made, &"eye", 1.0)
	return (core._sets[2] as FusionMech)._eye_of_the_storm(core, sim, made)


func _cast_thunderclap(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var foe := _target(sim, made)
	if foe == null:
		return []
	core.move_near(sim, unit, Vector2(foe.cell) + Vector2(0, 1))
	var near := _near(sim, unit.cell, 1)
	if not near.has(foe):
		near.append(foe)
	_show(core, sim, made, near)
	core._hit(sim, made, near, "damage_power")
	for other in near:
		if other.is_alive() and not sim.finished:
			sim.add_status(other, BattleUnit.Status.SHOCK, 1)
	if unit.is_alive():
		sim.add_status(unit, BattleUnit.Status.STRENGTH, near.size() * int(made["data"].value("strength")))
	return near


func _cast_power_line(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var friend := _friend(sim, made, true)
	if friend == null:
		return
	_show(core, sim, made, [friend])
	var points: int = made["unit"].strength_total()
	if points > 0:
		sim.add_mod(friend, "move:power_line", {"strength": float(points)}, 1.0)


func _cast_titan_relay(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var foes := _foes(sim)
	if foes.is_empty():
		return foes
	var reach := 1 + maxi(unit.strength_total(), 0) / maxi(int(made["data"].value("step")), 1)
	var crater := foes[0].cell
	var most := -1
	for foe in foes:
		var count := _near(sim, foe.cell, reach).size()
		if count > most:
			most = count
			crater = foe.cell
	if sim.chosen_foe() != null:
		crater = sim.chosen_foe().cell
	var hit := _near(sim, crater, reach)
	core._announce(sim, made, hit, [crater], 0.0)
	core.move_near(sim, unit, Vector2(crater))
	unit.target = null
	core.step(sim, made, "land", hit, [crater])
	core._hit(sim, made, hit, "damage_power")
	return hit


func _cast_flash_step(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	core.move_near(sim, made["unit"], Vector2(foe.cell) + Vector2(0, 1))
	made["unit"].target = foe
	core._hit(sim, made, [foe] as Array[BattleUnit], "damage_power")
	return [foe]


func _cast_spark_loop(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, [made["unit"]])
	sim.request_draw(int(made["data"].value("cards")))


func _cast_voltstrider(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var hit: Array[BattleUnit] = []
	var next := _target(sim, made)
	_show(core, sim, made, [] if next == null else [next])
	for i in clampi(sim.cards_played, 1, int(made["data"].value("most"))):
		if next == null or sim.finished:
			break
		core.step(sim, made, "blink", [next], [next.cell, next.cell])
		core._hit(sim, made, [next] as Array[BattleUnit], "damage_power")
		if not hit.has(next):
			hit.append(next)
		var foes := _foes(sim)
		next = null if foes.is_empty() else foes[(foes.find(next) + 1) % foes.size()]
	return hit


# ---------------------------------------------------------------- the new SKILLs

func _cast_whirlwind(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var near := _near(sim, unit.cell, 1)
	if near.is_empty() and _target(sim, made) != null:
		near.append(_target(sim, made))
	_show(core, sim, made, near)
	core.line_cast = made
	for i in int(made["data"].value("times")):
		for foe in near:
			if foe.is_alive() and unit.is_alive() and not sim.finished:
				sim._attack(unit, foe)
	core.line_cast = {}
	return near


func _cast_battle_roar(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var near := _near(sim, unit.cell, int(made["data"].value("reach")))
	_show(core, sim, made, near)
	taunt(sim, unit, near)
	for foe in near:
		sim.add_status(foe, BattleUnit.Status.WEAK, int(made["data"].value("weak")))


func _cast_smoke_bomb(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	_show(core, sim, made, [unit])
	unit.flags["smoke"] = sim.tick + sim.turn_ticks_left()


func _cast_cut_throat(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	core._hit(sim, made, [foe] as Array[BattleUnit], "damage_power")
	if not foe.is_alive() and not _refills.has(made["unit"]):
		_refills.append(made["unit"])
	return [foe]


func _cast_comet(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := sim.chosen_foe()
	var reach := int(made["data"].value("reach"))
	if foe == null:
		var most := 0
		for other in _foes(sim):
			if _near(sim, other.cell, reach).size() > most:
				most = _near(sim, other.cell, reach).size()
				foe = other
	if foe == null:
		return []
	var hit := _near(sim, foe.cell, reach)
	core._announce(sim, made, hit, [foe.cell], 0.0)
	core._dual(sim, made, hit, _amount(made, "damage_power") + _amount(made, "more_power") * sim.counts.other_cards(sim, made["unit"]), true)
	return hit


func _cast_mana_surge(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, [made["unit"]])
	sim.request_energy(1)
	sim.request_draw(1)


func _cast_provoke(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, [made["unit"]])
	taunt(sim, made["unit"], _foes(sim))


func _cast_shield_toss(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	core._hit(sim, made, [foe] as Array[BattleUnit], "damage_power")
	var team := _team(sim)
	if not team.is_empty() and not sim.finished:
		sim.gain_block(sim._ranked(team, Effect.Target.WEAKEST_ALLY))
	return [foe]


func _cast_bear_trap(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	_stun(sim, foe)
	foe.flags["trapped"] = true
	return [foe]


func _cast_take_aim(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, [made["unit"]])
	made["unit"].flags["aimed"] = made["data"].value("times")


func _cast_sanctuary(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var near := _team(sim).filter(func(u: BattleUnit) -> bool:
		return BattleSim.cells_apart(u.cell, unit.cell) <= int(made["data"].value("reach")))
	_show(core, sim, made, near)
	for hero: BattleUnit in near:
		sim.heal(hero, _amount(made, "heal_power"), unit)
		sim.add_status(hero, BattleUnit.Status.REGEN, int(made["data"].value("regen")))


func _cast_purify(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, _team(sim))
	for hero in _team(sim):
		var gone := int(hero.stun_ticks > 0)
		for status: BattleUnit.Status in BattleSim.DEBUFF_STATUSES:
			gone += int(status != BattleUnit.Status.POISON and hero.get_status(status) > 0)
		sim.cleanse(hero)
		if gone > 0:
			sim.heal(hero, _amount(made, "heal_power") * gone, made["unit"])


func _cast_blessing(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var friend := _friend(sim, made)
	_show(core, sim, made, [friend])
	friend.flags["blessed"] = true


# ---------------------------------------------------------------- burning ground

## Sets cells on fire: enemies on them get Burn when the turn ends.
func ignite(sim: BattleSim, cells: Array[Vector2i], unit: BattleUnit) -> void:
	var until := sim.tick + sim.turn_ticks_left() + sim.turn_ticks() * (FIRE_GROUND_TURNS - 1)
	for cell in cells:
		if not sim.layout.has_cell(cell):
			continue
		var zone := "ground_%d_%d" % [cell.x, cell.y]
		if not _ground.has(cell):
			sim._emit("zone", {"id": zone, "kind": "fire", "cells": [cell] as Array[Vector2i], "seconds": FIRE_GROUND_TURNS * sim.rules.turn_seconds,
				"team": BattleSim.Team.PLAYER})
		_ground[cell] = {"until": until, "zone": zone, "unit": unit}


func _burn_ground(sim: BattleSim) -> void:
	var doubled := sim.relic_rules != null and sim.relic_rules.has(&"hellmouth")
	for foe in _foes(sim):
		if _ground.has(foe.cell) and not sim.finished:
			var previous := [sim._caster, sim._source]
			sim._caster = _ground[foe.cell]["unit"]
			sim._source = {}
			ground_burns = true
			if doubled: # Hellmouth's second half never takes Burn above the cap.
				StatusRules.add_burn_capped(sim, foe, GROUND_BURN * 2,
					maxi(BattleUnit.BURN_DOUBLE_CAP, foe.get_status(BattleUnit.Status.BURN) + GROUND_BURN))
			else:
				sim.add_status(foe, BattleUnit.Status.BURN, GROUND_BURN)
			ground_burns = false
			sim._caster = previous[0]
			sim._source = previous[1]
	for cell: Vector2i in _ground.keys():
		if sim.tick >= _ground[cell]["until"]:
			sim._emit("zone_end", {"id": _ground[cell]["zone"]})
			_ground.erase(cell)


# ---------------------------------------------------------------- hooks

func on_tick(core: FusionRules, sim: BattleSim) -> void:
	for unit in _refills.duplicate():
		_refills.erase(unit)
		if unit.is_alive() and unit.max_mana > 0:
			sim.gain_mana(unit, unit.max_mana)
	if sim.tick % sim.turn_ticks() != 0:
		return
	_burn_ground(sim)
	for entry in _spirits.duplicate():
		if sim.tick >= entry["until"] or not entry["unit"].is_alive():
			_dismiss(core, sim, entry)


func turn_end(core: FusionRules, sim: BattleSim, effect: Dictionary) -> void:
	var made: Dictionary = effect["cast"]
	var data: HeroMoveData = made["data"]
	match effect["kind"]:
		&"monsoon":
			var amount: int = _amount(made, "rain_power") + _amount(made, "more_power") * int(effect["more"])
			for foe in _foes(sim):
				sim.isolated_hit(made["unit"], foe, amount, int(made["element"]), true, made["source"], true, false)
		&"thorns":
			for foe in _foes(sim):
				if effect["cells"].has(foe.cell):
					sim.isolated_hit(made["unit"], foe, _amount(made, "thorns_power"), int(made["element"]), false, made["source"], true, false)


func finish(core: FusionRules, sim: BattleSim, effect: Dictionary) -> void:
	var made: Dictionary = effect["cast"]
	var data: HeroMoveData = made["data"]
	var unit: BattleUnit = effect["unit"]
	match effect["kind"]:
		&"siege":
			unit.target = null
		&"overheat":
			if unit.is_alive() and unit.stats["kills"] <= effect["kills"] and unit.hp > 1 and not sim.finished:
				sim.lose_hp(unit, unit.hp - 1, "Overheat", unit)
		&"guard_all":
			var foes := _foes(sim)
			var total: float = effect["taken"] * data.value("share")
			if total >= 1.0 and not foes.is_empty():
				core.step(sim, made, "burst", foes, [unit.cell])
				core._dual(sim, made, foes, maxi(roundi(total / foes.size()), 1), false)
		&"kiss":
			var victim: BattleUnit = effect["victim"]
			if victim.is_alive() and effect["taken"] > 0:
				core.step(sim, made, "bloom", [victim], [victim.cell])
				core._dual(sim, made, [victim] as Array[BattleUnit], effect["taken"], false)
		&"dawn":
			for hero in HealRules.with_you(sim, _team(sim)):
				sim.heal(hero, hero.max_hp, unit)
		&"bastion":
			var stopped := int(data.value("hits")) - int(effect["hits"])
			for i in stopped:
				var foes := _foes(sim)
				if foes.is_empty() or sim.finished:
					break
				core._hit(sim, made, [foes[i % foes.size()]] as Array[BattleUnit], "damage_power")


func on_died(_core: FusionRules, sim: BattleSim, unit: BattleUnit) -> void:
	if unit.team == BattleSim.Team.ENEMY and not unit.is_boss and not unit.summoned:
		_dead.append({"data": unit.data, "hp": unit.max_hp, "attack": unit.attack, "cell": unit.cell})


## Smoke Bomb.
static func untouchable(sim: BattleSim, unit: BattleUnit) -> bool:
	return sim.tick <= int(unit.flags.get("smoke", -1))


## Smoke Bomb, Root Snare and Bear Trap. Uses up the trap.
func forced_crit(sim: BattleSim, source: BattleUnit, target: BattleUnit, basic: bool) -> bool:
	if source.team != BattleSim.Team.PLAYER:
		return false
	if target.flags.has("trapped"):
		target.flags.erase("trapped")
		return true
	if not basic:
		return false
	var snare: Dictionary = target.flags.get("snared", {})
	return untouchable(sim, source) or (not snare.is_empty() and snare["unit"] == source and sim.tick <= snare["until"])


## Take Aim: the factor of this attack, once.
static func aim_factor(unit: BattleUnit) -> float:
	if not unit.flags.has("aimed"):
		return 1.0
	var factor: float = unit.flags["aimed"]
	unit.flags.erase("aimed")
	return factor


## After a basic attack that hit: Siege Mode, Overcharge, Eye of the Storm.
func after_attack(core: FusionRules, sim: BattleSim, unit: BattleUnit, foe: BattleUnit, strength: int) -> void:
	if unit.team != BattleSim.Team.PLAYER or sim.finished or _chaining:
		return
	var siege := core._of(unit, &"siege")
	if not siege.is_empty() and siege["cast"]["data"] is HeroMoveData:
		var cells: Array[Vector2i] = []
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				cells.append(foe.cell + Vector2i(dx, dy))
		ignite(sim, cells, unit)
	var others: Array[BattleUnit] = []
	if not core._any(&"eye").is_empty():
		others = _typed(_foes(sim).filter(func(u: BattleUnit) -> bool: return u != foe))
	elif sim.tick <= int(unit.flags.get("overcharged", -1)):
		var rest := _typed(_foes(sim).filter(func(u: BattleUnit) -> bool: return u != foe))
		if not rest.is_empty():
			others.append(sim._closest_to(rest, Vector2(foe.cell)))
	for other in others:
		if not sim.finished:
			sim.isolated_hit(unit, other, strength, int(unit.element), false, sim._source, true, false)
