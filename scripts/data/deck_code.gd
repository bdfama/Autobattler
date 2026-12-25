class_name DeckCode
extends RefCounted
## A deck as one line of text to share. The same deck always gives the same code, and a code stays
## good when cards are added to the game: every card is 22 bits of the hash of its id, plus its copies.
## The class's own cards are not in it, every deck of that class has them.
##
## Bytes: version, class hash, 3 per different card, check byte; written as url-safe base64.

const PREFIX := "WISP-"
const VERSION := 1
const CARD_BYTES := 3
const MAX_COPIES := 4


static func encode(deck: Array[CardData], player_class: PlayerClassData) -> String:
	var counts := {}
	for card in deck:
		if not player_class.own_cards.has(card):
			counts[card] = counts.get(card, 0) + 1
	var parts: Array[int] = []
	for card: CardData in counts:
		parts.append(card_hash(card.id) * MAX_COPIES + mini(counts[card], MAX_COPIES) - 1)
	parts.sort()
	var bytes := PackedByteArray([VERSION, class_hash(player_class.id)])
	for part in parts:
		bytes.append_array([part >> 16, (part >> 8) & 0xff, part & 0xff])
	bytes.append(_check(bytes))
	return PREFIX + Marshalls.raw_to_base64(bytes).replace("+", "-").replace("/", "_").trim_suffix("=").trim_suffix("=")


## Reads the first code in `text`, which may hold more (the lines of share_text()).
## {"player_class", "deck", "unknown", "extra"}, `unknown` = card copies this version of the game doesn't
## have, `extra` = copies left out because a deck can't hold that many (also heroes and items over the class's limits); empty when there is no good code in it.
static func decode(text: String, library: ContentLibrary, renamed: Dictionary = {}) -> Dictionary:
	var pattern := RegEx.create_from_string(PREFIX + "([A-Za-z0-9_-]+)")
	var found := pattern.search(text)
	if found == null:
		return {}
	var body := found.get_string(1).replace("-", "+").replace("_", "/")
	if body.length() % 4 == 1:
		return {}
	var bytes := Marshalls.base64_to_raw(body + "=".repeat((4 - body.length() % 4) % 4))
	if bytes.size() < 3 or bytes[0] != VERSION or (bytes.size() - 3) % CARD_BYTES != 0 \
			or bytes[-1] != _check(bytes.slice(0, -1)):
		return {}
	var player_class: PlayerClassData = null
	for other: PlayerClassData in library.classes.values():
		if class_hash(other.id) == bytes[1]:
			player_class = other
	if player_class == null:
		return {}
	var by_hash := {}
	for old: String in renamed:
		by_hash[card_hash(StringName(old))] = library.cards.get(StringName(renamed[old]))
	for card: CardData in library.cards.values():
		by_hash[card_hash(card.id)] = card
	var deck: Array[CardData] = player_class.own_cards.duplicate()
	var unknown := 0
	var extra := 0
	for i in range(2, bytes.size() - 1, CARD_BYTES):
		var part := (bytes[i] << 16) | (bytes[i + 1] << 8) | bytes[i + 2]
		var card: CardData = by_hash.get(part / MAX_COPIES)
		for copy in part % MAX_COPIES + 1:
			if card == null:
				unknown += 1
			elif deck.count(card) >= library.max_copies(card, player_class) \
					or ContentLibrary.over_limit(deck, card, player_class):
				extra += 1
			else:
				deck.append(card)
	return {"player_class": player_class, "deck": deck, "unknown": unknown, "extra": extra}


## What goes on the clipboard: a list to read, with the code as its last line.
static func share_text(deck: Array[CardData], player_class: PlayerClassData) -> String:
	var lines: PackedStringArray = ["### WispHalo %s deck" % player_class.display_name]
	var seen := {}
	for card in deck:
		if not seen.has(card) and not player_class.own_cards.has(card):
			seen[card] = true
			lines.append("# %dx %s" % [deck.count(card), card.display_name])
	lines.append("# Copy this text and press \"Paste code\" in the game.")
	lines.append(encode(deck, player_class))
	return "\n".join(lines)


static func card_hash(id: StringName) -> int:
	var hash := String(id).md5_buffer()
	return ((hash[0] << 16) | (hash[1] << 8) | hash[2]) >> 2


static func class_hash(id: StringName) -> int:
	return String(id).md5_buffer()[0]


## Catches a code that was copied half or typed wrong.
static func _check(bytes: PackedByteArray) -> int:
	var sum := 7
	for byte in bytes:
		sum = (sum * 31 + byte) & 0xff
	return sum
