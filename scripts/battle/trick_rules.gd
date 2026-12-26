class_name TrickRules
extends RefCounted
## The trick of an Epic fight (TrickData), done by its leader, the first enemy; null without one. It works when
## a planning starts, from turn 1 on (curses from turn 2), and stops when the leader dies or changes sides.
## Random picks come from sim.rng. Event `trick` {id, step, unit (the leader), target / targets, amount}: curse,
## steal, return, lost, freeze {cards}, lock, unlock, tax, bomb {target, cell, hp, turns}, explode {targets}, end.

## Flag of a bomb: it stands still, never attacks and keeps no fight going.
const BOMB := "bomb"
const FOLDER := "res://data/tricks"

static var _library: Dictionary = {} ## StringName -> TrickData

var data: TrickData
var leader: BattleUnit
## Cards of the hand that can't be used this turn (freeze()).
var frozen: Array[CardInstance] = []
## The unit whose skill is locked, or null.
var jailed: BattleUnit
## Your own skill that is locked, -1 = none.
var jailed_skill: int = -1
## The bomb on the field, or null.
var bomb: BattleUnit

## Weak, so that the sim and its rules don't keep each other alive.
var _sim_ref: WeakRef
var _act: int = 1
var _over: bool = false
var _curses: int = 0
## Gold the thief carries, and gold that is gone for good.
var _held: int = 0
var _lost: int = 0
var _frozen_turn: int = 0
var _taxed_turn: int = 0
var _bombs: int = 0
var _bomb_turn: int = 0 ## The turn the bomb was laid.
var _next_bomb: int = 1 ## The first turn the next one can be laid.


## For screens: also works once the trick itself is gone.
static func data_of(id: StringName) -> TrickData:
	if _library.is_empty():
		_library = ContentLibrary._load_folder(FOLDER)
	return _library.get(id)


static func create(sim: BattleSim, encounter: EncounterData, act: int) -> TrickRules:
	if encounter.kind != EncounterData.Kind.ELITE or encounter.trick == null or sim.leader == null:
		return null
	var rules := TrickRules.new()
	rules._sim_ref = weakref(sim)
	rules._act = act
	rules.data = encounter.trick
	rules.leader = sim.leader
	rules.leader.display_name = "%s the %s" % [rules.leader.display_name, rules.data.display_name]
	if not encounter.champion:
		rules.leader.max_hp = maxi(roundi(rules.leader.max_hp * sim.rules.trick_leader_hp), 1)
		rules.leader.hp = rules.leader.max_hp
	return rules


func value(key: String) -> float:
	return data.value(key, _act)


func works() -> bool:
	return not _over and leader.is_alive() and not leader.flags.has("taken")


# ---------------------------------------------------------------- the fight

func on_start(sim: BattleSim) -> void:
	_work(sim)


## A planning phase starts, `sim.turn` is already the new turn.
func on_turn(sim: BattleSim) -> void:
	frozen.clear()
	_work(sim)


func _work(sim: BattleSim) -> void:
	if not works():
		_clear_bomb(sim)
		_lock(sim, null, -1)
		return
	match data.id:
		&"hexer", &"trapper":
			if sim.round_turn(sim.turn) >= 2 and _curses < int(value("max")):
				_curses += 1
				_emit(sim, &"curse", {"amount": _curses})
				sim._emit("add_curse", {"card_id": String(data.curse.id), "name": data.curse.display_name, "fight_only": true})
		&"jailer":
			_jail(sim)
		&"bomber":
			if bomb == null and sim.turn >= _next_bomb:
				_lay_bomb(sim)


## The turn is over, `sim.turn` is still that turn.
func on_turn_end(sim: BattleSim) -> void:
	if not works():
		return
	match data.id:
		&"thief":
			_steal(sim)
		&"bomber":
			if bomb != null and turns_to_blast(sim) <= 1:
				_explode(sim)


func on_died(sim: BattleSim, unit: BattleUnit) -> void:
	if unit == bomb:
		_bomb_gone(sim)
	elif unit == leader:
		_end(sim)
	elif unit == jailed and works():
		_jail(sim)


## Taken over by you at the end counts as beaten: nothing of it is left on the field.
func on_finish(sim: BattleSim, winner: String) -> void:
	if winner == "player" and not _over:
		_end(sim)


