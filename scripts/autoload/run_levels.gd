class_name RunLevels
extends RefCounted
## Hero and spell levels and the level-up perks.
## `run` is always RunState, which forwards its public functions here. No state of its own.


## Spells and player cards that can still level up, one per card.
static func upgradable_spells(run: Node) -> Array[CardInstance]:
	var list: Array[CardInstance] = []
	for card in run.deck:
		if card.data.is_castable() and card.level < run.max_level_of(card.data) and run.find_instance(card.data) == card:
			list.append(card)
	return list


## Levels up every copy of a spell and lets the player pick a perk.
## Copies of a merged spell can differ in level; those at the maximum are left alone.
static func upgrade_spell(run: Node, data: CardData) -> String:
	var copies: Array[CardInstance] = run.copies_of(data).filter(func(c: CardInstance) -> bool: return c.level < run.max_level_of(c.data))
	if copies.is_empty():
		return "%s is already max level." % data.display_name
	for card in copies:
		card.level += 1
	run._queue_level_up(copies[0], copies)
	run.changed.emit()
	return "%s reached level %d%s" % [data.display_name, copies.map(func(c: CardInstance) -> int: return c.level).min(), " (all %d copies)!" % copies.size() if copies.size() > 1 else "!"]


## The highest level of `data`, `owned` being the copy you have (or null): a hero on the board stops at 3
## (HeroMoveData.LEVELS), one that was bought back a level below that; the rest at rules.max_level.
static func max_level(run: Node, data: CardData, owned: CardInstance) -> int:
	if data.fixed_level:
		return 1
	if not run.places_heroes() or data.kind != CardData.Kind.HERO or data.is_totem():
		return run.rules.max_level
	var levels := HeroMoveData.LEVELS - 1 if owned != null and owned.bought_back else HeroMoveData.LEVELS
	return mini(run.rules.max_level, levels)


## max_level() of this very card.
static func card_cap(run: Node, card: CardInstance) -> int:
	return max_level(run, card.data, card)


## One level for an owned hero, with its level-up choices. Returns a short text for the UI.
static func level_hero(run: Node, card: CardInstance) -> String:
	if card.level >= card_cap(run, card):
		return "%s is already max level." % card.data.display_name
	card.level += 1
	if card.uses_kit():
		card.part_level = card.level
	run._queue_level_up(card)
	return "%s reached level %d!" % [card.data.display_name, card.level]


## `copies`: for spells, every card that gets the perk. Totems level without one, and so do the
## spells of a class without PlayerClassData.spell_perks.
static func _queue_level_up(run: Node, card: CardInstance, copies: Array[CardInstance] = []) -> void:
	if card.data.is_totem() or run._levels_without_perk(card):
		return
	if card.uses_kit():
		LevelChoice.queue(card, CardDB.library, run.pending_level_ups, run.rng)
		run.tutorial.fix_level_choice(run, card)
		return
	if card.data.kind == CardData.Kind.HERO and card.has_detonate() and not card.skill_picks.has(CardInstance.DETONATE_KEY) \
			and not run.pending_level_ups.any(func(e: Dictionary) -> bool: return e["card"] == card and e.has("detonates")):
		run.pending_level_ups.append({"card": card, "detonates": HeroSkill.DETONATES.duplicate()})
	var options: Array[PerkData] = run._perk_options(card, run.rng)
	if not options.is_empty():
		var entry := {"card": card, "options": options}
		if not copies.is_empty():
			entry["copies"] = copies
		run.pending_level_ups.append(entry)


static func _levels_without_perk(run: Node, card: CardInstance) -> bool:
	return card.data.is_castable() and run.player_class != null and not run.player_class.spell_perks


## A hero takes a SKILL, PASSIVE or CARD; the ULTIMATE comes with its level. A third SKILL first asks which one it replaces. Its other waiting
## choices get something else for what it has now.
static func _take_kit_perk(run: Node, hero: CardInstance, perk: PerkData) -> void:
	var skills := hero.perks.filter(func(p: PerkData) -> bool: return p.skill != &"")
	if perk.skill != &"" and skills.size() >= HeroMoveData.MAX_SKILLS:
		var current: Array[PerkData] = []
		current.assign(skills)
		run.pending_level_ups.push_front({"card": hero, "options": current, "replace_with": perk})
		return
	var move := perk.move_of()
	if move != null and move.is_ultimate():
		return
	hero.perks.append(perk)
	LevelChoice.refresh(hero, CardDB.library, run.pending_level_ups, run.rng)


## Up to PERK_CHOICES perks this card can still use.
static func _perk_options(run: Node, card: CardInstance, dice: RandomNumberGenerator) -> Array[PerkData]:
	var pool := CardDB.perks_for(card.data.kind).filter(func(p: PerkData) -> bool:
		if p.spell_cost < 0 and card.get_cost() == 0:
			return false
		return p.stackable or not card.perks.has(p))
	var options: Array[PerkData] = []
	while options.size() < run.PERK_CHOICES and not pool.is_empty():
		options.append(pool.pop_at(dice.randi_range(0, pool.size() - 1)))
	return options


## Pick option `index` for the oldest pending level-up: a perk, or the Detonate of a hero that
## reached level 3 ("detonates": HeroSkill indexes; returns null).
static func choose_perk(run: Node, index: int) -> PerkData:
	if run.pending_level_ups.is_empty():
		return null
	var entry: Dictionary = run.pending_level_ups.pop_front()
	if entry.has("detonates"):
		var skills: Array = entry["detonates"]
		(entry["card"] as CardInstance).pick_detonate(int(skills[clampi(index, 0, skills.size() - 1)]))
		run.changed.emit()
		return null
	var options: Array[PerkData] = entry["options"]
	var perk := options[clampi(index, 0, options.size() - 1)]
	var leveled: CardInstance = entry["card"]
	if entry.has("drop"):
		leveled.perks.erase(perk)
		run._queue_skill_drops(leveled)
		run.changed.emit()
		return null
	if entry.has("replace_with"):
		leveled.perks[leveled.perks.find(perk)] = entry["replace_with"]
		LevelChoice.refresh(leveled, CardDB.library, run.pending_level_ups, run.rng)
		run.changed.emit()
		return entry["replace_with"]
	if leveled.uses_kit():
		_take_kit_perk(run, leveled, perk)
		run.changed.emit()
		return perk
	var copies: Array[CardInstance] = [leveled]
	if entry.has("copies"):
		copies = entry["copies"]
	elif leveled.data.is_castable():
		copies = run.copies_of(leveled.data)
	for card in copies:
		card.perks.append(perk)
	run.changed.emit()
	return perk
