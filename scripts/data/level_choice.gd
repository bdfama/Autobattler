class_name LevelChoice
extends RefCounted
## What a hero with its own CARDs picks from at a level. Levels 1 and 2: 2 PASSIVEs, 1 SKILL of its class
## and the CARD of that level. Level 3: only its ULTIMATE (which comes with the level itself).
## A merged hero gets a random PASSIVE by itself, then picks 1 of 3: the CARD of either half or a SKILL.
## A new hero that is bought or found, level 1 too, has its choices made at random (arrive).
## `library` is CardDB.library (this script runs without autoloads).
## An entry of RunState.pending_level_ups: {"card", "level", "options": Array[PerkData]}, level 3 also "ultimate",
## a merged hero also "passive": the PerkData it got and, below level 3, "merged".

const PASSIVES := 2
const SIZE := 4
const MERGED_SIZE := 3


## The pending level-up of `hero` for the level it has now; {} without anything to show.
static func entry(hero: CardInstance, library: ContentLibrary, rng: RandomNumberGenerator) -> Dictionary:
	var made := {"card": hero, "level": hero.level}
	if hero.part != null:
		var passives: Array = pool(hero, library).filter(func(p: PerkData) -> bool: return p.skill == &"")
		if not passives.is_empty():
			made["passive"] = passives[rng.randi_range(0, passives.size() - 1)]
			hero.perks.append(made["passive"])
	if hero.level >= HeroMoveData.LEVELS:
		made["ultimate"] = true
		made["options"] = _cards(hero, library, HeroMoveData.Slot.ULTIMATE).slice(0, 1)
	elif hero.part != null:
		made["merged"] = true
		made["options"] = merged_options(hero, library, hero.level, rng)
	else:
		made["options"] = options(hero, library, hero.level, rng)
	return {} if made["options"].is_empty() else made


## Adds the level-up of `hero` to `pending`.
static func queue(hero: CardInstance, library: ContentLibrary, pending: Array[Dictionary], rng: RandomNumberGenerator) -> void:
	var made := entry(hero, library, rng)
	if made.has("passive"):
		refresh(hero, library, pending, rng) # Earlier choices no longer offer it.
	if not made.is_empty():
		pending.append(made)


## A new hero that joins at `level`: no menu, the game picks for every level from `from` on.
static func arrive(hero: CardInstance, level: int, library: ContentLibrary, pending: Array[Dictionary], rng: RandomNumberGenerator, from := 1) -> void:
	for i in range(pending.size() - 1, -1, -1):
		if pending[i]["card"] == hero:
			pending.remove_at(i)
	hero.level = level
	hero.part_level = level
	for step in range(from, mini(level, HeroMoveData.LEVELS - 1) + 1):
		var offered := options(hero, library, step, rng)
		if not offered.is_empty():
			hero.perks.append(offered[rng.randi_range(0, offered.size() - 1)])


## The CARDs of this level of both halves, filled up with SKILLs. `keep`: earlier options that stay.
static func merged_options(hero: CardInstance, library: ContentLibrary, level: int, rng: RandomNumberGenerator, keep: Array[PerkData] = []) -> Array[PerkData]:
	var list: Array[PerkData] = []
	list.assign(keep)
	list.append_array(_cards(hero, library, level).filter(func(p: PerkData) -> bool: return not hero.perks.has(p) and not list.has(p)))
	_draw(list, pool(hero, library).filter(func(p: PerkData) -> bool: return p.skill != &"" and not list.has(p)), MERGED_SIZE, rng)
	return list


