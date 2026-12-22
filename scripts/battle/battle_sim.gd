class_name BattleSim
extends RefCounted
## Pure battle logic on a 7x10 board, advanced in fixed ticks (10 per second).
## No nodes and a seeded RNG: the same setup, seed and spell timings give the same fight.
## The battle screen calls step() as time passes and plays the returned events.
##
## Rows 0-4 are the enemy side (row 4 is their front), rows 5-9 are the player side
## (row 5 is the front). When no heroes are left, enemies hit the player directly.

enum Team { PLAYER, ENEMY }

const TICKS_PER_SECOND := 10
const BOARD_WIDTH := 7
const BOARD_HEIGHT := 10
const PLAYER_FIRST_ROW := 5
## Ticks after a stun ends during which the unit cannot be stunned again.
const STUN_IMMUNITY_TICKS := 20

var rules: GameRules
var units: Array[BattleUnit] = [] ## Heroes and enemies on the board.
var commander: BattleUnit ## The player. Not on the board.
## Curse cards enemies added to your deck this fight.
var added_curses: Array[CardData] = []
var relics: Array[RelicData] = []
## Skill combos (from data/combos), set before heroes are built. Static so every sim
## shares the loaded list; ContentLibrary fills it.
static var combos: Array[SkillComboData] = []
var tick: int = 0
var finished: bool = false
var winner: String = ""
var rng := RandomNumberGenerator.new()
## Spells played, with their tick, so a fight can be replayed exactly.
var command_log: Array[Dictionary] = []

var _events: Array[Dictionary] = []
var _current_element: int = -1
## Unit whose effect is being applied: gets credit for statuses, healing and block.
var _caster: BattleUnit = null
## True while an ability, skill or spell resolves: its damage is magic damage.
var _magic: bool = false
## Kind of the encounter being fought; picks the enemy HP factor.
var _encounter_kind: EncounterData.Kind = EncounterData.Kind.NORMAL


## heroes: Array of {"card": CardInstance, "cell": Vector2i}.
func _init(p_rules: GameRules, player_hp: int, player_max_hp: int, heroes: Array, encounter: EncounterData,
		floor_number: int, p_relics: Array[RelicData], seed_value: int, act: int = 1) -> void:
	rules = p_rules
	relics = p_relics
	rng.seed = seed_value
	commander = BattleUnit.new()
	commander.id = "player"
	commander.display_name = "You"
	commander.is_commander = true
	commander.team = Team.PLAYER
	commander.max_hp = player_max_hp
	commander.hp = player_hp
	for entry in heroes:
		var card: CardInstance = entry["card"]
		var unit := _make_unit(card.data.unit, card.level, Team.PLAYER, entry["cell"], 1.0)
		unit.card = card
		for item in card.items:
			_apply_item(unit, item)
			for perk in item.perks:
				perk.apply_to_unit(unit)
		for perk in card.perks:
			perk.apply_to_unit(unit)
		_add_skills(unit, card)
		if _zone_of(unit.cell) == card.data.unit.preferred_zone:
			unit.attack = int(round(unit.attack * (1.0 + rules.zone_bonus)))
		for relic in relics:
			for effect in relic.effects:
				if effect != null:
					effect.apply_to_hero(unit)
		# Damage taken in earlier fights stays until a campfire or well heals it.
		unit.hp = maxi(int(round(unit.max_hp * (1.0 - card.wound))), 1)
		units.append(unit)
	var scaling := enemy_scaling(rules, floor_number, act)
	_encounter_kind = encounter.kind
	var taken: Dictionary = {}
	for slot in encounter.enemies:
		if slot != null and slot.unit != null:
			units.append(_make_unit(slot.unit, slot.level, Team.ENEMY, slot.cell, scaling))
			taken[slot.cell] = true
	_add_reinforcements(encounter, act, scaling, taken)
	if encounter.kind == EncounterData.Kind.ELITE:
		_make_curse_leader()
	elif encounter.kind == EncounterData.Kind.BOSS:
		_mark_bosses()
	for i in units.size():
		units[i].id = "%s_%d" % ["hero" if units[i].team == Team.PLAYER else "enemy", i]


