class_name TeamMult
extends RefCounted
## The Mult of a fight: all damage of the player's side to enemies is multiplied by it.
## One running value that starts at x1. The order you play cards in adds to it (the combo). A Chain
## card of a wrong element breaks the combo and the value goes back to 1. A Bridge gives a little
## Mult, keeps the combo and opens it to any element; a Detonate hits with double the Mult and ends
## the combo. Pure logic without rng.

## Pairs of opposite elements, in either order; a new pair is one line.
const OPPOSITES: Array[Array] = [
	[CardData.Element.FIRE, CardData.Element.WATER],
	[CardData.Element.EARTH, CardData.Element.LIGHTNING],
	[CardData.Element.DARK, CardData.Element.LIGHT],
]
## Id of the `mult` event of a broken combo.
const BREAK := &"break"
## Id of the `mult` event after a Detonate.
const DETONATE := &"detonate"
## Id of the `mult` event and row of Mult a boss took.
const EATEN := &"devour"

## Highest value of this fight.
var best: float = 1.0
## Element of the last card played that had one; NEUTRAL = none yet.
var last_element: int = CardData.Element.NEUTRAL
## A Bridge was played: the next Chain card may have any element.
var bridged: bool = false
## Cards in the combo: those in a row that fitted, with the one that started it.
var streak: int = 0
## Number of the running combo: goes up with every break and Detonate.
var combo: int = 0
## A boss rule (BossRules): Chain cards past this many in one combo add nothing; 0 = no limit.
var chain_limit: int = 0
## A boss rule: the share of the won Mult that a break leaves at least.
var break_keeps: float = 0.0
## A boss skill: Chain cards of this element add nothing and never break; NEUTRAL = none.
var sealed_element: int = CardData.Element.NEUTRAL
## A ban of the boss (BanRules): cards of this element add nothing but fit and break as always; -1 = none.
var muted_element: int = -1
## A relic: a Bridge gives the most a card can give (Halo Bridge).
var bridge_pays: bool = false
## A relic: Chain cards of this element are Bridges too (Path of Light); -1 = none.
var bridge_element: int = -1
## A relic: a Detonate does not end the combo, the Mult stays (Endless Fuse).
var detonate_keeps: bool = false
## A relic: no card breaks the combo, a wrong element fits (Wild Deck).
var wild: bool = false
## Prism Night: every card is every element, gives the same-element Mult and nothing breaks.
var prism: bool = false
## Whether the last card counted broke the combo.
var broke: bool = false
## Combos broken this fight (not the ones a guard saved, nor Detonates).
var broken_combos: int = 0

var _value: float = 1.0
var _same: float
var _bridge: float
var _opposite: float
var _bridge_card: float
var _detonate_factor: float
## Factor of the Detonate that is resolving, 0 = none.
var _detonating: float = 0.0
## What built the value since the last break or Detonate: {id, op, amount, count}.
var _rows: Array[Dictionary] = []
## Called as emit("mult", data).
var _emit: Callable


func _init(rules: GameRules, emit: Callable) -> void:
	_emit = emit
	_same = rules.mult_same
	_bridge = rules.mult_bridge
	_opposite = rules.mult_opposite
	_bridge_card = rules.mult_bridge_card
	_detonate_factor = rules.detonate_factor


## Makes the cards of a later world add more (GameRules.mult_gain_per_act).
func scale_gains(factor: float) -> void:
	_same *= factor
	_bridge *= factor
	_opposite *= factor
	_bridge_card *= factor


func value() -> float:
	return _value


## What a hit is multiplied by right now: the value, and more while a Detonate resolves.
func hit_value() -> float:
	return _value * (_detonating if _detonating > 0.0 else 1.0)


## What built the value, in order: {"id", "op": &"add" / &"times", "amount", "count"}.
## Equal ids in a row are one entry: `amount` is their sum (add) or product (times).
func rows() -> Array[Dictionary]:
	return _rows.duplicate(true)


