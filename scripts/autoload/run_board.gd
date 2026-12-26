class_name RunBoard
extends RefCounted
## Board, companions, gear, the cards they grant and the hero preview.
## `run` is always RunState, which forwards its public functions here. No state of its own.


## The extra cards that worn skills give (CardData.granted_card), never part of the deck itself.
## The same instances as long as nothing about the skill or its wearer changes. `fighting` leaves
## out the skills of heroes on the bench.
static func granted_cards(run: Node, fighting := true) -> Array[CardInstance]:
	var list: Array[CardInstance] = []
	for holder in run._holders():
		if fighting and not holder.is_you and not run.is_on_board(holder):
			continue
		for gear in holder.items:
			for half: Array in [[gear.data, gear.level], [gear.part, gear.part_level]]:
				if half[0] != null and half[0].granted_card != null:
					list.append_array(_granted_by(run, holder, gear, half[0], half[1]))
		if holder.uses_kit():
			list.append_array(_hero_cards(run, holder))
	return list


## The CARDs and the ULTIMATE of a hero. The same instances for the whole run; their text follows its stats.
static func _hero_cards(run: Node, hero: CardInstance) -> Array[CardInstance]:
	var cards: Array[CardInstance] = []
	var stats := HeroStats.of(hero, run.rules)
	var last: CardInstance = null
	for move in hero.hero_moves():
		if move.is_ultimate() and last != null:
			last.data = last.data.with_move(move, stats) # Merged: both ultimates in one card.
			continue
		var slot := "%d:%s" % [hero.uid, move.id]
		if not run._granted.has(slot):
			var made := CardInstance.new(null, 1)
			made.hero = hero
			run._granted[slot] = {"key": "", "cards": [made] as Array[CardInstance]}
		var card: CardInstance = run._granted[slot]["cards"][0]
		card.data = move.make_card(hero.data.unit if HeroMoveData.owns(hero.data.unit, move) else hero.part.unit, stats)
		cards.append(card)
		if move.is_ultimate():
			last = card
	return cards


static func _granted_by(run: Node, holder: CardInstance, gear: CardInstance, skill: CardData, level: int) -> Array[CardInstance]:
	var cards: Array[CardInstance] = []
	var extra := 0 if holder.is_you else roundi(run.preview_unit(holder).skill_armor * skill.granted_thorns_per_def)
	var slot := "%d:%s" % [gear.uid, skill.id]
	var key := "%d:%d:%d" % [holder.uid, level, extra]
	if not run._granted.has(slot) or run._granted[slot]["key"] != key:
		var data := skill.granted_card.with_thorns(level, extra, holder.data.display_name if holder.data != null else "")
		for i in skill.granted_count:
			cards.append(CardInstance.new(data, level))
		run._granted[slot] = {"key": key, "cards": cards}
	cards.assign(run._granted[slot]["cards"])
	return cards


## The heroes that lend their skill cards in a fight, in deck order.
static func companions(run: Node) -> Array[CardInstance]:
	return run.heroes().filter(func(c: CardInstance) -> bool: return run._companions.has(c)).slice(0, run.companion_limit())


## Takes a hero along or lets it rest. False if there is no room or it is not such a hero.
static func set_companion(run: Node, card: CardInstance, on: bool) -> bool:
	if run.places_heroes() or not run.heroes().has(card):
		return false
	var chosen: Array[CardInstance] = run.companions()
	if chosen.has(card) == on:
		return true
	if on and chosen.size() >= run.companion_limit():
		return false
	if on:
		run._companions.append(card)
	else:
		run._companions.erase(card)
	run.changed.emit()
	return true


## Resting heroes take the free places, in deck order.
static func _fill_companions(run: Node) -> void:
	for hero in run.heroes():
		if run.companions().size() >= run.companion_limit():
			return
		if not run._companions.has(hero):
			run._companions.append(hero)


## After loading a run: one from before a class stopped placing heroes takes them off the board,
## with their gear back in the bag. Also empties You of a class that no longer wears items.
static func settle_class(run: Node) -> void:
	run._update_you_slots()
	# Old saves may still wait with a perk choice for a spell that gets none any more.
	run.pending_level_ups = run.pending_level_ups.filter(func(e: Dictionary) -> bool: return not run._levels_without_perk(e["card"]))
	if run.places_heroes():
		return
	var changed_class := false
	for hero in run.heroes():
		if hero.offstage:
			continue
		changed_class = true
		if run.is_on_board(hero):
			run.board.erase(run.hero_cell(hero))
		for item in hero.items:
			item.locked = false
		hero.items.clear()
		hero.wound = 0.0
		hero.offstage = true
	if changed_class:
		run._fill_companions()


static func place_hero(run: Node, card: CardInstance, cell: Vector2i) -> bool:
	if not run._can_stand(card) or not BattleSim.is_player_cell(cell) or run.board.has(cell):
		return false
	if not card.data.is_totem() and run.board.values().filter(
			func(c: CardInstance) -> bool: return not c.data.is_totem()).size() >= run.board_limit():
		return false
	run.board[cell] = card
	run.changed.emit()
	return true


## Heroes keep their cells between fights; those whose cell does not exist on this
## battlefield move to the nearest free one.
static func settle_board(run: Node) -> void:
	var layout: BoardLayout = run.board_layout()
	for cell: Vector2i in run.board.keys():
		if layout.has_cell(cell):
			continue
		var spot: Vector2i = layout.nearest_free(cell, run.board, BattleSim.PLAYER_FIRST_ROW, BattleSim.BOARD_HEIGHT - 1)
		if spot != Vector2i(-1, -1):
			run.board[spot] = run.board[cell]
			run.board.erase(cell)