func _end(sim: BattleSim) -> void:
	_over = true
	frozen.clear()
	_clear_bomb(sim)
	_lock(sim, null, -1)
	if _held > 0:
		sim.purse += _held
		var back := _held
		_held = 0
		_emit(sim, &"return", {"amount": back})
	_emit(sim, &"end")


## A card of the deck was played.
func on_card(sim: BattleSim) -> void:
	var tax := extra_cost()
	_taxed_turn = sim.turn
	if tax > 0:
		_emit(sim, &"tax", {"amount": tax})


# ---------------------------------------------------------------- questions

## Energy on top of the cost of the next card of the deck.
func extra_cost() -> int:
	var sim: BattleSim = _sim_ref.get_ref()
	return int(value("energy")) if data.id == &"taxer" and works() and _taxed_turn < sim.turn else 0


## Freezes cards of the hand for this turn. Whoever owns the hand calls it once the turn's cards are drawn; a
## second call in the same turn changes nothing. Curses stay as they are, a card you could pay goes first.
func freeze(hand: Array[CardInstance]) -> Array[CardInstance]:
	var sim: BattleSim = _sim_ref.get_ref()
	if data.id != &"freezer" or not works() or sim.finished or _frozen_turn >= sim.turn:
		return frozen
	_frozen_turn = sim.turn
	var rest: Array[CardInstance] = []
	rest.assign(hand.filter(func(c: CardInstance) -> bool: return c.data.is_castable()))
	for i in int(value("cards")):
		if rest.is_empty():
			break
		var payable := rest.filter(func(c: CardInstance) -> bool: return c.get_cost() <= sim.rules.energy_per_round)
		var from: Array = rest if payable.is_empty() else payable
		var card: CardInstance = from[sim.rng.randi_range(0, from.size() - 1)]
		rest.erase(card)
		frozen.append(card)
	if not frozen.is_empty():
		var names := frozen.map(func(c: CardInstance) -> String: return String(c.data.id))
		sim.command_log.append({"tick": sim.tick, "turn": sim.turn, "freeze": names})
		_emit(sim, &"freeze", {"cards": names, "amount": frozen.size()})
	return frozen


## Gold that does not come back as things stand: lost, or still with a living thief.
func gold_gone() -> int:
	return _lost + _held


## Turns that still run in full or in part before the bomb goes off.
func turns_to_blast(sim: BattleSim) -> int:
	return maxi(_bomb_turn + int(value("turns")) - sim.turn, 0) if bomb != null else 0


## Who the blast hits and for how much: [[unit, damage]].
func blast_hits(sim: BattleSim) -> Array[Array]:
	var hits: Array[Array] = []
	var team := sim.living(BattleSim.Team.PLAYER)
	if not sim._has_fighters():
		team.append(sim.commander)
	for unit in team:
		hits.append([unit, maxi(roundi(unit.max_hp * value("percent") / 100.0), 1)])
	return hits


## The enemies worth killing first, the most urgent one first.
func prey() -> Array[BattleUnit]:
	var list: Array[BattleUnit] = []
	if works():
		if bomb != null:
			list.append(bomb)
		list.append(leader)
	return list


## For the screen: {"id", "name", "text", "unit" (id of the leader), "active", "note"}, "target" (id) of what is
## locked or laid and "turns_left" of a thief or a bomb.
func status() -> Dictionary:
	var sim: BattleSim = _sim_ref.get_ref()
	var row := {"id": data.id, "name": data.display_name, "text": data.describe(_act), "unit": leader.id,
		"active": works(), "note": ""}
	if not works():
		row["note"] = "Stopped"
		if _lost > 0:
			row["note"] = "%d gold lost" % _lost
		return row
	match data.id:
		&"hexer", &"trapper":
			row["note"] = "%d of %d" % [_curses, int(value("max"))]
		&"thief":
			var left := maxi(int(value("turns")) + 1 - sim.round_turn(sim.turn), 0)
			row["turns_left"] = left
			row["note"] = "%d gold stolen, %s left" % [_held, BanRules._turns(left)] if left > 0 else "%d gold lost" % _lost
		&"freezer":
			row["note"] = ", ".join(PackedStringArray(frozen.map(func(c: CardInstance) -> String: return c.get_display_name())))
		&"jailer":
			if jailed != null:
				row["target"] = jailed.id
				row["note"] = "%s is locked" % jailed.display_name
			elif jailed_skill >= 0:
				row["target"] = sim.commander.id
				row["note"] = "%s is locked" % sim.player_skills[jailed_skill].data.display_name
		&"taxer":
			row["note"] = "Next card +%d energy" % extra_cost() if extra_cost() > 0 else "Paid this turn"
		&"bomber":
			row["turns_left"] = turns_to_blast(sim)
			if bomb != null:
				row["target"] = bomb.id
				row["note"] = "Explodes in %s" % BanRules._turns(turns_to_blast(sim))
			else:
				row["note"] = "Next bomb in turn %d" % _next_bomb
	return row


