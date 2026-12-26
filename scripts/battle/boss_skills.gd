class_name BossSkills
extends RefCounted
## The extra skills of a boss (BossSkillData, data/boss_skills): the first 1, 2 or 3 of its list by
## the form of the act. One on every odd turn (from turn 3 in form 1, else from turn 1), in a fixed
## rotation, 1 second into the fighting; lost when the boss cannot act that turn. No rng.
## Events `boss_skill` {unit, id, name, targets, result, ...} before and `boss_skill_end` {unit}
## after the events of its effects, and `recipes_back` {names}.

const FOLDER := "res://data/boss_skills"
const STUMBLE := &"stumble"
const NONE := &"none"
## A Mirror Moon sent it back before it did anything.
const MIRRORED := &"mirrored"
## Skills that go for your combo or your recipes instead of hitting somebody.
const NO_HITS: Array[StringName] = [&"shatter_chain", &"seal_element", &"kaleidoscope"]

## The boss they belong to.
var boss: BattleUnit
## Set while a skill deals its damage: `power` counts from the attack stat, which already has the
## factor of the form (BossRules.damage_factor).
var casting: bool = false
var casting_name: String = "" ## Of the skill that is being cast.

## Weak, so that the sim and its boss don't keep each other alive.
var _sim_ref: WeakRef
var _list: Array[BossSkillData] = []
## The rotation; a skill that works once leaves it.
var _queue: Array[BossSkillData] = []
var _next: int = 0
var _first_turn: int = 1
## The turn its round began; turns below count from there.
var _round_turn: int = 1
## Last turn whose skill was used or lost.
var _done_turn: int = 0
var _casts: int = 0
var _sealed_turn: int = 0
## Element -> cards of it you played, in the order they first came.
var _played: Dictionary = {}

static var _library: Array[BossSkillData] = []


## The extra skills of a boss in this act, in the order of the rotation.
static func of(boss_id: StringName, act: int) -> Array[BossSkillData]:
	if _library.is_empty():
		_library.assign(ContentLibrary._load_folder(FOLDER).values())
		_library.sort_custom(func(a: BossSkillData, b: BossSkillData) -> bool: return a.order < b.order)
	var found: Array[BossSkillData] = []
	found.assign(_library.filter(func(s: BossSkillData) -> bool: return s.boss == boss_id))
	return found.slice(0, BossRuleData.form_of(act) + 1)


static func text(skill: BossSkillData) -> String:
	return skill.description()


static func create(sim: BattleSim, encounter: EncounterData, act: int) -> BossSkills:
	if encounter.kind != EncounterData.Kind.BOSS or encounter.enemies.is_empty() or encounter.enemies[0] == null:
		return null
	var data: UnitData = encounter.enemies[0].unit
	var found := of(data.id, act) if data != null else ([] as Array[BossSkillData])
	if found.is_empty():
		return null
	for unit in sim.units:
		if unit.team == BattleSim.Team.ENEMY and unit.is_alive() and unit.data == data:
			var skills := BossSkills.new()
			skills.boss = unit
			skills._sim_ref = weakref(sim)
			skills._list = found
			skills._queue = found.duplicate()
			skills._round_turn = sim.round_start_turn
			skills._first_turn = 3 if BossRuleData.form_of(act) == 0 else 1
			return skills
	return null


func list() -> Array[BossSkillData]:
	return _list.duplicate()


## The one coming in the fighting of this turn; null when none is (or it was used).
func next() -> BossSkillData:
	var sim: BattleSim = _sim_ref.get_ref()
	if sim == null or sim.finished or not boss.is_alive() or _queue.is_empty() or not _due(sim.turn):
		return null
	return _queue[_next % _queue.size()]


func _due(turn: int) -> bool:
	var own := turn - _round_turn + 1
	return turn != _done_turn and own >= _first_turn and own % 2 == 1


func on_tick(sim: BattleSim) -> void:
	if sim.mult.sealed_element != CardData.Element.NEUTRAL and sim.turn > _sealed_turn:
		sim.mult.sealed_element = CardData.Element.NEUTRAL
	var skill := next()
	if skill == null:
		return
	var in_turn := (sim.tick - 1) % sim.turn_ticks() + 1
	if in_turn > BattleSim.TICKS_PER_SECOND and sim.can_act(boss):
		_cast(sim, skill)
	elif in_turn == sim.turn_ticks():
		_done_turn = sim.turn
		_next += 1


