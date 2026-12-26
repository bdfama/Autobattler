class_name EnemyList
extends Control
## The living enemies left of the field, one EnemyTile each, in the order of the fight. A click
## on a tile opens its details; while a card for an enemy is held the tiles are targets.

signal clicked(tile: EnemyTile)

const AT := Vector2(8, 154)
const TILE_HEIGHT := 66.0
const GAP := 5.0
## The list never comes near the plate (y 528) and the hint over it.
const BOTTOM := 512.0

var _tiles: Array[EnemyTile] = []


func _init() -> void:
	name = "EnemyList"
	position = AT
	size = Vector2(EnemyTile.WIDTH, BOTTOM - AT.y)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func tile_height(count: int) -> float:
	return minf(TILE_HEIGHT, floorf((BOTTOM - AT.y - GAP * maxi(count - 1, 0)) / maxi(count, 1)))


## `units` in order; `picture` gives the sprite of one without a face: func(unit) -> Texture2D.
## The tiles are made again when the units change.
func refresh(units: Array[BattleUnit], picture: Callable) -> void:
	if units.size() == _tiles.size() and range(units.size()).all(func(i: int) -> bool: return _tiles[i].unit == units[i]):
		return
	for tile in _tiles:
		remove_child(tile)
		tile.queue_free()
	_tiles.clear()
	var tall := tile_height(units.size())
	for i in units.size():
		var tile := EnemyTile.new().setup(units[i], picture.call(units[i]), tall)
		tile.position = Vector2(0, i * (tall + GAP))
		tile.clicked.connect(func() -> void: clicked.emit(tile))
		add_child(tile)
		_tiles.append(tile)


func tiles() -> Array[EnemyTile]:
	return _tiles


func tile_of(unit_id: String) -> EnemyTile:
	for tile in _tiles:
		if tile.unit.id == unit_id:
			return tile
	return null


## The enemy whose tile is at `point` (global), or null.
func unit_at(point: Vector2) -> BattleUnit:
	if not is_visible_in_tree():
		return null
	for tile in _tiles:
		if tile.get_global_rect().has_point(point):
			return tile.unit
	return null


func covers(point: Vector2) -> bool:
	return unit_at(point) != null
