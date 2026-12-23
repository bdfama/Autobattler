class_name ElementsHelp
extends Control
## The Elements tab (ElementsView) as a popup, for the battle screen.


static func open(parent: Control) -> void:
	parent.add_child(ElementsHelp.new())


func _ready() -> void:
	top_level = true
	z_index = 150 # Above POPUP_Z and the board.
	position = Vector2.ZERO
	size = get_viewport_rect().size
	mouse_filter = Control.MOUSE_FILTER_STOP
	TeamScreen.add_book(self)
	var view := ElementsView.new()
	view.name = "View"
	add_child(view)
	var close := UiKit.button("Close", queue_free, 120)
	close.name = "Close"
	close.position = TeamScreen.CLOSE_AT
	add_child(close)


## The combo with the amounts it has as a reaction at level 1. The scaling and rounding are
## those of the fight itself (BattleSim._scaled).
static func in_fight(combo: SkillComboData) -> SkillComboData:
	var sim := RunState._preview_sim([], 1)
	sim._reacting = true
	var copy: SkillComboData = combo.duplicate()
	var effects: Array[Effect] = []
	for effect in combo.effects:
		if effect == null:
			continue
		var scaled: Effect = effect.duplicate()
		for field: StringName in [&"amount", &"stacks"]:
			if field in scaled:
				scaled.set(field, sim._scaled(scaled.get(field)))
		effects.append(scaled)
	copy.effects = effects
	return copy


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		queue_free()
		get_viewport().set_input_as_handled()
