class_name RecipeRules
extends RefCounted
## The recipe slot (`BattleSim.recipes`): one card or hero skill per turn goes in, four places in all,
## and it stays across turns and fights until brewed (load_slot() / carried()). Only the entry of
## this turn can be taken out again; reordering always works. seal() fixes the plan of a full slot,
## brew() carries it out; a right order at `rules.recipe_perfect_mult` is PERFECT. Four elements of a recipe (RecipeData,
## any order) make its super skill, always a Detonate; in the wrong order it does half the damage.
## Anything else is a miss, a small hit. The only rng is the
## wheel, rolled once in seal(). A curse can go in while the Mult is high (can_burn) and is burned by
## the brew. Off until BattleSim.use_recipes().

const SIZE := 4
## Every recipe has one fixed strength, times its own `power`.
const STRENGTH := 2.0
## Every recipe gives You this share of your max HP back: a big moment for a weak build too.
const YOU_HEAL := 0.12
## Instead, for a recipe with at least HOT_CARDS Fire or Lightning cards in its order.
const YOU_HEAL_HOT := 0.25
const HOT_CARDS := 2
## Attacks per turn the heroes get while a recipe's haste lasts.
const HASTE_ATTACKS := 1.0
const HASTE_KEY := "recipe:haste"
## Source id of a brew that is no recipe.
const MISS := &"miss"
## Where `pull_together` drags the enemies: the middle of their half.
const MIDDLE := Vector2((BattleSim.BOARD_WIDTH - 1) / 2.0, (BattleSim.PLAYER_FIRST_ROW - 1) / 2.0)
## Values of a FusionSkillData that are its hit, the first one found counts.
const FUSION_HITS: Array[String] = ["damage_power", "blast_power", "hit_power", "shot_power", "shard_power", "arrow_power"]

## The cards in the slot: {"name", "element", "worth", "art": Texture2D or null,
## "card": CardInstance or null for a hero skill (or a card the run no longer has),
## "turn": the turn it went in, 0 = carried over from an earlier fight}.
var slot: Array[Dictionary] = []

## The recipes you found, set by the battle screen (the bot: all of them).
var known: Array[StringName] = []
## Torn out by a boss: they count as no recipe until he spits them back.
var eaten: Array[StringName] = []

var _last_brewed: StringName = &""
## The turn that has had its entry; -1 = none.
var _slotted_turn: int = -1

## Weak, so that the sim and its slot don't keep each other alive.
var _sim_ref: WeakRef
var _list: Array[RecipeData] = []
var _active: bool = false
var _plan: Dictionary = {}


func _init(sim: BattleSim) -> void:
	_sim_ref = weakref(sim)


func setup(list: Array[RecipeData]) -> void:
	_list = list.duplicate()
	_active = _sim().rules.recipes_enabled


## The recipes of this fight.
func list() -> Array[RecipeData]:
	return _list.duplicate()


func name_of(id: StringName) -> String:
	for recipe in _list:
		if recipe.id == id:
			return recipe.display_name
	return ""


## A boss eats the last brewed recipe, else the first known one; &"" when there is none left.
func tear_out() -> StringName:
	var id := next_eaten()
	if id != &"":
		eaten.append(id)
	return id


## The recipe tear_out() would take; empty when there is none left.
func next_eaten() -> StringName:
	var candidates: Array[StringName] = [_last_brewed]
	candidates.append_array(known)
	for id in candidates:
		if id != &"" and not eaten.has(id) and name_of(id) != "":
			return id
	return &""


## The elements of the slot; RecipeData.ANY for a card that counts as any (element_of).
func elements() -> Array[int]:
	var result: Array[int] = []
	for entry in slot:
		result.append(element_of(entry["card"]) if entry["card"] != null else int(entry["element"]))
	return result


## What `card` counts as in the slot: with Blank Page a Strike is any element.
func element_of(card: CardInstance) -> int:
	var relics := _sim().relic_rules
	if card.data.id == &"strike" and relics != null and relics.has(&"blank_page"):
		return RecipeData.ANY
	return int(card.data.element)


## Four cards, not sealed yet.
func is_full() -> bool:
	return slot.size() == SIZE and _plan.is_empty()


