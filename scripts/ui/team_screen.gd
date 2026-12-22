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
	# One line, also used for what the team panel has to say.
	var help := UiKit.label("Nature + Mech hero = merge     Skill + skill = fuse", 15, UiKit.MUTED)
	help.mouse_filter = Control.MOUSE_FILTER_PASS
	help.tooltip_text = "Click a skill, then a hero, You or a slot. Right click a slot to empty it.\nDrag a hero onto a hero, or a bag skill onto a bag skill."
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(help)
	var team := TeamPanel.new()
	team.placing = false
	team.popup_host = self
	team.notice.connect(func(text: String) -> void: help.text = text)
	column.add_child(team)
	if not RunState.heroes().is_empty():
		team.select(RunState.heroes()[0])
	var close := UiKit.button("Close", queue_free)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(close)
