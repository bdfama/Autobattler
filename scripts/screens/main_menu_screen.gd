extends Control
## Main menu: a hand of cards (MenuHand) held in front of our own floating islands
## (MenuScene), under a watercolor sky (MenuWash) that takes the mood of the selected card.
## Stats and sound sit quietly in the bottom corners.

const DevChatScript := preload("res://scripts/dev/dev_chat.gd")
const CARD_ART := "res://art/menu/card_%s.png"

var _wash := MenuWash.new()
var _scene := MenuScene.new()
var _hand := MenuHand.new()
var _sound: Button
var _music: MusicControl
## Resuming failed: the saved run is not offered again.
var _broken_save: bool = false


func _ready() -> void:
	TealTheme.install()
	_wash.name = "Wash"
	add_child(_wash)
	_scene.name = "Scene"
	add_child(_scene)
	_hand.name = "Hand"
	_hand.selection_changed.connect(_on_selection)
	add_child(_hand)
	_build_menu()
	_build_corners()


## With a saved run "Continue" comes first and is selected, else "New game".
func _build_menu() -> void:
	var saved := not _broken_save and RunSave.has_run()
	var new_game := _item("NewGame", "New game", "new", CardData.Element.FIRE, "class_select")
	var items: Array[Dictionary] = [
		new_game,
		_item("BuildDeck", "Build deck", "deck", CardData.Element.WATER, "deck_builder"),
		_item("Unlocks", "Unlock cards", "unlock", CardData.Element.NATURE, "unlocks"),
		_item("Leaderboard", "Leaderboard", "board", CardData.Element.SHADOW, "leaderboard"),
		{"name": "Quit", "text": "Quit", "art": load(CARD_ART % "quit"), "mood": CardData.Element.NEUTRAL,
			"action": func() -> void: get_tree().quit()},
	]
	if saved:
		new_game["tip"] = "Replaces your saved run"
		var info := RunSave.summary()
		items.push_front({"name": "Continue", "text": "Continue", "art": load(CARD_ART % "continue"),
			"mood": CardData.Element.LIGHT, "action": _on_continue,
			"tip": "%s · %s · floor %d" % [info.get("class_name", ""), info.get("place", ""), int(info.get("floor", 1))]})
	_hand.set_items(items)
	_wash.set_mood(_hand.selected_button().mood, not is_node_ready())


func _item(node_name: String, text: String, art: String, mood: CardData.Element, screen: String) -> Dictionary:
	return {"name": node_name, "text": text, "art": load(CARD_ART % art), "mood": mood,
		"action": func() -> void: EventBus.go_to(screen)}


func _on_selection(card_name: StringName, mood: CardData.Element) -> void:
	_wash.set_mood(mood)
	_scene.react(card_name)


func _on_continue() -> void:
	var screen := RunSave.resume()
	if screen != "":
		EventBus.go_to(screen)
		return
	_broken_save = true
	_build_menu()


## Stats (and the F1 hint) bottom left, "Sound" with its MusicControl bottom right.
func _build_corners() -> void:
	var corner := VBoxContainer.new()
	corner.name = "Stats"
	corner.add_theme_constant_override("separation", 0)
	_pin(corner, Vector2(0, 1), Vector2(16, -12))
	for line: Array in [["Gems", SaveManager.gems], ["Runs", SaveManager.runs_played],
			["Wins", SaveManager.runs_won], ["Best floor", SaveManager.best_floor]]:
		corner.add_child(_quiet_label("%s %d" % line))
	if DevChatScript.is_enabled():
		var hint := _quiet_label("F1 Claude")
		hint.tooltip_text = "F1: talk to Claude (dev builds only)"
		hint.mouse_filter = Control.MOUSE_FILTER_PASS
		corner.add_child(hint)

	_sound = Button.new()
	_sound.name = "Sound"
	_sound.text = "Sound"
	_sound.tooltip_text = "Music and sound volume"
	_sound.custom_minimum_size = Vector2(88, 44)
	_sound.add_theme_font_override("font", UiKit.medium_font())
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
	# Over the raised card.
	_music.z_index = UiKit.POPUP_Z
	_pin(_music, Vector2(1, 1), Vector2(-16, -56))

	var main := _hand.main_button()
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
	label.add_theme_font_override("font", UiKit.text_font())
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	label.add_theme_color_override("font_shadow_color", Color(0.05, 0.02, 0.1, 0.35))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_constant_override("shadow_outline_size", 6)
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
