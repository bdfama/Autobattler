class_name TileList
extends Control
## A block of UnitTiles in the column left of the field, one per unit in the order given. The
## column holds your heroes (AllyList) above the enemies (EnemyList); share() gives both their
## tile height, place() their spot.

signal clicked(tile: UnitTile)

const X := 8.0
const TOP := 154.0
## The column never comes near the plate (y 528) and the two lines of the hint over it.
const BOTTOM := 508.0
const TILE_HEIGHT := 66.0
## Between your heroes and the enemies.
const BLOCK_GAP := 8.0

var _tiles: Array[UnitTile] = []
var _tall: float = 0.0
var _gap: float = 5.0


func _init() -> void:
	position = Vector2(X, TOP)
	size = Vector2(UnitTile.WIDTH, 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## {"tall", "gap"} of the tiles for `allies` heroes and `foes` enemies.
static func share(allies: int, foes: int) -> Dictionary:
	var count := maxi(allies + foes, 1)
	var room := BOTTOM - TOP - (BLOCK_GAP if allies > 0 and foes > 0 else 0.0)
	var between := maxi(count - (2 if allies > 0 and foes > 0 else 1), 0)
	var gap := 5.0 if floorf((room - 5.0 * between) / count) >= UnitTile.FULL else 2.0
	if floorf((room - gap * between) / count) < 20.0:
		gap = 1.0
	return {"tall": minf(TILE_HEIGHT, floorf((room - gap * between) / count)), "gap": gap}


## How high a block of `count` tiles is.
static func height_of(count: int, layout: Dictionary) -> float:
	return count * layout["tall"] + maxi(count - 1, 0) * layout["gap"]


## `units` in order; `picture` gives the sprite of one without a face: func(unit) -> Texture2D.
## The tiles are made again when the units or their height change.
func place(units: Array[BattleUnit], picture: Callable, layout: Dictionary, top: float) -> void:
	position.y = top
	size.y = height_of(units.size(), layout)
	if layout["tall"] == _tall and layout["gap"] == _gap and units.size() == _tiles.size() \
			and range(units.size()).all(func(i: int) -> bool: return _tiles[i].unit == units[i]):
		return
	_tall = layout["tall"]
	_gap = layout["gap"]
	clear()
	for i in units.size():
		var tile := _make(units[i], picture.call(units[i]), _tall)
		tile.position = Vector2(0, i * (_tall + _gap))
		tile.clicked.connect(func() -> void: clicked.emit(tile))
		add_child(tile)
		_tiles.append(tile)


## Overridden: the tile of this list.
func _make(_unit: BattleUnit, _sprite: Texture2D, _height: float) -> UnitTile:
	return null


func clear() -> void:
	for tile in _tiles:
		CardReadout.hide_for(tile)
		remove_child(tile)
		tile.queue_free()
	_tiles.clear()


func tiles() -> Array:
	return _tiles


func tile_of(unit_id: String) -> UnitTile:
	for tile in _tiles:
		if tile.unit.id == unit_id:
			return tile
	return null


## The unit whose tile is at `point` (global), or null.
func unit_at(point: Vector2) -> BattleUnit:
	if not is_visible_in_tree():
		return null
	for tile in _tiles:
		if tile.get_global_rect().has_point(point):
			return tile.unit
	return null


func covers(point: Vector2) -> bool:
	return unit_at(point) != null