## Cards can be put in, taken out or moved: planning and not sealed.
func can_change() -> bool:
	return _active and _plan.is_empty() and not _sim().finished and _sim().planning


func can_slot() -> bool:
	return can_change() and slot.size() < SIZE and _slotted_turn != _sim().turn and _sim().slot_refusal(null) == ""


## Not full, but this turn's entry is used.
func slot_wait() -> bool:
	return _active and not _sim().finished and slot.size() < SIZE and _slotted_turn == _sim().turn


## The entry at `index` is a card that went in this turn.
func can_take_back(index: int) -> bool:
	return can_change() and index >= 0 and index < slot.size() and slot[index]["card"] != null \
			and slot[index].get("turn", 0) == _sim().turn


## A full slot that brew() would carry out now.
func can_brew() -> bool:
	return is_full() and can_change() and _sim().slot_refusal(null) == ""


## A brew is still to come: the fight is not just waiting (BattleSim.nothing_left_to_do).
func holds_fight() -> bool:
	return is_waiting() or (slot.size() == SIZE and _sim().slot_refusal(null) == "")


## Puts the slot of earlier fights back; call before start().
func load_slot(entries: Array[Dictionary]) -> void:
	slot.clear()
	_slotted_turn = -1
	for entry in entries:
		var copy := entry.duplicate()
		copy["turn"] = 0
		if copy["card"] != null:
			copy["worth"] = card_worth(copy["card"])
		slot.append(copy)


## A copy of the slot, for the next fight.
func carried() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry in slot:
		result.append(entry.duplicate())
	return result


## A curse can be burned in the slot from `rules.recipe_burn_mult` on.
func can_burn(card: CardInstance) -> bool:
	return card != null and card.data.kind == CardData.Kind.CURSE \
			and _sim().mult.value() >= _sim().rules.recipe_burn_mult - BattleSim.AIM_EPSILON


## Curses in the slot; brew() burns them and the caller removes them from the run.
func burned() -> int:
	return slot.filter(func(entry: Dictionary) -> bool:
		return entry["card"] != null and entry["card"].data.kind == CardData.Kind.CURSE).size()


## Puts a card in the slot; the caller takes it out of the hand.
func slot_card(card: CardInstance) -> bool:
	if not can_slot() or card == null or _sim().slot_refusal(card) != "" or not (card.data.is_castable() or can_burn(card)):
		return false
	_sim().command_log.append({"tick": _sim().tick, "turn": _sim().turn, "slot": String(card.data.id), "level": card.level})
	_add(card.get_display_name(), int(card.data.element), card_worth(card), card.data.art, card)
	return true


## Takes the card of this turn out again and returns it, so another can go in; null for an older
## entry, a hero skill (it is used up) or when the slot can't change (turn running, sealed).
func take_back(index: int) -> CardInstance:
	if not can_take_back(index):
		return null
	var card: CardInstance = slot[index]["card"]
	slot.remove_at(index)
	_slotted_turn = -1
	_sim().command_log.append({"tick": _sim().tick, "turn": _sim().turn, "take_back": index})
	return card


## Takes the entry at `from` out and puts it back at `to`, the others shift.
func move(from: int, to: int) -> bool:
	if not can_change() or from == to or from < 0 or from >= slot.size() or to < 0 or to >= slot.size():
		return false
	var entry: Dictionary = slot.pop_at(from)
	slot.insert(to, entry)
	_sim().command_log.append({"tick": _sim().tick, "turn": _sim().turn, "move": [from, to]})
	return true


## Fixes the plan of a full slot (the wheel is rolled here); nothing can change after it.
func seal() -> bool:
	if not can_brew():
		return false
	_sim().command_log.append({"tick": _sim().tick, "turn": _sim().turn, "seal": true})
	_plan = _make_plan()
	return true


