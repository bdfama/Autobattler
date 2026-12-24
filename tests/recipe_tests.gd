extends RefCounted
## The recipe slot (RecipeRules): worth, plan, brew, the extra fields and the bot.
## Part of tests/run_tests.gd.

const FIRE := CardData.Element.FIRE
const WATER := CardData.Element.WATER
const DARK := CardData.Element.DARK
const LIGHT := CardData.Element.LIGHT

var t ## The test run: check(), card(), lib and its sim helpers.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_worth_and_plan()
	_test_brew()
	_test_miss()
	_test_extras()
	_test_skill()
	_test_your_skill()
	_test_end_and_bot()
	_test_every_recipe()


func _recipe(power: float = 0.5) -> RecipeData:
	var recipe := RecipeData.new()
	recipe.id = &"test"
	recipe.order.assign([DARK, DARK, LIGHT, LIGHT])
	recipe.power = power
	return recipe


func _fight(recipe: RecipeData, levels: Dictionary = {}, seed_value: int = 1) -> BattleSim:
	var sim: BattleSim = t._sim([t._hero("ember_knight", Vector2i(2, 5)), t._hero("thorn_archer", Vector2i(4, 9))], "slimes", seed_value)
	for unit in sim.units:
		t._clear_defenses(unit)
		unit.crit_chance = 0
		unit.max_hp = 1000000
		unit.hp = 1000000
	sim.use_recipes([recipe] as Array[RecipeData], levels)
	return sim


func _card(element: int, amount: int = 100, hits: int = 1) -> CardInstance:
	var data := CardData.new()
	data.id = &"test_card"
	data.kind = CardData.Kind.SPELL
	data.element = element
	var effect := DamageEffect.new()
	effect.amount = amount
	effect.hits = hits
	effect.per_level = 10
	data.effects.assign([effect] if amount > 0 else [])
	return CardInstance.new(data)


func _fill(sim: BattleSim, elements: Array) -> void:
	for element: int in elements:
		sim.recipes.slot_card(_card(element))


func _lost(foes: Array[BattleUnit]) -> Array:
	return foes.map(func(u: BattleUnit) -> int: return u.max_hp - u.hp)


func _test_worth_and_plan() -> void:
	var sim := _fight(_recipe())
	t.check(sim.recipes.card_worth(_card(FIRE, 100, 2)) == 200, "worth is amount x hits")
	t.check(sim.recipes.card_worth(_card(FIRE, 0)) == t.lib.rules.recipe_card_worth, "a card without damage has the flat worth")
	t.check(not _fight(_recipe()).recipes.brew(), "nothing to brew in an empty slot")
	_fill(sim, [DARK, DARK, LIGHT])
	t.check(sim.recipes.pending().is_empty() and sim.recipes.can_slot(), "three cards are no plan")
	sim.mult.add(1.0, &"cards")
	_fill(sim, [LIGHT])
	var plan := sim.recipes.pending()
	t.check(not sim.recipes.can_slot() and not sim.recipes.slot_card(_card(FIRE)), "a full slot takes nothing")
	t.check(plan["right"] == 4 and plan["mult"] == 6.0 and plan["worth"] == 400, "Mult and order bonus")
	t.check(plan["wheel"] == t.lib.rules.recipe_wheels[1] and plan["factor"] == plan["wheel"][plan["part"]], "wheel of Mult 2")
	t.check(plan["damage"] == roundi(roundi(400 * 2.0 * plan["factor"] * 0.5) * 6.0), "damage of the plan")
	var state := sim.rng.state
	t.check(sim.recipes.pending() == plan and sim.rng.state == state, "the plan is fixed once")
	var again := _fight(_recipe())
	again.mult.add(1.0, &"cards")
	_fill(again, [DARK, DARK, LIGHT, LIGHT])
	t.check(again.recipes.pending()["part"] == plan["part"], "same seed, same wheel")
	var upgraded := _fight(_recipe(), {&"test": 3})
	_fill(upgraded, [DARK, LIGHT, DARK, LIGHT])
	plan = upgraded.recipes.pending()
	t.check(plan["right"] == 1 and plan["level"] == 3, "only the first card is right")
	t.check(plan["damage"] == roundi(roundi(400 * 2.0 * plan["factor"] * 0.5 * 1.5) * 2.0), "level bonus")
	var off := _fight(_recipe())
	var plain: BattleSim = t._spell_sim()
	t.check(off.recipes.can_slot() and not plain.recipes.can_slot(), "off without use_recipes")