func add(amount: float, id: StringName, index: int = -1) -> void:
	_record(id, &"add", amount)
	_set_value(_value + amount, id, index)


func multiply(factor: float, id: StringName, index: int = -1) -> void:
	_record(id, &"times", factor)
	_set_value(_value * factor, id, index)


## Mult the order of the cards gave in this combo and that is still there; not what else added to it.
func order_gain() -> float:
	var sum := 0.0
	for row in _rows:
		if row["id"] == &"cards" or row["id"] == EATEN:
			sum += row["amount"]
	return clampf(sum, 0.0, _value - 1.0)


## A boss takes `amount` of order_gain(); the combo itself goes on. Its row in the breakdown is EATEN.
func eat(amount: float) -> void:
	if amount > 0.0:
		_record(EATEN, &"add", -amount)
		_set_value(maxf(_value - amount, 1.0), EATEN, -1)


## The chain continues from `element`; the Mult and the streak stay.
func jump(element: int) -> void:
	last_element = element
	bridged = false


## True while the damage of a Detonate resolves.
func is_detonating() -> bool:
	return _detonating > 0.0


## Factor the next Detonate hits with.
func detonate_factor() -> float:
	return _detonate_factor


# ---------------------------------------------------------------- cards

## Whether a Chain card of `element` continues the order. Neutral cards are outside it.
func fits(element: int) -> bool:
	if prism:
		return true
	if element == CardData.Element.NEUTRAL:
		return false
	return last_element == CardData.Element.NEUTRAL or bridged or element == last_element \
		or (wild and element != sealed_element) \
		or opposites(last_element, element)


static func opposites(a: int, b: int) -> bool:
	return OPPOSITES.has([a, b]) or OPPOSITES.has([b, a])


## Whether a card would break the order. Only Chain cards can.
func breaks(element: int, type: int = CardData.ComboType.CHAIN) -> bool:
	return not prism and type == CardData.ComboType.CHAIN and element != CardData.Element.NEUTRAL and element != sealed_element \
		and element != bridge_element and not fits(element)


## Which pair of elements this card links, or {}: {"kind": &"bridge" / &"break", "from", "to"}.
## A Bridge links two elements that are neither the same nor opposites; a break sets off the
## skill of the two.
func link_of(element: int, type: int = CardData.ComboType.CHAIN) -> Dictionary:
	if prism or type != CardData.ComboType.CHAIN or element == CardData.Element.NEUTRAL or last_element == CardData.Element.NEUTRAL \
			or element == last_element or opposites(last_element, element):
		return {}
	if bridged:
		return {"kind": &"bridge", "from": last_element, "to": element}
	if breaks(element):
		return {"kind": &"break", "from": last_element, "to": element}
	return {}


## You played a card: the order. A Detonate needs end_detonate() once its damage is done.
func count_card(element: int, cost: int, type: int = CardData.ComboType.CHAIN) -> void:
	var plan := _plan(element, cost, type)
	broke = plan["broken"]
	if type != CardData.ComboType.CHAIN:
		_detonating = detonate_factor() if type == CardData.ComboType.DETONATE else 0.0
		if type == CardData.ComboType.BRIDGE and last_element != CardData.Element.NEUTRAL and not bridged:
			bridged = true
			_emit.call("mult", {"value": _value, "gain": 0.0, "id": &"bridge", "index": -1})
		if plan["gain"] > 0.0:
			add(plan["gain"], &"cards")
	else:
		if broke:
			streak = 1
		elif (element != CardData.Element.NEUTRAL or prism) and (element != sealed_element or fits(element)):
			streak += 1
		# A sealed card that does not fit leaves the chain where it is.
		if element != CardData.Element.NEUTRAL and (element != sealed_element or fits(element)):
			last_element = element
			bridged = element == bridge_element
		if broke:
			_break(plan["base"])
		elif plan["gain"] > 0.0:
			add(plan["gain"], &"cards")