## Active skills: every pair of different elements with a matching combo fuses into it.
## A hero without an ability of its own gets a mana bar for its skills.
func _add_skills(unit: BattleUnit, card: CardInstance) -> void:
	var remaining: Array[CardInstance] = []
	for skill in card.skills:
		if not skill.data.is_passive():
			remaining.append(skill)
	if remaining.is_empty():
		return
	var index := 0
	while index < remaining.size():
		var a := remaining[index]
		var fused := false
		for b: CardInstance in remaining.slice(index + 1):
			var combo := _combo_for(a, b)
			if combo == null:
				continue
			unit.skill_casts.append({"name": combo.display_name, "effects": combo.effects, "level": mini(a.level, b.level),
				"element": combo.element_a, "fx": String(SkillComboData.Fx.keys()[combo.fx]).to_lower(), "combo": true,
				"mana": combo.mana})
			remaining.erase(a)
			remaining.erase(b)
			fused = true
			break
		if not fused:
			index += 1
	for skill in remaining:
		unit.skill_casts.append({"name": skill.data.display_name, "effects": skill.data.effects, "level": skill.level,
			"element": skill.data.element, "fx": String(CardData.Element.keys()[skill.data.element]).to_lower(), "combo": false,
			"mana": skill.data.skill_mana})
	if unit.max_mana <= 0:
		var mana := 999
		for cast in unit.skill_casts:
			mana = mini(mana, cast["mana"])
		unit.max_mana = mana
		unit.ability_name = unit.skill_casts[0]["name"]


func _combo_for(a: CardInstance, b: CardInstance) -> SkillComboData:
	if a.data.element == b.data.element:
		return null
	for combo: SkillComboData in combos:
		if combo.matches(a.data.element, b.data.element):
			return combo
	return null


## Enemy stat multiplier: grows per floor and per act; in the Eternal (after the last act)
## every act multiplies it again, so the endless mode keeps getting harder.
static func enemy_scaling(p_rules: GameRules, floor_number: int, act: int) -> float:
	var scaling := 1.0 + p_rules.enemy_scaling_per_floor * maxi(floor_number - 1, 0) \
		+ p_rules.enemy_scaling_per_act * maxi(act - 1, 0)
	var eternal_acts := act - p_rules.bosses_per_act.size()
	if eternal_acts > 0:
		scaling *= pow(p_rules.eternal_scaling, eternal_acts)
	return scaling


## From act 2 on, normal and elite fights bring extra enemies (copies of the encounter's
## units) so the board fills up as the run goes on.
func _add_reinforcements(encounter: EncounterData, act: int, scaling: float, taken: Dictionary) -> void:
	if encounter.kind == EncounterData.Kind.BOSS or act <= 1:
		return
	var pool: Array[EncounterSlot] = []
	for slot in encounter.enemies:
		if slot != null and slot.unit != null:
			pool.append(slot)
	if pool.is_empty():
		return
	var extra := mini((act - 1) * rules.reinforcements_per_act, 8)
	for i in extra:
		var slot := pool[rng.randi_range(0, pool.size() - 1)]
		var cell := Vector2i(-1, -1)
		for attempt in 30:
			var candidate := Vector2i(rng.randi_range(0, BOARD_WIDTH - 1), rng.randi_range(0, PLAYER_FIRST_ROW - 1))
			if not taken.has(candidate):
				cell = candidate
				break
		if cell == Vector2i(-1, -1):
			return
		taken[cell] = true
		units.append(_make_unit(slot.unit, slot.level, Team.ENEMY, cell, scaling))


## The toughest enemy of an elite fight curses the player when its mana is full.
## Kill it first to avoid the curse.
func _make_curse_leader() -> void:
	var leader: BattleUnit = null
	for unit in units:
		if unit.team == Team.ENEMY and (leader == null or unit.max_hp > leader.max_hp):
			leader = unit
	if leader == null:
		return
	leader.casts_curse = true
	leader.max_mana = rules.elite_curse_mana
	leader.ability_name = "Curse"
	leader.display_name += " (Curser)"


## The toughest enemy type of a boss fight is the boss.
func _mark_bosses() -> void:
	var toughest: UnitData = null
	for unit in units:
		if unit.team == Team.ENEMY and (toughest == null or unit.data.max_hp > toughest.max_hp):
			toughest = unit.data
	for unit in units:
		unit.is_boss = unit.team == Team.ENEMY and unit.data == toughest


