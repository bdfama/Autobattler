extends Control
## The adventure: the list of chapters (AdventureChapterList) and the chapter being played
## (AdventureScenePlayer). AdventureProgress decides what comes next and saves itself.

const LIST := "list"
const COMPLETE := "complete"
const CHOICE := Vector2(760, 84)

var _progress: AdventureProgress
var _player: AdventureScenePlayer
var _list: Control
var _heading: Label
var _place: Label
var _chapters: Button
## What is on screen: "list", "complete" or the kind of the step.
var _view := LIST
## The line shown of a lines or ending step.
var _line := 0


func _ready() -> void:
	TealTheme.install()
	_progress = SaveManager.adventure_progress()
	ScreenBackdrop.add_to(self)
	_player = AdventureScenePlayer.new()
	_player.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_player.clicked.connect(_on_click)
	add_child(_player)
	_build_header()
	show_list()


func view() -> String:
	return _view


## The step being shown; empty on the list and after the last one.
func shown() -> Dictionary:
	return {} if _view in [LIST, COMPLETE] else _progress.current()


func show_list() -> void:
	_view = LIST
	_player.visible = false
	_chapters.visible = false
	_heading.text = "Adventure"
	_place.text = ""
	_drop_list()
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 100
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_list = center
	var list := AdventureChapterList.new().setup(_progress)
	list.name = "Chapters"
	list.picked.connect(func(id: String, restart: bool) -> void: open_chapter(id, restart))
	center.add_child(list)


func open_chapter(id: String, restart: bool = false) -> bool:
	if not _progress.start_chapter(id, restart):
		return false
	var chapter := _progress.story.chapter(id)
	_heading.text = chapter["title"]
	_place.text = chapter["place"]
	_drop_list()
	_player.visible = true
	_chapters.visible = true
	_show_step()
	return true


## The next line, or past a fight, card choice, ending or the "Chapter complete" card.
func advance() -> void:
	if _view == COMPLETE:
		show_list()
		return
	var step := shown()
	if step.has("lines") and _line + 1 < (step["lines"] as Array).size():
		_line += 1
		_show_line(step)
		return
	if step.get("kind", "") in ["lines", "fight", "cards", "ending"]:
		_progress.advance()
		_show_step()


func choose(option_id: String) -> bool:
	if shown().is_empty() or not _progress.choose(option_id):
		return false
	_show_step()
	return true


func take_side(take: bool) -> void:
	if _view != "side_offer":
		return
	_progress.take_side(take)
	_show_step()


func _drop_list() -> void:
	if _list != null:
		remove_child(_list)
		_list.queue_free()
		_list = null


func _show_step() -> void:
	var step := _progress.current()
	_line = 0
	_view = step.get("kind", COMPLETE)
	_player.clear_room()
	match _view:
		"lines", "ending":
			_show_line(step)
		"choice_hero":
			_player.say("", step["prompt"])
			var column := _player.room()
			for option: Dictionary in step["options"]:
				_choice(column, option["id"], "%s\n%s" % [option["name"], option["pitch"]], choose.bind(option["id"]))
		"choice_build":
			_player.say(step["name"], step["prompt"], step["portrait"])
			var column := _player.room()
			for option: Dictionary in step["options"]:
				var again := "  (played before)" if option["seen"] else ""
				_choice(column, option["id"], str(option["label"]) + again, choose.bind(option["id"]))
		"side_offer":
			_player.say("", step["title"])
			var column := _player.room()
			_choice(column, "take", "Take the side path", take_side.bind(true))
			_choice(column, "walk", "Walk on", take_side.bind(false))
		"fight":
			var title: String = step["title"] if step["title"] != "" else "Unnamed fight"
			_card("Fight skipped: %s" % title, "BOSS" if step["boss"] else "")
		"cards":
			_card("Card choice skipped")
		COMPLETE:
			_card("Chapter complete")


func _show_line(step: Dictionary) -> void:
	var lines: Array = step["lines"]
	if lines.is_empty():
		advance()
		return
	var line: Dictionary = lines[_line]
	_player.say(line["name"], line["text"], line["portrait"])


func _choice(column: VBoxContainer, id: String, text: String, on_pressed: Callable) -> void:
	var button := UiKit.button(text, on_pressed, int(CHOICE.x))
	button.name = "Choice_%s" % id
	button.custom_minimum_size = CHOICE
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_size_override("font_size", 22)
	column.add_child(button)


## One panel with a text and "Continue".
func _card(text: String, mark: String = "") -> void:
	_player.say("", "")
	var panel := UiKit.group(_player.room(), 16, 28)
	panel.name = "Card"
	if mark != "":
		var boss := UiKit.heading(mark, 30, UiKit.HP_COLOR)
		boss.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		panel.add_child(boss)
	var label := UiKit.heading(text, 26)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(label)
	var go := UiKit.primary_button("Continue", advance)
	go.name = "Continue"
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.add_child(go)
	go.grab_focus()


func _build_header() -> void:
	var bar := HBoxContainer.new()
	bar.position = Vector2(20, 14)
	bar.size = Vector2(1240, 80)
	bar.add_theme_constant_override("separation", 16)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	var back := UiKit.button("Back", EventBus.go_to.bind("main_menu"), 100)
	back.name = "Back"
	back.tooltip_text = "Main menu. Your way is saved."
	_chapters = UiKit.button("Chapters", show_list, 120)
	_chapters.name = "ChapterList"
	for button: Button in [back, _chapters]:
		# Space and Enter belong to the story.
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		bar.add_child(button)

	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(names)
	_heading = UiKit.title("")
	_heading.name = "Heading"
	names.add_child(_heading)
	_place = UiKit.label("", 20, UiKit.MUTED)
	_place.name = "Place"
	_place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	names.add_child(_place)

	var test := VBoxContainer.new()
	bar.add_child(test)
	var skip := CheckButton.new()
	skip.name = "SkipFights"
	skip.text = "Skip fights (test)"
	skip.button_pressed = true
	skip.disabled = true
	skip.focus_mode = Control.FOCUS_NONE
	test.add_child(skip)
	test.add_child(UiKit.label("Fights are not in the adventure yet.", 15, UiKit.MUTED))


func _on_click() -> void:
	if _view in ["lines", "ending"]:
		advance()


func _unhandled_input(event: InputEvent) -> void:
	if _view in ["lines", "ending"] and event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		advance()
