class_name FusionFxSet
extends RefCounted
## The effects of one batch of fusion skills. FusionFx owns the sets and calls these; `fx` is
## that FusionFx, with the clock, the tokens and the drawing helpers. Colors come from the
## element of the cast (fx._tint), never from the hero.


func handles(_id: String) -> bool:
	return false


## The "fusion" event of one of the skills (plus "start"); it stays lasting if it has seconds.
func cast(_fx: FusionFx, _effect: Dictionary) -> void:
	pass


## A "fusion_step" event. Unknown steps do nothing.
func step(_fx: FusionFx, _event: Dictionary) -> void:
	pass


## A lasting skill got its "fusion_end".
func ended(_fx: FusionFx, _effect: Dictionary) -> void:
	pass


func advance(_fx: FusionFx) -> void:
	pass


func draw_lasting(_fx: FusionFx, _effect: Dictionary, _age: float) -> void:
	pass


## Marks that are not tied to a lasting skill.
func draw(_fx: FusionFx) -> void:
	pass


## Under the units, in board coordinates.
func draw_floor(_fx: FusionFx, _on: Node2D) -> void:
	pass


func busy() -> bool:
	return false


## End of the fight: give the tokens back as they were.
func clear(_fx: FusionFx) -> void:
	pass