## PASSIVEs first, then the SKILL, then the CARD. `keep`: earlier options that stay.
static func options(hero: CardInstance, library: ContentLibrary, level: int, rng: RandomNumberGenerator, keep: Array[PerkData] = []) -> Array[PerkData]:
	var passives: Array[PerkData] = []
	var skills: Array[PerkData] = []
	var cards: Array[PerkData] = []
	for perk in keep:
		(cards if perk.card != &"" else skills if perk.skill != &"" else passives).append(perk)
	var free := pool(hero, library).filter(func(p: PerkData) -> bool: return not keep.has(p))
	var free_passives := free.filter(func(p: PerkData) -> bool: return p.skill == &"")
	var free_skills := free.filter(func(p: PerkData) -> bool: return p.skill != &"")
	_draw(passives, free_passives, PASSIVES, rng)
	_draw(skills, free_skills, 1, rng)
	if cards.is_empty():
		# A merged hero is offered the CARD of one of its halves.
		_draw(cards, _cards(hero, library, level).filter(func(p: PerkData) -> bool: return not hero.perks.has(p)), 1, rng)
	# A short pool or no CARD left: filled up with what there is.
	var size := passives.size() + skills.size() + cards.size()
	for more: Array in [free_passives, free_skills]:
		var list := passives if more == free_passives else skills
		var before := list.size()
		_draw(list, more, before + SIZE - size, rng)
		size += list.size() - before
	return passives + skills + cards


## The SKILLs of its classes and the PASSIVEs of its classes and elements that it does not have yet.
static func pool(hero: CardInstance, library: ContentLibrary) -> Array[PerkData]:
	var units: Array[UnitData] = [hero.data.unit]
	if hero.part != null and hero.part.unit != null:
		units.append(hero.part.unit)
	var list: Array[PerkData] = []
	var all: Array = library.perks.values().filter(func(p: PerkData) -> bool: return p.passive or p.skill != &"")
	all.sort_custom(func(a: PerkData, b: PerkData) -> bool: return String(a.id) < String(b.id)) # The same rolls after a load.
	for perk: PerkData in all:
		var move := perk.move_of()
		var fits := units.any(func(u: UnitData) -> bool:
			return move.unit_class == u.unit_class if move != null \
					else perk.pool_classes.has(u.unit_class) or perk.pool_element == u.element)
		if fits and not hero.perks.has(perk):
			list.append(perk)
	return list


## The waiting choices of a hero get something else for what it has by now.
static func refresh(hero: CardInstance, library: ContentLibrary, pending: Array[Dictionary], rng: RandomNumberGenerator) -> void:
	for waiting in pending:
		if waiting["card"] == hero and waiting.has("level") and not waiting.has("ultimate"):
			var still: Array[PerkData] = []
			still.assign(waiting["options"].filter(func(p: PerkData) -> bool: return not hero.perks.has(p)))
			waiting["options"] = merged_options(hero, library, waiting["level"], rng, still) if waiting.has("merged") \
					else options(hero, library, waiting["level"], rng, still)


## Old saves: heroes already owned keep the CARDs their level gave them.
static func grant_old_cards(heroes: Array, library: ContentLibrary) -> void:
	for hero: CardInstance in heroes:
		if not hero.uses_kit():
			continue
		for level in range(1, mini(hero.level, HeroMoveData.LEVELS - 1) + 1):
			for perk in _cards(hero, library, level):
				if not hero.perks.has(perk):
					hero.perks.append(perk)


## The CARD (or ULTIMATE) choices of this slot, one per half of the hero.
static func _cards(hero: CardInstance, library: ContentLibrary, slot: int) -> Array[PerkData]:
	var list: Array[PerkData] = []
	for data: CardData in [hero.data, hero.part]:
		if data == null or data.unit == null:
			continue
		for move in HeroMoveData.cards_of(data.unit, HeroMoveData.LEVELS):
			if move.slot == slot:
				list.append(library.perks[StringName("card_%s" % move.id)])
	return list


static func _draw(into: Array[PerkData], from: Array, count: int, rng: RandomNumberGenerator) -> void:
	while into.size() < count and not from.is_empty():
		into.append(from.pop_at(rng.randi_range(0, from.size() - 1)))
