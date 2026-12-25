class_name TeamMult
extends RefCounted
## The Mult of a fight: all damage of the player's side to enemies is multiplied by it.
## One running value that starts at x1. The order you play cards in adds to it (the combo) and
## charms add to it or multiply it (CharmRules). A Chain card of a wrong element breaks the
## combo and the value goes back to 1, unless a guard of a charm softens or stops that. A Bridge
## gives a little Mult, keeps the combo and opens it to any element; a Detonate hits with double the Mult and ends
## the combo. Charms also open windows here, for what the next cards do. Pure logic without rng.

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
## Open windows {kind, index (charm seat), id, ticks, amount, elements, need}.
var windows: Array[Dictionary] = []
## Guards against a wrong element {kind, index, id, amount}, at most one per seat.
var guards: Array[Dictionary] = []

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
## A relic: the share of your damage that is left (Wild Deck); applied with the Mult.
var damage_share: float = 1.0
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


## Mult the order of the cards gave in this combo and that is still there; not what charms gave.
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


# ---------------------------------------------------------------- windows and guards

## Opens the window of a charm seat, or starts it again. `ticks` it stays open.
func open_window(kind: StringName, index: int, id: StringName, ticks: int, amount: float = 0.0,
		elements: Array[int] = [], need: int = 0) -> void:
	windows = windows.filter(func(w: Dictionary) -> bool: return w["index"] != index)
	windows.append({"kind": kind, "index": index, "id": id, "ticks": ticks, "amount": amount, "elements": elements, "need": need})


## Sets the guard of a charm seat: &"soften" or &"forgive".
func set_guard(kind: StringName, index: int, id: StringName, amount: float = 0.0) -> void:
	guards = guards.filter(func(g: Dictionary) -> bool: return g["index"] != index)
	guards.append({"kind": kind, "index": index, "id": id, "amount": amount})


func tick_windows() -> void:
	for window in windows:
		window["ticks"] -= 1
	windows = windows.filter(func(w: Dictionary) -> bool: return w["ticks"] > 0)


## True while the damage of a Detonate resolves.
func is_detonating() -> bool:
	return _detonating > 0.0


## Factor the next Detonate hits with.
func detonate_factor() -> float:
	var open := windows.filter(func(w: Dictionary) -> bool: return w["kind"] == &"detonate")
	if open.is_empty():
		return _detonate_factor
	var factor := 0.0
	for window: Dictionary in open:
		factor = maxf(factor, window["amount"])
	return factor


# ---------------------------------------------------------------- cards

## Whether a Chain card of `element` continues the order. Neutral cards are outside it.
func fits(element: int) -> bool:
	if element == CardData.Element.NEUTRAL:
		return false
	return last_element == CardData.Element.NEUTRAL or bridged or element == last_element \
		or (wild and element != sealed_element) \
		or opposites(last_element, element) or _linked(last_element, element)


static func opposites(a: int, b: int) -> bool:
	return OPPOSITES.has([a, b]) or OPPOSITES.has([b, a])


## Whether a charm lets these two elements chain.
func _linked(a: int, b: int) -> bool:
	for window in windows:
		if window["kind"] == &"link" and a in window["elements"] and b in window["elements"]:
			return true
	return false


## Whether a card would break the order (a guard can still save the combo). Only Chain cards can.
func breaks(element: int, type: int = CardData.ComboType.CHAIN) -> bool:
	return type == CardData.ComboType.CHAIN and element != CardData.Element.NEUTRAL and element != sealed_element \
		and element != bridge_element and not fits(element)


## Which pair of elements this card links, or {}: {"kind": &"bridge" / &"break", "from", "to"}.
## A Bridge links two elements that are neither the same nor opposites; a break that no guard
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