## You played a card.
func on_card(element: int) -> void:
	if element != CardData.Element.NEUTRAL:
		_played[element] = int(_played.get(element, 0)) + 1


## A Detonate now would save the Mult from a Shatter Chain.
func wants_detonate(sim: BattleSim) -> bool:
	var skill := next()
	return skill != null and skill.id == &"shatter_chain" and sim.mult.value() > skill.value("floor")


## The worldeater chokes: every eaten recipe comes back.
func spit_back(sim: BattleSim) -> void:
	if sim.recipes.eaten.is_empty():
		return
	var names: Array[String] = []
	for id in sim.recipes.eaten:
		names.append(sim.recipes.name_of(id))
	sim.recipes.eaten.clear()
	sim._emit("recipes_back", {"names": names})


func _cast(sim: BattleSim, skill: BossSkillData) -> void:
	_done_turn = sim.turn
	_casts += 1
	if skill.id == &"metamorphosis":
		_queue.erase(skill)
		_next %= maxi(_queue.size(), 1)
	else:
		_next += 1
	var previous := [sim._current_element, sim._magic, sim._caster, sim._source]
	sim._current_element = -1
	sim._magic = true
	sim._caster = boss
	sim._source = sim._cast_source(boss, &"hero_skill", skill.id, skill.display_name)
	casting = true
	casting_name = skill.display_name
	var outer_skill := sim.begin_skill()
	var mirrored := _harms(sim, skill) and sim.skill_rules.begin_mirror(sim, boss)
	if mirrored and skill.id in NO_HITS:
		_begin(sim, skill, [], MIRRORED)
	else:
		call("_" + String(skill.id), sim, skill)
	if mirrored:
		sim.skill_rules.end_mirror(sim)
	sim.end_skill(outer_skill)
	casting = false
	sim._current_element = previous[0]
	sim._magic = previous[1]
	sim._caster = previous[2]
	sim._source = previous[3]
	sim._emit("boss_skill_end", {"unit": boss.id})
	sim._check_end()


# ---------------------------------------------------------------- the skills, `_<id>`

func _shatter_chain(sim: BattleSim, skill: BossSkillData) -> void:
	if sim.mult.value() <= skill.value("floor") + BattleSim.AIM_EPSILON:
		_begin(sim, skill, [boss], STUMBLE)
		sim.add_mod(boss, "boss_skill:stumble", {"taken": skill.value("taken")}, skill.value("turns"))
		return
	_begin(sim, skill, [])
	sim.mult.shatter()


func _duel(sim: BattleSim, skill: BossSkillData) -> void:
	var target := _drawn(sim, [_strongest(sim)] as Array[BattleUnit])[0]
	_begin(sim, skill, [target])
	_hit(sim, skill, target)
	if _debuffable(sim, target):
		sim.add_status(target, BattleUnit.Status.WEAK, int(skill.value("turns")))


func _burning_wings(sim: BattleSim, skill: BossSkillData) -> void:
	_begin(sim, skill, [boss])
	var burnt := mini(roundi(boss.max_hp * skill.value("burn") / 100.0), boss.hp - 1)
	if burnt > 0:
		boss.hp -= burnt
		sim.report_hp(boss, skill.display_name, -burnt)
	sim.add_mod(boss, "boss_skill:wings:%d" % _casts, {"strength": skill.value("strength")}, 0.0)


func _eat_recipe(sim: BattleSim, skill: BossSkillData) -> void:
	if sim.skill_rules.stops_skill() and sim.recipes.next_eaten() != &"":
		_begin(sim, skill, [], MIRRORED)
		return
	var id := sim.recipes.tear_out()
	if id == &"":
		var targets := _with_spirits(sim, _drawn(sim, _heroes(sim)))
		_begin(sim, skill, targets, NONE)
		for target in targets:
			_hit(sim, skill, target)
		return
	_begin(sim, skill, [], &"", {"recipe": id, "recipe_name": sim.recipes.name_of(id)})


func _magma_breath(sim: BattleSim, skill: BossSkillData) -> void:
	var row := _nearest_row(sim)
	var targets := _drawn(sim, row) + _row_spirits(sim, row)
	_begin(sim, skill, targets)
	for target in targets:
		_hit(sim, skill, target)
		if _debuffable(sim, target) and target.is_alive():
			sim.add_status(target, BattleUnit.Status.BURN, int(skill.value("burn")))


