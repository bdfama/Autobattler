class_name TeamMult
extends RefCounted
## The Mult of a fight: all damage of the player's side to enemies is multiplied by it.
## It starts at x1, the order you play cards in builds it (the combo), and charms apply left to
## right after that base row. A Chain card of a wrong element breaks the combo: all Mult won
## during the fight is gone, from the order and from charms that count (LOST_RULES). The rest of
## the charms stays, and KEEP charms soften or stop the break. A Bridge keeps the combo and opens
## it to any element; a Detonate hits with double the Mult and ends the combo. Pure logic without rng; BattleSim feeds it what happens.

## Rules that count during the fight; all others are fixed when the fight starts.
const LIVE_RULES: Array[StringName] = [&"reaction", &"crit", &"kill", &"card", &"cards", &"same", &"opposite", &"dusk", &"big_card", &"skill", &"time"]
## Charm rules whose count goes back to 0 when the combo breaks.
const LOST_RULES: Array[StringName] = [&"reaction", &"crit", &"kill", &"card", &"same", &"opposite", &"dusk", &"big_card", &"skill"]
## Base rows in front of the charm seats.
const BASE_ROWS := 1
## Pairs of opposite elements, in either order; a new pair is one line.
const OPPOSITES: Array[Array] = [
	[CardData.Element.FIRE, CardData.Element.WATER],
	[CardData.Element.EARTH, CardData.Element.LIGHTNING],
	[CardData.Element.DARK, CardData.Element.LIGHT],
]
## Elements the `dusk` charm rule counts.
const DUSK: Array[int] = [CardData.Element.DARK, CardData.Element.LIGHT]

## Highest value of this fight.
var best: float = 1.0
## Element of the last card played that had one; NEUTRAL = none yet.
var last_element: int = CardData.Element.NEUTRAL
## Id of the `mult` event of a broken combo.
const BREAK := &"break"
## Id of the `mult` event after a Detonate.
const DETONATE := &"detonate"

## A Bridge was played: the next Chain card may have any element.
var bridged: bool = false

## Cards in the combo: those in a row that fitted, with the one that started it.
var streak: int = 0

var _value: float = 1.0
var _same: float
var _bridge: float
var _opposite: float
var _detonate_factor: float
var _detonating: bool = false
var _rows: Array[Dictionary] = []
## Called as emit("mult", data).
var _emit: Callable


func _init(rules: GameRules, emit: Callable) -> void:
	_emit = emit
	_same = rules.mult_same
	_bridge = rules.mult_bridge
	_detonate_factor = rules.detonate_factor
	_opposite = rules.mult_opposite
	# Its amount is what the combo gave so far.
	_rows = [_row(&"cards", CharmData.Op.ADD, &"order", 0.0, 0, 0)]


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
			_rows.append(_row(id, copied.op, copied.rule, copied.amount, _start_count(copied, facts), i, copied.need, copied.elements))
	_value = _compute()
	best = _value


func value() -> float:
	return _value


## What a hit is multiplied by right now: the value, and more while a Detonate resolves.
func hit_value() -> float:
	return _value * (_detonate_factor if _detonating else 1.0)


## Whether the charm in seat `index` will count: its condition is met.
func active(index: int) -> bool:
	if index < 0 or index + BASE_ROWS >= _rows.size():
		return false
	var row := _rows[index + BASE_ROWS]
	if row["op"] == CharmData.Op.TIMES:
		return _met(row, row["count"])
	if row["op"] == CharmData.Op.KEEP:
		return row["count"] > 0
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


## Whether a Chain card of `element` continues the order. Neutral cards are outside it.
func fits(element: int) -> bool:
	if element == CardData.Element.NEUTRAL:
		return false
	return last_element == CardData.Element.NEUTRAL or bridged or element == last_element \
		or opposites(last_element, element) or _linked(last_element, element)


static func opposites(a: int, b: int) -> bool:
	return OPPOSITES.has([a, b]) or OPPOSITES.has([b, a])


## Whether a charm lets these two elements chain.
func _linked(a: int, b: int) -> bool:
	for row in _rows:
		if row["rule"] == &"link" and a in row["elements"] and b in row["elements"]:
			return true
	return false


## Whether a card would break the order (a charm can still save the combo). Only Chain cards can.
func breaks(element: int, type: int = CardData.ComboType.CHAIN) -> bool:
	return type == CardData.ComboType.CHAIN and element != CardData.Element.NEUTRAL and not fits(element)


## Which pair of elements this card links, or {}: {"kind": &"bridge" / &"break", "from", "to"}.
## A Bridge links two elements that are neither the same nor opposites; a break that no charm
## stops sets off the skill of the two.
func link_of(element: int, type: int = CardData.ComboType.CHAIN) -> Dictionary:
	if type != CardData.ComboType.CHAIN or element == CardData.Element.NEUTRAL or last_element == CardData.Element.NEUTRAL \
			or element == last_element or opposites(last_element, element):
		return {}
	if bridged:
		return {"kind": &"bridge", "from": last_element, "to": element}
	if breaks(element) and _saver().is_empty():
		return {"kind": &"break", "from": last_element, "to": element}
	return {}


