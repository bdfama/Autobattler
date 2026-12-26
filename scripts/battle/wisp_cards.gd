class_name WispCards
extends RefCounted
## The Legendary HaloWisp cards (HaloWispEffect); one per sim, always there.
## Every card emits `halowisp` {kind, stage, target, turns}: `arrive`, and for the drunk one a `cast`
## per spell and `leave` after the last. Deck events (`hand_costs`, `fill_bridges`) go to
## FightDeck.wisp_event. Holds no reference to the sim.

## Turns one Drunk HaloWisp casts.
const DRUNK_TURNS := 3
const SAINT_MULT := 2.0
const DOUBLES := "A card is in your deck twice"
const NO_MOB := "No mob to charm"
const NAMES: Array[StringName] = [&"drunk", &"adhd", &"saint", &"sexy"]

## The spells HaloWisp picks from; set from outside (run).
var pool: Array[CardData] = []
## A spell is in the deck twice; set from outside (run).
var has_doubles: bool = false
## Most cards the hand holds (FightDeck.bind); 0 = rules.max_hand_size.
var hand_limit: int = 0
## Spells the drunk wisp still casts, one at the start of each turn.
var drunk_turns: int = 0
## Card -> what it costs this turn (ADHD), rolled by FightDeck.shuffle_costs().
var costs: Dictionary = {}
## Once-per-run cards that were played.
var _gone: Dictionary = {}
## Runs the charmed mob in a fight without fusion rules.
var _core: FusionRules = null


static func is_wisp_card(data: CardData) -> bool:
	return data.effects.any(func(e: Effect) -> bool: return e is HaloWispEffect)


static func is_charm(card: CardInstance) -> bool:
	return card.data.effects.any(func(e: Effect) -> bool: return e is HaloWispEffect and e.kind == HaloWispEffect.Kind.SEXY)


## Why a HaloWisp card can't be played; "" when it can.
func refusal(sim: BattleSim, card: CardInstance) -> String:
	for effect in card.data.effects:
		if effect is not HaloWispEffect:
			continue
		if effect.kind == HaloWispEffect.Kind.SAINT and has_doubles:
			return DOUBLES
		if effect.kind == HaloWispEffect.Kind.SEXY and charmable(sim).is_empty():
			return NO_MOB
	return ""


## False when `focus` was clicked for a charm and is no mob that can be picked.
func focus_ok(sim: BattleSim, card: CardInstance, focus: BattleUnit) -> bool:
	return focus == null or not is_charm(card) or can_charm(sim, focus)


## A card of the deck was played.
func on_played(sim: BattleSim, card: CardInstance) -> void:
	if card.data.once_per_run:
		_gone[card] = true
		sim._emit("card_gone", {"card": card.uid})


func is_gone(card: CardInstance) -> bool:
	return _gone.has(card)


## The effect of a HaloWisp card resolves.
func play(sim: BattleSim, kind: HaloWispEffect.Kind) -> void:
	if sim.finished:
		return
	match kind:
		HaloWispEffect.Kind.DRUNK:
			drunk_turns += DRUNK_TURNS
			_show(sim, kind, &"arrive", "")
			_drunk_cast(sim)
		HaloWispEffect.Kind.ADHD:
			_show(sim, kind, &"arrive", "")
			sim._emit("hand_costs", {})
		HaloWispEffect.Kind.SAINT:
			_show(sim, kind, &"arrive", "")
			sim.mult.multiply(SAINT_MULT, &"saint")
			sim._emit("fill_bridges", {"cards": _bridges(sim)})
		HaloWispEffect.Kind.SEXY:
			_charm(sim)


## A new turn, the player is to play: the costs of the last one are gone and the drunk wisp casts.
func on_turn_start(sim: BattleSim) -> void:
	costs.clear()
	if drunk_turns <= 0:
		return
	sim.blows.open(sim)
	var outer_skill := sim.begin_skill()
	_drunk_cast(sim)
	sim.end_skill(outer_skill)
	sim.surges.check()
	sim.blows.close(sim)
	sim._check_end()
	sim._sync_spots()


func pool_card(id: StringName) -> CardData:
	for data in pool:
		if data.id == id:
			return data
	return null


# ---------------------------------------------------------------- charm

## A mob: no Elite, no leader of an Epic, no boss, no bomb and nothing summoned.
func can_charm(sim: BattleSim, unit: BattleUnit) -> bool:
	return unit != null and unit.team == BattleSim.Team.ENEMY and unit.is_alive() and not unit.summoned \
		and not unit.is_boss and not unit.flags.has("wake") and not unit.flags.has(TrickRules.BOMB) and not _is_big(sim, unit)


func charmable(sim: BattleSim) -> Array[BattleUnit]:
	var mobs: Array[BattleUnit] = []
	mobs.assign(sim.living(BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool: return can_charm(sim, u)))
	return mobs


## The mob taken when nobody was clicked: the highest attack, ties: the first. Null when there is none.
func best_charm(sim: BattleSim) -> BattleUnit:
	var best: BattleUnit = null
	for unit in charmable(sim):
		if best == null or unit.attack > best.attack:
			best = unit
	return best


## What runs summoned units; null when there can be none.
func summons(sim: BattleSim) -> FusionRules:
	return sim.fusion_rules if sim.fusion_rules != null else _core