func _molten_shell(sim: BattleSim, skill: BossSkillData) -> void:
	var targets := _with_spirits(sim, _drawn(sim, _heroes(sim)))
	_begin(sim, skill, targets)
	for target in targets:
		_hit(sim, skill, target)
	sim.add_mod(boss, "boss_skill:shell", {"taken": skill.value("taken")}, skill.value("turns"))


## Holds through the next planning; ties: the element played first.
func _seal_element(sim: BattleSim, skill: BossSkillData) -> void:
	var most := CardData.Element.NEUTRAL as int
	for element: int in _played:
		if most == CardData.Element.NEUTRAL or _played[element] > _played[most]:
			most = element
	if most == CardData.Element.NEUTRAL:
		_begin(sim, skill, [], NONE)
		return
	_begin(sim, skill, [], &"", {"element": most})
	sim.mult.sealed_element = most
	# Cards are played while planning, so it counts from the next planning on.
	_sealed_turn = sim.turn + int(skill.value("turns")) - 1


func _cold_grip(sim: BattleSim, skill: BossSkillData) -> void:
	var target := _drawn(sim, [_strongest(sim)] as Array[BattleUnit])[0]
	_begin(sim, skill, [target])
	_hit(sim, skill, target)
	if not target.is_commander and not sim.is_stopped(target):
		sim.stun(target, int(skill.value("turns")) * sim.turn_ticks())


func _last_toll(sim: BattleSim, skill: BossSkillData) -> void:
	var closed := sim.boss_rules.closed_hands() if sim.boss_rules != null else 0
	if closed <= 0:
		_begin(sim, skill, [], NONE)
		return
	var targets := _with_spirits(sim, _drawn(sim, _heroes(sim)))
	_begin(sim, skill, targets)
	for target in targets:
		_hit(sim, skill, target, closed)


func _kaleidoscope(sim: BattleSim, skill: BossSkillData) -> void:
	var at := CardData.ELEMENTS.find(sim.mult.last_element)
	if at < 0:
		_begin(sim, skill, [], NONE)
		return
	var element: int = CardData.ELEMENTS[(at + 1) % CardData.ELEMENTS.size()]
	_begin(sim, skill, [], &"", {"element": element})
	sim.mult.last_element = element


func _toxic_bloom(sim: BattleSim, skill: BossSkillData) -> void:
	var targets := _poisoned(sim)
	targets.append_array(SpiritRules.reached(sim, boss).filter(
		func(u: BattleUnit) -> bool: return u.get_status(BattleUnit.Status.POISON) > 0))
	_begin(sim, skill, _drawn(sim, targets), NONE if targets.is_empty() else &"")
	var drawn := sim.skill_rules.draws(boss)
	var most := 0
	for target in targets:
		var stacks := target.get_status(BattleUnit.Status.POISON)
		target.change_status(BattleUnit.Status.POISON, -stacks)
		sim._emit("status", {"target": target.id, "status": BattleUnit.STATUS_NAMES[BattleUnit.Status.POISON],
			"stacks": -stacks, "text": target.status_text()})
		var times := mini(stacks, int(skill.value("stacks")))
		if drawn:
			most = maxi(most, times)
		else:
			_hit(sim, skill, target, times)
	if most > 0:
		_hit(sim, skill, sim.commander, most) # Come at Me: one hit, the heaviest.


func _metamorphosis(sim: BattleSim, skill: BossSkillData) -> void:
	_begin(sim, skill, [boss])
	sim.add_mod(boss, "boss_skill:metamorphosis", {"speed": skill.value("attacks"), "taken": skill.value("taken")}, 0.0)


# ---------------------------------------------------------------- helpers

func _begin(sim: BattleSim, skill: BossSkillData, targets: Array, result: StringName = &"",
		extra: Dictionary = {}) -> void:
	var ids: Array[String] = []
	for unit: BattleUnit in targets:
		ids.append(unit.id)
	var event := {"unit": boss.id, "id": skill.id, "name": skill.display_name, "targets": ids, "result": result}
	event.merge(extra)
	sim._emit("boss_skill", event)


func _hit(sim: BattleSim, skill: BossSkillData, target: BattleUnit, times: int = 1) -> void:
	sim.deal_damage(boss, target, boss.attack * skill.value("power") / 100.0 * times)


