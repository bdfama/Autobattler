class_name BoardLayout
extends RefCounted
## Shape of one battlefield: which cells of the 7x10 board exist and which hold a
## floor spot. Pure data; BattleSim applies the rules.

## Floor spots, active while a living unit stands on them. Debuffs belong to a layout, lie on
## the enemy half and hurt both teams. Buffs are earned from bosses and only help your heroes.
enum Spot { MIGHT, GUARD, SPRING, MIRE, EMBER }

const LAYOUTS: Dictionary = {
	&"verdant": {"island": &"verdant", "gone": [], "spots": {}},
	&"verdant_steps": {"island": &"verdant_steps", "gone": [Rect2i(0, 8, 2, 2), Rect2i(6, 0, 1, 3)],
		"spots": {}},
	&"ember": {"island": &"ember", "gone": [],
		"spots": {Vector2i(3, 3): Spot.EMBER}},
	&"ember_corner": {"island": &"ember_corner", "gone": [Rect2i(5, 8, 2, 2), Rect2i(0, 0, 1, 3)],
		"spots": {Vector2i(2, 4): Spot.EMBER}},
	&"spire": {"island": &"spire", "gone": [], "spots": {Vector2i(2, 3): Spot.MIRE, Vector2i(4, 4): Spot.EMBER}},
	&"spire_cross": {"island": &"spire_cross",
		"gone": [Rect2i(0, 0, 1, 3), Rect2i(6, 0, 1, 3), Rect2i(0, 8, 1, 2), Rect2i(6, 8, 1, 2)],
		"spots": {Vector2i(3, 3): Spot.EMBER, Vector2i(5, 4): Spot.MIRE}},
	&"frost": {"island": &"frost", "gone": [],
		"spots": {Vector2i(2, 4): Spot.MIRE, Vector2i(4, 3): Spot.MIRE}},
}
## Cells of the buff spots you earn, in that order. They exist on every layout.
const BUFF_CELLS: Array[Vector2i] = [Vector2i(3, 7), Vector2i(2, 5), Vector2i(5, 6)]
const BUFFS: Array[Spot] = [Spot.MIGHT, Spot.GUARD, Spot.SPRING]
## Layout ids per world; fights in a world take turns by floor.
const WORLDS: Array[Array] = [[&"verdant", &"verdant_steps"], [&"ember", &"ember_corner"], [&"spire", &"frost", &"spire_cross"]]

var id: StringName = &"plain"
var island: StringName = &"verdant"
## Cells that don't exist, used as a set of Vector2i.
var gone: Dictionary = {}
## Vector2i -> Spot.
var spots: Dictionary = {}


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


## The battlefield of a fight; the Eternal cycles through the worlds.
static func for_fight(act: int, floor_number: int) -> BoardLayout:
	var names: Array = WORLDS[posmod(act - 1, WORLDS.size())]
	return of(names[posmod(floor_number - 1, names.size())])


## Puts the earned buff spots on the floor.
func add_buffs(buffs: Array[int]) -> void:
	for i in mini(buffs.size(), BUFF_CELLS.size()):
		spots[BUFF_CELLS[i]] = buffs[i]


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
	return ["Might", "Guard", "Spring", "Mire", "Ember"][spot]


## Rule text of a spot; `rules` null uses the default numbers.
static func spot_text(spot: Spot, rules: GameRules = null) -> String:
	if rules == null:
		rules = GameRules.new()
	match spot:
		Spot.MIGHT:
			return "Deals %d%% more damage." % rules.spot_might_percent
		Spot.GUARD:
			return "Takes %d%% less damage." % rules.spot_guard_percent
		Spot.SPRING:
			return "Heals %d%% of max HP per second." % rules.spot_spring_percent
		Spot.MIRE:
			return "Attacks %d%% slower." % rules.spot_mire_percent
	return "Loses %d%% of max HP per second." % rules.spot_ember_percent


static func is_buff(spot: Spot) -> bool:
	return spot in BUFFS
