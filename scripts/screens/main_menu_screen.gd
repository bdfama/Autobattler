extends Control
## Main menu: the menu as a solar system (MenuOrrery) over a watercolor sky (MenuWash) that
## takes the mood of the selected item. Stats and sound sit quietly in the bottom corners.

const DevChatScript := preload("res://scripts/dev/dev_chat.gd")

var _wash := MenuWash.new()
var _orrery := MenuOrrery.new()
var _sound: Button
var _music: MusicControl
var _corner_font := FontVariation.new()
## Resuming failed: the saved run is not offered again.
var _broken_save: bool = false


func _ready() -> void:
	TealTheme.install()
	_wash.name = "Wash"
	add_child(_wash)
	_orrery.name = "Orrery"
	_orrery.mood_chosen.connect(_wash.set_mood)
	add_child(_orrery)
	_build_menu()
	_build_corners()


## "Continue" is the main item when a run is saved, else "New game".
func _build_menu() -> void:
	var saved := not _broken_save and RunSave.has_run()
	var new_game := {"name": "NewGame", "text": "New game", "mood": CardData.Element.FIRE,
		"action": func() -> void: EventBus.go_to("class_select")}
	var deck := _item("BuildDeck", "Build deck", CardData.Element.WATER, "deck_builder")
	var unlocks := _item("Unlocks", "Unlock cards", CardData.Element.NATURE, "unlocks")
	var board := _item("Leaderboard", "Leaderboard", CardData.Element.SHADOW, "leaderboard")
	var quit := {"name": "Quit", "text": "Quit", "mood": CardData.Element.NEUTRAL,
		"action": func() -> void: get_tree().quit()}
	var items: Array[Dictionary] = [new_game, deck, board, quit, unlocks]
	if saved:
		new_game["tip"] = "Replaces your saved run"
		var info := RunSave.summary()
		var resume := {"name": "Continue", "text": "Continue", "mood": CardData.Element.LIGHT, "action": _on_continue,
			"tip": "%s · %s · floor %d" % [info.get("class_name", ""), info.get("place", ""), int(info.get("floor", 1))]}
		items = [resume, new_game, deck, quit, board, unlocks]
	_orrery.set_items(items)
	_wash.set_mood(items[0]["mood"] as CardData.Element, not is_node_ready())


func _item(node_name: String, text: String, mood: CardData.Element, screen: String) -> Dictionary:
	return {"name": node_name, "text": text, "mood": mood, "action": func() -> void: EventBus.go_to(screen)}


func _on_continue() -> void:
	var screen := RunSave.resume()
	if screen != "":
		EventBus.go_to(screen)
		return
	_broken_save = true
	_build_menu()


## Stats (and the F1 hint) bottom left, "Sound" with its MusicControl bottom right.
func _build_corners() -> void:
	_corner_font.base_font = MenuOrrery.LABEL_FONT
	_corner_font.spacing_glyph = 1
	var corner := VBoxContainer.new()
	corner.name = "Stats"
	corner.add_theme_constant_override("separation", 4)
	_pin(corner, Vector2(0, 1), Vector2(24, -18))
	corner.add_child(_quiet_label("Gems %d     Runs %d     Wins %d     Best floor %d" % [
		SaveManager.gems, SaveManager.runs_played, SaveManager.runs_won, SaveManager.best_floor]))
	if DevChatScript.is_enabled():
		corner.add_child(_quiet_label("F1: talk to Claude (dev builds only)"))

	_sound = Button.new()
	_sound.name = "Sound"
	_sound.text = "Sound"
	_sound.tooltip_text = "Music and sound volume"
	_sound.custom_minimum_size = Vector2(88, 44)
	_sound.add_theme_font_override("font", _corner_font)
	_sound.add_theme_font_size_override("font_size", 17)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		_sound.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_sound.add_theme_color_override("font_color", Color(1, 1, 1, 0.82))
	for state: String in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		_sound.add_theme_color_override(state, Color.WHITE)
	_sound.pressed.connect(func() -> void: _music.visible = not _music.visible)
	_pin(_sound, Vector2(1, 1), Vector2(-14, -6))

	_music = MusicControl.new()
	_music.name = "Music"
	_music.visible = false
	_pin(_music, Vector2(1, 1), Vector2(-16, -56))

	var main := _orrery.main_button()
	_sound.focus_neighbor_left = _sound.get_path_to(main)
	_sound.focus_neighbor_top = _sound.get_path_to(main)


## Puts `control` at a corner of the screen (`anchor` 0 or 1), growing inwards.
func _pin(control: Control, anchor: Vector2, offset: Vector2) -> void:
	control.anchor_left = anchor.x
	control.anchor_right = anchor.x
	control.anchor_top = anchor.y
	control.anchor_bottom = anchor.y
	control.offset_left = offset.x
	control.offset_right = offset.x
	control.offset_top = offset.y
	control.offset_bottom = offset.y
	control.grow_horizontal = Control.GROW_DIRECTION_BEGIN if anchor.x > 0.0 else Control.GROW_DIRECTION_END
	control.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(control)


func _quiet_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", _corner_font)
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color(1, 1, 1, 0.78))
	return label


## A press beside the open sound panel, or Esc, closes it.
func _input(event: InputEvent) -> void:
	if _music == null or not _music.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		_music.visible = false
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		var at: Vector2 = (make_input_local(event) as InputEventMouseButton).position + global_position
		if not _music.get_global_rect().has_point(at) and not _sound.get_global_rect().has_point(at):
			_music.visible = false