## Puts the ready skill of `unit` in the slot: it is not cast, its bar starts over and nothing
## counts for the Mult, the boss or the relics.
func slot_skill(unit: BattleUnit) -> bool:
	var sim := _sim()
	if not can_slot() or not sim._held.has(unit) or not sim._playable(unit):
		return false
	var next := sim.next_cast(unit)
	var worth := skill_worth(unit)
	var art := _skill_art(unit, next["id"])
	sim.command_log.append({"tick": sim.tick, "turn": sim.turn, "slot_skill": unit.id})
	var saved: int = sim._held[unit]["saved"]
	unit.mana = 0
	sim._remove_card(unit, true)
	sim._emit("mana", {"unit": unit.id, "mana": unit.mana, "max_mana": unit.max_mana})
	# The skill is used up: the next bar brings the next one.
	if not unit.hero_skills.is_empty():
		unit.next_skill += 1
		sim.set_bar(unit)
	sim._start_bar(unit, saved)
	_add(next["name"], int(next["element"]), worth, art)
	return true


## The hero's picture. You have no UnitData: there it is the gear that gives the skill.
func _skill_art(unit: BattleUnit, id: StringName) -> Texture2D:
	if unit.data != null:
		return unit.data.art
	for item in _sim()._you.items if _sim()._you != null else []:
		if item.data.id == id:
			return item.data.art
	return null


## What a card is worth in the slot: the damage it does to one target, before the Mult. A curse
## has the flat worth, its damage is aimed at you.
func card_worth(card: CardInstance) -> int:
	var damage := 0 if card.data.kind == CardData.Kind.CURSE else _damage_of(card.data.effects, card.effect_level())
	return _or_default(damage, card.effect_level())


## The same for the next skill of `unit`.
func skill_worth(unit: BattleUnit) -> int:
	var sim := _sim()
	var total := _damage_of(unit.ability_effects, unit.level)
	if not unit.part_ability.is_empty():
		total += _damage_of(unit.part_ability["effects"], unit.part_ability["level"])
	if not unit.hero_skills.is_empty():
		total += _hero_hit(sim, unit, sim._hero_entry(unit, unit.next_skill))
	for cast in unit.skill_casts:
		total += _damage_of(cast["effects"], cast["level"])
	return _or_default(total, unit.level)


## The plan of a sealed slot; empty before seal() and after the fight.
## {"recipe": RecipeData or null, "elements", "worth", "right" (cards in order, from the first),
## "order" (1, or the share left in the wrong order), "mult", "wheel", "part", "factor",
## "damage" (one target, before Block), "burned" (curses in the slot), "respun", "perfect"}.
func pending() -> Dictionary:
	return {} if _sim().finished else _plan.duplicate()


func is_waiting() -> bool:
	return not pending().is_empty()


## Gold to spin the wheel of the sealed recipe once more (relic rule "respin"); 0 when that is not
## on offer: no such relic, no recipe, or already spun again. The caller takes the gold.
func respin_cost() -> int:
	var relics := _sim().relic_rules
	if pending().is_empty() or _plan["recipe"] == null or _plan["respun"] or relics == null \
			or not relics.has(&"respin"):
		return 0
	return int(relics.val(&"respin", "cost"))


## Rolls the wheel of the sealed recipe again; the new part counts, also when it is worse.
func respin() -> bool:
	if respin_cost() <= 0:
		return false
	_sim().command_log.append({"tick": _sim().tick, "turn": _sim().turn, "respin": true})
	_plan["respun"] = true
	_roll(_plan)
	return true


## The wheel a recipe would get at the Mult of this moment.
func wheel_now() -> PackedFloat32Array:
	var rules := _sim().rules
	var index := 0
	for i in mini(rules.recipe_wheel_mults.size(), rules.recipe_wheels.size()):
		if _sim().mult.value() >= rules.recipe_wheel_mults[i] - BattleSim.AIM_EPSILON:
			index = i
	return rules.recipe_wheels[index]


## Forgets the plan (the fight is over); the slot stays.
func drop_plan() -> void:
	_plan = {}