## Moves (or swaps) heroes on the board during preparation.
static func move_hero(run: Node, from: Vector2i, to: Vector2i) -> void:
	if not run.board.has(from) or not BattleSim.is_player_cell(to) or from == to:
		return
	var other: CardInstance = run.board.get(to)
	run.board[to] = run.board[from]
	if other != null:
		run.board[from] = other
	else:
		run.board.erase(from)
	run.changed.emit()


## Why this hero (or You) can't wear this item at all, "" if it can. `slot`: the one it would go in.
static func gear_refusal(run: Node, gear: CardInstance, hero: CardInstance, slot: int = -1) -> String:
	var reason := ItemRules.legendary_refusal(gear, hero, slot, run.holder_of(gear))
	if reason != "":
		return reason
	var pieces: Array[CardData] = [gear.data]
	if gear.part != null:
		pieces.append(gear.part)
	if hero.is_you:
		if not run.you_wears_items():
			return "You can't wear items."
		return "Only a hero can use %s." % gear.get_display_name() if pieces.any(func(c: CardData) -> bool: return c.gear_rule != &"") else ""
	return ""


## Equips an item or skill for free on a hero or on `you`, from the bag or another holder.
## Gear that was in `slot` (or the first unlocked one when full) swaps places with it.
## Locked gear can't be moved or replaced.
static func equip(run: Node, gear: CardInstance, hero: CardInstance, slot: int = -1) -> bool:
	if not gear.data.is_gear() or hero.item_slots() <= 0 or hero.items.has(gear) or run.gear_refusal(gear, hero, slot) != "":
		return false
	var from: CardInstance = run.holder_of(gear)
	if from != null and gear.locked:
		return false
	var index := -1
	if slot >= 0 and slot < hero.items.size():
		index = slot
		if hero.items[index].locked:
			return false
	elif not hero.has_free_item_slot():
		for i in hero.items.size():
			if not hero.items[i].locked:
				index = i
				break
		if index < 0:
			return false
	if index >= 0 and run.gear_refusal(gear, hero, index) != "": # The swapped item has to fit too.
		return false
	var from_index: int = from.items.find(gear) if from != null else -1
	if from != null:
		from.items.remove_at(from_index)
	if index < 0:
		hero.items.append(gear)
	else:
		if from != null:
			from.items.insert(from_index, hero.items[index])
		hero.items[index] = gear
	run.changed.emit()
	return true


## Puts equipped gear back in the bag (free), unless it is locked.
static func unequip(run: Node, gear: CardInstance) -> bool:
	var hero: CardInstance = run.holder_of(gear)
	if hero == null or gear.locked:
		return false
	hero.items.erase(gear)
	run.changed.emit()
	return true


## A fight starts: the gear of board heroes and you is stuck until it is freed.
static func lock_gear(run: Node) -> void:
	var holders: Array = run.board.values()
	if run.you != null:
		holders.append(run.you)
	for holder: CardInstance in holders:
		for item in holder.items:
			item.locked = true
	run.changed.emit()


## Frees all gear (every new world).
static func unlock_gear(run: Node) -> void:
	for holder in run._holders():
		for item in holder.items:
			item.locked = false
	run.changed.emit()


## Slots of `you`: more per act (up to the maximum) plus relic slots, none for a class that
## doesn't wear items. Overflow goes to the bag.
static func _update_you_slots(run: Node) -> void:
	if run.you == null:
		return
	var count := mini(run.rules.you_slots + run.act - 1, run.rules.you_max_slots)
	for relic in run.bonuses():
		for effect in relic.effects:
			if effect != null and effect.has_method(&"you_slots"):
				count += int(effect.call(&"you_slots"))
	run.you.slots = maxi(count, 0) if run.you_wears_items() else 0
	while run.you.items.size() > run.you.slots:
		var dropped: CardInstance = run.you.items.pop_back()
		dropped.locked = false


## The hero as it would enter a fight now, with level, gear, perks, relics and wounds applied.
## A hero on the board fights next to the others; a bench hero or companion is shown alone.
## For `you` it is the commander, next to the heroes on the board.
static func preview_unit(run: Node, hero: CardInstance) -> BattleUnit:
	if hero.is_you:
		return run._preview_sim(_board_entries(run), run.total_floor()).commander
	if run.is_on_board(hero):
		for unit in run._preview_sim(_board_entries(run), 1).units:
			if unit.card == hero:
				return unit
	# On the bench, or fused away by Forced Fusion.
	var cell: Vector2i = run.hero_cell(hero)
	if not run.is_on_board(hero):
		# Any row outside the preferred zone, so there is no zone bonus.
		cell = Vector2i(0, BattleSim.BOARD_HEIGHT - 1 if hero.data.unit.preferred_zone == UnitData.Zone.FRONT else BattleSim.PLAYER_FIRST_ROW)
	return run._preview_sim([{"card": hero, "cell": cell}], 1).units[0]


static func _board_entries(run: Node) -> Array:
	var entries: Array = []
	for cell: Vector2i in run.board:
		entries.append({"card": run.board[cell], "cell": cell})
	return entries


static func _preview_sim(run: Node, entries: Array, floor_no: int) -> BattleSim:
	return BattleSim.new(run.rules, PlayerHp.to_points(run.hp), PlayerHp.to_points(run.max_hp), entries, EncounterData.new(), floor_no, run.bonuses(), 1, run.act, run.you, run.relic_stacks)
