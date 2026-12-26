extends Control
## "Build deck" in the main menu: the deck editor with a tab per Player. Nothing counts before
## "Save deck".

var editor: DeckEditorView
var player_class: PlayerClassData:
	get:
		return editor.player_class
var deck: Array[CardData]:
	get:
		return editor.deck


func _ready() -> void:
	var first: PlayerClassData = CardDB.get_class_data(StringName(SaveManager.last_class))
	PlayerClassData.viewed = first
	editor = DeckEditorView.new().setup(first, SaveManager.get_deck(first), true)
	add_child(editor)
	var back := UiKit.button("Back", _back, 0)
	back.name = "Leave" # "Back" is the picture behind a portrait.
	editor.add_action(back)
	var save := UiKit.primary_button("Save deck", _save, 0)
	save.name = "Save"
	editor.add_action(save, true)
	editor.class_chosen.connect(_switch_class)
	editor.other_class_pasted.connect(func(made: Dictionary) -> void:
		_switch_class(made["player_class"])
		editor.load_deck(made["deck"], made["notice"]))


func _switch_class(other: PlayerClassData) -> void:
	SaveManager.set_last_class(other)
	PlayerClassData.viewed = other
	editor.set_class(other, SaveManager.get_deck(other))


## Leaving keeps the last saved deck, so ask first when there are changes to lose.
func _back() -> void:
	if _has_changes():
		_confirm_leave()
	else:
		EventBus.go_to("main_menu")


func _has_changes() -> bool:
	var ids := func(cards: Array[CardData]) -> Array:
		var out := cards.map(func(c: CardData) -> String: return String(c.id))
		out.sort()
		return out
	return ids.call(deck) != ids.call(SaveManager.get_deck(player_class))


func _confirm_leave() -> void:
	var overlay := ColorRect.new()
	overlay.name = "LeaveDialog"
	overlay.color = Color(0, 0, 0, 0.8)
	overlay.size = Vector2(1280, 720)
	overlay.z_index = 20
	add_child(overlay)
	var column := UiKit.centered_column(overlay)
	var error := CardDB.library.validate_deck(deck, player_class)
	column.add_child(UiKit.title("Deck not saved"))
	var reason := error if error != "" else "Your changes are not saved yet."
	for text: String in [reason, "Leaving keeps your last saved deck."]:
		var label := UiKit.label(text, 18, UiKit.INK)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
	if error == "":
		column.add_child(UiKit.primary_button("Save and leave", _save, 320))
	column.add_child(UiKit.button("Keep editing", overlay.queue_free, 320))
	column.add_child(UiKit.button("Leave without saving", func() -> void: EventBus.go_to("main_menu"), 320))


func _save() -> void:
	SaveManager.set_deck(player_class, deck)
	EventBus.go_to("main_menu")