## Carries out the plan, sealing a full slot first; false without one or when the fight is over.
func brew() -> bool:
	var sim := _sim()
	if sim.finished or sim.living(BattleSim.Team.ENEMY).is_empty():
		drop_plan()
		return false
	seal()
	if _plan.is_empty():
		return false
	var plan := _plan
	var brewed := slot.duplicate()
	slot.clear()
	drop_plan()
	sim.command_log.append({"tick": sim.tick, "brew": true})
	var recipe: RecipeData = plan["recipe"]
	if recipe != null:
		_last_brewed = recipe.id
	var targets := _targets(sim, recipe)
	var id: StringName = recipe.id if recipe != null else MISS
	sim._emit("recipe", {"id": recipe.id if recipe != null else &"",
		"right": plan["right"], "damage": plan["damage"], "burned": plan["burned"], "perfect": plan["perfect"],
		"targets": targets.map(func(u: BattleUnit) -> String: return u.id), "elements": plan["elements"]})
	sim.gold_rules.on_brew(plan, brewed)
	var you := sim.commander
	var previous := [sim._current_element, sim._magic, sim._caster, sim._source, sim._no_marks, sim._mult_override]
	sim._source = FightSources.source(&"recipe", id, recipe.display_name if recipe != null else "Failed Recipe", you)
	sim._row(sim._source)["uses"] += 1
	# One element for the whole hit, and no marks: four elements never start reactions.
	sim._current_element = _main_element(recipe.order if recipe != null else plan["elements"])
	sim._magic = true
	sim._caster = you
	sim._no_marks = true
	# The hit gets the amount before the Mult, so healing and reflects from it stay without it.
	sim._mult_override = plan["mult"]
	sim.blows.open(sim)
	if plan["perfect"]:
		sim.blows.say_perfect(sim, targets[0])
	var outer_skill := sim.begin_skill()
	for foe in targets:
		sim.deal_damage(you, foe, plan["base"])
	sim._mult_override = -1.0
	if recipe != null:
		_hit_extras(sim, recipe, targets)
	sim.end_skill(outer_skill)
	sim._current_element = previous[0]
	sim._magic = previous[1]
	sim._caster = previous[2]
	sim._source = previous[3]
	sim._no_marks = previous[4]
	if recipe != null:
		if recipe.dummy and recipe.combo != null:
			sim._cast_pair(recipe.combo, &"recipe")
		sim.mult.end_brew(recipe.next_mult)
		_help_your_side(sim, recipe)
	sim._mult_override = previous[5]
	if sim.blows.is_outermost():
		sim.surges.check()
	sim.blows.close(sim)
	sim._check_end()
	sim._sync_spots()
	return true


func _sim() -> BattleSim:
	return _sim_ref.get_ref()


func _add(display_name: String, element: int, worth: int, art: Texture2D, card: CardInstance = null) -> void:
	slot.append({"name": display_name, "element": element, "worth": worth, "art": art, "card": card, "turn": _sim().turn})
	_slotted_turn = _sim().turn


## The recipe a full slot of these elements makes; null = none. A Strike that counts as any element
## can fit more than one: a recipe you know goes first, then the most cards in the right place.
func recipe_of(found: Array[int]) -> RecipeData:
	var best: RecipeData = null
	var best_score := -1
	for candidate in _list:
		if not candidate.fits(found) or eaten.has(candidate.id):
			continue
		var score := candidate.right_count(found) + (SIZE + 1 if known.has(candidate.id) else 0)
		if score > best_score:
			best = candidate
			best_score = score
	return best


func _make_plan() -> Dictionary:
	var sim := _sim()
	var found := elements()
	var worth := 0
	for entry in slot:
		worth += entry["worth"]
	var recipe := recipe_of(found)
	var real: Array[int] = []
	if recipe != null:
		real.assign(recipe.filled(found))
	else:
		for entry in slot:
			real.append(entry["element"])
	var plan := {"recipe": recipe, "elements": real, "worth": worth, "right": 0, "order": 1.0, "mult": sim.mult.value(),
		"wheel": PackedFloat32Array(), "part": -1, "factor": 1.0, "burned": burned(),
		"respun": false, "perfect": false, "base": roundi(worth * sim.rules.recipe_miss_share)}
	if recipe != null:
		plan["right"] = recipe.right_count(found)
		plan["order"] = 1.0 if plan["right"] == SIZE else sim.rules.recipe_wrong_order
		plan["mult"] = sim.mult.value() + sim.rules.recipe_mult
		plan["perfect"] = plan["right"] == SIZE and plan["mult"] >= sim.rules.recipe_perfect_mult - BattleSim.AIM_EPSILON
		plan["wheel"] = wheel_now()
		_roll(plan)
	else:
		plan["damage"] = roundi(plan["base"] * plan["mult"])
	return plan


