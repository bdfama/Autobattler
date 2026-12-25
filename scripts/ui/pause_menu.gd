class_name PauseMenu
extends CanvasLayer
## Esc on a run screen: pauses the game over a shade with Continue, the volume sliders, display settings, Main menu
## and Quit game. It listens in _unhandled_input, so popups, aimed cards and held heroes that
## handle Esc themselves always win. main.gd adds one.

## Above card readouts, below DevChat.
const LAYER := 95
const FIGHT_NOTE := "This fight starts again when you come back."
const STOP_NOTE := "This stop starts again when you come back."

var _overlay: Control
var _terms: Control
## Something in the fight is selected, which Esc closes first. Read before the key arrives,
## because the battle screen clears it without marking the key handled.
var _selected: bool = false


func _init() -> void:
	name = "PauseMenu"
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS


func is_open() -> bool:
	return _overlay != null


static func can_open() -> bool:
	return RunState.active and EventBus.current_screen in RunSave.SCREENS


func _process(_delta: float) -> void:
	_selected = false
	if EventBus.current_screen != "battle" or get_parent() == null:
		return
	for screen in get_parent().get_children():
		var team: Variant = screen.get("_team")
		if team is TeamPanel and not screen.is_queued_for_deletion() and screen.get("phase") != screen.get_script().get_script_constant_map()["Phase"]["DONE"]:
			_selected = team.selected != null or screen.get("_shown_unit") != null


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or event.is_echo():
		return
	if _terms != null:
		_close_terms()
	elif is_open():
		close()
	elif can_open() and not _selected:
		open()
	else:
		return
	get_viewport().set_input_as_handled()


func open() -> void:
	if is_open():
		return
	_overlay = Control.new()
	_overlay.name = "Overlay"
	add_child(_overlay)
	var column := UiKit.popup_column(_overlay, 12)
	var heading := UiKit.title("Paused")
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var resume := UiKit.primary_button("Continue", close)
	resume.name = "Continue"
	column.add_child(resume)
	var volume := MusicControl.new()
	volume.name = "Volume"
	column.add_child(volume)
	var display := DisplayControl.new()
	display.name = "Display"
	column.add_child(display)
	var terms := UiKit.button("Terms", _show_terms)
	terms.name = "TermsButton"
	column.add_child(terms)
	var menu := UiKit.button("Main menu", _to_menu)
	menu.name = "MainMenu"
	column.add_child(menu)
	var quit := UiKit.button("Quit game", _quit)
	quit.name = "Quit"
	column.add_child(quit)
	# A lost fight has no save left to start again.
	if EventBus.current_screen != "map" and (EventBus.current_screen != "battle" or RunSave.has_run()):
		var note := UiKit.label(FIGHT_NOTE if EventBus.current_screen == "battle" else STOP_NOTE, 15, UiKit.MUTED)
		note.name = "Note"
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(note)
	get_tree().paused = true
	resume.grab_focus()


func close() -> void:
	if not is_open():
		return
	_close_terms()
	remove_child(_overlay)
	_overlay.queue_free()
	_overlay = null
	get_tree().paused = false


## All the game words, over the menu; Back or Esc returns to it.
func _show_terms() -> void:
	_terms = Control.new()
	_terms.name = "TermsList"
	_terms.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.visible = false
	add_child(_terms)
	var column := UiKit.popup_column(_terms, 8)
	var heading := UiKit.title("Terms")
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	TermList.append(column, Terms.TEXT.keys(), 700.0, 16)
	var back := UiKit.button("Back", _close_terms)
	back.name = "Back"
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(back)
	back.grab_focus()


func _close_terms() -> void:
	if _terms == null:
		return
	remove_child(_terms)
	_terms.queue_free()
	_terms = null
	_overlay.visible = true


## The autosave was written when this screen opened. On the map everything done since is kept
## too; elsewhere the screen starts over, so nothing can be bought or taken twice.
func _keep_map() -> void:
	if EventBus.current_screen == "map":
		RunSave.checkpoint("map")


func _to_menu() -> void:
	_keep_map()
	close()
	EventBus.go_to("main_menu")


func _quit() -> void:
	_keep_map()
	get_tree().quit()
