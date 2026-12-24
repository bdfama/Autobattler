class_name BuffTileData
extends Resource
## A buff tile you earn from one of the first three bosses. It lies in one zone of your half
## and works the whole fight for the hero that starts on it (rules in BuffTileRules).

const MAX_TIER := 3

@export var id: StringName
@export var display_name: String = "New Tile"
@export var zone: UnitData.Zone = UnitData.Zone.FRONT
## 1 = common, 2 = epic, 3 = legendary; the n-th boss offers tier n.
@export_range(1, 3) var tier: int = 1
@export var icon: Texture2D
## Shows the numbers of `values` as {key}.
@export_multiline var text: String = ""
## Stat changes for the whole fight: StatModEffect key -> key in `values`.
@export var mods: Dictionary = {}
## Special behaviour in BuffTileRules, empty = only `mods`.
@export var rule: StringName = &""
@export var values: Dictionary = {}


func describe() -> String:
	return text.format(GameRules.attack_placeholders(values.duplicate(), values))


func rarity() -> CardData.Rarity:
	return [CardData.Rarity.COMMON, CardData.Rarity.EPIC, CardData.Rarity.LEGENDARY][clampi(tier, 1, MAX_TIER) - 1]