## Whether it does something to your side now, so whether a Mirror Moon answers it.
func _harms(sim: BattleSim, skill: BossSkillData) -> bool:
	match skill.id:
		&"shatter_chain":
			return sim.mult.value() > skill.value("floor") + BattleSim.AIM_EPSILON
		&"seal_element":
			return not _played.is_empty()
		&"kaleidoscope":
			return sim.mult.last_element != CardData.Element.NEUTRAL
		&"eat_recipe":
			return true
	return not planned_hits(sim, skill).is_empty()


## Who the skill of this turn hits and how many times its power, for the player to see: [[unit, times]].
func planned_hits(sim: BattleSim, skill: BossSkillData) -> Array[Array]:
	var hits: Array[Array] = []
	match skill.id:
		&"duel", &"cold_grip":
			hits.append([_strongest(sim), 1])
		&"magma_breath":
			for unit in _nearest_row(sim):
				hits.append([unit, 1])
		&"molten_shell":
			for unit in _heroes(sim):
				hits.append([unit, 1])
		&"eat_recipe":
			for unit in (_heroes(sim) if sim.recipes.next_eaten() == &"" else ([] as Array[BattleUnit])):
				hits.append([unit, 1])
		&"last_toll":
			var closed := sim.boss_rules.closed_hands() if sim.boss_rules != null else 0
			for unit in (_heroes(sim) if closed > 0 else ([] as Array[BattleUnit])):
				hits.append([unit, closed])
		&"toxic_bloom":
			for unit in _poisoned(sim):
				hits.append([unit, mini(unit.get_status(BattleUnit.Status.POISON), int(skill.value("stacks")))])
	if hits.is_empty() or not sim.skill_rules.draws(boss):
		return hits
	var most := 0
	for hit in hits:
		most = maxi(most, hit[1])
	return [[sim.commander, most]]


## Whom a skill that reaches `targets` hits: You instead under Come at Me.
func _drawn(sim: BattleSim, targets: Array[BattleUnit]) -> Array[BattleUnit]:
	return sim.skill_rules.aimed_at(sim, boss, targets)


## `targets` of a skill that hits all your heroes, and the Spirits it reaches too.
func _with_spirits(sim: BattleSim, targets: Array[BattleUnit]) -> Array[BattleUnit]:
	return targets + SpiritRules.reached(sim, boss)


## The Spirits in the row of `heroes`; without a hero on the board, in the row of them nearest to the boss.
func _row_spirits(sim: BattleSim, heroes: Array[BattleUnit]) -> Array[BattleUnit]:
	var spirits := SpiritRules.reached(sim, boss)
	var on_board := heroes.filter(func(u: BattleUnit) -> bool: return not u.is_commander)
	var row := 1000
	for unit: BattleUnit in (spirits if on_board.is_empty() else on_board):
		row = mini(row, absi(unit.cell.y - boss.cell.y))
	spirits.assign(spirits.filter(func(u: BattleUnit) -> bool: return absi(u.cell.y - boss.cell.y) == row))
	return spirits


## You get no debuffs of a boss skill, unless you called it to you.
func _debuffable(sim: BattleSim, target: BattleUnit) -> bool:
	return not target.is_commander or sim.skill_rules.draws(boss)


## The heroes in the row nearest to the boss.
func _nearest_row(sim: BattleSim) -> Array[BattleUnit]:
	var targets := _heroes(sim)
	var row := 1000
	for unit in targets:
		if not unit.is_commander:
			row = mini(row, absi(unit.cell.y - boss.cell.y))
	targets.assign(targets.filter(func(u: BattleUnit) -> bool: return u.is_commander or absi(u.cell.y - boss.cell.y) == row))
	return targets


func _poisoned(sim: BattleSim) -> Array[BattleUnit]:
	var targets: Array[BattleUnit] = []
	for unit in sim.living(BattleSim.Team.PLAYER) + ([sim.commander] as Array[BattleUnit]):
		if sim.ban_rules != null and unit == sim.ban_rules.hostage:
			continue
		if unit.get_status(BattleUnit.Status.POISON) > 0:
			targets.append(unit)
	return targets


## Every hero; You when there is none.
func _heroes(sim: BattleSim) -> Array[BattleUnit]:
	var heroes := sim.living(BattleSim.Team.PLAYER)
	if sim.ban_rules != null:
		heroes = sim.ban_rules.seen_by_enemies(heroes)
	if heroes.is_empty():
		heroes = [sim.commander]
	return heroes


## The highest attack, the first of equals.
func _strongest(sim: BattleSim) -> BattleUnit:
	var best: BattleUnit = null
	for unit in _heroes(sim):
		if best == null or unit.attack > best.attack:
			best = unit
	return best
