class_name RelicData
extends Resource
## A relic: a passive bonus for the whole team for the rest of the run.

@export var id: StringName
@export var display_name: String = "New Relic"
@export var art: Texture2D
@export var rarity: CardData.Rarity = CardData.Rarity.COMMON
## Does nothing for a player without heroes, so it is not offered to one.
@export var needs_heroes: bool = false
## One of the strong relics a run starts with: you pick 1 of 3 before the first fight (RunState.next_pick).
@export var start_choice: bool = false
## The element this relic is about, NEUTRAL if none. The shop and the start choice use it to follow your build.
@export var element: CardData.Element = CardData.Element.NEUTRAL
## Leave empty to build the text from the effects.
@export_multiline var description: String = ""
@export var effects: Array[RelicEffect] = []


func build_description() -> String:
	if description != "":
		return description
	var parts: PackedStringArray = []
	for effect in effects:
		if effect != null:
			parts.append(effect.describe())
	return ". ".join(parts)
