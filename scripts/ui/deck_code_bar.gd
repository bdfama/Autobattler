class_name DeckCodeBar
extends HBoxContainer
## One bar for the code of a deck: it shows the code as soon as the deck is full, and a code pasted
## into it is read at once.

signal copied(notice: String)
signal pasted(text: String)

const BUTTON := 72
## A change of this many letters at once was pasted, not typed.
const PASTED_LETTERS := 10

var field: LineEdit
var _code: String = ""
var _before: String = ""


func setup(deck: Array[CardData], player_class: PlayerClassData, width: int) -> DeckCodeBar:
	TealTheme.install()
	name = "DeckCode"
	add_theme_constant_override("separation", 6)
	if CardDB.library.validate_deck(deck, player_class) == "":
		_code = DeckCode.encode(deck, player_class)
	_before = _code
	field = LineEdit.new()
	field.name = "Code"
	field.text = _code
	field.placeholder_text = "Paste a deck code"
	field.tooltip_text = "The code of this deck. Paste another code here to get that deck." if _code != "" \
		else "Paste a code here to get that deck. Your own code shows once the deck has %d cards (now %d)." % [player_class.deck_size(), deck.size()]
	field.select_all_on_focus = true
	field.custom_minimum_size = Vector2(width - 2 * (BUTTON + 6), 40)
	field.text_changed.connect(_on_text)
	field.text_submitted.connect(func(text: String) -> void: pasted.emit(text))
	add_child(field)
	var copy := UiKit.button("Copy", func() -> void: copied.emit(DeckShare.copy(deck, player_class)), BUTTON)
	copy.name = "CopyCode"
	copy.disabled = _code == ""
	copy.tooltip_text = "Copies the code of this deck, to share it."
	var paste := UiKit.button("Paste", func() -> void: pasted.emit(DisplayServer.clipboard_get()), BUTTON)
	paste.name = "PasteCode"
	paste.tooltip_text = "Builds the deck of the code you copied."
	for b: Button in [copy, paste]:
		b.custom_minimum_size = Vector2(BUTTON, 40)
		b.focus_mode = Control.FOCUS_NONE
		add_child(b)
	return self


func _on_text(text: String) -> void:
	var at_once := absi(text.length() - _before.length()) >= PASTED_LETTERS or text.length() == _before.length()
	_before = text
	if text == _code or not text.contains(DeckCode.PREFIX):
		return
	if at_once or not DeckCode.decode(text, CardDB.library, SaveManager.REPLACED_CARDS).is_empty():
		pasted.emit.call_deferred(text) # The screen builds a new bar.
