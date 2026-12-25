class_name ElementWheel
extends RefCounted
## What an element does to another. One way along Water > Fire > Earth > Lightning > Water;
## Light and Dark are strong against each other. An element hits its own a little less hard.

## Attack element -> the element it is strong against.
const STRONG: Dictionary = {
	CardData.Element.WATER: CardData.Element.FIRE,
	CardData.Element.FIRE: CardData.Element.EARTH,
	CardData.Element.EARTH: CardData.Element.LIGHTNING,
	CardData.Element.LIGHTNING: CardData.Element.WATER,
	CardData.Element.LIGHT: CardData.Element.DARK,
	CardData.Element.DARK: CardData.Element.LIGHT,
}


static func factor(rules: GameRules, attack_element: int, target_element: int) -> float:
	if STRONG.get(attack_element, -1) == target_element:
		return rules.element_strong
	if STRONG.get(target_element, -1) == attack_element:
		return rules.element_weak
	if attack_element == target_element and attack_element != CardData.Element.NEUTRAL:
		return rules.element_same
	return 1.0
