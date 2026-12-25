class_name UnlockRules
extends RefCounted
## The single place that decides which cards are locked before they are earned. The numbers are
## GameRules.start_heroes and GameRules.locked_spell_rarities. Gems, finds and old saves add to
## SaveManager.unlocked_cards on top of this.

## Keys of BattleSim.unlock_facts() that add up over all runs. A card with a goal on one of them
## (data/unlock_goals/<card id>.tres) is a deed card: only that goal opens it, and no pack ever holds it.
const DEED_EVENTS: Array[StringName] = [&"damage", &"taken", &"attacks", &"magic_damage", &"crits", &"healing",
		&"thorns_damage", &"poison_damage", &"burn_damage", &"detonate_kills", &"stopped"]


static func is_deed(card: CardData, goals: Dictionary) -> bool:
	var goal: UnlockGoal = goals.get(card.id)
	return goal != null and DEED_EVENTS.has(goal.event)


## Open for everyone from the start.
static func is_open(card: CardData, rules: GameRules) -> bool:
	if not card.unlocked_by_default:
		return false
	# What can never be found (curses, merged cards, player skills) is never locked, nor are totems.
	if not card.in_reward_pool or card.is_totem():
		return true
	if card.kind == CardData.Kind.HERO:
		return rules.start_heroes.has(card.id)
	return not (card.is_castable() and rules.locked_spell_rarities.has(card.rarity))


## The ids a save from before these locks keeps: open by default then, locked now.
static func lost_by_old_saves(cards: Array, rules: GameRules) -> PackedStringArray:
	var ids := PackedStringArray()
	for card: CardData in cards:
		if card.unlocked_by_default and not is_open(card, rules):
			ids.append(String(card.id))
	return ids
