class_name RoundRules
extends RefCounted
## Fights in two rounds (`BattleSim.use_next_round`); null without. The sim is built with the first
## round's enemies. Once they are all dead the next ones come instead of the win: at once while
## planning, else at the end of the turn. Everything on your side carries over; turn counts of the
## boss, its bans and WISPHALO start again. Event `round_start` {round, rounds, units}.
## Holds no reference to the sim.

var _next: EncounterData
## Marks of the next round; -1 = as many as now.
var _next_marks: int = -1
## Bans wait for the next round (the boss).
var _bans: Array[Dictionary] = []
var _bans_off: int = 0
## Gold a thief of the first round took for good.
var gold_gone: int = 0


## Registers `encounter` and weakens the enemies already built (rules.first_round_hp / _attack).
static func create(sim: BattleSim, encounter: EncounterData, marks: int) -> RoundRules:
	var made := RoundRules.new()
	made._next = encounter
	made._next_marks = marks
	for unit in sim.living(BattleSim.Team.ENEMY):
		weaken(sim.rules, unit)
	var bans := sim.ban_rules
	if bans != null:
		for ban in bans._bans:
			made._bans.append({"id": ban["data"].id, "element": ban["element"]})
		made._bans_off = bans._off_turns
		sim.ban_rules = null
	return made


## An enemy of the first round.
static func weaken(rules: GameRules, unit: BattleUnit) -> void:
	unit.max_hp = maxi(roundi(unit.max_hp * rules.first_round_hp), 1)
	unit.hp = unit.max_hp
	unit.attack = roundi(unit.attack * rules.first_round_attack)
	unit.skill_factor *= rules.first_round_attack


func pending() -> bool:
	return _next != null


## The encounter still to come, or null.
func next_encounter() -> EncounterData:
	return _next


## True while the bans have to wait; keeps them.
func hold_bans(bans: Array[Dictionary], off_turns: int) -> bool:
	if not pending():
		return false
	_bans = bans
	_bans_off = off_turns
	return true


## The share of rules.mark_damage goes by the kind of the round that is being fought.
func apply_mark_share(sim: BattleSim) -> void:
	if sim.marks != null:
		sim.marks.share = _mark_share(sim)


## Brings the next round when the first one is beaten and the player is to play.
func settle(sim: BattleSim) -> void:
	if pending() and not sim.finished and sim.planning and sim.wisphalo.ending == 0 \
			and sim.commander.is_alive() and not sim._enemies_left():
		_advance(sim)


func _mark_share(sim: BattleSim) -> float:
	return sim.rules.mark_boss_share if sim._encounter_kind == EncounterData.Kind.BOSS else 1.0


func _advance(sim: BattleSim) -> void:
	var encounter := _next
	_next = null
	sim.round += 1
	sim.round_start_turn = sim.turn
	sim.round_start_tick = sim.tick
	var bombs := _end_trick(sim)
	sim.wisphalo.restart(sim.turn)
	var fresh := _spawn(sim, encounter)
	sim.boss_rules = BossRules.create(sim, encounter, sim.world)
	sim.boss_skills = BossSkills.create(sim, encounter, sim.world)
	sim.trick_rules = TrickRules.create(sim, encounter, sim.world)
	if sim.trick_rules != null:
		sim.trick_rules._bombs = bombs
	sim.blows.setup(sim, encounter)
	sim._emit("round_start", {"round": sim.round, "rounds": sim.rounds(),
		"units": fresh.map(func(u: BattleUnit) -> String: return u.id)})
	for unit in fresh:
		unit.block = mini(unit.block + int(unit.start_block + 0.001), sim.rules.max_block)
		if sim.is_hunter(unit) and unit.data.hunt == UnitData.Hunt.BACKLINE:
			unit.flags["opening_jump"] = true
			unit.flags["jump_at"] = sim.tick
			unit.flags["prey"] = ""
	if not _bans.is_empty():
		sim.ban_rules = BanRules.create(sim, _bans, _bans_off)
		if sim.ban_rules != null:
			sim.ban_rules.on_start(sim)
	if sim.trick_rules != null:
		sim.trick_rules.on_start(sim)
	var count := _next_marks if _next_marks >= 0 else (sim.marks.count if sim.marks != null else 0)
	sim.use_marks(count, _mark_share(sim))
	if sim.marks != null:
		sim.marks.draw()
	if sim.relic_rules != null:
		sim.relic_rules.refresh(sim)
		sim.relic_rules.elements.draw_enemies(sim, sim.relic_rules)
	sim._sync_spots()


## A trick of the round that ends stops: gold back, bomb and locks gone. Returns its bombs so far.
func _end_trick(sim: BattleSim) -> int:
	var trick := sim.trick_rules
	if trick == null:
		return 0
	trick.on_finish(sim, "player")
	gold_gone += trick.gold_gone()
	sim.trick_rules = null
	return trick._bombs


## The enemies of `encounter`, built as at a fight start, on their cells or the nearest free one.
func _spawn(sim: BattleSim, encounter: EncounterData) -> Array[BattleUnit]:
	var before := sim.units.size()
	sim._encounter_kind = encounter.kind
	sim.leader = null
	sim.gold_rules._champion = encounter.enemies[0].unit \
			if encounter.champion and not encounter.enemies.is_empty() and encounter.enemies[0] != null else null
	var taken: Dictionary = {}
	for unit in sim._all_living():
		taken[unit.cell] = true
	var slots := encounter.enemies.filter(func(s: EncounterSlot) -> bool: return s != null and s.unit != null)
	# Free cells of the slots are kept for them, so a moved one doesn't take another's.
	var reserved := taken.duplicate()
	for slot: EncounterSlot in slots:
		if sim.layout.has_cell(slot.cell):
			reserved[slot.cell] = true
	for slot: EncounterSlot in slots:
		var cell := slot.cell
		if taken.has(cell) or not sim.layout.has_cell(cell):
			cell = sim.layout.nearest_free(slot.cell, reserved, 0, FightSetup.last_row(slot.unit))
			if not sim.layout.has_cell(cell):
				cell = sim.layout.nearest_free(slot.cell, reserved, 0, BattleSim.BOARD_HEIGHT - 1)
			reserved[cell] = true
		taken[cell] = true
		var level := slot.level if encounter.rule == null else mini(slot.level, sim.world)
		sim.units.append(sim._make_unit(slot.unit, level, BattleSim.Team.ENEMY, cell))
		if sim.leader == null:
			sim.leader = sim.units.back()
	FightSetup._add_reinforcements(sim, encounter, sim.world, taken)
	var fresh: Array[BattleUnit] = []
	fresh.assign(sim.units.slice(before))
	UnitPassives.number_slots(fresh, encounter)
	UnitPassives.give(fresh, sim.next_passives)
	var toughest: UnitData = null
	for unit in fresh:
		sim.set_bar(unit)
		if toughest == null or unit.data.max_hp > toughest.max_hp:
			toughest = unit.data
	if encounter.kind == EncounterData.Kind.BOSS:
		for unit in fresh:
			unit.is_boss = unit.data == toughest
	EnemyPlans.head_start(fresh)
	for i in fresh.size():
		fresh[i].id = "enemy_%d" % (before + i)
	return fresh
