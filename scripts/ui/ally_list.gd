class_name AllyList
extends TileList
## Your heroes in the fight, on top of the column left of the field, one AllyTile each. A click
## opens the details; while a card for a hero is held the tiles are targets. A fallen hero's
## tile stays, grey, while its skull does (FallenShow).

## The pointer is on the tile of `unit` (null = on none).
signal hover_changed(unit: BattleUnit)
signal zoom_requested(unit: BattleUnit, event: InputEvent)


func _init() -> void:
	super()
	name = "AllyList"


func _make(unit: BattleUnit, sprite: Texture2D, height: float) -> UnitTile:
	var tile := AllyTile.new().setup(unit, sprite, height)
	tile.hover_changed.connect(func(on: bool) -> void: hover_changed.emit(unit if on else null))
	tile.zoom_requested.connect(func(event: InputEvent) -> void: zoom_requested.emit(unit, event))
	return tile