## You played a card: first the order, then what the open windows add. A Detonate needs
## end_detonate() once its damage is done.
func count_card(element: int, cost: int, type: int = CardData.ComboType.CHAIN) -> void:
	var plan := _plan(element, cost, type)
	broke = plan["broken"] and plan["saver"].is_empty()
	if type != CardData.ComboType.CHAIN:
		_detonating = detonate_factor() if type == CardData.ComboType.DETONATE else 0.0
		_use(plan["used"])
		if type == CardData.ComboType.BRIDGE and last_element != CardData.Element.NEUTRAL and not bridged:
			bridged = true
			_emit.call("mult", {"value": _value, "gain": 0.0, "id": &"bridge", "index": -1})
		if plan["gain"] > 0.0:
			add(plan["gain"], &"cards")
	else:
		var broken: bool = plan["broken"]
		var saver: Dictionary = plan["saver"]
		if broken:
			streak = streak + 1 if not saver.is_empty() else 1
		elif element != CardData.Element.NEUTRAL and (element != sealed_element or fits(element)):
			streak += 1
		# A sealed card that does not fit leaves the chain where it is.
		if element != CardData.Element.NEUTRAL and (element != sealed_element or fits(element)):
			last_element = element
			bridged = element == bridge_element
		_use(plan["used"])
		if not saver.is_empty():
			guards.erase(saver)
			_emit.call("mult", {"value": _value, "gain": 0.0, "id": saver["id"], "index": saver["index"]})
		elif broken:
			_break(plan["base"])
		elif plan["gain"] > 0.0:
			add(plan["gain"], &"cards")
	for extra: Dictionary in plan["extra"]:
		add(extra["amount"], extra["id"], extra["index"])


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


## A boss skill breaks the combo with no card: back to x1, guards don't help.
func shatter() -> void:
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
	for extra: Dictionary in plan["extra"]:
		result += extra["amount"]
	return snappedf(result, 0.0001)


## What a card does, without doing it: {"broken", "saver" (guard), "base" (value after a
## break, else now), "gain" (of the order), "extra" (rows of big_card windows), "used" (windows)}.
func _plan(element: int, cost: int, type: int) -> Dictionary:
	var plan := {"broken": breaks(element, type), "saver": {}, "base": _value, "gain": 0.0, "extra": [], "used": []}
	if plan["broken"]:
		plan["saver"] = _saver()
		if plan["saver"].is_empty():
			plan["base"] = snappedf(1.0 + (_value - 1.0) * _kept_share(), 0.0001)
	elif bridge_pays and element != muted_element and (type == CardData.ComboType.BRIDGE \
			or (type == CardData.ComboType.CHAIN and element == bridge_element and element != sealed_element)):
		plan["gain"] = snappedf(maxf(maxf(_same, _bridge), _opposite), 0.0001)
	elif type == CardData.ComboType.BRIDGE and element != muted_element:
		plan["gain"] = snappedf(_bridge_card, 0.0001)
	elif type == CardData.ComboType.CHAIN and element != sealed_element and element != muted_element \
			and (chain_limit <= 0 or streak < chain_limit):
		var gain := _order_gain(element)
		for window in windows:
			var same: bool = window["kind"] == &"same" and element == last_element
			var opposite: bool = window["kind"] == &"opposite" and opposites(last_element, element)
			if element != CardData.Element.NEUTRAL and (same or opposite):
				gain *= window["amount"]
				plan["used"].append(window)
		plan["gain"] = snappedf(gain, 0.0001)
	for window in windows:
		if window["kind"] == &"big_card" and cost >= window["need"]:
			plan["extra"].append({"amount": window["amount"], "id": window["id"], "index": window["index"]})
			plan["used"].append(window)
		elif window["kind"] == &"detonate" and type == CardData.ComboType.DETONATE:
			plan["used"].append(window)
	return plan


func _use(used: Array) -> void:
	for window: Dictionary in used:
		windows.erase(window)


## What the order gives for this card.
func _order_gain(element: int) -> float:
	if fits(element):
		if last_element == CardData.Element.NEUTRAL or element == last_element:
			return _same
		return _opposite if opposites(last_element, element) else _bridge
	return 0.0


## The share of the won Mult that the soften guards keep on a break.
func _kept_share() -> float:
	var lost := 1.0
	for guard in guards:
		if guard["kind"] == &"soften":
			lost *= 1.0 - guard["amount"]
	return maxf(1.0 - lost, break_keeps)


## The guard that stops a break; empty when none does or there is nothing to lose.
func _saver() -> Dictionary:
	if _value > 1.0:
		for guard in guards:
			if guard["kind"] == &"forgive":
				return guard
	return {}


## The combo breaks and `left` of the value stays.
func _break(left: float) -> void:
	broken_combos += 1
	combo += 1
	_rows.clear()
	if left > 1.0:
		for guard in guards:
			if guard["kind"] == &"soften":
				_record(guard["id"], &"add", left - 1.0)
				break
		if _rows.is_empty():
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
