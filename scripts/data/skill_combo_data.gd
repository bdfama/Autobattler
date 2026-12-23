class_name SkillComboData
extends Resource
## Two skills of different elements equipped on the same hero fuse into this combo
## skill. Create one in data/combos: pick the two elements, the effects and the effect
## animation (fx).

enum Fx { MAGMA, STEAM, BLOOM, HELLFIRE, DROWN, PLAGUE, SOLAR, PRISM, DAWN, ECLIPSE,
	QUAKE, PLASMA, SURGE, FLASH, BLACKBOLT }

@export var id: StringName
@export var display_name: String = "New Combo"
@export var element_a: CardData.Element = CardData.Element.FIRE
@export var element_b: CardData.Element = CardData.Element.EARTH
## What the combo does when the hero casts it. `level` is the lower of the two skills.
@export var effects: Array[Effect] = []
@export var mana: int = 70
@export var fx: Fx = Fx.MAGMA


func matches(a: CardData.Element, b: CardData.Element) -> bool:
	return (a == element_a and b == element_b) or (a == element_b and b == element_a)


func build_description(level: int = 1) -> String:
	var parts: PackedStringArray = []
	for effect in effects:
		if effect != null:
			parts.append(effect.describe(level - 1))
	return ". ".join(parts) + ("." if parts.size() > 0 else "")