## You played a card: first the order, then every charm it counts for. A Detonate needs
## end_detonate() once its damage is done.
func count_card(element: int, cost: int, type: int = CardData.ComboType.CHAIN) -> void:
	var raised := _card_rules(element, type)
	if type != CardData.ComboType.CHAIN:
		_detonating = type == CardData.ComboType.DETONATE
		if type == CardData.ComboType.BRIDGE and last_element != CardData.Element.NEUTRAL and not bridged:
			bridged = true
			_emit.call("mult", {"value": _value, "gain": 0.0, "id": &"bridge", "index": -1})
		for rule: StringName in raised:
			count(rule, cost)
		return
	var gain := _order_gain(element)
	var broken := breaks(element)
	var share := _kept_share(element)
	var saver := _saver() if broken and _compute({}, 0, 0.0) < _value else {}
	if broken:
		streak = streak + 1 if not saver.is_empty() else 1
	elif element != CardData.Element.NEUTRAL:
		streak += 1
	if element != CardData.Element.NEUTRAL:
		last_element = element
		bridged = false
	if not saver.is_empty():
		saver["count"] -= 1
		_emit.call("mult", {"value": _value, "gain": 0.0, "id": saver["id"], "index": saver["index"]})
	elif broken:
		for row in _rows:
			_cut(row, share)
		_update(_rows[0], BREAK)
	elif gain > 0.0:
		var row := _rows[0]
		row["amount"] = snappedf(row["amount"] + gain, 0.0001)
		row["count"] = 1
		_update(row)
	for rule: StringName in raised:
		count(rule, cost)


## The Detonate did its damage: the combo and all Mult won in the fight are gone.
func end_detonate() -> void:
	if not _detonating:
		return
	_detonating = false
	last_element = CardData.Element.NEUTRAL
	bridged = false
	streak = 0
	for row in _rows:
		_cut(row, 0.0)
	var before := _value
	_value = _compute()
	_emit.call("mult", {"value": _value, "gain": _value - before, "id": DETONATE, "index": -1})


## The value after end_detonate(), if a Detonate were played now.
func after_detonate() -> float:
	return _compute({}, 0, 0.0)


## The value this card hits with after setting off `reactions`; changes nothing. For a Detonate
## that is before the combo ends, without the double.
## `skill_cast`: it is the skill card of a hero, which also counts for `skill`.
func preview(element: int, cost: int, reactions: int, skill_cast: bool = false, type: int = CardData.ComboType.CHAIN) -> float:
	var extra := _card_rules(element, type)
	extra[&"reaction"] = reactions
	extra[&"skill"] = int(skill_cast)
	if type != CardData.ComboType.CHAIN:
		return _compute(extra, cost)
	extra[&"order"] = _order_gain(element)
	return _compute(extra, cost, _kept_share(element))


## What the order gives for this card.
func _order_gain(element: int) -> float:
	if fits(element):
		if last_element == CardData.Element.NEUTRAL or element == last_element:
			return _same
		return _opposite if opposites(last_element, element) else _bridge
	return 0.0


## The share of the won Mult that is left after a card of `element`: 1 unless it breaks the combo.
func _kept_share(element: int) -> float:
	if not breaks(element) or not _saver().is_empty():
		return 1.0
	var lost := 1.0
	for row in _rows:
		if row["op"] == CharmData.Op.KEEP and row["rule"] == &"soften":
			lost *= 1.0 - row["amount"]
	return 1.0 - lost


## Leaves `share` of what a row won during the fight.
func _cut(row: Dictionary, share: float) -> void:
	if not row["seat"]:
		row["amount"] = snappedf(row["amount"] * share, 0.0001)
	elif row["rule"] in LOST_RULES:
		row["count"] = int(row["count"] * share)


## The first charm that still stops a break; empty when none does.
func _saver() -> Dictionary:
	for row in _rows:
		if row["op"] == CharmData.Op.KEEP and row["rule"] == &"forgive" and row["count"] > 0:
			return row
	return {}


## The rules a card counts for. `same` and `opposite` look at the element before it.
func _card_rules(element: int, type: int) -> Dictionary:
	var result := {&"card": 1, &"cards": 1, &"big_card": 1}
	if element == CardData.Element.NEUTRAL or type != CardData.ComboType.CHAIN:
		return result
	if element == last_element:
		result[&"same"] = 1
	elif opposites(last_element, element):
		result[&"opposite"] = 1
	if element in DUSK:
		result[&"dusk"] = 1
	return result


func _start_count(charm: CharmData, facts: Dictionary) -> int:
	var heroes: int = facts["heroes"]
	match charm.rule:
		&"forgive":
			return charm.need
		&"soften", &"link":
			return 1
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


## `share`: how much of the won Mult is left, for a card that breaks the combo.
func _compute(extra: Dictionary = {}, cost: int = 0, share: float = 1.0) -> float:
	var total := 1.0
	for each in _rows:
		var row := each
		if share < 1.0:
			row = each.duplicate()
			_cut(row, share)
		if not row["seat"]:
			total += row["amount"] * row["count"] + float(extra.get(row["rule"], 0.0))
			continue
		var times: int = row["count"]
		if _fits(row, cost):
			times += int(extra.get(row["rule"], 0))
		if row["op"] == CharmData.Op.ADD:
			total += row["amount"] * times
		elif row["op"] == CharmData.Op.TIMES and _met(row, times):
			total *= row["amount"]
	return snappedf(total, 0.0001)


func _update(row: Dictionary, id: StringName = row["id"]) -> void:
	var next := _compute()
	if next == _value:
		return
	var gain := next - _value
	_value = next
	best = maxf(best, next)
	_emit.call("mult", {"value": next, "gain": gain, "id": id, "index": row["index"] if row["seat"] else -1})


func _row(id: StringName, op: CharmData.Op, rule: StringName, amount: float, times: int, index: int, need: int = 0,
		elements: Array[int] = []) -> Dictionary:
	return {"id": id, "op": op, "rule": rule, "amount": amount, "count": times, "index": index, "need": need, "elements": elements,
		"seat": _rows.size() >= BASE_ROWS}
