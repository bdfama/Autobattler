class_name UltimateRules
extends RefCounted
## The ultimate of the Player: its meter (0..FULL, filled by what you do, PlayerClassData.ultimate_gains) and
## the four ultimates (PlayerSkillEffect). `stage` 0..3 = bosses beaten: every stage adds an effect.
## The same code does the damage preview: `dry` is null in a fight and the `hits` of DamagePreview in a dry run.
## No rng. Events `ultimate` {id, stage, name}, `ultimate_hit` {step, kind, targets, source}, `ultimate_end` {id},
## `ultimate_charge` {value, gain}, `undying` {unit}.

const FULL := 100.0
const STAGES := 3
const LEGION_KEY := "ultimate:legion"
const NOBODY := -1

var charge: float = 0.0
## What fills the meter: hero_skill, kill, card, detonate -> points.
var gains: Dictionary = {}
## Cards and skill cards played this fight, without your own skills.
var cards: int = 0

var _index: int = NOBODY
## What was gained this turn (GameRules.ultimate_turn_cap).
var _gained: float = 0.0
## The ultimate that resolves now, or null: what it does fills nothing.
var _playing: CardData
var _step: int = 0
## Last turn in which You, or all of your side, can't die.
var _you_until: int = 0
var _team_until: int = 0
var _saved: Array[BattleUnit] = []
## Abyssal Oath: HP that comes back when it kills, and the enemies dead before it.
var _refund: int = 0
var _dead_before: int = 0


static func stage_of(level: int) -> int:
	return clampi(level - 1, 0, STAGES)


# ---------------------------------------------------------------- the meter

func setup(skills: Array[CardInstance], start_charge: float) -> void:
	_index = NOBODY
	gains = {}
	for i in skills.size():
		if skills[i].data.ultimate and _index == NOBODY:
			_index = i
			gains = PlayerClassData.gains_for(skills[i].data)
	charge = clampf(start_charge, 0.0, FULL)


func is_full() -> bool:
	return charge >= FULL - 0.001


## Something that fills the meter happened (a key of `gains`).
func gain(sim: BattleSim, what: StringName) -> void:
	if _index == NOBODY or _playing != null:
		return
	var amount := minf(float(gains.get(String(what), 0.0)), sim.rules.ultimate_turn_cap - _gained)
	if amount > 0.0:
		_gained += amount
		fill(sim, amount)


## Fills the meter whatever the turn already gave.
func fill(sim: BattleSim, amount: float) -> void:
	if _index == NOBODY or is_full() or amount <= 0.0:
		return
	var before := charge
	charge = minf(charge + amount, FULL)
	if is_full():
		charge = FULL
	sim._emit("ultimate_charge", {"value": charge, "gain": charge - before})
	if is_full():
		sim._emit("player_skill_ready", {"index": _index})


func on_enemy_died(sim: BattleSim, unit: BattleUnit) -> void:
	if not unit.flags.has(TrickRules.BOMB):
		gain(sim, &"kill")


## A card of the hand or the skill card of a hero.
func on_played(sim: BattleSim, what: StringName, type: int) -> void:
	cards += 1
	gain(sim, what)
	if type == CardData.ComboType.DETONATE:
		gain(sim, &"detonate")


func on_turn_end() -> void:
	_gained = 0.0
	_saved.clear()


# ---------------------------------------------------------------- can't die

func undying(sim: BattleSim, unit: BattleUnit) -> bool:
	if unit.is_commander:
		return sim.turn <= maxi(_you_until, _team_until)
	return unit.team == BattleSim.Team.PLAYER and not unit.summoned and not unit.companion and not unit.is_totem() \
		and sim.turn <= _team_until


## `unit` would have died now.
func note_save(sim: BattleSim, unit: BattleUnit) -> void:
	if undying(sim, unit) and not _saved.has(unit):
		_saved.append(unit)
		sim._emit("undying", {"unit": unit.id})


# ---------------------------------------------------------------- playing one

func begin(sim: BattleSim, card: CardInstance) -> void:
	charge = 0.0
	_playing = card.data
	_step = 0
	sim._emit("ultimate", {"id": card.data.id, "stage": stage_of(card.level), "name": card.data.display_name})


## Everything of it happened; also called when it ends the fight.
func end(sim: BattleSim) -> void:
	_give_back(sim)
	if _playing == null:
		return
	var id := _playing.id
	_playing = null
	sim._emit("ultimate_end", {"id": id})


func resolve(sim: BattleSim, effect: PlayerSkillEffect, level: int) -> void:
	_run(sim, effect, level, null)


## What it would do to the enemies now, into `hits` (DamagePreview).
func preview(sim: BattleSim, effect: PlayerSkillEffect, level: int, hits: Dictionary) -> void:
	_run(sim, effect, level, hits)