func _make_unit(data: UnitData, level: int, team: Team, cell: Vector2i, scaling: float) -> BattleUnit:
	var unit := BattleUnit.new()
	unit.data = data
	unit.team = team
	unit.display_name = data.display_name
	unit.element = data.element
	unit.level = level
	unit.cell = cell
	var mult := rules.level_multiplier(level) * scaling
	var hp_mult := mult
	var attack_mult := mult
	if team == Team.ENEMY:
		hp_mult *= _enemy_hp_factor()
		attack_mult *= _enemy_attack_factor()
	unit.max_hp = int(round(data.max_hp * hp_mult))
	unit.hp = unit.max_hp
	unit.attack = int(round(data.attack * attack_mult))
	unit.attack_ticks = maxi(int(round(data.attack_interval * rules.attack_tempo * TICKS_PER_SECOND)), 1)
	unit.move_ticks = maxi(int(round(data.move_interval * rules.move_tempo * TICKS_PER_SECOND)), 1)
	unit.attack_range = data.attack_range
	unit.on_hit_effects = data.on_hit_effects.duplicate()
	unit.crit_chance = data.crit_chance
	unit.magic_power = data.magic_power
	unit.armor = data.armor
	unit.magic_resist = data.magic_resist
	for element: CardData.Element in [CardData.Element.WATER, CardData.Element.NATURE, CardData.Element.FIRE, CardData.Element.SHADOW]:
		var resist := data.resist_for(element, rules.own_element_resist)
		if resist != 0:
			unit.resists[element] = resist
	if data.has_ability():
		unit.max_mana = data.ability_mana
		unit.ability_name = data.ability_name
		unit.ability_effects = data.ability_effects.duplicate()
	return unit


func _enemy_hp_factor() -> float:
	match _encounter_kind:
		EncounterData.Kind.ELITE:
			return rules.elite_hp_factor
		EncounterData.Kind.BOSS:
			return rules.boss_hp_factor
	return rules.enemy_hp_factor


func _enemy_attack_factor() -> float:
	match _encounter_kind:
		EncounterData.Kind.ELITE:
			return rules.elite_attack_factor
		EncounterData.Kind.BOSS:
			return rules.boss_attack_factor
	return rules.enemy_attack_factor


func _apply_item(unit: BattleUnit, item: CardInstance) -> void:
	var data := item.data
	unit.attack += data.bonus_attack * item.level
	unit.item_attack += data.bonus_attack * item.level
	unit.max_hp += data.bonus_hp * item.level
	unit.hp = unit.max_hp
	if data.bonus_attack_speed != 0:
		var factor := maxf(1.0 - data.bonus_attack_speed * item.level / 100.0, 0.2)
		unit.attack_ticks = maxi(int(round(unit.attack_ticks * factor)), 1)
	unit.crit_chance += data.bonus_crit * item.level
	unit.magic_power += data.bonus_magic * item.level
	if data.every_n_attacks > 0:
		var stun_seconds := 0.0
		if data.nth_attack_stun > 0.0:
			stun_seconds = data.nth_attack_stun + data.nth_attack_stun_per_level * (item.level - 1)
		unit.nth_attacks.append({"every": data.every_n_attacks, "damage": data.nth_attack_damage * item.level,
			"stun_ticks": int(round(stun_seconds * TICKS_PER_SECOND)), "element": data.element, "count": 0})
	for effect in data.item_on_hit_effects:
		if effect != null:
			unit.item_on_hit.append({"effect": effect, "level": item.level, "element": data.element})


static func zone_of_row(row: int) -> UnitData.Zone:
	var depth := row - PLAYER_FIRST_ROW
	if depth <= 1:
		return UnitData.Zone.FRONT
	if depth == 2:
		return UnitData.Zone.MIDDLE
	return UnitData.Zone.BACK


func _zone_of(cell: Vector2i) -> UnitData.Zone:
	return zone_of_row(cell.y)


# ---------------------------------------------------------------- running

## Call once before the first step(). Applies relic start effects.
func start() -> Array[Dictionary]:
	_emit("battle_start", {})
	for relic in relics:
		for effect in relic.effects:
			if effect != null:
				effect.on_battle_start(self)
	return _take_events()


