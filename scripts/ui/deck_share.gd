class_name DeckShare
extends RefCounted
## Copying and pasting deck codes (DeckCode) and searching cards, for every screen with a deck.

const NO_CODE := "There is no deck code on your clipboard. Copy one first."


static func copy(deck: Array[CardData], player_class: PlayerClassData) -> String:
	DisplayServer.clipboard_set(DeckCode.share_text(deck, player_class))
	return "Deck code copied. Paste it anywhere to share it."


## Reads a code. {"player_class", "deck" (only cards you may use), "notice", "ok"}; without a good code
## only "notice" and "ok" = false.
static func read(text: String) -> Dictionary:
	var made := DeckCode.decode(text, CardDB.library, SaveManager.REPLACED_CARDS)
	if made.is_empty():
		return {"ok": false, "notice": NO_CODE if not text.contains(DeckCode.PREFIX) else "This deck code is damaged. Copy the whole code."}
	var player_class: PlayerClassData = made["player_class"]
	var deck: Array[CardData] = []
	var locked: PackedStringArray = []
	var gone: int = made["unknown"]
	for card: CardData in made["deck"]:
		if card.shelved or not card.fits_class(player_class.id):
			gone += 1
		elif player_class.own_cards.has(card) or SaveManager.can_use_in_deck(card, player_class):
			deck.append(card)
		elif not locked.has(card.display_name):
			locked.append(card.display_name)
	var notes: PackedStringArray = ["%s deck pasted." % player_class.display_name]
	if not locked.is_empty():
		notes.append("Still locked: %s." % ", ".join(locked))
	if gone > 0:
		notes.append("%d card%s not in this version." % [gone, " is" if gone == 1 else "s are"])
	var extra: int = made.get("extra", 0)
	if extra > 0:
		notes.append("%d extra %s left out: at most 1 of the same Legendary and %d of any other card." % [extra,
				"copy" if extra == 1 else "copies", CardDB.rules.max_spell_copies])
	return {"ok": true, "player_class": player_class, "deck": deck, "notice": " ".join(notes),
		"complete": locked.is_empty() and gone == 0 and extra == 0}


## A search field; `on_change` gets the text while you type.
static func search_field(text: String, width: int, on_change: Callable) -> LineEdit:
	TealTheme.install()
	var field := LineEdit.new()
	field.name = "Search"
	field.text = text
	field.placeholder_text = "Search cards"
	field.tooltip_text = "Name, effect, element or type. For example: fire burn"
	field.clear_button_enabled = true
	field.max_length = 40
	field.custom_minimum_size = Vector2(width, 40)
	field.text_changed.connect(on_change)
	return field


## Every word of `query` is somewhere in the card's name, text, element or type.
static func matches(card: CardData, query: String, level: int = 1) -> bool:
	var words := query.to_lower().split(" ", false)
	if words.is_empty():
		return true
	var parts: PackedStringArray = [card.display_name, CardData.element_name(card.element), CardData.kind_name(card.kind)]
	if card.has_combo_type():
		parts.append((CardData.ComboType.keys()[card.combo_type] as String))
	if card.unit != null:
		parts.append("totem" if card.is_totem() else (UnitData.HeroType.keys()[card.unit.hero_type] as String))
		if card.unit.hero_class != null:
			parts.append(card.unit.hero_class.resource_path.get_file().get_basename())
	parts.append(card.build_description(level))
	var plain := RegEx.create_from_string("\\[[^\\]]*\\]").sub("\n".join(parts), "", true).to_lower()
	for word in words:
		if not plain.contains(word):
			return false
	return true
