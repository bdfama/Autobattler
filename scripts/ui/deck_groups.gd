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


## "Heroes 4": how many of a kind is up to the player. A class with a hero or item limit shows
## "Hero 1/1" or "Item 1/1".
static func text(deck: Array[CardData], group: Group, player_class: PlayerClassData = null) -> String:
	if group == Group.HEROES and player_class != null and player_class.hero_limit > 0:
		return "%s %d/%d" % ["Hero" if player_class.hero_limit == 1 else NAMES[group],
				ContentLibrary.hero_count(deck), player_class.hero_limit]
	if group == Group.SKILLS and player_class != null and player_class.item_limit > 0:
		return "%s %d/%d" % ["Item" if player_class.item_limit == 1 else "Items",
				ContentLibrary.item_count(deck), player_class.item_limit]
	return "%s %d" % [NAMES[group], count(deck, group)]


## Puts one copy in `deck`. With no room for another hero or item, the new one takes the place of
## the one there.
static func add(deck: Array[CardData], player_class: PlayerClassData, card: CardData) -> void:
	if ContentLibrary.over_limit(deck, card, player_class):
		for i in range(deck.size() - 1, -1, -1):
			if (ContentLibrary.is_hero(deck[i]) if ContentLibrary.is_hero(card) else deck[i].is_gear()):
				deck.remove_at(i)
				break
	deck.append(card)


static func is_own(player_class: PlayerClassData, card: CardData) -> bool:
	return player_class.own_cards.has(card)


## Copies of this card a deck of the class may hold (ContentLibrary.max_copies).
static func limit(player_class: PlayerClassData, card: CardData) -> int:
	return CardDB.library.max_copies(card, player_class)


## Why one more copy can't be added, "" if it can.
static func refusal(deck: Array[CardData], player_class: PlayerClassData, card: CardData) -> String:
	if deck.count(card) >= limit(player_class, card):
		return CardDB.library.copy_refusal(card, player_class)
	if ContentLibrary.over_hero_limit(deck, card, player_class):
		return "" # It swaps the hero.
	if ContentLibrary.over_item_limit(deck, card, player_class):
		return "" # It swaps the item.
	if deck.size() >= player_class.deck_size():
		return "Your deck is full (%d cards). Take one out first." % player_class.deck_size()
	return ""