## Advances one tick (0.1 s). Returns what happened in this tick.
func step() -> Array[Dictionary]:
	if finished:
		return []
	tick += 1
	if tick % TICKS_PER_SECOND == 0:
		for unit in _all_living():
			_tick_statuses(unit)
	for unit in units:
		if unit.is_alive() and not finished:
			_act(unit)
	if not finished:
		_overtime()
		if rules.energy_regen_seconds > 0 and tick % (rules.energy_regen_seconds * TICKS_PER_SECOND) == 0:
			_emit("energy_regen", {"amount": 1})
	_check_end()
	return _take_events()


## Runs until the end without spells. Used by tests and balance reports.
func run_to_end() -> String:
	start()
	while not finished:
		step()
	return winner


## Plays a spell card now. Returns false if the battle is over.
func play_spell(card: CardInstance) -> bool:
	if finished:
		return false
	command_log.append({"tick": tick, "card": String(card.data.id), "level": card.level})
	_emit("spell", {"name": card.get_display_name(), "card_id": String(card.data.id)})
	_current_element = card.data.element
	_magic = true
	_caster = commander
	for _cast in 1 + card.perk_bonus(&"spell_echo"):
		for effect in card.data.effects:
			if effect != null:
				effect.apply(self, commander, card.effect_level() - 1)
	for perk in card.perks:
		for effect in perk.cast_effects:
			if effect != null:
				effect.apply(self, commander, 0)
	_caster = null
	_magic = false
	_current_element = -1
	_check_end()
	return true


## A curse card was drawn: its effects hit your side. Source is the player.
func trigger_curse(card: CardInstance) -> void:
	if finished:
		return
	command_log.append({"tick": tick, "card": String(card.data.id), "level": card.level})
	_emit("curse", {"name": card.get_display_name(), "card_id": String(card.data.id)})
	_caster = commander
	for effect in card.data.effects:
		if effect != null:
			effect.apply(self, commander, 0)
	_caster = null
	_check_end()


func take_events() -> Array[Dictionary]:
	return _take_events()


func _act(unit: BattleUnit) -> void:
	if unit.stun_ticks > 0:
		# Cooldowns stand still while stunned.
		unit.stun_ticks -= 1
		if unit.stun_ticks == 0:
			_end_stun(unit)
		return
	unit.stun_immune_ticks = maxi(unit.stun_immune_ticks - 1, 0)
	unit.attack_cooldown -= 1
	unit.move_cooldown -= 1
	if unit.target == null or not unit.target.is_alive():
		unit.target = _find_target(unit)
	var foe := unit.target
	if foe == null:
		# No heroes left: enemies hit the player directly.
		if unit.team == Team.ENEMY and unit.attack_cooldown <= 0:
			unit.attack_cooldown = unit.attack_ticks
			_attack(unit, commander)
		return
	if _distance(unit.cell, foe.cell) <= unit.attack_range:
		if unit.attack_cooldown <= 0:
			unit.attack_cooldown = unit.attack_ticks
			_attack(unit, foe)
	elif unit.move_cooldown <= 0:
		unit.move_cooldown = unit.move_ticks
		_move_towards(unit, foe.cell)


## After overtime starts, every living enemy chips the player each second.
func _overtime() -> void:
	if tick < rules.overtime_seconds * TICKS_PER_SECOND or tick % TICKS_PER_SECOND != 0:
		return
	if tick == rules.overtime_seconds * TICKS_PER_SECOND:
		_emit("overtime", {})
	for unit in living(Team.ENEMY):
		lose_hp(commander, maxi(unit.attack / 3, 1), "Overtime", unit)


func _attack(unit: BattleUnit, foe: BattleUnit) -> void:
	_emit("attack", {"unit": unit.id, "target": foe.id})
	var disarmed := unit.get_status(BattleUnit.Status.DISARM) > 0
	deal_damage(unit, foe, unit.attack - (unit.item_attack if disarmed else 0), true)
	if foe.is_alive() or foe.is_commander:
		_caster = unit
		for effect in unit.on_hit_effects:
			if effect != null:
				effect.apply(self, unit, unit.level - 1, foe)
		if not disarmed:
			for entry in unit.item_on_hit:
				_current_element = entry["element"]
				(entry["effect"] as Effect).apply(self, unit, entry["level"] - 1, foe)
			_current_element = -1
		_caster = null
	_count_attack(unit, foe, disarmed)
	if foe.is_alive():
		gain_mana(foe, rules.mana_per_hit)
	if unit.is_alive():
		gain_mana(unit, rules.mana_per_attack)


