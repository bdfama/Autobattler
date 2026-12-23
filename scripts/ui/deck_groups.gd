class_name DeckGroups
extends RefCounted
## The three parts of a deck (combat cards, skills, heroes), counted apart, and the class's own
## cards that every deck has. Shared by the Player setup and the deck builder.

enum Group { CARDS, SKILLS, HEROES }

const NAMES: Array[String] = ["Cards", "Skills", "Heroes"]
const OWN_NOTE := "Always in your deck"


static func group_of(card: CardData) -> Group:
	if card.kind == CardData.Kind.HERO:
		return Group.HEROES
	return Group.SKILLS if card.is_gear() else Group.CARDS


static func size_of(player_class: PlayerClassData, group: Group) -> int:
	return [player_class.deck_cards, player_class.deck_skills, player_class.deck_heroes][group]


static func count(deck: Array[CardData], group: Group) -> int:
	return deck.filter(func(c: CardData) -> bool: return group_of(c) == group).size()


## "Cards 20/20"
static func text(deck: Array[CardData], player_class: PlayerClassData, group: Group) -> String:
	return "%s %d/%d" % [NAMES[group], count(deck, group), size_of(player_class, group)]


static func is_own(player_class: PlayerClassData, card: CardData) -> bool:
	return player_class.own_cards.has(card)


## Copies of this card a deck of the class may hold; own cards are fixed.
static func limit(player_class: PlayerClassData, card: CardData) -> int:
	var own := player_class.own_cards.count(card)
	if own > 0:
		return own
	return CardDB.rules.max_spell_copies if card.is_castable() else 1


## Why one more copy can't be added, "" if it can.
static func refusal(deck: Array[CardData], player_class: PlayerClassData, card: CardData) -> String:
	if deck.count(card) >= limit(player_class, card):
		return "%s: at most %d in a deck." % [card.display_name, limit(player_class, card)]
	var group := group_of(card)
	if count(deck, group) >= size_of(player_class, group):
		return "%s are full. Take one out first." % NAMES[group]
	return ""
