class_name SwapCardRelicEffect
extends RelicEffect
## Turns every copy of one card into another, with its level and upgrades: a basic attack of a
## different element. RunState does it when the relic is taken (and with cards that come later).

@export var from: CardData
@export var to: CardData


func describe() -> String:
	return "Your %s becomes %s (%s)" % [from.display_name, to.display_name, CardData.element_name(to.element)]
