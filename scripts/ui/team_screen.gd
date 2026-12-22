class_name TeamScreen
extends Control
## Overlay on the map: look at your heroes and move gear between fights.


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.85)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var column := UiKit.centered_column(self, 6)
	UiKit.below_header(column)
	column.add_child(UiKit.title("Your team"))
	var how := "Click a skill, then a hero, you or a slot. Right click a slot to empty it.\nMerge: put a Nature hero on a Mech one, or a bag skill on a bag skill."
	var help := UiKit.label(how, 15, UiKit.MUTED)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(help)
	var team := TeamPanel.new()
	team.placing = false
	team.popup_host = self
	team.notice.connect(func(text: String) -> void: help.text = how.get_slice("\n", 0) + "\n" + text)
	column.add_child(team)
	if not RunState.heroes().is_empty():
		team.select(RunState.heroes()[0])
	var close := UiKit.button("Close", queue_free)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(close)
