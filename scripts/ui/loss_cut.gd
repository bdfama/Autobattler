class_name LossCut
extends ColorRect
## The part of a unit's HP bar that goes this turn: it blinks, like David's HP.

const LIGHT := Color("ffe08a")
const DARK := Color("b3261e")


func _init() -> void:
	name = "LossCut"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = LIGHT


func _process(_delta: float) -> void:
	if visible:
		color = LIGHT if fmod(Time.get_ticks_msec() / 1000.0, YouBar.BLINK_SECONDS) < YouBar.BLINK_SECONDS / 2.0 else DARK
