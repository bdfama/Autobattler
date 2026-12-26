class_name BanRules
extends RefCounted
## What the boss of this fight forbids (BanData); null without a ban. RunState rolls the bans, BattleSim calls
## the hooks. No rng. The bans sleep in turns 1..off_turns (Ban Breaker) and end with the boss, the first enemy.
## Event `ban` {id, step, ...}: on {element}, toll {amount, purse}, spent (one_bang), hold / free {unit}, end.

const FOLDER := "res://data/bans"
## Sources of damage that are no card and no skill: an element lock leaves them alone.
const NOT_LOCKED: Array[StringName] = [&"attack", &"relic", &"recipe", &"totem", &"other"]
## `wake` of the hostage: only this file lets it go.
const HELD := 1 << 30

static var _library: Dictionary = {} ## StringName -> BanData

var boss: BattleUnit
## The hero that sits out now, or null.
var hostage: BattleUnit
## Gold the toll took.
var tolled: int = 0

## Weak, so that the sim and its rules don't keep each other alive.
var _sim_ref: WeakRef
var _bans: Array[Dictionary] = [] ## {"data": BanData, "element": int}
var _off_turns: int = 0
## The turn the bans started to count: that of the round.
var _first: int = 1
## Detonates played while one_bang worked.
var _bangs: int = 0
var _awake: bool = false


static func data_of(id: StringName) -> BanData:
	if _library.is_empty():
		_library = ContentLibrary._load_folder(FOLDER)
	return _library.get(id)


static func create(sim: BattleSim, bans: Array[Dictionary], off_turns: int) -> BanRules:
	var rules := BanRules.new()
	rules._sim_ref = weakref(sim)
	for ban in bans:
		var data := data_of(ban["id"])
		if data != null:
			rules._bans.append({"data": data, "element": int(ban.get("element", 0))})
	if rules._bans.is_empty() or sim.leader == null:
		return null
	rules.boss = sim.leader
	rules._off_turns = off_turns
	rules._first = sim.round_start_turn
	return rules


# ---------------------------------------------------------------- the fight

func on_start(sim: BattleSim) -> void:
	_refresh(sim)


## A planning phase starts, `sim.turn` is already the new turn.
func on_turn(sim: BattleSim) -> void:
	_refresh(sim)


## Whatever else hides and shows units (relics, bonds) does not free the hostage.
func on_tick(_sim: BattleSim) -> void:
	if hostage != null and hostage.is_alive():
		hostage.flags["wake"] = HELD


func on_died(sim: BattleSim, unit: BattleUnit) -> void:
	if unit == hostage:
		hostage = null
		unit.flags.erase("wake")
	if unit == boss:
		_refresh(sim)
		for ban in _bans:
			_emit(sim, ban["data"], &"end")


## You played a card or a skill of a hero.
func on_card(sim: BattleSim, type: int) -> void:
	var data := _working(&"one_bang", sim.turn)
	if data == null or type != CardData.ComboType.DETONATE:
		return
	_bangs += 1
	if _bangs == int(data.value("count")):
		_emit(sim, data, &"spent")


## A card of the deck was played.
func pay_toll(sim: BattleSim) -> void:
	var data := _working(&"toll", sim.turn)
	var amount := mini(int(data.value("gold")), sim.purse) if data != null else 0
	if amount <= 0:
		return
	sim.purse -= amount
	tolled += amount
	_emit(sim, data, &"toll", {"amount": amount, "purse": sim.purse})


# ---------------------------------------------------------------- questions

## Why this card (of the deck, or an own skill) can't be played; "" when it can.
func card_refusal(sim: BattleSim, card: CardInstance) -> String:
	if card.data.combo_type == CardData.ComboType.BRIDGE and card.data.has_combo_type():
		var bridges := _working(&"no_bridge", sim.turn)
		if bridges != null:
			return bridges.display_name
	if card.data.combo_type == CardData.ComboType.DETONATE and _bang_spent(sim.turn):
		return data_of(&"one_bang").display_name
	return ""


func skill_refusal(unit: BattleUnit) -> String:
	return data_of(&"hostage").display_name if unit == hostage else ""


func slot_refusal(sim: BattleSim) -> String:
	var data := _working(&"closed_book", sim.turn)
	return data.display_name if data != null else ""


## The type a hero's skill card counts as.
func skill_type(sim: BattleSim, type: int) -> int:
	return CardData.ComboType.CHAIN if type == CardData.ComboType.DETONATE and _bang_spent(sim.turn) else type


