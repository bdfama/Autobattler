class_name Retrain
extends RefCounted
## Shop service, once per shop for rules.retrain_price: a SKILL or PASSIVE of a hero is swapped for
## 1 of 3 others of the same kind from its pool. CARDs stay. `run` is RunState (flag `retrained`).

const CHOICES := 3


## The heroes with something to swap.
static func heroes(run: Node) -> Array[CardInstance]:
	var list: Array[CardInstance] = []
	list.assign(run.heroes().filter(func(c: CardInstance) -> bool:
		return swappable(c).any(func(p: PerkData) -> bool: return not _others(c, p, _library(run)).is_empty())))
	return list


static func swappable(hero: CardInstance) -> Array[PerkData]:
	var list: Array[PerkData] = []
	if hero.uses_kit():
		list.assign(hero.perks.filter(func(p: PerkData) -> bool: return p.passive or p.skill != &""))
	return list


## Why the service can't be used now, "" if it can.
static func refusal(run: Node) -> String:
	if run.retrained:
		return "Already used in this shop."
	if heroes(run).is_empty():
		return "Nothing to retrain."
	return "" if run.gold >= run.rules.retrain_price else "Not enough gold."


## The same three every time it is asked in this shop, so backing out never rerolls them.
static func options(run: Node, hero: CardInstance, old: PerkData) -> Array[PerkData]:
	var list: Array[PerkData] = []
	if not swappable(hero).has(old):
		return list
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("retrain:%d:%d:%d:%d:%s" % [run.seed_value, run.act, run.floor_number(), hero.uid, old.id])
	var from := _others(hero, old, _library(run))
	while list.size() < CHOICES and not from.is_empty():
		list.append(from.pop_at(dice.randi_range(0, from.size() - 1)))
	return list


## Pays and swaps. Returns the text for the UI, "" if refused.
static func take(run: Node, hero: CardInstance, old: PerkData, new: PerkData) -> String:
	if refusal(run) != "" or not heroes(run).has(hero) or not options(run, hero, old).has(new):
		return ""
	hero.perks[hero.perks.find(old)] = new
	LevelChoice.refresh(hero, _library(run), run.pending_level_ups, run.rng)
	run.retrained = true
	run.spend_gold(run.rules.retrain_price) # Emits `changed`.
	return "%s swapped %s for %s." % [hero.data.display_name, old.display_name, new.display_name]


static func _others(hero: CardInstance, old: PerkData, library: ContentLibrary) -> Array:
	return LevelChoice.pool(hero, library).filter(func(p: PerkData) -> bool: return (p.skill == &"") == (old.skill == &""))


static func _library(run: Node) -> ContentLibrary:
	return run.get_node("/root/CardDB").library
