class_name DeckShelf
extends ColorRect
## Your kept decks of one Player: keep the deck of the screen under a name, load one or throw it
## away. The starter deck is below them, then the ready-made decks that come with the game
## (node "Ready_<i>"; none for some Players). One with locked cards says how many and can't be loaded.

const WIDTH := 600
const NAME_LETTERS := 24
const LIST_HEIGHT := 430.0
const FACE := 52.0

var _player_class: PlayerClassData
var _deck: Array[CardData] = []
## Gets the cards and a line of text.
var _on_load: Callable
var _name: LineEdit
var _list: VBoxContainer
var _note: Label


static func open(parent: Control, player_class: PlayerClassData, deck: Array[CardData], on_load: Callable) -> DeckShelf:
	var shelf := DeckShelf.new()
	shelf._player_class = player_class
	shelf._deck = deck
	shelf._on_load = on_load
	parent.add_child(shelf)
	return shelf


func _ready() -> void:
	TealTheme.install()
	name = "DeckShelf"
	color = Color(0, 0, 0, 0.8)
	z_index = 20
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.big_panel_style())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = WIDTH
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	column.add_child(UiKit.title("My %s decks" % _player_class.display_name))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	_name = LineEdit.new()
	_name.name = "DeckName"
	_name.placeholder_text = "Name for the deck you have now"
	_name.max_length = NAME_LETTERS
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.text_submitted.connect(func(_text: String) -> void: _keep())
	row.add_child(_name)
	var keep := UiKit.primary_button("Save this deck", _keep, 190)
	keep.name = "Keep"
	row.add_child(keep)
	_note = UiKit.label("", 15, UiKit.GOLD)
	_note.name = "Note"
	column.add_child(_note)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(WIDTH, LIST_HEIGHT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.name = "Decks"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)
	var close := UiKit.button("Close", queue_free, 200)
	close.name = "Close"
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(close)
	_fill()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


## Q, E and Enter are for the screen behind it.
func _unhandled_key_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


func _fill() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	for entry: Dictionary in SaveManager.decks_of(_player_class):
		_list.add_child(_row(entry["name"], SaveManager.kept_deck(_player_class, entry["name"]), true))
	_list.add_child(_row("Starter deck", SaveManager.starting_deck(_player_class), false))
	var ready_made: Array = SaveManager.ready_decks(_player_class)
	if ready_made.is_empty():
		return
	var head := UiKit.heading("Ready-made", 20)
	head.name = "ReadyHead"
	_list.add_child(head)
	for i in ready_made.size():
		_list.add_child(_ready_row(i, ready_made[i]["name"], ready_made[i]["text"]))


## A deck that comes with the game: its hero, name and one line, and "Load".
func _ready_row(index: int, deck_name: String, text: String) -> Control:
	var cards := SaveManager.ready_deck(_player_class, deck_name)
	var row := HBoxContainer.new()
	row.name = "Ready_%d" % index
	row.add_theme_constant_override("separation", 10)
	var face := Control.new()
	face.name = "Face"
	face.custom_minimum_size = Vector2(FACE, FACE)
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(face)
	for card in cards:
		if ContentLibrary.is_hero(card):
			var origin := RunState.offered_origin(card)
			var picture: Control = PortraitView.create(card.unit, Vector2(FACE, FACE), origin)
			if picture == null:
				picture = PieceIcon.make_picture(card, int(FACE))
			picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
			face.add_child(picture)
			face.tooltip_text = card.display_name
			break
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(words)
	var title := UiKit.heading(deck_name, 18, UiKit.INK)
	title.name = "Name"
	words.add_child(title)
	var locked := SaveManager.locked_cards_in(cards, _player_class)
	var line := UiKit.label(text, 15, UiKit.MUTED)
	if not locked.is_empty():
		line.text = "%d locked %s" % [locked.size(), "card" if locked.size() == 1 else "cards"]
		line.add_theme_color_override("font_color", UiKit.WORSE)
		line.mouse_filter = Control.MOUSE_FILTER_STOP
		line.tooltip_text = "Locked: %s" % ", ".join(locked.map(func(c: CardData) -> String: return c.display_name))
	line.name = "Text"
	line.clip_text = true
	words.add_child(line)
	var use := UiKit.button("Load", func() -> void:
		_on_load.call(cards, "Loaded %s." % deck_name)
		queue_free(), 100)
	use.name = "Load"
	use.disabled = not locked.is_empty()
	use.tooltip_text = "Unlock its cards first" if use.disabled else ""
	use.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(use)
	return row


func _row(deck_name: String, cards: Array[CardData], own: bool) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var words := UiKit.label(deck_name, 18, UiKit.INK)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.clip_text = true
	row.add_child(words)
	var full := CardDB.library.validate_deck(cards, _player_class) == ""
	var counts := UiKit.label("%d/%d" % [cards.size(), _player_class.deck_size()], 16, UiKit.BETTER if full else UiKit.WORSE)
	counts.tooltip_text = "%d heroes, %d skills, %d cards" % [DeckGroups.count(cards, DeckGroups.Group.HEROES),
		DeckGroups.count(cards, DeckGroups.Group.SKILLS), DeckGroups.count(cards, DeckGroups.Group.CARDS)]
	counts.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(counts)
	var use := UiKit.button("Load", func() -> void:
		_on_load.call(cards, "Loaded %s." % deck_name)
		queue_free(), 100)
	use.name = "Load"
	row.add_child(use)
	if own:
		var drop := UiKit.button("Delete", _delete.bind(row, deck_name), 100)
		drop.name = "Delete"
		row.add_child(drop)
	return row


## The first click asks, the second one deletes.
func _delete(row: Control, deck_name: String) -> void:
	var button: Button = row.get_child(-1)
	if button.text == "Delete":
		button.text = "Sure?"
		return
	SaveManager.forget_deck(_player_class, deck_name)
	_note.text = "%s is deleted." % deck_name
	_fill()


func _keep() -> void:
	var deck_name := _name.text.strip_edges()
	if deck_name == "":
		deck_name = _free_name()
	var known := SaveManager.decks_of(_player_class).any(func(d: Dictionary) -> bool: return d["name"] == deck_name)
	SaveManager.keep_deck(_player_class, deck_name, _deck)
	_note.text = "%s is %s." % [deck_name, "replaced" if known else "saved"]
	_name.text = ""
	_fill()


func _free_name() -> String:
	var number := 1
	while SaveManager.decks_of(_player_class).any(func(d: Dictionary) -> bool: return d["name"] == "Deck %d" % number):
		number += 1
	return "Deck %d" % number
