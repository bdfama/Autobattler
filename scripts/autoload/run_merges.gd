class_name RunMerges
extends RefCounted
## Origins, hero merges, skill fusions and spell merges.
## `run` is always RunState, which forwards its public functions here. No state of its own.


## Nature or Mech: fixed per hero. Heroes without a type roll it, the same until you acquire them.
## Totems have none.
static func offered_origin(run: Node, data: CardData) -> CardInstance.Origin:
	if data.kind != CardData.Kind.HERO or data.is_totem():
		return CardInstance.Origin.NONE
	match data.unit.hero_type:
		UnitData.HeroType.NATURE:
			return CardInstance.Origin.NATURE
		UnitData.HeroType.MECH:
			return CardInstance.Origin.MECH
	var roll := RandomNumberGenerator.new()
	roll.seed = hash("%d:%s:%d" % [run.seed_value, data.id, int(run._acquired_heroes.get(data.id, 0))])
	return CardInstance.Origin.NATURE if roll.randi_range(0, 1) == 0 else CardInstance.Origin.MECH


## The hero a copy of this origin levels up: the same origin first, then a hybrid with this
## hero as main. Prefers one below the maximum level. Null if the copy is a new hero.
static func _matching_hero(run: Node, data: CardData, origin: CardInstance.Origin) -> CardInstance:
	var same: Array[CardInstance] = []
	var hybrids: Array[CardInstance] = []
	for card in run.deck:
		if card.uses_kit() and (card.data == data or card.part == data):
			return card
		if card.data != data:
			continue
		if card.origin == origin or card.origin == CardInstance.Origin.NONE:
			same.append(card)
		elif card.origin == CardInstance.Origin.HYBRID:
			hybrids.append(card)
	var found := same + hybrids
	for card in found:
		if card.level < RunLevels.card_cap(run, card):
			return card
	return found[0] if not found.is_empty() else null


## Two different hero instances, one Nature and one Mech, while a merge is left.
static func can_merge_heroes(run: Node, keep: CardInstance, other: CardInstance) -> bool:
	return run.merges_left > 0 and run.are_mergeable_heroes(keep, other)


## Like can_merge_heroes(), whether or not a merge is left.
static func are_mergeable_heroes(run: Node, keep: CardInstance, other: CardInstance) -> bool:
	if keep == other or keep.is_you or other.is_you:
		return false
	for hero: CardInstance in [keep, other]:
		if hero.data.kind != CardData.Kind.HERO or hero.data.is_totem() or hero.offstage:
			return false
	var origins := [keep.origin, other.origin]
	return origins.has(CardInstance.Origin.NATURE) and origins.has(CardInstance.Origin.MECH)


## `keep` becomes the hybrid and keeps its gear and wound; `other` leaves the run.
## A kept hero from the bench takes over the other's place on the board.
## It gets every skill of `other` except `dropped` (HeroSkill indexes of the new level), and the
## Detonate `detonate` (-1 = the one it has or the default).
static func merge_heroes(run: Node, keep: CardInstance, other: CardInstance, dropped: Array[int] = [], detonate := -1) -> String:
	if not run.can_merge_heroes(keep, other):
		return "These heroes can't be merged."
	var highest := maxi(keep.level, other.level)
	run.merges_left -= 1
	_blend(run, keep, other, dropped, detonate)
	# The merge chose the Detonate already.
	run.pending_level_ups = run.pending_level_ups.filter(func(e: Dictionary) -> bool:
		return not e.has("detonates") or (e["card"] != keep and e["card"] != other))
	_move_level_ups(run, other, keep)
	if keep.uses_kit():
		LevelChoice.refresh(keep, CardDB.library, run.pending_level_ups, run.rng)
		run._queue_skill_drops(keep)
	# A fusion skill replaces the perk pick of the merge.
	if keep.level > highest and CardDB.fusion_of(keep.data.unit) == null:
		run._queue_level_up(keep)
	var spot: Vector2i = run.hero_cell(other) if run.is_on_board(other) and not run.is_on_board(keep) else Vector2i(-1, -1)
	run.remove_card(other) # Its gear goes back to the bag, unlocked.
	if spot != Vector2i(-1, -1):
		run.place_hero(keep, spot)
	return "%s and %s merged into a %s hero!" % [keep.data.display_name, other.data.display_name, keep.origin_name()]