## Lands the wheel of a recipe's plan on a random part and sets its damage.
func _roll(plan: Dictionary) -> void:
	var sim := _sim()
	var recipe: RecipeData = plan["recipe"]
	var wheel: PackedFloat32Array = plan["wheel"]
	plan["part"] = sim.rng.randi_range(0, wheel.size() - 1)
	plan["factor"] = snappedf(wheel[plan["part"]], 0.0001)
	plan["base"] = roundi(plan["worth"] * sim.mult.detonate_factor() * plan["factor"] * recipe.power
			* STRENGTH * _act_power() * plan["order"])
	plan["damage"] = roundi(plan["base"] * plan["mult"])


## Every enemy for a recipe that hits all, else the one with the most HP (first of equals).
func _targets(sim: BattleSim, recipe: RecipeData) -> Array[BattleUnit]:
	var foes := sim.living(BattleSim.Team.ENEMY)
	if recipe != null and recipe.hits_all:
		return foes
	var strongest: BattleUnit = null
	for foe in foes:
		if strongest == null or foe.hp > strongest.hp:
			strongest = foe
	return [strongest] as Array[BattleUnit]


func _hit_extras(sim: BattleSim, recipe: RecipeData, targets: Array[BattleUnit]) -> void:
	var alive: Array[BattleUnit] = []
	alive.assign(targets.filter(func(u: BattleUnit) -> bool: return u.is_alive()))
	for foe in alive:
		if recipe.burn > 0:
			sim.add_status(foe, BattleUnit.Status.BURN, recipe.burn)
		if recipe.poison > 0:
			sim.add_status(foe, BattleUnit.Status.POISON, recipe.poison)
		if recipe.stun_turns > 0.0:
			sim.stun(foe, sim.ticks(recipe.stun_turns))
		if recipe.silence_turns > 0:
			sim.add_status(foe, BattleUnit.Status.SILENCE, recipe.silence_turns)
		if recipe.blind_turns > 0:
			sim.add_status(foe, BattleUnit.Status.BLIND, recipe.blind_turns)
	if recipe.push_back:
		_push_back(sim, alive)
	if recipe.pull_together:
		var previous := sim._aim
		sim._aim = MIDDLE
		sim.pull(alive.filter(func(u: BattleUnit) -> bool: return not u.is_boss))
		sim._aim = previous


## The back row of the enemies is the top one; the ones already farthest back go first.
func _push_back(sim: BattleSim, targets: Array[BattleUnit]) -> void:
	var order := targets.filter(func(u: BattleUnit) -> bool: return not u.is_boss)
	order.sort_custom(func(a: BattleUnit, b: BattleUnit) -> bool:
		return a.cell.y < b.cell.y or (a.cell.y == b.cell.y and a.cell.x < b.cell.x))
	for foe: BattleUnit in order:
		var cell := _back_cell(sim, foe)
		if cell != foe.cell:
			sim.place_unit(foe, cell)


## The free cell farthest back, nearest to the column of `unit`; its own when none is farther.
func _back_cell(sim: BattleSim, unit: BattleUnit) -> Vector2i:
	for y in unit.cell.y:
		var best := BattleSim.NOWHERE
		for x in BattleSim.BOARD_WIDTH:
			var cell := Vector2i(x, y)
			if sim.layout.has_cell(cell) and sim.unit_at(cell) == null \
					and (best == BattleSim.NOWHERE or absi(x - unit.cell.x) < absi(best.x - unit.cell.x)):
				best = cell
		if best != BattleSim.NOWHERE:
			return best
	return unit.cell


