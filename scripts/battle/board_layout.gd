class_name BoardLayout
extends RefCounted
## Shape of one battlefield: which cells of the 7x10 board exist and which hold a
## floor spot. Pure data; BattleSim applies the rules.

## Debuff spots, active while a living unit stands on them. They belong to a layout, lie on
## the enemy half and hurt both teams.
enum Spot { MIRE, EMBER }

const LAYOUTS: Dictionary = {
	&"verdant": {"island": &"verdant", "gone": [], "spots": {}},
	&"verdant_steps": {"island": &"verdant_steps", "gone": [Rect2i(0, 8, 2, 2), Rect2i(6, 0, 1, 3)],
		"spots": {}},
	&"verdant_2": {"island": &"verdant", "gone": [], "spots": {Vector2i(3, 3): Spot.MIRE}},
	&"verdant_steps_2": {"island": &"verdant_steps", "gone": [Rect2i(0, 8, 2, 2), Rect2i(6, 0, 1, 3)],
		"spots": {Vector2i(2, 4): Spot.MIRE}},
	&"verdant_3": {"island": &"verdant", "gone": [], "spots": {Vector2i(2, 3): Spot.MIRE, Vector2i(4, 4): Spot.EMBER}},
	&"verdant_steps_3": {"island": &"verdant_steps", "gone": [Rect2i(0, 8, 2, 2), Rect2i(6, 0, 1, 3)],
		"spots": {Vector2i(2, 4): Spot.EMBER, Vector2i(4, 3): Spot.MIRE}},
	&"ember_1": {"island": &"ember", "gone": [], "spots": {}},
	&"ember_corner_1": {"island": &"ember_corner", "gone": [Rect2i(5, 8, 2, 2), Rect2i(0, 0, 1, 3)], "spots": {}},
	&"ember": {"island": &"ember", "gone": [],
		"spots": {Vector2i(3, 3): Spot.EMBER}},
	&"ember_corner": {"island": &"ember_corner", "gone": [Rect2i(5, 8, 2, 2), Rect2i(0, 0, 1, 3)],
		"spots": {Vector2i(2, 4): Spot.EMBER}},
	&"ember_3": {"island": &"ember", "gone": [], "spots": {Vector2i(2, 4): Spot.EMBER, Vector2i(4, 3): Spot.EMBER}},
	&"ember_corner_3": {"island": &"ember_corner", "gone": [Rect2i(5, 8, 2, 2), Rect2i(0, 0, 1, 3)],
		"spots": {Vector2i(2, 3): Spot.EMBER, Vector2i(4, 4): Spot.EMBER}},
	&"spire_1": {"island": &"spire", "gone": [], "spots": {}},
	&"spire_cross_1": {"island": &"spire_cross",
		"gone": [Rect2i(0, 0, 1, 3), Rect2i(6, 0, 1, 3), Rect2i(0, 8, 1, 2), Rect2i(6, 8, 1, 2)], "spots": {}},
	&"spire_2": {"island": &"spire", "gone": [], "spots": {Vector2i(3, 3): Spot.MIRE}},
	&"spire_cross_2": {"island": &"spire_cross",
		"gone": [Rect2i(0, 0, 1, 3), Rect2i(6, 0, 1, 3), Rect2i(0, 8, 1, 2), Rect2i(6, 8, 1, 2)],
		"spots": {Vector2i(3, 3): Spot.EMBER}},
	&"spire": {"island": &"spire", "gone": [], "spots": {Vector2i(2, 3): Spot.MIRE, Vector2i(4, 4): Spot.EMBER}},
	&"spire_cross": {"island": &"spire_cross",
		"gone": [Rect2i(0, 0, 1, 3), Rect2i(6, 0, 1, 3), Rect2i(0, 8, 1, 2), Rect2i(6, 8, 1, 2)],
		"spots": {Vector2i(3, 3): Spot.EMBER, Vector2i(5, 4): Spot.MIRE}},
	&"frost": {"island": &"frost", "gone": [],
		"spots": {Vector2i(2, 4): Spot.MIRE, Vector2i(4, 3): Spot.MIRE}},
	&"storm": {"island": &"storm", "gone": [], "spots": {}},
	&"storm_2": {"island": &"storm", "gone": [], "spots": {Vector2i(3, 3): Spot.MIRE}},
	&"storm_3": {"island": &"storm", "gone": [], "spots": {Vector2i(2, 4): Spot.EMBER, Vector2i(4, 3): Spot.MIRE}},
	&"light": {"island": &"light", "gone": [], "spots": {}},
	&"light_2": {"island": &"light", "gone": [], "spots": {Vector2i(3, 3): Spot.EMBER}},
	&"light_3": {"island": &"light", "gone": [], "spots": {Vector2i(2, 3): Spot.EMBER, Vector2i(4, 4): Spot.EMBER}},
	&"water": {"island": &"water", "gone": [], "spots": {}},
	&"water_2": {"island": &"water", "gone": [], "spots": {Vector2i(3, 3): Spot.MIRE}},
	&"water_3": {"island": &"water", "gone": [], "spots": {Vector2i(2, 4): Spot.MIRE, Vector2i(4, 3): Spot.MIRE}},
	# The arenas of the final bosses, named after the encounter: the same in every world, no spots.
	&"moth_empress": {"island": &"moth_empress", "gone": [], "spots": {}},
	&"worldeater": {"island": &"worldeater", "gone": [], "spots": {}},
	&"hollow_queen": {"island": &"hollow_queen", "gone": [], "spots": {}},
	&"first_champion": {"island": &"first_champion", "gone": [], "spots": {}},
}
## Cells of the buff tiles you earn per zone, in that order. They exist on every layout.
const TILE_CELLS: Dictionary = {
	UnitData.Zone.FRONT: [Vector2i(3, 6), Vector2i(1, 5), Vector2i(5, 5)],
	UnitData.Zone.MIDDLE: [Vector2i(3, 7), Vector2i(1, 7), Vector2i(5, 7)],
	UnitData.Zone.BACK: [Vector2i(3, 8), Vector2i(2, 9), Vector2i(4, 9)],
}
## Layout ids per world for a fight without an element; fights take turns by floor.
const WORLDS: Array[Array] = [[&"verdant", &"verdant_steps"], [&"ember", &"ember_corner"], [&"spire", &"frost", &"spire_cross"],
	[&"light", &"light_2"]]