func _test_brew() -> void:
	var sim := _fight(_recipe())
	sim.mult.count_card(DARK, 1)
	var mult := sim.mult.value()
	_fill(sim, [DARK, DARK, LIGHT, LIGHT])
	var plan := sim.recipes.pending()
	var foes := sim.living(BattleSim.Team.ENEMY)
	for foe in foes:
		foe.element = CardData.Element.NEUTRAL
		foe.mark = FIRE
	sim.take_events()
	t.check(sim.recipes.brew() and sim.recipes.slot.is_empty() and sim.recipes.pending().is_empty(), "brewed")
	var lost := _lost(foes)
	t.check(plan["mult"] == mult + 4 and lost.all(func(n: int) -> bool: return n == plan["damage"]),
		"every enemy takes the planned damage, the Mult once: %s vs %d" % [lost, plan["damage"]])
	var events := sim.take_events()
	t.check(events[0]["type"] == "recipe" and events[0]["id"] == &"test" and events[0]["right"] == 4, "recipe event")
	t.check(t._events_of(events, "reaction").is_empty() and foes[0].mark == FIRE, "no reactions")
	t.check(sim.mult.value() == 1.0 and sim.mult.streak == 0 and sim.mult.last_element == CardData.Element.NEUTRAL, "Mult starts over")
	t.check(sim.source_stats().any(func(r: Dictionary) -> bool: return r["kind"] == &"recipe" and r["damage"] > 0), "credited as recipe")
	var one := _recipe()
	one.hits_all = false
	one.next_mult = 2.0
	sim = _fight(one)
	foes = sim.living(BattleSim.Team.ENEMY)
	foes[1].hp += 5
	foes[1].max_hp += 5
	_fill(sim, [DARK, DARK, LIGHT, LIGHT])
	sim.recipes.brew()
	lost = _lost(foes)
	t.check(lost[1] > 0 and lost.count(0) == foes.size() - 1 and sim.mult.value() == 2.0, "only the strongest; next Mult")


func _test_miss() -> void:
	var sim := _fight(_recipe())
	sim.mult.count_card(FIRE, 1)
	var mult := sim.mult.value()
	var state := sim.rng.state
	_fill(sim, [FIRE, FIRE, WATER, WATER])
	var plan := sim.recipes.pending()
	t.check(plan["recipe"] == null and plan["part"] == -1 and plan["damage"] == roundi(200 * mult) and sim.rng.state == state,
		"miss: half x Mult, no wheel")
	var foes := sim.living(BattleSim.Team.ENEMY)
	for foe in foes:
		foe.element = CardData.Element.NEUTRAL
	sim.recipes.brew()
	var lost := _lost(foes)
	t.check(lost.count(0) == foes.size() - 1 and lost.max() == plan["damage"], "miss hits one enemy")
	t.check(sim.mult.value() == mult and sim.mult.last_element == FIRE and sim.mult.streak == 1, "miss keeps the combo")


func _test_extras() -> void:
	var recipe := _recipe(0.1)
	recipe.burn = 3
	recipe.poison = 2
	recipe.stun_seconds = 2.0
	recipe.push_back = true
	recipe.heal = 0.1
	recipe.haste_seconds = 5.0
	recipe.charge_heroes = true
	recipe.charge_own_skills = true
	recipe.dummy = true
	recipe.combo = BattleSim.combos[0]
	var sim := _fight(recipe)
	sim.hold_skills = true
	var mine: Array[CardData] = [t.lib.cards.values().filter(func(c: CardData) -> bool: return c.kind == CardData.Kind.PLAYER)[0]]
	sim.use_player_skills(mine)
	sim._player_charge[0] = 0
	sim.commander.hp = 10
	var foes := sim.living(BattleSim.Team.ENEMY)
	var rows := foes.map(func(u: BattleUnit) -> int: return u.cell.y)
	_fill(sim, [DARK, DARK, LIGHT, LIGHT])
	sim.take_events()
	sim.recipes.brew()
	var events := sim.take_events()
	for foe in foes:
		t.check(foe.get_status(BattleUnit.Status.BURN) >= 3 and foe.get_status(BattleUnit.Status.POISON) >= 2
			and foe.stun_ticks > 0, "burn, poison, stun")
	var farther := 0
	for i in foes.size():
		t.check(foes[i].cell.y <= rows[i], "never pushed forward")
		farther += rows[i] - foes[i].cell.y
	t.check(farther > 0, "pushed back")
	t.check(sim.commander.hp > 10 and sim.units[0].mod_of("speed") > 0.0, "heal and haste")
	t.check(sim.player_skill_cards()[0]["ready"], "own skills charged")
	t.check(sim.ready_skills().size() > 0, "heroes charged")
	t.check(t._events_of(events, "skill").any(func(e: Dictionary) -> bool: return e["kind"] == &"recipe"), "a dummy casts its combo")
	recipe.push_back = false
	recipe.pull_together = true
	sim = _fight(recipe)
	foes = sim.living(BattleSim.Team.ENEMY)
	var spread := _spread(foes)
	_fill(sim, [DARK, DARK, LIGHT, LIGHT])
	sim.recipes.brew()
	t.check(_spread(foes) <= spread, "pulled together")


