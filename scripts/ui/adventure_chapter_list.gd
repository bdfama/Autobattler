class_name AdventureChapterList
extends VBoxContainer
## The chapters of the adventure, one row each. A row starts its chapter; a chapter left halfway
## offers "Continue" and "Restart".

signal picked(chapter: String, restart: bool)

const ROW := Vector2(860, 60)
const SIDE := 130


func setup(progress: AdventureProgress) -> AdventureChapterList:
	add_theme_constant_override("separation", 8)
	var notes := UiKit.label("Gwyn's notes %d/%d" % [progress.notes(), progress.story.notes_total()], 22, UiKit.GOLD)
	notes.name = "Notes"
	notes.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(notes)
	var chapters := progress.chapters()
	# Room beside every row only when one needs it, so the list stays centered.
	var any_halfway := chapters.any(_halfway)
	for chapter: Dictionary in chapters:
		add_child(_row(chapter, any_halfway))
	return self


func _halfway(chapter: Dictionary) -> bool:
	return chapter["in_progress"] and chapter["state"] in [AdventureProgress.OPEN, AdventureProgress.DONE]


func _row(chapter: Dictionary, beside: bool) -> HBoxContainer:
	var id: String = chapter["id"]
	var state: String = chapter["state"]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var main := UiKit.button("", func() -> void: picked.emit(id, false), int(ROW.x))
	main.name = "Chapter_%s" % id
	main.custom_minimum_size = ROW
	main.disabled = state not in [AdventureProgress.OPEN, AdventureProgress.DONE]
	row.add_child(main)

	var parts := HBoxContainer.new()
	parts.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parts.offset_left = 20
	parts.offset_right = -20
	parts.add_theme_constant_override("separation", 16)
	parts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.add_child(parts)
	var ink := UiKit.MUTED if main.disabled else UiKit.INK
	_cell(parts, chapter["title"], 24, ink if main.disabled else UiKit.GOLD, 270)
	_cell(parts, chapter["place"], 18, ink, 250)
	_cell(parts, _state_text(state), 18, ink, 80)
	if state != AdventureProgress.HIDDEN:
		_cell(parts, "%d / %d roads" % [chapter["roads_taken"], chapter["roads_total"]], 18, ink, 120)

	if not beside:
		return row
	var side := HBoxContainer.new()
	side.custom_minimum_size.x = SIDE * 2 + 8
	side.add_theme_constant_override("separation", 8)
	row.add_child(side)
	if _halfway(chapter):
		var resume := UiKit.button("Continue", func() -> void: picked.emit(id, false), SIDE)
		resume.name = "Continue_%s" % id
		side.add_child(resume)
		var restart := UiKit.button("Restart", func() -> void: picked.emit(id, true), SIDE)
		restart.name = "Restart_%s" % id
		side.add_child(restart)
	return row


func _state_text(state: String) -> String:
	match state:
		AdventureProgress.DONE:
			return "Done"
		AdventureProgress.OPEN:
			return "Open"
	return "Locked"


func _cell(parent: Control, text: String, size: int, color: Color, width: int) -> void:
	var label := UiKit.label(text, size, color)
	label.custom_minimum_size.x = width
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
