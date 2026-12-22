class_name TeamMult
extends RefCounted
## The Mult of a fight: all damage of the player's side to enemies is multiplied by it.
## It starts at x1, every reaction and card adds to it, and charms apply left to right
## after those base rows. Pure logic without rng; BattleSim feeds it what happens.

## Rules that count during the fight; all others are fixed when the fight starts.
const LIVE_RULES: Array[StringName] = [&"reaction", &"crit", &"kill", &"card", &"cards", &"alternate", &"big_card", &"skill", &"time"]
## Base rows in front of the charm seats.
const BASE_ROWS := 2

## Highest value of this fight.
var best: float = 1.0

var _value: float = 1.0
var _last_element: int = CardData.Element.NEUTRAL ## Of the last card with an element.
var _rows: Array[Dictionary] = []
## Called as emit("mult", data).
var _emit: Callable


func _init(rules: GameRules, emit: Callable) -> void:
	_emit = emit
	_rows = [
		_row(&"reactions", CharmData.Op.ADD, &"reaction", rules.mult_per_reaction, 0, 0),
		_row(&"cards", CharmData.Op.ADD, &"card", rules.mult_per_card, 0, 0),
	]


## Seats the charms, left to right. `facts` describes the board at the start of the fight:
## heroes, elements (distinct), neutral, front, merged, gold, bosses.
func setup(charms: Array[CharmData], facts: Dictionary) -> void:
	_rows.resize(BASE_ROWS)
	for i in charms.size():
		# A mirror takes over the first charm to its right that is not a mirror.
		var from := i
		while from < charms.size() and charms[from] != null and charms[from].op == CharmData.Op.COPY:
			from += 1
		var seat := charms[i]
		var copied: CharmData = charms[from] if from < charms.size() else null
		var id: StringName = seat.id if seat != null else &""
		if copied == null:
			_rows.append(_row(id, CharmData.Op.COPY, &"", 0.0, 0, i))
		else:
			_rows.append(_row(id, copied.op, copied.rule, copied.amount, _start_count(copied, facts), i, copied.need))
	_value = _compute()
	best = _value


func value() -> float:
	return _value


## Whether the charm in seat `index` will count: its condition is met.
func active(index: int) -> bool:
	if index < 0 or index + BASE_ROWS >= _rows.size():
		return false
	var row := _rows[index + BASE_ROWS]
	if row["op"] == CharmData.Op.TIMES:
		return _met(row, row["count"])
	return row["rule"] in LIVE_RULES or row["count"] > 0


## Breakdown in the order it is applied.
func rows() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row in _rows:
		result.append({"id": row["id"], "op": row["op"], "amount": row["amount"], "count": row["count"]})
	return result


## Something that counts happened once. Every row it raises reports its own gain.
func count(rule: StringName, cost: int = 0) -> void:
	for row in _rows:
		if row["rule"] == rule and _fits(row, cost):
			row["count"] += 1
			_update(row)


func on_tick(tick: int) -> void:
	for row in _rows:
		if row["rule"] != &"time":
			continue
		var passed := tick / (maxi(row["need"], 1) * BattleSim.TICKS_PER_SECOND)
		if passed != row["count"]:
			row["count"] = passed
			_update(row)


## You played a card; it counts for every card rule it fits.
func count_card(element: int, cost: int) -> void:
	var raised := _card_rules(element, cost)
	if element != CardData.Element.NEUTRAL:
		_last_element = element
	for rule: StringName in raised:
		count(rule, cost)


## The value after playing this card and setting off `reactions`; changes nothing.
func preview(element: int, cost: int, reactions: int) -> float:
	var extra := _card_rules(element, cost)
	extra[&"reaction"] = reactions
	return _compute(extra, cost)


## The rules a card counts for. `alternate`: another element than the card before it.
func _card_rules(element: int, _cost: int) -> Dictionary:
	var result := {&"card": 1, &"cards": 1, &"big_card": 1}
	if element != CardData.Element.NEUTRAL and _last_element != CardData.Element.NEUTRAL and element != _last_element:
		result[&"alternate"] = 1
	return result


func _start_count(charm: CharmData, facts: Dictionary) -> int:
	var heroes: int = facts["heroes"]
	match charm.rule:
		&"heroes":
			return heroes
		&"elements":
			return facts["elements"]
		&"gold":
			return int(facts["gold"]) / maxi(charm.need, 1)
		&"bosses":
			return facts["bosses"]
		&"mono":
			return int(heroes >= charm.need and facts["elements"] == 1 and facts["neutral"] == 0)
		&"few_heroes":
			return int(heroes <= charm.need)
		&"front":
			return int(facts["front"] >= charm.need)
		&"merged":
			return int(facts["merged"] >= charm.need)
		&"unmerged":
			return int(heroes >= charm.need and facts["merged"] == 0)
	return 0


## A `big_card` row only takes cards that cost at least `need`.
func _fits(row: Dictionary, cost: int) -> bool:
	return row["rule"] != &"big_card" or cost >= row["need"]


## Whether a TIMES row counts: `cards` waits for its number of cards, the others are 0 or 1.
func _met(row: Dictionary, times: int) -> bool:
	return times >= (row["need"] if row["rule"] == &"cards" else 1)


func _compute(extra: Dictionary = {}, cost: int = 0) -> float:
	var total := 1.0
	for row in _rows:
		var times: int = row["count"]
		if _fits(row, cost):
			times += int(extra.get(row["rule"], 0))
		if row["op"] == CharmData.Op.ADD:
			total += row["amount"] * times
		elif row["op"] == CharmData.Op.TIMES and _met(row, times):
			total *= row["amount"]
	return snappedf(total, 0.0001)


func _update(row: Dictionary) -> void:
	var next := _compute()
	if next == _value:
		return
	var gain := next - _value
	_value = next
	best = maxf(best, next)
	_emit.call("mult", {"value": next, "gain": gain, "id": row["id"], "index": row["index"] if row["seat"] else -1})


func _row(id: StringName, op: CharmData.Op, rule: StringName, amount: float, times: int, index: int, need: int = 0) -> Dictionary:
	return {"id": id, "op": op, "rule": rule, "amount": amount, "count": times, "index": index, "need": need,
		"seat": _rows.size() >= BASE_ROWS}