## Two different skills in the bag, neither fused yet.
static func can_fuse_skills(run: Node, a: CardInstance, b: CardInstance) -> bool:
	if not BattleSim.hero_pairs or a == b or a.is_you or b.is_you:
		return false
	for skill: CardInstance in [a, b]:
		if skill.data.kind != CardData.Kind.SKILL or skill.part != null or not run.deck.has(skill) or run.holder_of(skill) != null:
			return false
	return true


## `a` does the work of both skills in one slot; `b` leaves the run.
static func fuse_skills(run: Node, a: CardInstance, b: CardInstance) -> String:
	if not run.can_fuse_skills(a, b):
		return "These skills can't be fused."
	var highest := maxi(a.level, b.level)
	_blend(run, a, b)
	_move_level_ups(run, b, a)
	if a.level > highest:
		run._queue_level_up(a)
	run.remove_card(b)
	return "%s and %s fused into %s!" % [a.data.display_name, b.data.display_name, a.get_display_name()]


## A throwaway copy showing the result of a merge or fusion, or null. Changes nothing.
static func merge_preview(run: Node, keep: CardInstance, other: CardInstance, dropped: Array[int] = [], detonate := -1) -> CardInstance:
	if not run.can_merge_heroes(keep, other) and not run.can_fuse_skills(keep, other):
		return null
	var copy := CardInstance.new(keep.data, keep.level)
	copy.origin = keep.origin
	copy.items = keep.items.duplicate()
	copy.perks = keep.perks.duplicate()
	copy.wound = keep.wound
	copy.scars = keep.scars
	copy.bought_back = keep.bought_back
	copy.skill_picks = keep.skill_picks.duplicate()
	_blend(run, copy, other, dropped, detonate)
	return copy


static func _blend(run: Node, keep: CardInstance, other: CardInstance, dropped: Array[int] = [], detonate := -1) -> void:
	keep.bought_back = keep.bought_back or other.bought_back
	if keep.uses_kit() and other.uses_kit():
		_blend_kits(run, keep, other)
		return
	keep.part = other.data
	keep.part_level = other.level
	keep.perks.append_array(other.perks)
	# One above the highest of the two, so the result is always at least level 2.
	# A bought back half stops the gain, but takes no level away.
	var highest := maxi(keep.level, other.level)
	keep.level = maxi(highest, mini(highest + 1, RunLevels.card_cap(run, keep)))
	if keep.data.kind == CardData.Kind.HERO:
		keep.origin = CardInstance.Origin.HYBRID
		keep.scars = maxi(keep.scars, other.scars)
		for index in dropped:
			if keep.active_skills(true).has(index):
				keep.pick_skill(index, true)
		keep.pick_detonate(detonate) # Ignores -1.
	else:
		keep.part_level = keep.level # Both halves of a fused skill get the new level.


## One hero of two: the highest level, the CARDs and PASSIVEs of both, and the SKILLs of both until
## merge_heroes() asks which two stay.
static func _blend_kits(run: Node, keep: CardInstance, other: CardInstance) -> void:
	keep.part = other.data
	keep.level = maxi(keep.level, other.level)
	keep.part_level = keep.level
	for perk in other.perks:
		if not keep.perks.has(perk):
			keep.perks.append(perk)
	keep.origin = CardInstance.Origin.HYBRID
	keep.scars = maxi(keep.scars, other.scars)


## Asks one SKILL to drop at a time until two are left.
static func _queue_skill_drops(run: Node, hero: CardInstance) -> void:
	var skills: Array[PerkData] = []
	skills.assign(hero.perks.filter(func(p: PerkData) -> bool: return p.skill != &""))
	if skills.size() > HeroMoveData.MAX_SKILLS:
		run.pending_level_ups.push_front({"card": hero, "options": skills, "drop": true})


## Two spells of the deck, neither merged yet, while a merge is left. The class's own
## cards (CardInstance.own_card) never merge.
static func can_merge_spells(run: Node, a: CardInstance, b: CardInstance) -> bool:
	return run.merges_left > 0 and run.has_spell_merge_room() and run.are_mergeable_spells(a, b)


