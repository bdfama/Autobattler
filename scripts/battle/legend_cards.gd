class_name LegendCards
extends RefCounted
## The Legendary cards of LegendEffect, one rule object each; one per sim, always there.
## Holds no reference to the sim.

## The bot: Stolen Hour with this little energy left after it, or with this share of HP about to be lost.
const BOT_SPARE_ENERGY := 1
const BOT_DANGER := 0.15
## The bot plays Army of the Fallen from this many Spirits on.
const BOT_ARMY := 3
## The bot: worth of a Legendary that should go before the other cards.
const BOT_FIRST := 1.5

var stolen := StolenHour.new()
var deja := DejaVu.new()
var prism := PrismNight.new()
var army := ArmyOfTheFallen.new()
var reckoning := Reckoning.new()
var shared := SharedFate.new()


static func is_legend(data: CardData) -> bool:
	return data.effects.any(func(e: Effect) -> bool: return e is LegendEffect)


static func is_kind(data: CardData, kind: LegendEffect.Kind) -> bool:
	return data.effects.any(func(e: Effect) -> bool: return e is LegendEffect and e.kind == kind)


## Why this card can't be played; "" when it can.
func refusal(sim: BattleSim, card: CardInstance) -> String:
	var over := stolen.refusal(sim)
	if over != "":
		return over
	if is_kind(card.data, LegendEffect.Kind.DEJA_VU):
		return deja.refusal(sim)
	if is_kind(card.data, LegendEffect.Kind.ARMY):
		return army.refusal(sim)
	if is_kind(card.data, LegendEffect.Kind.RECKONING):
		return reckoning.refusal(sim)
	if is_kind(card.data, LegendEffect.Kind.SHARED_FATE):
		return shared.refusal(sim)
	return ""


func play(sim: BattleSim, kind: LegendEffect.Kind, level: int) -> void:
	match kind:
		LegendEffect.Kind.STOLEN_HOUR:
			stolen.play(sim)
		LegendEffect.Kind.DEJA_VU:
			deja.play(sim)
		LegendEffect.Kind.PRISM_NIGHT:
			prism.play(sim)
		LegendEffect.Kind.ARMY:
			army.play(sim, level)
		LegendEffect.Kind.RECKONING:
			reckoning.play(sim)
		LegendEffect.Kind.SHARED_FATE:
			shared.play(sim)


## A new turn is there.
func on_turn(sim: BattleSim) -> void:
	stolen.turn_over()
	prism.on_turn(sim)
	shared.on_turn(sim)


## What BattleBot adds to the worth of a Legendary card from `hand`; below 0 = keep it.
func bot_worth(sim: BattleSim, card: CardInstance, hand: Array[CardInstance], energy: int) -> float:
	var spare := energy - card.get_cost() - sim.extra_cost(card)
	var others: Array[CardInstance] = []
	others.assign(hand.filter(func(c: CardInstance) -> bool: return c != card and c.data.is_castable()))
	if is_kind(card.data, LegendEffect.Kind.STOLEN_HOUR):
		var coming := EnemyPlans.on_you(EnemyPlans.all(sim), sim)
		if coming["deadly"] or coming["loss"] >= sim.commander.max_hp * BOT_DANGER:
			return BOT_FIRST
		return 0.0 if spare <= BOT_SPARE_ENERGY else -1.0
	if is_kind(card.data, LegendEffect.Kind.DEJA_VU):
		var back := deja.last_turn(sim)
		var usable := back.any(func(c: CardInstance) -> bool: return c.get_cost() <= spare)
		return BOT_FIRST if usable and _bot_value(back) > _bot_value(others) else -1.0
	if is_kind(card.data, LegendEffect.Kind.PRISM_NIGHT):
		var elements := {}
		for other in others:
			if other.data.element != CardData.Element.NEUTRAL:
				elements[other.data.element] = true
		return BOT_FIRST if elements.size() >= 2 and not prism.active(sim) else -1.0
	if is_kind(card.data, LegendEffect.Kind.RECKONING):
		return 0.0 if reckoning.bot_wants(sim, card) else -1.0
	if is_kind(card.data, LegendEffect.Kind.SHARED_FATE):
		return BOT_FIRST if shared.hero(sim) == null else -1.0
	return BOT_FIRST if army.count(sim) >= BOT_ARMY else -1.0


static func _bot_value(cards: Array[CardInstance]) -> int:
	return cards.reduce(func(total: int, c: CardInstance) -> int: return total + c.get_cost() + 1, 0)
