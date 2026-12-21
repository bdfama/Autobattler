class_name ElementDamageRelicEffect
extends RelicEffect
## Multiplies all damage of one element dealt by your heroes and spells.

@export var element: CardData.Element = CardData.Element.FIRE
@export var multiplier: float = 2.0


func damage_multiplier(p_element: CardData.Element) -> float:
	return multiplier if p_element == element else 1.0


func describe() -> String:
	return "%s damage x%s" % [CardData.element_name(element), str(multiplier)]