func _help_your_side(sim: BattleSim, recipe: RecipeData) -> void:
	var previous := [sim._caster, sim._source]
	sim._source = FightSources.source(&"recipe", recipe.id, recipe.display_name, sim.commander)
	sim._caster = sim.commander
	var heroes := sim.living(BattleSim.Team.PLAYER)
	sim.heal(sim.commander, roundi(sim.commander.max_hp * you_heal_share(recipe)), sim.commander)
	if recipe.heal > 0.0:
		for unit: BattleUnit in heroes + ([sim.commander] as Array[BattleUnit]):
			sim.heal(unit, roundi(unit.max_hp * recipe.heal), sim.commander)
	if recipe.heal_flat > 0 or recipe.regen > 0:
		# A heal for all heroes reaches You too (HealRules).
		var fighters := heroes.filter(func(u: BattleUnit) -> bool: return not u.summoned and not u.companion and not u.is_totem())
		for unit in HealRules.with_you(sim, fighters):
			if recipe.heal_flat > 0:
				sim.heal(unit, PlayerHp.to_points(recipe.heal_flat) if unit.is_commander
					else roundi(recipe.heal_flat * sim.card_power), sim.commander)
			if recipe.regen > 0:
				sim.add_status(unit, BattleUnit.Status.REGEN, recipe.regen)
	if recipe.haste_turns > 0.0:
		for unit in heroes:
			sim.add_mod(unit, HASTE_KEY, {"speed": HASTE_ATTACKS}, recipe.haste_turns)
	if recipe.charge_own_skills:
		for i in sim.player_skills.size():
			var full := sim.player_skills[i].data.player_charge_turns()
			if sim.player_skills[i].data.ultimate:
				sim.ultimates.fill(sim, sim.rules.ultimate_recipe_charge)
			elif sim._player_charge[i] < full and not sim.is_own_skill_locked(i):
				sim._player_charge[i] = full
				sim._emit("player_skill_ready", {"index": i})
	sim._caster = previous[0]
	sim._source = previous[1]
	# Last: a full bar casts at once, with its own caster and source.
	if recipe.charge_heroes and not sim.living(BattleSim.Team.ENEMY).is_empty():
		for unit in heroes:
			sim.gain_mana(unit, unit.max_mana)


## The share of your max HP a brew of `recipe` gives you back.
static func you_heal_share(recipe: RecipeData) -> float:
	var hot := recipe.order.filter(func(element: int) -> bool:
		return element == CardData.Element.FIRE or element == CardData.Element.LIGHTNING).size()
	return YOU_HEAL_HOT if hot >= HOT_CARDS else YOU_HEAL


## The line of the book about that heal, for a Player of `max_hp` HP.
static func heal_line(recipe: RecipeData, max_hp: int) -> String:
	return "Heals {you} %d HP." % roundi(max_hp * you_heal_share(recipe))


## The most common element, the first one of equals.
static func _main_element(of: Array) -> int:
	var best: int = of[0]
	for element: int in of:
		if of.count(element) > of.count(best):
			best = element
	return best


static func _damage_of(effects: Array, level: int) -> int:
	var total := 0.0
	for effect: Effect in effects:
		if effect is DamageEffect:
			total += (effect as DamageEffect).exact_amount(level - 1) * (effect as DamageEffect).hits
	return roundi(total)


## The hit of a hero or fusion skill on one enemy, as cast_hero_skill() would deal it.
func _hero_hit(sim: BattleSim, unit: BattleUnit, entry: Dictionary) -> int:
	var fusion: FusionSkillData = entry.get("fusion")
	var source: UnitData = unit.data if fusion != null else entry["unit"]
	var power := sim._merged_power(unit, entry.get("part", false)) * sim._timing_factor(source.hero_class)
	if sim.relic_rules != null:
		power *= sim.relic_rules.skill_factor()
	if fusion != null:
		for key in FUSION_HITS:
			if fusion.values.has(key):
				return HeroSkill.amount(power, fusion.value(key), 1.0)
		return 0
	var template: Dictionary = HeroSkill.TEMPLATES[entry["index"]]
	if not template.has("damage"):
		return 0
	return HeroSkill.amount(power, template["damage"], HeroSkill.share_of(source, entry["index"]))


## A card or skill without damage is worth the flat number of its level.
func _or_default(damage: int, level: int) -> int:
	var rules := _sim().rules
	return damage if damage > 0 else rules.recipe_card_worth + rules.recipe_card_worth_per_level * (level - 1)


## Recipes hit harder in later worlds; a miss does not.
func _act_power() -> float:
	var steps := _sim().rules.recipe_act_power
	return 1.0 if steps.is_empty() else steps[clampi(_sim().world - 1, 0, steps.size() - 1)]