func _run(sim: BattleSim, effect: PlayerSkillEffect, level: int, dry: Variant) -> void:
	var stage := clampi(level, 0, STAGES)
	match effect.mode:
		PlayerSkillEffect.Mode.DRAGONFALL:
			_dragonfall(sim, effect, level, stage, dry)
		PlayerSkillEffect.Mode.LEGION:
			_legion(sim, effect, level, stage, dry)
		PlayerSkillEffect.Mode.STARFALL:
			_starfall(sim, effect, level, stage, dry)
		PlayerSkillEffect.Mode.OATH:
			_oath(sim, effect, level, stage, dry)


# ---------------------------------------------------------------- Dragonfall

func _dragonfall(sim: BattleSim, effect: PlayerSkillEffect, level: int, stage: int, dry: Variant) -> void:
	var dead := sim.counts.enemy_deaths
	for _time in int(effect.at("times")) if stage >= 3 else 1:
		_blow(sim, effect.at("damage", level), &"blow", dry)
		if stage >= 1:
			_execute(sim, effect.at("execute"), dry)
		for hero in _heroes(sim):
			var target := _fullest(sim)
			if target == null or sim.finished:
				break
			_tell(sim, &"hero", [target], hero, dry)
			_hit(sim, hero, target, hero.attack * effect.at("attack") / 100.0, dry)
	if stage < 2 or dry != null:
		return
	for _kill in sim.counts.enemy_deaths - dead:
		var hero := PlayerSkillRules.most_missing(sim.skill_rules.callable_heroes(sim))
		if hero == null or sim.finished:
			break
		sim.skill_rules.ready_skill(sim, hero)


## Enemies at or under `percent` of their HP die, but no bosses and nobody whose Block stopped the blow.
func _execute(sim: BattleSim, percent: float, dry: Variant) -> void:
	var doomed: Array[BattleUnit] = []
	doomed.assign(_foes(sim).filter(func(u: BattleUnit) -> bool:
		return not u.is_boss and not sim.is_stopped(u) and u.hp <= u.max_hp * percent / 100.0))
	if doomed.is_empty() or sim.finished:
		return
	_tell(sim, &"execute", doomed, sim.commander, dry)
	for foe in doomed:
		if dry == null:
			sim.lose_hp(foe, foe.hp, "Execute", sim.commander, false)
		else:
			var hit: Dictionary = dry.get(foe.id, {"unit": foe, "hp": foe.hp, "damage": 0, "effect": 0})
			hit["damage"] += foe.hp
			foe.hp = sim._hp_floor(foe)
			dry[foe.id] = hit


# ---------------------------------------------------------------- Rise, My Legion

func _legion(sim: BattleSim, effect: PlayerSkillEffect, level: int, stage: int, dry: Variant) -> void:
	if dry == null:
		_raise(sim, effect, stage)
		_team_until = sim.turn + (int(effect.at("more_turns")) if stage >= 3 else 0)
		if stage >= 2:
			for hero in _heroes(sim):
				sim.add_mod(hero, LEGION_KEY, {"speed": effect.at("attacks")}, 0.0)
	_blow(sim, effect.at("damage", level), &"blow", dry)


func _raise(sim: BattleSim, effect: PlayerSkillEffect, stage: int) -> void:
	var fallen := sim._fallen.filter(func(u: BattleUnit) -> bool: return not u.is_alive())
	if fallen.is_empty():
		return
	_tell(sim, &"rise", fallen, sim.commander, null)
	while true:
		var hero := sim.revive(BattleSim.Team.PLAYER, int(effect.at("hp")))
		if hero == null:
			return
		if stage >= 1 and sim.skill_rules.callable_heroes(sim).has(hero):
			sim.skill_rules.ready_skill(sim, hero)


# ---------------------------------------------------------------- Starfall

## Meteors a Starfall has now: one per card you played this fight.
func meteors(effect: PlayerSkillEffect) -> int:
	return clampi(cards, int(effect.at("least")), int(effect.at("most")))


func _starfall(sim: BattleSim, effect: PlayerSkillEffect, level: int, stage: int, dry: Variant) -> void:
	var damage := effect.at("damage", level)
	var left := meteors(effect)
	var had := {} # BattleUnit -> meteors it got.
	while left > (1 if stage >= 3 else 0) and not sim.finished:
		left -= 1
		var target := _next(sim, had)
		if target == null:
			break
		had[target] = int(had.get(target, 0)) + 1
		_tell(sim, &"meteor", [target], sim.commander, dry)
		_hit(sim, sim.commander, target, damage, dry)
		if not target.is_alive():
			left += int(effect.at("more")) if stage >= 2 else 0
		elif stage >= 1 and dry == null:
			sim.add_status(target, BattleUnit.Status.BURN, int(effect.at("burn")))
	if stage >= 3:
		_blow(sim, damage * effect.at("moon"), &"moon", dry)


## The enemy with the fewest meteors, the first of equals; none that Block already saved from this card.
func _next(sim: BattleSim, had: Dictionary) -> BattleUnit:
	var best: BattleUnit = null
	for foe in _foes(sim):
		if not sim.is_stopped(foe) and (best == null or int(had.get(foe, 0)) < int(had.get(best, 0))):
			best = foe
	return best