## Hit-count passives: every Nth basic attack adds its bonus (not while disarmed).
func _count_attack(unit: BattleUnit, foe: BattleUnit, disarmed: bool) -> void:
	for passive in unit.nth_attacks:
		passive["count"] += 1
		if passive["count"] % int(passive["every"]) != 0 or disarmed or not foe.is_alive():
			continue
		if passive["damage"] > 0:
			_current_element = passive["element"]
			deal_damage(unit, foe, passive["damage"])
			_current_element = -1
		if passive["stun_ticks"] > 0:
			stun(foe, passive["stun_ticks"])


## Stuns for a number of ticks (bosses: half). Ignored while stunned or just recovered,
## and on the player.
func stun(target: BattleUnit, ticks: int) -> void:
	if finished or not target.is_alive() or target.is_commander or target.stun_ticks > 0 or target.stun_immune_ticks > 0:
		return
	if target.is_boss:
		ticks = int(round(ticks / 2.0))
	if ticks <= 0:
		return
	target.stun_ticks = ticks
	var seconds := ceili(ticks / float(TICKS_PER_SECOND))
	target.statuses[BattleUnit.Status.STUN] = seconds
	_emit("status", {"target": target.id, "status": BattleUnit.STATUS_NAMES[BattleUnit.Status.STUN], "stacks": seconds,
		"text": target.status_text()})


func _end_stun(unit: BattleUnit) -> void:
	var seconds := unit.get_status(BattleUnit.Status.STUN)
	unit.statuses.erase(BattleUnit.Status.STUN)
	unit.stun_immune_ticks = STUN_IMMUNITY_TICKS
	_emit("status", {"target": unit.id, "status": BattleUnit.STATUS_NAMES[BattleUnit.Status.STUN], "stacks": -seconds,
		"text": unit.status_text()})


## Adds mana; a full bar casts the unit's ability (or the elite curse).
func gain_mana(unit: BattleUnit, amount: int) -> void:
	if unit.max_mana <= 0 or finished or unit.stun_ticks > 0 or unit.get_status(BattleUnit.Status.SILENCE) > 0:
		return
	unit.mana = mini(unit.mana + amount, unit.max_mana)
	_emit("mana", {"unit": unit.id, "mana": unit.mana, "max_mana": unit.max_mana})
	if unit.mana < unit.max_mana:
		return
	unit.mana = 0
	if unit.casts_curse:
		# Once per fight: the bar stays empty afterwards.
		unit.max_mana = 0
		_emit("elite_curse", {"unit": unit.id, "name": unit.display_name})
		return
	if not unit.ability_effects.is_empty():
		_emit("ability", {"unit": unit.id, "name": unit.ability_name})
		_magic = true
		_caster = unit
		for effect in unit.ability_effects:
			if effect != null:
				effect.apply(self, unit, unit.level - 1, unit.target)
		_caster = null
		_magic = false
	for cast in unit.skill_casts:
		if finished:
			break
		var aoe := false
		var allies := false
		for effect: Effect in cast["effects"]:
			if effect != null:
				aoe = aoe or effect.target == Effect.Target.ALL_ENEMIES
				allies = allies or effect.target == Effect.Target.ALL_ALLIES or effect.target == Effect.Target.WEAKEST_ALLY
		_emit("skill", {"unit": unit.id, "name": cast["name"], "fx": cast["fx"], "combo": cast["combo"], "aoe": aoe,
			"allies": allies, "target": unit.target.id if unit.target != null else ""})
		_current_element = cast["element"]
		_magic = true
		_caster = unit
		for effect: Effect in cast["effects"]:
			if effect != null:
				effect.apply(self, unit, cast["level"] - 1, unit.target)
		_caster = null
		_magic = false
		_current_element = -1
	_check_end()


