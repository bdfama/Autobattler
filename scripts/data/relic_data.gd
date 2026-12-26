class_name RelicData
extends Resource
## A relic: a passive bonus for the whole team for the rest of the run.

@export var id: StringName
@export var display_name: String = "New Relic"
@export var art: Texture2D
@export var rarity: CardData.Rarity = CardData.Rarity.COMMON
## Does nothing for a player without heroes, so it is not offered to one.
@export var needs_heroes: bool = false
## The element this relic is about, NEUTRAL if none. The shop and the start relic pick use it to follow your build.
@export var element: CardData.Element = CardData.Element.NEUTRAL
## Leave empty to build the text from the effects.
@export_multiline var description: String = ""
@export var effects: Array[RelicEffect] = []


## True if all it does is give You more item slots: nothing for a class that wears no items.
func only_adds_you_slots() -> bool:
	return not effects.is_empty() and effects.all(func(effect: RelicEffect) -> bool:
		var you := effect as YouRelicEffect
		return you != null and you.slots > 0 and you.strength_per_world == 0 and you.hp_per_world == 0 \
				and you.solo_strength_per_world == 0 and you.leech_per_world == 0)


## Data texts write the figure as {you} (PlayerClassData.card_name()).
func build_description() -> String:
	return PlayerClassData.fill_you(_build_description())


func _build_description() -> String:
	if description != "":
		return description
	var parts: PackedStringArray = []
	for effect in effects:
		if effect != null:
			parts.append(effect.describe())
	return ". ".join(parts)
