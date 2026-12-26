class_name DejaVu
extends RefCounted
## Déjà Vu: the hand becomes the cards played by hand last turn; one per sim, in LegendCards.
## Free copies, own skills, hero SKILLs and HaloWisp cards are not remembered, nor cards that can't come back.
## Emits `recall_cards` {cards: uids, first played first}; FightDeck.wisp_event moves the real cards.

const NOTHING := "No cards from last turn"

## Turn -> cards played by hand in it, in order.
var _played: Dictionary = {}


## A card from the hand was played.
func note(sim: BattleSim, card: CardInstance) -> void:
	if not _can_return(card):
		return
	var cards: Array = _played.get_or_add(sim.turn, [])
	if not cards.has(card):
		cards.append(card)


func last_turn(sim: BattleSim) -> Array[CardInstance]:
	var cards: Array[CardInstance] = []
	cards.assign(_played.get(sim.turn - 1, []))
	return cards


func refusal(sim: BattleSim) -> String:
	return NOTHING if last_turn(sim).is_empty() else ""


func play(sim: BattleSim) -> void:
	var cards := last_turn(sim)
	if sim.finished or cards.is_empty():
		return
	sim._emit("recall_cards", {"cards": cards.map(func(c: CardInstance) -> int: return c.uid)})


static func _can_return(card: CardInstance) -> bool:
	var data := card.data
	return not data.once_per_battle and not data.once_per_run and not WispCards.is_wisp_card(data) \
		and not LegendCards.is_kind(data, LegendEffect.Kind.DEJA_VU) \
		and not data.moves.any(func(m: HeroMoveData) -> bool: return m.is_ultimate())