## An affliction picked up mid-fight takes effect right away.
func apply_affliction(affliction: RelicData) -> void:
	for effect in affliction.effects:
		if effect != null:
			effect.on_battle_start(self)


func _find_target(unit: BattleUnit) -> BattleUnit:
	var best: BattleUnit = null
	var best_distance := 999
	for other in units:
		if other.team == unit.team or not other.is_alive():
			continue
		var d := _distance(unit.cell, other.cell)
		if d < best_distance:
			best = other
			best_distance = d
	return best


func _move_towards(unit: BattleUnit, goal: Vector2i) -> void:
	var best := unit.cell
	var best_score := _distance(unit.cell, goal) * 100 + _distance_sq(unit.cell, goal)
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if dx == 0 and dy == 0:
				continue
			var cell := unit.cell + Vector2i(dx, dy)
			if not is_on_board(cell) or unit_at(cell) != null:
				continue
			var score := _distance(cell, goal) * 100 + _distance_sq(cell, goal)
			if score < best_score:
				best = cell
				best_score = score
	if best != unit.cell:
		unit.cell = best
		_emit("move", {"unit": unit.id, "cell": best})


func _tick_statuses(unit: BattleUnit) -> void:
	# The player is hit softer than heroes, also by damage over time.
	var factor := rules.player_damage_factor if unit.is_commander else 1.0
	var burn := unit.get_status(BattleUnit.Status.BURN)
	if burn > 0:
		lose_hp(unit, maxi(int(round(burn * factor)), 1), "Burn", _status_source(unit, BattleUnit.Status.BURN))
		unit.change_status(BattleUnit.Status.BURN, -1)
	var poison := unit.get_status(BattleUnit.Status.POISON)
	if poison > 0 and unit.is_alive():
		lose_hp(unit, maxi(int(round(poison * factor)), 1), "Poison", _status_source(unit, BattleUnit.Status.POISON))
		unit.change_status(BattleUnit.Status.POISON, -1)
	var regen := unit.get_status(BattleUnit.Status.REGEN)
	if regen > 0 and unit.is_alive():
		heal(unit, regen, _status_source(unit, BattleUnit.Status.REGEN))
		unit.change_status(BattleUnit.Status.REGEN, -1)
	for timed in [BattleUnit.Status.WEAK, BattleUnit.Status.SILENCE, BattleUnit.Status.DISARM]:
		if unit.get_status(timed) > 0:
			unit.change_status(timed, -1)


func _check_end() -> void:
	if finished:
		return
	if not commander.is_alive():
		_finish("enemies")
	elif living(Team.ENEMY).is_empty():
		_finish("player")
	elif tick >= rules.max_battle_seconds * TICKS_PER_SECOND:
		_finish("enemies")


func _finish(p_winner: String) -> void:
	finished = true
	winner = p_winner
	# Break unit -> target references so the units can be freed.
	for unit in units:
		unit.target = null
	_emit("battle_end", {"winner": winner, "player_hp": commander.hp, "seconds": tick / float(TICKS_PER_SECOND)})


# ---------------------------------------------------------------- fight stats

## Totals per unit of one side, highest damage first; the player's side includes "You".
## Valid at any tick, also after the fight.
func team_stats(team: Team = Team.PLAYER) -> Array[Dictionary]:
	var side: Array[BattleUnit] = []
	for unit in units:
		if unit.team == team:
			side.append(unit)
	if team == Team.PLAYER:
		side.append(commander)
	var order := range(side.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var first: int = side[a].stats["damage"]
		var second: int = side[b].stats["damage"]
		return first > second or (first == second and a < b))
	var rows: Array[Dictionary] = []
	for i: int in order:
		var unit := side[i]
		rows.append({"unit": unit, "name": unit.display_name, "damage": unit.stats["damage"], "taken": unit.stats["taken"],
			"healing": unit.stats["healing"], "blocked": unit.stats["blocked"], "shield": unit.stats["shield"],
			"kills": unit.stats["kills"], "alive": unit.is_alive()})
	return rows


## Who applied a status; null when nobody did (relics, perks).
func _status_source(unit: BattleUnit, status: BattleUnit.Status) -> BattleUnit:
	return find_unit(unit.status_sources.get(status, ""))