## A fight is on the battlefield of the element most of its enemies have, in every world. Per
## element the layout ids of world 1, 2 and 3 (0, 1 and 2 debuff spots); fights take turns by floor.
const ELEMENT_LAYOUTS: Dictionary = {
	CardData.Element.EARTH: [[&"verdant", &"verdant_steps"], [&"verdant_2", &"verdant_steps_2"], [&"verdant_3", &"verdant_steps_3"]],
	CardData.Element.FIRE: [[&"ember_1", &"ember_corner_1"], [&"ember", &"ember_corner"], [&"ember_3", &"ember_corner_3"]],
	CardData.Element.DARK: [[&"spire_1", &"spire_cross_1"], [&"spire_2", &"spire_cross_2"], [&"spire", &"spire_cross"]],
	CardData.Element.LIGHTNING: [[&"storm"], [&"storm_2"], [&"storm_3"]],
	CardData.Element.LIGHT: [[&"light"], [&"light_2"], [&"light_3"]],
	CardData.Element.WATER: [[&"water"], [&"water_2"], [&"water_3", &"frost"]],
}

var id: StringName = &"plain"
var island: StringName = &"verdant"
## Cells that don't exist, used as a set of Vector2i.
var gone: Dictionary = {}
## Vector2i -> Spot.
var spots: Dictionary = {}
## Vector2i -> BuffTileData, for the hero that starts the fight there.
var tiles: Dictionary = {}


## The full board without spots.
static func plain() -> BoardLayout:
	return BoardLayout.new()


static func of(layout_id: StringName) -> BoardLayout:
	var layout := BoardLayout.new()
	var data: Dictionary = LAYOUTS[layout_id]
	layout.id = layout_id
	layout.island = data["island"]
	for area: Rect2i in data["gone"]:
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				layout.gone[Vector2i(x, y)] = true
	layout.spots = (data["spots"] as Dictionary).duplicate()
	return layout


## The battlefield of a fight; the Eternal cycles through the worlds. Element battlefields stay in their
## hardest form in world 4. `element` is what most of
## the enemies have; `arena` is `EncounterData.arena()`, a layout that goes before everything else.
static func for_fight(act: int, floor_number: int, element: CardData.Element = CardData.Element.NEUTRAL,
		arena: StringName = &"") -> BoardLayout:
	if LAYOUTS.has(arena):
		return of(arena)
	var worlds: Array = ELEMENT_LAYOUTS.get(element, WORLDS)
	var world := posmod(act - 1, WORLDS.size())
	var names: Array = worlds[mini(world, worlds.size() - 1)]
	return of(names[posmod(floor_number - 1, names.size())])


## Puts the earned buff tiles on the floor, each on the next cell of its zone.
func add_tiles(earned: Array[BuffTileData]) -> void:
	for tile in earned:
		for cell: Vector2i in TILE_CELLS[tile.zone]:
			if not tiles.has(cell):
				tiles[cell] = tile
				break


func has_cell(cell: Vector2i) -> bool:
	return BattleSim.is_on_board(cell) and not gone.has(cell)


## The existing cell not in `taken` that is nearest to `cell`, within rows
## `rows_from`..`rows_to` (inclusive); (-1, -1) when there is none.
func nearest_free(cell: Vector2i, taken: Dictionary, rows_from: int, rows_to: int) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_distance := INF
	for y in range(rows_from, rows_to + 1):
		for x in BattleSim.BOARD_WIDTH:
			var candidate := Vector2i(x, y)
			var distance := Vector2(cell).distance_squared_to(Vector2(candidate))
			if distance < best_distance and has_cell(candidate) and not taken.has(candidate):
				best = candidate
				best_distance = distance
	return best


static func spot_name(spot: Spot) -> String:
	return ["Mire", "Ember"][spot]


## Rule text of a spot; `rules` null uses the default numbers.
static func spot_text(spot: Spot, rules: GameRules = null) -> String:
	if rules == null:
		rules = GameRules.new()
	match spot:
		Spot.MIRE:
			return "%s." % GameRules.attacks_text(-rules.spot_mire_attacks)
	return "Loses %d%% of max HP every turn." % rules.spot_ember_percent