## Cards fewer that are drawn at the start of this turn.
func draw_less() -> int:
	var data := _working(&"small_hand", _sim().turn)
	return int(data.value("cards")) if data != null else 0


## On a hit of `source` with `element`; `kind` is that of its FightSources row, empty in a dry run.
func damage_factor(sim: BattleSim, source: BattleUnit, element: int, basic_attack: bool, kind: StringName) -> float:
	if basic_attack or source.team != BattleSim.Team.PLAYER or kind in NOT_LOCKED or element != _locked_element(sim.turn):
		return 1.0
	return 1.0 - data_of(&"element_lock").value("percent") / 100.0


## What an enemy can go for: not the hostage.
func seen_by_enemies(heroes: Array[BattleUnit]) -> Array[BattleUnit]:
	var seen: Array[BattleUnit] = []
	seen.assign(heroes.filter(func(u: BattleUnit) -> bool: return u != hostage))
	return seen


## For the screen, in the order of the run: {"id", "element", "name", "text", "off", "turns_left" (until it
## starts), "note"}, and "unit" (id) of the hostage.
func status() -> Array[Dictionary]:
	var sim := _sim()
	var rows: Array[Dictionary] = []
	for ban in _bans:
		var data: BanData = ban["data"]
		var element: int = ban["element"]
		var row := {"id": data.id, "element": element, "name": data.title(element), "text": data.describe(element),
			"off": not _is_on(data, sim.turn), "turns_left": 0, "note": ""}
		if not boss.is_alive():
			row["note"] = "The boss is down"
		elif sim.round_turn(sim.turn) <= _off_turns:
			row["turns_left"] = _off_turns + 1 - sim.round_turn(sim.turn)
			row["note"] = "Starts in %s" % _turns(row["turns_left"])
		else:
			row["note"] = _note(sim, data)
		if data.id == &"hostage" and hostage != null:
			row["unit"] = hostage.id
		rows.append(row)
	return rows


func _note(sim: BattleSim, data: BanData) -> String:
	match data.id:
		&"toll":
			return "%d gold paid" % tolled
		&"one_bang":
			var left := maxi(int(data.value("count")) - _bangs, 0)
			return "%d Detonate left" % left if left > 0 else "No Detonates left"
		&"hostage":
			if hostage == null:
				return "Nobody is held"
			return "%s is back in %s" % [hostage.display_name, _turns(int(data.value("turns")) + 1 - sim.round_turn(sim.turn))]
	return ""


static func _turns(count: int) -> String:
	return "%d turn%s" % [count, "" if count == 1 else "s"]


# ---------------------------------------------------------------- inside

func _sim() -> BattleSim:
	return _sim_ref.get_ref()


func _is_on(data: BanData, turn: int) -> bool:
	var own := turn - _first + 1
	return own > _off_turns and boss.is_alive() and (data.id != &"hostage" or own <= int(data.value("turns")))


## The ban `id` while it works in `turn`, else null.
func _working(id: StringName, turn: int) -> BanData:
	for ban in _bans:
		if ban["data"].id == id and _is_on(ban["data"], turn):
			return ban["data"]
	return null


func _bang_spent(turn: int) -> bool:
	var data := _working(&"one_bang", turn)
	return data != null and _bangs >= int(data.value("count"))


## -1 without one.
func _locked_element(turn: int) -> int:
	for ban in _bans:
		if ban["data"].id == &"element_lock" and _is_on(ban["data"], turn):
			return ban["element"]
	return -1


## Brings the Mult and the hostage in line with the bans that work now.
func _refresh(sim: BattleSim) -> void:
	var on := sim.round_turn(sim.turn) > _off_turns and boss.is_alive()
	sim.mult.muted_element = _locked_element(sim.turn)
	if on and not _awake:
		for ban in _bans:
			if _is_on(ban["data"], sim.turn):
				_emit(sim, ban["data"], &"on", {"element": ban["element"]})
	_awake = on
	var data := _working(&"hostage", sim.turn)
	if data == null and hostage != null:
		hostage.flags.erase("wake")
		_emit(sim, data_of(&"hostage"), &"free", {"unit": hostage.id})
		hostage = null
	elif data != null and hostage == null:
		hostage = sim.strongest_hero()
		if hostage != null:
			hostage.flags["wake"] = HELD
			_emit(sim, data, &"hold", {"unit": hostage.id})


func _emit(sim: BattleSim, data: BanData, step: StringName, extra: Dictionary = {}) -> void:
	var event := {"id": data.id, "step": step}
	event.merge(extra)
	sim._emit("ban", event)
