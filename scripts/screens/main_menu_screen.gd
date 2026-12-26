extends Control
## Main menu: a hand of cards (MenuHand) held in front of our own floating islands
## (MenuScene), under a watercolor sky (MenuWash) that takes the mood of the selected card.
## "Settings" (node "Sound") sits quietly in the bottom right corner. In the first game "New game"
## starts the tutorial.

const BOSS_DIR := "res://art/units/%s"
const CARD_ART := "res://art/menu/card_%s.png"
const REPLAY_TEXT := "Play tutorial"
const CONFIRM_TEXT := "Replaces your run. Sure?"

var _wash := MenuWash.new()
var _scene := MenuScene.new()
var _hand := MenuHand.new()
var _sound: Button
var _music: MusicControl
var _replay: Button
## Resuming failed: the saved run is not offered again.
var _broken_save: bool = false


func _ready() -> void:
	TealTheme.install()
	_wash.name = "Wash"
	add_child(_wash)
	_scene.name = "Scene"
	_scene.set_player(_last_player())
	_show_boss()
	add_child(_scene)
	_hand.name = "Hand"
	_hand.selection_changed.connect(_on_selection)
	add_child(_hand)
	_build_menu()
	_build_sound()


## The final boss of the saved or next run (`SaveManager.menu_boss`), else the Void Lich.
func _show_boss() -> void:
	if SaveManager.has_method(&"menu_boss"):
		var boss: UnitData = SaveManager.call(&"menu_boss")
		var dir := BOSS_DIR % boss.id if boss != null else ""
		if boss != null and ResourceLoader.exists(dir.path_join("south-west.png")):
			_scene.set_boss(dir, 2, UiKit.ELEMENT_COLORS[boss.element])
			return
	_scene.set_boss(BOSS_DIR % "void_lich", 4, UiKit.ELEMENT_COLORS[CardData.Element.DARK])


## The class of the last run, else the first one.
func _last_player() -> PlayerClassData:
	var classes := CardDB.all_classes()
	for player_class: PlayerClassData in classes:
		if String(player_class.id) == SaveManager.last_played:
			return player_class
	return classes[0]


## With a saved run "Continue" comes first and is selected, else "New game".
func _build_menu() -> void:
	var saved := _has_saved_run()
	var new_game := _item("NewGame", "New game", "new", CardData.Element.FIRE, "class_select")
	new_game["action"] = _on_new_game
	var items: Array[Dictionary] = [
		new_game,
		_item("Adventure", "Adventure", "continue", CardData.Element.LIGHT, "adventure"),
		_item("BuildDeck", "Build deck", "deck", CardData.Element.WATER, "deck_builder"),
		_item("Unlocks", "Unlock cards", "unlock", CardData.Element.EARTH, "unlocks"),
		_item("Leaderboard", "Leaderboard", "board", CardData.Element.DARK, "leaderboard"),
		{"name": "Quit", "text": "Quit", "art": load(CARD_ART % "quit"), "mood": CardData.Element.NEUTRAL,
			"action": func() -> void: get_tree().quit()},
	]
	if saved:
		new_game["tip"] = "Replaces your saved run"
		var info := RunSave.summary()
		items.push_front({"name": "Continue", "text": "Continue", "art": load(CARD_ART % "continue"),
			"mood": CardData.Element.LIGHT, "action": _on_continue,
			"tip": "%s · %s · fight %d" % [info.get("class_name", ""), info.get("place", ""), int(info.get("floor", 1))]})
	_hand.set_items(items)
	_wash.set_mood(_hand.selected_button().mood, not is_node_ready())


func _item(node_name: String, text: String, art: String, mood: CardData.Element, screen: String) -> Dictionary:
	return {"name": node_name, "text": text, "art": load(CARD_ART % art), "mood": mood,
		"action": func() -> void: EventBus.go_to(screen)}


func _on_selection(card_name: StringName, mood: CardData.Element) -> void:
	_wash.set_mood(mood)
	_scene.react(card_name)


func _has_saved_run() -> bool:
	return not _broken_save and RunSave.has_run()


func _on_new_game() -> void:
	if SaveManager.is_first_game() and not _has_saved_run():
		TutorialGuide.begin()
	else:
		EventBus.go_to("class_select")


## With a saved run the first press only asks.
func _on_replay() -> void:
	if _has_saved_run() and _replay.text != CONFIRM_TEXT:
		_replay.text = CONFIRM_TEXT
	else:
		TutorialGuide.begin()


## Closing the panel forgets the question; the keys reach "Play tutorial" only while it is open.
func _on_panel_shown() -> void:
	var up: Control = _replay if _music.visible else _hand.main_button()
	_sound.focus_neighbor_top = _sound.get_path_to(up)
	if _music.visible:
		return
	_replay.text = REPLAY_TEXT
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and _music.is_ancestor_of(focused):
		_sound.grab_focus()


func _on_continue() -> void:
	var screen := RunSave.resume()
	if screen != "":
		EventBus.go_to(screen)
		return
	_broken_save = true
	_build_menu()


## "Settings" with its panel, bottom right: the volumes, the tutorial and the achievements.
func _build_sound() -> void:
	_sound = Button.new()
	_sound.name = "Sound"
	_sound.text = "Settings"
	_sound.tooltip_text = "Sound and tutorial"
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
	_replay = UiKit.button(REPLAY_TEXT, _on_replay)
	_replay.name = "PlayTutorial"
	_music.add_row(_replay)
	_music.add_row(AchievementList.new())

	var main := _hand.main_button()
	_sound.focus_neighbor_left = _sound.get_path_to(main)
	_sound.focus_neighbor_top = _sound.get_path_to(main)
	_replay.focus_neighbor_bottom = _replay.get_path_to(_sound)
	_music.visibility_changed.connect(_on_panel_shown)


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


## A press beside the open settings panel, or Esc, closes it.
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