func _spread(foes: Array[BattleUnit]) -> float:
	var total := 0.0
	for foe in foes:
		total += RecipeRules.MIDDLE.distance_to(Vector2(foe.cell))
	return total


func _test_skill() -> void:
	var sim := _fight(_recipe())
	sim.hold_skills = true
	var hero := sim.units[0]
	sim.gain_mana(hero, hero.max_mana)
	t.check(sim.is_holding(hero), "skill card waits")
	var mult := sim.mult.value()
	var next := hero.next_skill
	var foes := sim.living(BattleSim.Team.ENEMY)
	t.check(sim.recipes.slot_skill(hero) and not sim.is_holding(hero) and hero.mana == 0, "the skill goes in, the bar starts over")
	t.check(sim.mult.value() == mult and _lost(foes).max() == 0 and sim.recipes.slot.size() == 1, "no cast, no Mult")
	t.check(hero.hero_skills.is_empty() or hero.next_skill == next + 1, "the next skill is up")
	t.check(sim.recipes.slot[0]["worth"] > 0 and not sim.recipes.slot_skill(hero), "worth; not without a ready skill")


## The skill of gear on You: You have no UnitData (this crashed in a real run).
func _test_your_skill() -> void:
	var you: CardInstance = t._you(["fire_nova"])
	var gear: CardInstance = you.items[0]
	var sim: BattleSim = t._solo(you)
	sim.use_recipes([_recipe()] as Array[RecipeData], {})
	sim.hold_skills = true
	sim.start()
	sim.gain_mana(sim.commander, sim.commander.max_mana)
	t.check(sim.commander.data == null and sim.is_holding(sim.commander), "your gear skill waits")
	t.check(sim.recipes.slot_skill(sim.commander) and sim.recipes.slot.size() == 1 and not sim.is_holding(sim.commander), "it goes in the slot")
	t.check(sim.recipes.slot[0]["art"] == gear.data.art and sim.recipes.slot[0]["worth"] > 0, "with the picture and worth of the gear")


func _test_end_and_bot() -> void:
	var sim := _fight(_recipe())
	_fill(sim, [DARK, DARK, LIGHT, LIGHT])
	for foe in sim.living(BattleSim.Team.ENEMY):
		foe.hp = 0
	t.step(sim)
	t.check(sim.finished and sim.recipes.pending().is_empty() and not sim.recipes.brew() and not sim.recipes.can_slot(),
		"a waiting brew is dropped when the fight ends")
	sim = _fight(_recipe(100.0))
	for foe in sim.living(BattleSim.Team.ENEMY):
		foe.hp = 1
	_fill(sim, [DARK, DARK, LIGHT, LIGHT])
	BattleBot.play_skills(sim)
	t.check(sim.finished and sim.winner == "player", "the bot brews and a brew can end the fight")
	sim = _fight(_recipe())
	var fire := _card(FIRE, 900)
	var light := _card(LIGHT)
	var dark := _card(DARK)
	var hand: Array[CardInstance] = [fire, light, dark]
	t.check(BattleBot.pick_slot(sim, hand) == dark, "the bot starts with the best order")
	sim.recipes.slot_card(dark)
	sim.recipes.slot_card(dark)
	t.check(BattleBot.pick_slot(sim, hand) == light, "the bot keeps the recipe possible")
	t.check(BattleBot.pick_slot(sim, [fire] as Array[CardInstance]) == fire, "else any card")


## Every recipe of the data brews without trouble.
func _test_every_recipe() -> void:
	var count := 0
	for file in DirAccess.get_files_at("res://data/recipes"):
		var recipe := load("res://data/recipes/" + file.trim_suffix(".remap")) as RecipeData
		if recipe == null:
			continue
		var sim := _fight(recipe)
		_fill(sim, recipe.order)
		if sim.recipes.pending().get("recipe") == recipe and sim.recipes.brew() and sim.recipes.slot.is_empty():
			count += 1
	t.check(count == 50, "all 50 recipes brew: %d" % count)