## Merged spells you can have: rules.start_spell_merges, one more per beaten world boss.
static func spell_merge_limit(run: Node) -> int:
	return mini(run.rules.start_spell_merges + run.worlds_beaten(), run.rules.max_spell_merges)


static func merged_spells(run: Node) -> Array[CardInstance]:
	return run.deck.filter(func(c: CardInstance) -> bool: return c.data.is_merged_spell())


static func has_spell_merge_room(run: Node) -> bool:
	return run.merged_spells().size() < run.spell_merge_limit()


## Like can_merge_spells(), whether or not a merge is left.
static func are_mergeable_spells(run: Node, a: CardInstance, b: CardInstance) -> bool:
	if run.player_class == null or not run.player_class.merges_spells or a == b:
		return false
	for card: CardInstance in [a, b]:
		if card == null or card.data == null or not card.data.is_castable() or card.data.is_merged_spell() \
				or card.own_card or card.data.fixed_level or not run.deck.has(card):
			return false
	return true


## `a` becomes the merged spell, one level above the highest; `b` leaves the run.
## `perk_pick`: which of spell_merge_perks() it gets.
## `detonate`: it becomes a Detonate, if it deals damage.
static func merge_spells(run: Node, a: CardInstance, b: CardInstance, perk_pick := 0, detonate := false) -> String:
	if run.are_mergeable_spells(a, b) and not run.has_spell_merge_room():
		return run.NO_SPELL_ROOM
	if not run.can_merge_spells(a, b):
		return "These spells can't be merged."
	var names := [a.data.display_name, b.data.display_name]
	var perk := _merge_perk(run, a, b, perk_pick)
	run.merges_left -= 1
	_blend_spells(run, a, a, b, perk, detonate)
	_move_level_ups(run, b, a)
	run.remove_card(b)
	return "%s and %s merged into one spell!" % names


## A throwaway copy showing the result of merge_spells(), or null. Changes nothing.
static func spell_merge_preview(run: Node, a: CardInstance, b: CardInstance, perk_pick := 0, detonate := false) -> CardInstance:
	if not run.can_merge_spells(a, b):
		return null
	var copy := CardInstance.new()
	_blend_spells(run, copy, a, b, _merge_perk(run, a, b, perk_pick), detonate)
	return copy


## The perks to choose from when these spells merge. The same pair keeps the same ones, whichever
## leads and however often you look, and looking doesn't touch the run's dice.
static func spell_merge_perks(run: Node, a: CardInstance, b: CardInstance) -> Array[PerkData]:
	if not run.can_merge_spells(a, b):
		return []
	var merged := CardInstance.new()
	_blend_spells(run, merged, a, b)
	var ids := ["%s%d" % [a.data.id, a.level], "%s%d" % [b.data.id, b.level]]
	ids.sort()
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([run.rng.seed, ids])
	return run._perk_options(merged, dice)


static func _merge_perk(run: Node, a: CardInstance, b: CardInstance, index: int) -> PerkData:
	var options: Array[PerkData] = run.spell_merge_perks(a, b)
	return null if options.is_empty() else options[clampi(index, 0, options.size() - 1)]


## Makes `into` the merged spell of `a` (which may be the same card) and `b`.
static func _blend_spells(run: Node, into: CardInstance, a: CardInstance, b: CardInstance, extra: PerkData = null, detonate := false) -> void:
	var perks := a.perks.duplicate()
	for perk in b.perks:
		if perk.stackable or not perks.has(perk):
			perks.append(perk)
	if extra != null:
		perks.append(extra)
	into.level = mini(maxi(a.level, b.level) + 1, run.rules.max_level)
	into.data = CardData.merge_of(a.data, b.data, detonate)
	into.perks = perks


## Perks still to be picked for a merged-away card go to the card that stays.
static func _move_level_ups(run: Node, from: CardInstance, to: CardInstance) -> void:
	for entry in run.pending_level_ups:
		if entry["card"] == from:
			entry["card"] = to
		var copies: Array = entry.get("copies", [])
		if copies.has(from):
			copies.erase(from)
			if not copies.has(to):
				copies.append(to)