# ---------------------------------------------------------------- the tricks

func _steal(sim: BattleSim) -> void:
	var amount := mini(int(value("gold")), sim.purse)
	if amount > 0:
		sim.purse -= amount
		_held += amount
		_emit(sim, &"steal", {"amount": amount, "purse": sim.purse})
	# From here on killing it brings nothing back.
	if _held > 0 and sim.round_turn(sim.turn) >= int(value("turns")):
		var gone := _held
		_lost += gone
		_held = 0
		_emit(sim, &"lost", {"amount": gone})


func _jail(sim: BattleSim) -> void:
	if (jailed != null and jailed.is_alive()) or (jailed_skill >= 0 and sim.strongest_hero() == null):
		return
	var hero := sim.strongest_hero()
	if hero == null and sim.player_skills.is_empty() and not sim.companions.is_empty():
		hero = BattleSim.strongest_of(sim.companions)
	_lock(sim, hero, 0 if hero == null and not sim.player_skills.is_empty() else -1)


func _lock(sim: BattleSim, unit: BattleUnit, own_skill: int) -> void:
	if unit == jailed and own_skill == jailed_skill:
		return
	if jailed != null or jailed_skill >= 0:
		_emit(sim, &"unlock", {"target": jailed.id if jailed != null else sim.commander.id, "index": jailed_skill})
	jailed = unit
	jailed_skill = own_skill
	if jailed != null or jailed_skill >= 0:
		_emit(sim, &"lock", {"target": jailed.id if jailed != null else sim.commander.id, "index": jailed_skill})


func _lay_bomb(sim: BattleSim) -> void:
	var free: Array[Vector2i] = []
	for y in BattleSim.PLAYER_FIRST_ROW:
		for x in BattleSim.BOARD_WIDTH:
			var cell := Vector2i(x, y)
			if sim.layout.has_cell(cell) and sim.unit_at(cell) == null:
				free.append(cell)
	if free.is_empty():
		return
	bomb = sim._make_unit(data.unit, 1, BattleSim.Team.ENEMY, free[sim.rng.randi_range(0, free.size() - 1)])
	_bombs += 1
	bomb.id = "enemy_bomb_%d" % _bombs
	bomb.max_hp = maxi(roundi(leader.max_hp * value("hp") / 100.0), 1)
	bomb.hp = bomb.max_hp
	bomb.flags[BOMB] = true
	_bomb_turn = sim.turn
	sim.units.append(bomb)
	_emit(sim, &"bomb", {"target": bomb.id, "cell": bomb.cell, "hp": bomb.hp, "turns": int(value("turns"))})


## One skill on everybody: a point of Block stops it.
func _explode(sim: BattleSim) -> void:
	var hits := blast_hits(sim)
	_emit(sim, &"explode", {"target": bomb.id, "targets": hits.map(func(hit: Array) -> String: return hit[0].id),
		"amount": int(value("percent"))})
	_clear_bomb(sim)
	var outer_skill := sim.begin_skill()
	for hit in hits:
		var target: BattleUnit = hit[0]
		if sim.finished:
			break
		if not target.is_alive():
			continue
		if sim.use_block(target):
			target.stats["blocked"] += hit[1]
			sim._emit("block", {"target": target.id, "amount": -1, "block": target.block})
		else:
			sim.lose_hp(target, hit[1], "Bomb", leader, false)
	sim.end_skill(outer_skill)
	sim._check_end()


## Takes the bomb off the field; nobody gets credit for it.
func _clear_bomb(sim: BattleSim) -> void:
	if bomb == null:
		return
	bomb.hp = 0
	sim._emit("died", {"unit": bomb.id})
	_bomb_gone(sim)


## The next one comes after a turn without.
func _bomb_gone(sim: BattleSim) -> void:
	bomb.target = null
	bomb = null
	_next_bomb = sim.turn + 2


func _emit(sim: BattleSim, step: StringName, extra: Dictionary = {}) -> void:
	var event := {"id": data.id, "step": step, "unit": leader.id}
	event.merge(extra)
	sim._emit("trick", event)
