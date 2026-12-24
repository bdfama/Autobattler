class_name RecipeRules
extends RefCounted
## The recipe slot of a fight (`BattleSim.recipes`): four cards go in, the fourth fixes the plan
## and brew() carries it out. Four elements of a recipe (RecipeData, any order) make its super
## skill, always a Detonate; anything else is a small hit. The only rng is the wheel, rolled once
## when the slot fills. Off until BattleSim.use_recipes().

const SIZE := 4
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
## "card": CardInstance or null for a hero skill}.
var slot: Array[Dictionary] = []

## Weak, so that the sim and its slot don't keep each other alive.
var _sim_ref: WeakRef
var _list: Array[RecipeData] = []
var _levels: Dictionary = {}
var _active: bool = false
var _plan: Dictionary = {}


func _init(sim: BattleSim) -> void:
	_sim_ref = weakref(sim)


func setup(list: Array[RecipeData], levels: Dictionary) -> void:
	_list = list.duplicate()
	_levels = levels.duplicate()
	_active = _sim().rules.recipes_enabled


## The recipes of this fight.
func list() -> Array[RecipeData]:
	return _list.duplicate()


func elements() -> Array[int]:
	var result: Array[int] = []
	for entry in slot:
		result.append(entry["element"])
	return result


func can_slot() -> bool:
	return _active and slot.size() < SIZE and _plan.is_empty() and not _sim().finished and _sim().planning


## Puts a card in the slot; the caller takes it out of the hand. No use is spent.
func slot_card(card: CardInstance) -> bool:
	if not can_slot() or card == null or not card.data.is_castable():
		return false
	_sim().command_log.append({"tick": _sim().tick, "turn": _sim().turn, "slot": String(card.data.id), "level": card.level})
	_add(card.get_display_name(), int(card.data.element), card_worth(card), card.data.art, card)
	return true


## Takes the card at `index` out again and returns it; null for a hero skill (it is used up)
## or when the slot can't change (turn running, slot full).
func take_back(index: int) -> CardInstance:
	if not can_slot() or index < 0 or index >= slot.size() or slot[index]["card"] == null:
		return null
	var card: CardInstance = slot[index]["card"]
	slot.remove_at(index)
	_sim().command_log.append({"tick": _sim().tick, "turn": _sim().turn, "take_back": index})
	return card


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


## What a card is worth in the slot: the damage it does to one target, before the Mult.
func card_worth(card: CardInstance) -> int:
	return _or_default(_damage_of(card.data.effects, card.effect_level()))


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
	return _or_default(total)


## The plan of a full slot, fixed when it filled; empty before that and after the fight.
## {"recipe": RecipeData or null, "elements", "worth", "right", "mult", "wheel", "part",
## "factor", "damage" (one target, before resists), "level"}.
func pending() -> Dictionary:
	return {} if _sim().finished else _plan.duplicate()


func is_waiting() -> bool:
	return not pending().is_empty()


## The wheel a recipe would get at the Mult of this moment.
func wheel_now() -> PackedFloat32Array:
	var rules := _sim().rules
	var index := 0
	for i in mini(rules.recipe_wheel_mults.size(), rules.recipe_wheels.size()):
		if _sim().mult.value() >= rules.recipe_wheel_mults[i] - BattleSim.AIM_EPSILON:
			index = i
	return rules.recipe_wheels[index]


## Empties the slot without doing anything (the fight is over).
func drop() -> void:
	slot.clear()
	_plan = {}