## summons(), made when there is none yet. It becomes the fusion rules of the fight, so that the sim
## ticks it and what is summoned fades in time.
func ensure_summons(sim: BattleSim) -> FusionRules:
	if sim.fusion_rules == null:
		sim.fusion_rules = _core if _core != null else FusionRules.new()
	return sim.fusion_rules


## An Elite, the leader of an Epic, or in an Epic without either its toughest enemies.
func _is_big(sim: BattleSim, unit: BattleUnit) -> bool:
	if unit.is_elite:
		return true
	if sim._encounter_kind == EncounterData.Kind.NORMAL:
		return false
	if unit == sim.leader:
		return true
	if sim._encounter_kind != EncounterData.Kind.ELITE or sim.trick_rules != null or sim.gold_rules._champion != null \
			or sim.units.any(func(u: BattleUnit) -> bool: return u.is_elite):
		return false
	return not sim.units.any(func(u: BattleUnit) -> bool:
		return u.team == BattleSim.Team.ENEMY and not u.summoned and u.data.max_hp > unit.data.max_hp)


func _charm(sim: BattleSim) -> void:
	# An echo of the same card takes no second mob.
	if sim._spell.has("charmed"):
		return
	var mob := sim.chosen_unit() if sim.chosen_unit() != null else best_charm(sim)
	if not can_charm(sim, mob):
		return
	sim._spell["charmed"] = true
	if sim.fusion_rules == null and _core == null:
		_core = FusionRules.new()
	var made := {"unit": sim.commander, "source": sim._source, "magic": false}
	summons(sim).take_over(sim, made, mob, 1.0)
	_cut_loose(sim, mob)
	_show(sim, HaloWispEffect.Kind.SEXY, &"arrive", mob.id)


## Nothing the mob was about to do as an enemy goes on, and no hunter keeps it as prey.
func _cut_loose(sim: BattleSim, mob: BattleUnit) -> void:
	sim._casting.erase(mob)
	mob.skill_aims.clear()
	if sim.marks != null:
		sim.marks.marked.erase(mob)
	for flag: String in ["opening_jump", "jump_at", "prey", "at_player", "flew"]:
		mob.flags.erase(flag)
	for unit in sim.units:
		if unit.flags.get("prey", "") == mob.id:
			unit.flags["prey"] = ""
			unit.flags["jump_at"] = sim.tick


# ---------------------------------------------------------------- drunk and saint

## One random spell, free: it counts as no played card and never moves the Mult or the combo.
func _drunk_cast(sim: BattleSim) -> void:
	if sim.finished or drunk_turns <= 0:
		return
	drunk_turns -= 1
	var spells: Array[CardData] = []
	spells.assign(pool.filter(_drunk_may_cast))
	if not spells.is_empty():
		var card := CardInstance.new(spells[sim.rng.randi_range(0, spells.size() - 1)])
		var focus := _random_target(sim, card.data)
		_show(sim, HaloWispEffect.Kind.DRUNK, &"cast", focus.id if focus != null else "")
		SpellPlay._play_again(sim, card, focus, -1, 1.0) # Not resolve_again: once-per-battle cards may come too.
	if drunk_turns <= 0:
		_show(sim, HaloWispEffect.Kind.DRUNK, &"leave", "")


static func _is_spell(data: CardData) -> bool:
	return data.is_castable() and data.moves.is_empty() and not data.ultimate and data.choices.is_empty() and not is_wisp_card(data) \
		and not LegendCards.is_legend(data)


## Never a spell that costs HP, adds curses or moves the Mult.
static func _drunk_may_cast(data: CardData) -> bool:
	return _is_spell(data) and not data.effects.any(func(e: Effect) -> bool:
		return e is HpCostEffect or e is PlayerDamageEffect or e is AddCurseCardEffect or e is MultEffect \
			or (e is PlayerSkillEffect and e.mode <= PlayerSkillEffect.Mode.OATH))


## Any enemy for a harmful spell, else a hero or You (You only where the card can land on You).
func _random_target(sim: BattleSim, data: CardData) -> BattleUnit:
	var picks: Array[BattleUnit] = []
	if data.aims_at_enemies():
		picks = sim.living(BattleSim.Team.ENEMY)
	else:
		picks.assign(sim.living(BattleSim.Team.PLAYER).filter(func(u: BattleUnit) -> bool: return not u.is_totem()))
		if not data.is_aimed() or DavidTarget.takes(data):
			picks.append(sim.commander)
	return null if picks.is_empty() else picks[sim.rng.randi_range(0, picks.size() - 1)]


## Ids for a whole hand; FightDeck stops at the hand limit.
func _bridges(sim: BattleSim) -> Array[String]:
	var spells: Array[CardData] = []
	spells.assign(pool.filter(_is_spell))
	var ids: Array[String] = []
	if not spells.is_empty():
		for i in (hand_limit if hand_limit > 0 else sim.rules.max_hand_size):
			ids.append(String(spells[sim.rng.randi_range(0, spells.size() - 1)].id))
	return ids


func _show(sim: BattleSim, kind: HaloWispEffect.Kind, stage: StringName, target: String) -> void:
	sim._emit("halowisp", {"kind": NAMES[kind], "stage": stage, "target": target,
		"turns": drunk_turns if kind == HaloWispEffect.Kind.DRUNK else 0})