# ---------------------------------------------------------------- Abyssal Oath

func _oath(sim: BattleSim, effect: PlayerSkillEffect, level: int, stage: int, dry: Variant) -> void:
	var you := sim.commander
	var target := sim.chosen_foe()
	if target == null:
		var foes := sim.get_targets(you, effect.target)
		target = foes[0] if not foes.is_empty() else null
	var paid := oath_price(sim, effect)
	if dry == null:
		_dead_before = sim.counts.enemy_deaths
		if stage >= 1:
			_you_until = sim.turn
		if paid > 0:
			var before := you.hp
			sim.lose_hp(you, paid, "Sacrifice")
			_refund = before - you.hp if stage >= 2 else 0
	# The Player reads and pays HP, so the damage counts in HP too.
	var damage := effect.at("damage", level) * maxi(PlayerHp.to_hp(paid), 1)
	while target != null and roundi(damage) > 0 and not sim.finished:
		_tell(sim, &"oath", [target], you, dry)
		var before := target.hp
		var dealt := _hit(sim, you, target, damage, dry)
		if target.is_alive() or stage < 3 or dealt <= before:
			break
		damage *= 1.0 - float(before) / dealt
		target = _fullest(sim)
	if dry == null:
		_give_back(sim)


## The HP (in points) the oath takes from You now.
func oath_price(sim: BattleSim, effect: PlayerSkillEffect) -> int:
	return clampi(roundi(sim.commander.hp * effect.at("pay") / 100.0), 0, sim.commander.hp - 1)


func _give_back(sim: BattleSim) -> void:
	var back := _refund
	_refund = 0
	if back <= 0 or sim.counts.enemy_deaths <= _dead_before or not sim.commander.is_alive() \
			or StatusRules.is_poisoned(sim.commander):
		return
	back = mini(back, sim.commander.max_hp - sim.commander.hp)
	sim.commander.hp += back
	sim.report_hp(sim.commander, "", back)
	sim.legends.shared.on_heal(sim, sim.commander, back)


# ---------------------------------------------------------------- shared

func _blow(sim: BattleSim, damage: float, kind: StringName, dry: Variant) -> void:
	var foes := _foes(sim)
	if foes.is_empty() or sim.finished:
		return
	_tell(sim, kind, foes, sim.commander, dry)
	for foe in foes:
		_hit(sim, sim.commander, foe, damage, dry)


## One hit of the card, with its element; a hit of a hero is booked on that hero. Returns the damage it would
## do to endless HP.
func _hit(sim: BattleSim, source: BattleUnit, foe: BattleUnit, amount: float, dry: Variant) -> int:
	if dry != null:
		var had: int = dry[foe.id]["damage"] if dry.has(foe.id) else 0
		DamagePreview._hit(sim, source, foe, amount, {}, dry)
		return (int(dry[foe.id]["damage"]) if dry.has(foe.id) else had) - had
	if sim.finished or not foe.is_alive():
		return 0
	var previous := [sim._caster, sim._source]
	if source != sim.commander:
		sim._caster = source
		sim._source = FightSources.source(&"spell", sim._source.get("id", &""), sim._source.get("name", ""), source)
	var seen := sim._events.size()
	sim.deal_damage(source, foe, amount)
	sim._caster = previous[0]
	sim._source = previous[1]
	for i in range(sim._events.size() - 1, seen - 1, -1):
		var event: Dictionary = sim._events[i]
		if event["type"] == "damage" and event["target"] == foe.id and event["source"] == source.id:
			return event["amount"]
	return 0


func _tell(sim: BattleSim, kind: StringName, targets: Array, source: BattleUnit, dry: Variant) -> void:
	if dry != null:
		return
	_step += 1
	sim._emit("ultimate_hit", {"step": _step, "kind": kind, "source": source.id,
		"targets": targets.map(func(u: BattleUnit) -> String: return u.id)})


## The enemies that can be hit now.
func _foes(sim: BattleSim) -> Array[BattleUnit]:
	var foes: Array[BattleUnit] = []
	foes.assign(sim.living(BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool: return not u.flags.has("wake")))
	return foes


## Your heroes on the field, without totems and whoever is hidden or held.
func _heroes(sim: BattleSim) -> Array[BattleUnit]:
	var heroes: Array[BattleUnit] = []
	heroes.assign(sim.living(BattleSim.Team.PLAYER).filter(func(u: BattleUnit) -> bool:
		return not u.is_totem() and not u.flags.has("wake")))
	return heroes


## The enemy with the most HP left, first the ones whose Block did not stop this card.
func _fullest(sim: BattleSim) -> BattleUnit:
	var best: BattleUnit = null
	for foe in _foes(sim):
		if best == null or (sim.is_stopped(best) and not sim.is_stopped(foe)) \
				or (sim.is_stopped(best) == sim.is_stopped(foe) and foe.hp > best.hp):
			best = foe
	return best
