class_name CardData
extends Resource
## One card. Create a new card in the FileSystem dock:
## right click data/cards > Create New > Resource > CardData.

enum Element { NEUTRAL, WATER, NATURE, FIRE, SHADOW }
enum Rarity { STARTER, COMMON, UNCOMMON, RARE }

## Unique id. Leave empty to use the file name.
@export var id: StringName
@export var display_name: String = "New Card"
## Leave empty to build the text from the effects automatically.
@export_multiline var description: String = ""
@export var element: Element = Element.NEUTRAL
@export var rarity: Rarity = Rarity.COMMON
@export_range(0, 9) var cost: int = 1
@export var art: Texture2D
## What the card does, in order. Click "Add Element" and pick an effect type.
@export var effects: Array[Effect] = []

@export_group("Economy")
## Price in the shop. 0 = use the default price for its rarity.
@export var shop_price: int = 0
@export_range(0, 5) var max_level: int = 2
## Can show up as a reward or in the shop.
@export var in_reward_pool: bool = true

@export_group("Unlocking")
@export var unlocked_by_default: bool = true
## Gems needed to unlock this card in the main menu.
@export var unlock_cost_gems: int = 0

const DEFAULT_PRICES := {
	Rarity.STARTER: 30,
	Rarity.COMMON: 45,
	Rarity.UNCOMMON: 65,
	Rarity.RARE: 90,
}


func get_shop_price() -> int:
	return shop_price if shop_price > 0 else DEFAULT_PRICES[rarity]


func build_description(level: int = 0) -> String:
	if description != "":
		return description
	var parts: PackedStringArray = []
	for effect in effects:
		if effect != null:
			parts.append(effect.describe(level))
	return ". ".join(parts) + ("." if parts.size() > 0 else "")


static func element_name(value: Element) -> String:
	return Element.keys()[value].capitalize()


static func rarity_name(value: Rarity) -> String:
	return Rarity.keys()[value].capitalize()