## Books removed HP + block. Uncredited damage to enemies counts for the player.
func _record_damage(source: BattleUnit, target: BattleUnit, removed: int) -> void:
	target.stats["taken"] += removed
	if source == null and target.team == Team.ENEMY:
		source = commander
	if source == null or source.team == target.team:
		return
	source.stats["damage"] += removed
	if removed > 0 and not target.is_alive():
		source.stats["kills"] += 1


# ---------------------------------------------------------------- API for effects

func get_targets(source: BattleUnit, target: Effect.Target, focus: BattleUnit = null) -> Array[BattleUnit]:
	var foe_team := Team.ENEMY if source.team == Team.PLAYER else Team.PLAYER
	var foes := living(foe_team)
	var allies := living(source.team)
	var result: Array[BattleUnit] = []
	match target:
		Effect.Target.ENEMY:
			if focus != null and focus.is_alive():
				result.append(focus)
			elif not foes.is_empty():
				result.append(_closest_to_source(source, foes))
		Effect.Target.RANDOM_ENEMY:
			if not foes.is_empty():
				result.append(foes[rng.randi_range(0, foes.size() - 1)])
		Effect.Target.ALL_ENEMIES:
			result = foes
		Effect.Target.SELF:
			if source.is_alive():
				result.append(source)
		Effect.Target.ALL_ALLIES:
			result = allies
		Effect.Target.WEAKEST_ALLY:
			var weakest: BattleUnit = null
			for unit in allies:
				if weakest == null or unit.hp * weakest.max_hp < weakest.hp * unit.max_hp:
					weakest = unit
			if weakest != null:
				result.append(weakest)
	# Enemies with no heroes in front of them target the player.
	if result.is_empty() and source.team == Team.ENEMY and target != Effect.Target.SELF and target != Effect.Target.ALL_ALLIES and target != Effect.Target.WEAKEST_ALLY:
		result.append(commander)
	return result


## Spells hit the enemy closest to your side; units hit the closest enemy to themselves.
func _closest_to_source(source: BattleUnit, candidates: Array[BattleUnit]) -> BattleUnit:
	var best := candidates[0]
	for unit in candidates:
		if source.is_commander:
			if unit.cell.y > best.cell.y or (unit.cell.y == best.cell.y and absi(unit.cell.x - 3) < absi(best.cell.x - 3)):
				best = unit
		elif _distance(source.cell, unit.cell) < _distance(source.cell, best.cell):
			best = unit
	return best


## `basic_attack` hits can crit. Damage is magic while an ability, skill or spell resolves
## (magic power vs magic resist), otherwise physical (armor). Elemental resists apply to both.
func deal_damage(source: BattleUnit, target: BattleUnit, amount: int, basic_attack: bool = false) -> void:
	if not target.is_alive():
		return
	var element: int = _current_element if _current_element >= 0 else source.element
	var damage := float(amount + source.get_status(BattleUnit.Status.STRENGTH))
	if source.get_status(BattleUnit.Status.WEAK) > 0:
		damage *= 0.75
	var crit := false
	if basic_attack and source.crit_chance > 0 and rng.randi_range(1, 100) <= source.crit_chance:
		crit = true
		damage *= rules.crit_multiplier
	if _magic:
		damage *= 1.0 + source.magic_power / 100.0
		damage *= _resist_factor(target.magic_resist)
	else:
		damage *= _resist_factor(target.armor)
	damage *= _resist_factor(target.resists.get(element, 0))
	if source.team == Team.PLAYER:
		for relic in relics:
			for effect in relic.effects:
				if effect != null:
					damage *= effect.damage_multiplier(element)
	if target.is_commander and source.team == Team.ENEMY:
		damage *= rules.player_damage_factor
	var total := maxi(int(round(damage)), 0)
	var blocked := mini(target.block, total)
	target.block -= blocked
	var hp_loss := total - blocked
	var hp_before := target.hp
	target.hp = maxi(target.hp - hp_loss, 0)
	target.stats["blocked"] += blocked
	_record_damage(source, target, blocked + hp_before - target.hp)
	_emit("damage", {"source": source.id, "target": target.id, "amount": hp_loss, "blocked": blocked,
		"hp": target.hp, "block": target.block, "element": element, "crit": crit})
	var thorns := target.get_status(BattleUnit.Status.THORNS)
	if thorns > 0 and source != target and not source.is_commander and source.is_alive():
		var thorns_source := _status_source(target, BattleUnit.Status.THORNS)
		lose_hp(source, thorns, "Thorns", thorns_source if thorns_source != null else target)
	if not target.is_alive():
		_emit("died", {"unit": target.id})
		_check_end()


