class_name UnlockNews
extends RefCounted
## The cards a fight unlocked, said the same way on the rewards screen and, in Eternal (which has
## none), on the map and in the shop.


## Moves the cards unlocked by a deed out of the run's news; other ids stay.
static func take_deeds() -> Array[CardData]:
	var won: Array[CardData] = []
	for id: StringName in RunState.new_unlocks.duplicate():
		var card: CardData = CardDB.library.cards.get(id)
		if card != null:
			won.append(card)
			RunState.new_unlocks.erase(id)
	return won


static func text(cards: Array[CardData]) -> String:
	var names := PackedStringArray(cards.slice(0, 3).map(func(c: CardData) -> String: return c.display_name))
	var more := cards.size() - names.size()
	return "Unlocked for your deck: %s%s" % [", ".join(names), " and %d more" % more if more > 0 else ""]


## The line itself, "Unlocks".
static func line(cards: Array[CardData]) -> Label:
	var label := UiKit.label(text(cards), 18, UiKit.COIN_COLOR)
	label.name = "Unlocks"
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.custom_minimum_size.y = 30
	return label