## The Detonate did its damage: the combo and the Mult are gone, unless `detonate_keeps`. True when a
## Detonate was resolving.
func end_detonate() -> bool:
	if _detonating <= 0.0:
		return false
	_detonating = 0.0
	if detonate_keeps:
		return true
	last_element = CardData.Element.NEUTRAL
	bridged = false
	streak = 0
	combo += 1
	_rows.clear()
	var gain := 1.0 - _value
	_value = 1.0
	_emit.call("mult", {"value": _value, "gain": gain, "id": DETONATE, "index": -1})
	return true


## A boss skill breaks the combo with no card: back to x1.
func shatter() -> void:
	if prism:
		return
	last_element = CardData.Element.NEUTRAL
	bridged = false
	streak = 0
	_break(1.0)


## A recipe was brewed: it ends the combo like a Detonate, the next one starts at `next`.
func end_brew(next: float = 1.0) -> void:
	var keeps := detonate_keeps
	detonate_keeps = false # A recipe is no Detonate.
	_detonating = 1.0
	end_detonate()
	detonate_keeps = keeps
	if next > 1.0:
		add(next - 1.0, &"recipe")


## The value this card hits with; changes nothing. For a Detonate that is before the combo
## ends, without its factor.
func preview(element: int, cost: int, type: int = CardData.ComboType.CHAIN) -> float:
	var plan := _plan(element, cost, type)
	var result: float = plan["base"] + plan["gain"]
	return snappedf(result, 0.0001)


## What a card does, without doing it: {"broken", "base" (value after a break, else now),
## "gain" (of the order)}.
func _plan(element: int, _cost: int, type: int) -> Dictionary:
	var plan := {"broken": breaks(element, type), "base": _value, "gain": 0.0}
	if plan["broken"]:
		plan["base"] = snappedf(1.0 + (_value - 1.0) * break_keeps, 0.0001)
	elif bridge_pays and element != muted_element and (type == CardData.ComboType.BRIDGE \
			or (type == CardData.ComboType.CHAIN and element == bridge_element and element != sealed_element)):
		plan["gain"] = snappedf(maxf(maxf(_same, _bridge), _opposite), 0.0001)
	elif type == CardData.ComboType.BRIDGE and element != muted_element:
		plan["gain"] = snappedf(_bridge_card, 0.0001)
	elif type == CardData.ComboType.CHAIN and element != sealed_element and element != muted_element \
			and (chain_limit <= 0 or streak < chain_limit):
		plan["gain"] = snappedf(_order_gain(element), 0.0001)
	return plan


## What the order gives for this card.
func _order_gain(element: int) -> float:
	if prism:
		return _same
	if fits(element):
		if last_element == CardData.Element.NEUTRAL or element == last_element:
			return _same
		return _opposite if opposites(last_element, element) else _bridge
	return 0.0


## The combo breaks and `left` of the value stays.
func _break(left: float) -> void:
	broken_combos += 1
	combo += 1
	_rows.clear()
	if left > 1.0:
		_record(&"dizzying_dust", &"add", left - 1.0)
	_set_value(left, BREAK, -1)


func _set_value(next: float, id: StringName, index: int) -> void:
	next = snappedf(next, 0.0001)
	if next == _value:
		return
	var gain := next - _value
	_value = next
	best = maxf(best, next)
	_emit.call("mult", {"value": next, "gain": gain, "id": id, "index": index})


func _record(id: StringName, op: StringName, amount: float) -> void:
	if not _rows.is_empty() and _rows.back()["id"] == id and _rows.back()["op"] == op:
		var last: Dictionary = _rows.back()
		last["amount"] = snappedf(last["amount"] * amount if op == &"times" else last["amount"] + amount, 0.0001)
		last["count"] += 1
		return
	_rows.append({"id": id, "op": op, "amount": amount, "count": 1})
