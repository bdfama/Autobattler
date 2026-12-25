class_name DeckGroups
extends RefCounted
## The three parts of a deck (combat cards, skills, heroes; the mix is free) and the class's own
## cards that every deck has. Shared by the Player setup and the deck builder.

enum Group { CARDS, SKILLS, HEROES }

const NAMES: Array[String] = ["Cards", "Skills", "Heroes"]
const OWN_NOTE := "Always in your deck"


static func group_of(card: CardData) -> Group:
	if card.kind == CardData.Kind.HERO:
		return Group.HEROES
	return Group.SKILLS if card.is_gear() else Group.CARDS


static func count(deck: Array[CardData], group: Group) -> int:
	return deck.filter(func(c: CardData) -> bool: return group_of(c) == group).size()


## "Heroes 4": how many of a kind is up to the player.
static func text(deck: Array[CardData], group: Group) -> String:
	return "%s %d" % [NAMES[group], count(deck, group)]


static func is_own(player_class: PlayerClassData, card: CardData) -> bool:
	return player_class.own_cards.has(card)


## Copies of this card a deck of the class may hold (ContentLibrary.max_copies).
static func limit(player_class: PlayerClassData, card: CardData) -> int:
	return CardDB.library.max_copies(card, player_class)


## Why one more copy can't be added, "" if it can.
static func refusal(deck: Array[CardData], player_class: PlayerClassData, card: CardData) -> String:
	if deck.count(card) >= limit(player_class, card):
		return CardDB.library.copy_refusal(card, player_class)
	if deck.size() >= player_class.deck_size():
		return "Your deck is full (%d cards). Take one out first." % player_class.deck_size()
	return ""
