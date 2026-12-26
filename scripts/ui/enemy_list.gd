class_name EnemyList
extends TileList
## The living enemies left of the field, under your heroes, one EnemyTile each, in the order of
## the fight. A click on a tile opens its details; while a card for an enemy is held the tiles
## are targets.


func _init() -> void:
	super()
	name = "EnemyList"


func _make(unit: BattleUnit, sprite: Texture2D, height: float) -> UnitTile:
	return EnemyTile.new().setup(unit, sprite, height)