## Carries out the pending plan; false without one or when the fight is over.
func brew() -> bool:
	var sim := _sim()
	if sim.finished or sim.living(BattleSim.Team.ENEMY).is_empty():
		drop()
		return false
	if _plan.is_empty():
		return false
	var plan := _plan
	drop()
	sim.command_log.append({"tick": sim.tick, "brew": true})
	var recipe: RecipeData = plan["recipe"]
	var targets := _targets(sim, recipe)
	var id: StringName = recipe.id if recipe != null else MISS
	sim._emit("recipe", {"id": id if recipe != null else &"", "right": plan["right"], "damage": plan["damage"],
		"targets": targets.map(func(u: BattleUnit) -> String: return u.id), "elements": plan["elements"]})
	var you := sim.commander
	var previous := [sim._current_element, sim._magic, sim._caster, sim._source, sim._no_marks, sim._mult_override, you.magic_power]
	sim._source = FightSources.source(&"recipe", id, recipe.display_name if recipe != null else "Failed Recipe", you)
	sim._row(sim._source)["uses"] += 1
	# One element for the whole hit, and no marks: four elements never start reactions.
	sim._current_element = _main_element(recipe.order if recipe != null else plan["elements"])
	sim._magic = true
	sim._caster = you
	sim._no_marks = true
	you.magic_power = 0
	# The hit gets the amount before the Mult, so healing and reflects from it stay without it.
	sim._mult_override = plan["mult"]
	for foe in targets:
		sim.deal_damage(you, foe, plan["base"])
	sim._mult_override = -1.0
	if recipe != null:
		_hit_extras(sim, recipe, targets)
	sim._current_element = previous[0]
	sim._magic = previous[1]
	sim._caster = previous[2]
	sim._source = previous[3]
	sim._no_marks = previous[4]
	you.magic_power = previous[6]
	if recipe != null:
		if recipe.dummy and recipe.combo != null:
			sim._cast_pair(recipe.combo, &"recipe")
		sim.mult.end_brew(recipe.next_mult)
		_help_your_side(sim, recipe)
	sim._mult_override = previous[5]
	sim._check_end()
	sim._sync_spots()
	return true


func _sim() -> BattleSim:
	return _sim_ref.get_ref()


func _add(display_name: String, element: int, worth: int, art: Texture2D, card: CardInstance = null) -> void:
	slot.append({"name": display_name, "element": element, "worth": worth, "art": art, "card": card})
	if slot.size() == SIZE:
		_plan = _make_plan()


func _make_plan() -> Dictionary:
	var sim := _sim()
	var found := elements()
	var worth := 0
	for entry in slot:
		worth += entry["worth"]
	var recipe: RecipeData = null
	for candidate in _list:
		if candidate.key() == RecipeData.key_of(found):
			recipe = candidate
			break
	var plan := {"recipe": recipe, "elements": found, "worth": worth, "right": 0, "mult": sim.mult.value(),
		"wheel": PackedFloat32Array(), "part": -1, "factor": 1.0, "level": 1,
		"base": roundi(worth * sim.rules.recipe_miss_share)}
	if recipe != null:
		var wheel := wheel_now()
		plan["right"] = recipe.right_count(found)
		plan["mult"] = sim.mult.value() + plan["right"]
		plan["wheel"] = wheel
		plan["part"] = sim.rng.randi_range(0, wheel.size() - 1)
		plan["factor"] = snappedf(wheel[plan["part"]], 0.0001)
		plan["level"] = int(_levels.get(recipe.id, 1))
		var level_factor: float = 1.0 + sim.rules.recipe_level_bonus * (plan["level"] - 1)
		plan["base"] = roundi(worth * sim.mult.detonate_factor() * plan["factor"] * recipe.power * level_factor)
	plan["damage"] = roundi(plan["base"] * plan["mult"] * sim.power)
	return plan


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
		if recipe.stun_seconds > 0.0:
			sim.stun(foe, roundi(recipe.stun_seconds * BattleSim.TICKS_PER_SECOND))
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
	if recipe.heal > 0.0:
		for unit: BattleUnit in heroes + ([sim.commander] as Array[BattleUnit]):
			sim.heal(unit, roundi(unit.max_hp * recipe.heal), sim.commander)
	if recipe.haste_seconds > 0.0:
		for unit in heroes:
			sim.add_mod(unit, HASTE_KEY, {"speed": HASTE_ATTACKS}, recipe.haste_seconds)
	if recipe.charge_own_skills:
		for i in sim.player_skills.size():
			var full := sim.player_skills[i].data.player_charge_turns()
			if sim._player_charge[i] < full:
				sim._player_charge[i] = full
				sim._emit("player_skill_ready", {"index": i})
	sim._caster = previous[0]
	sim._source = previous[1]
	# Last: a full bar casts at once, with its own caster and source.
	if recipe.charge_heroes and not sim.living(BattleSim.Team.ENEMY).is_empty():
		for unit in heroes:
			sim.gain_mana(unit, unit.max_mana)


## The most common element, the first one of equals.
static func _main_element(of: Array) -> int:
	var best: int = of[0]
	for element: int in of:
		if of.count(element) > of.count(best):
			best = element
	return best


static func _damage_of(effects: Array, level: int) -> int:
	var total := 0
	for effect: Effect in effects:
		if effect is DamageEffect:
			total += (effect as DamageEffect).get_amount(level - 1) * (effect as DamageEffect).hits
	return total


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


func _or_default(damage: int) -> int:
	return damage if damage > 0 else _sim().rules.recipe_card_worth