func _resist_factor(percent: int) -> float:
	return 1.0 - clampi(percent, -50, rules.max_resist) / 100.0


## HP loss that ignores block (Burn, Poison, Thorns).
func lose_hp(target: BattleUnit, amount: int, cause: String, source: BattleUnit = null) -> void:
	if not target.is_alive():
		return
	var hp_before := target.hp
	target.hp = maxi(target.hp - amount, 0)
	_record_damage(source, target, hp_before - target.hp)
	_emit("lose_hp", {"target": target.id, "amount": amount, "cause": cause, "hp": target.hp})
	if not target.is_alive():
		_emit("died", {"unit": target.id})
		_check_end()


func gain_block(target: BattleUnit, amount: int) -> void:
	target.block += amount
	(_caster if _caster != null else target).stats["shield"] += amount
	_emit("block", {"target": target.id, "amount": amount, "block": target.block})


func heal(target: BattleUnit, amount: int, source: BattleUnit = null) -> void:
	var before := target.hp
	target.hp = mini(target.hp + amount, target.max_hp)
	if source == null:
		source = _caster if _caster != null else target
	source.stats["healing"] += target.hp - before
	_emit("heal", {"target": target.id, "amount": target.hp - before, "hp": target.hp})


func add_status(target: BattleUnit, status: BattleUnit.Status, stacks: int) -> void:
	if status == BattleUnit.Status.STUN:
		stun(target, stacks * TICKS_PER_SECOND)
		return
	target.change_status(status, stacks)
	if stacks > 0:
		if _caster != null:
			target.status_sources[status] = _caster.id
		else:
			target.status_sources.erase(status)
	_emit("status", {"target": target.id, "status": BattleUnit.STATUS_NAMES[status], "stacks": stacks,
		"text": target.status_text()})


## Enemy effect: a curse card goes into the player's deck (RunState adds it after the
## event; the sim only records it so headless runs can see it too).
func add_curse_card(curse: CardData) -> void:
	if added_curses.size() >= rules.max_curses_per_fight:
		return
	added_curses.append(curse)
	_emit("add_curse", {"card_id": String(curse.id), "name": curse.display_name})


## Asks the battle screen to draw cards (the sim does not own the hand).
func request_draw(count: int) -> void:
	_emit("draw_request", {"count": count})


func request_energy(amount: int) -> void:
	_emit("energy_request", {"amount": amount})


# ---------------------------------------------------------------- helpers

func living(team: Team) -> Array[BattleUnit]:
	var alive: Array[BattleUnit] = []
	for unit in units:
		if unit.team == team and unit.is_alive():
			alive.append(unit)
	return alive


func _all_living() -> Array[BattleUnit]:
	var alive: Array[BattleUnit] = []
	for unit in units:
		if unit.is_alive():
			alive.append(unit)
	if commander.is_alive():
		alive.append(commander)
	return alive


func unit_at(cell: Vector2i) -> BattleUnit:
	for unit in units:
		if unit.is_alive() and unit.cell == cell:
			return unit
	return null


func find_unit(unit_id: String) -> BattleUnit:
	if unit_id == "player":
		return commander
	for unit in units:
		if unit.id == unit_id:
			return unit
	return null


static func is_on_board(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < BOARD_WIDTH and cell.y >= 0 and cell.y < BOARD_HEIGHT


static func is_player_cell(cell: Vector2i) -> bool:
	return is_on_board(cell) and cell.y >= PLAYER_FIRST_ROW


static func _distance(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


static func _distance_sq(a: Vector2i, b: Vector2i) -> int:
	return (a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y)


func _emit(type: String, data: Dictionary) -> void:
	data["type"] = type
	data["tick"] = tick
	_events.append(data)


func _take_events() -> Array[Dictionary]:
	var out := _events
	_events = []
	return out
