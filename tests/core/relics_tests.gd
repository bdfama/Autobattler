extends RefCounted
## Relics: rules, triggers, growth, offers and marks. Part of tests/run_tests.gd.

const Runner := preload("res://tests/run_tests.gd")

var t: Runner ## The test run: check(), lib and the shared helpers.


func _init(tests: Runner) -> void:
	t = tests


func test_you_relics() -> void:
	var relic := func(id: String) -> Array[RelicData]:
		var list: Array[RelicData] = [t.lib.relics[StringName(id)]]
		return list
	var gear := t._you([t._plain_gear(2, 0)])
	var base := t._solo(gear).commander.strength
	t.check(t._solo(gear, relic.call("lone_fang")).commander.strength > base, "lone fang")
	t.check(t.lib.relics[&"spare_belt"].effects[0].you_slots() == 1, "spare belt")
	var sim := t._solo(null, relic.call("blood_pact"), 20)
	t._clear_defenses(sim.units[0])
	sim.units[0].hp = 1000
	sim.deal_damage(sim.commander, sim.units[0], 100)
	var healed: int = relic.call("blood_pact")[0].effects[0].you_leech(1)
	t.check(sim.commander.hp == 20 + healed, "blood pact heals with every hit: %d" % sim.commander.hp)


func _relic_sim(id: String, act: int = 1) -> BattleSim:
	var list: Array[RelicData] = [t.lib.relics[StringName(id)]]
	var sim := BattleSim.new(t.lib.rules, 50, 50, [t._hero("ember_knight", Vector2i(3, 5)), t._hero("grove_warden", Vector2i(2, 5))],
		t.lib.encounters[&"slimes"], 1, list, 1, act)
	for unit in sim.units:
		t._clear_defenses(unit)
		unit.crit_chance = 0
		unit.on_hit_effects.clear()
		unit.max_mana = 0
		unit.element = CardData.Element.NEUTRAL
	return sim


## Every relic of the Nature + Mech set in a fight with each class, a merged pair and You. It must
## have a clear text, change the fight, and never break it.
func test_rule_relics() -> void:
	var by_class := {}
	for card: CardData in t.lib.cards.values():
		if card.kind == CardData.Kind.HERO and not card.is_totem():
			by_class[[card.unit.unit_class, card.unit.element]] = card
	var encounters := t.lib.encounters.values().filter(func(e: EncounterData) -> bool: return e.kind == EncounterData.Kind.NORMAL)
	var count := 0
	var plain := {} ## setup -> the fight without a relic, the same for every relic
	for relic: RelicData in t.lib.relics.values():
		if not relic.effects[0] is RuleRelicEffect:
			continue
		count += int(relic.resource_path.contains("/set/"))
		t.check(not relic.build_description().contains("{"), "%s fills in its numbers" % relic.id)
		var changed := false
		for setup in 30:
			# A rare trigger (Steam Blast) gets six more teams, of Water and Fire heroes.
			if setup >= 6 and changed:
				break
			var logs: Array = []
			for with_relic in 2:
				if with_relic == 0 and plain.has(setup):
					logs.append(plain[setup])
					continue
				var team: Array = []
				var cards: Array = by_class.values()
				if setup == 4:
					cards = cards.filter(func(c: CardData) -> bool: return c.unit.unit_class == UnitData.UnitClass.WARRIOR)
				if setup == 5:
					cards = cards.filter(func(c: CardData) -> bool: return c.element == CardData.Element.FIRE)
				if setup >= 6:
					cards = cards.filter(func(c: CardData) -> bool: return c.element in [CardData.Element.WATER, CardData.Element.FIRE])
				for i in 5:
					var card: CardData = cards[(setup * 5 + i * 3) % cards.size()]
					var hero := CardInstance.new(card, 2 + setup % 2)
					hero.scars = 2
					hero.origin = card.unit.hero_type as CardInstance.Origin
					if i == 0 and setup % 2 == 0:
						hero.part = cards[(setup * 5 + 7) % cards.size()]
						hero.part_level = hero.level
						hero.origin = CardInstance.Origin.HYBRID
					if setup >= 12: # Later teams also take SKILLs: the mana rules need heroes with a full kit.
						for move: HeroMoveData in HeroMoveData.skills_of(card.unit.unit_class).slice(0, 2):
							hero.perks.append(t.lib.perks[StringName("skill_%s" % move.id)])
					team.append({"card": hero, "cell": Vector2i(1 + i, [5, 7, 9][card.unit.preferred_zone]) if setup < 3 else Vector2i(2 + i / 2, 6 + i % 2)})
				var active: Array[RelicData] = []
				if with_relic == 1:
					active.append(relic)
				var sim := BattleSim.new(t.lib.rules, 50, 50, team, encounters[setup % encounters.size()], 6, active, 20 + setup, 2, null, {relic.id: 3})
				for unit in sim.units:
					if unit.team == BattleSim.Team.ENEMY:
						unit.max_hp = maxi(unit.max_hp / 3, 1) # This team plays no cards, and somebody must die.
						unit.hp = unit.max_hp
						unit.attack = int(unit.attack * 0.35) # The same reason: skills need a few turns to show a relic.
				sim.run_to_end()
				t.check(sim.finished, "%s: the fight ends" % relic.id)
				logs.append([sim.winner, sim.tick, sim.team_stats().map(func(row: Dictionary) -> Array: return [row["damage"], row["taken"]])])
			plain[setup] = logs[0]
			changed = changed or logs[0] != logs[1]
		# The anvil only boosts other relics; Second Spin waits for your choice (recipe_ui_tests).
		# Necrotic Compost needs enemies that die Poisoned (relic_flat_tests).
		# The merged SKILL relics have their own test (_test_merged_skill_relics); the relics per element need cards or SKILLs too (gear_relic_tests), Falling Halo needs a Detonate (turns_tests).
		t.check(changed or relic.id in [&"relic_forgers_anvil", &"second_spin",
			&"halo_bridge", &"hellmouth", &"path_of_light", &"restless_dead", &"storm_engine", &"verdant_crown", &"eclipse_battery",
			&"endless_fuse", &"falling_halo", &"phoenix_feather", &"storm_conductor", &"tidal_pearl", &"weightless_deck",
			&"cross_wire_module", &"two_hearts",
			&"necrotic_compost",
			# Need cards, SKILLs, Rage or a recipe: build_relic_tests.
			&"blank_page", &"cooling_valve", &"deep_roots", &"empty_chair", &"rain_gauge", &"red_ledger", &"static_cloak",
			&"thin_ice", &"third_eye",
			# Need Slow, Blind or a Water card: slow_card_tests.
			&"avalanche", &"frozen_assets", &"sticky_fingers", &"wellspring",
			# Needs Spirits: build_relic_tests.
			&"last_whisper"], "%s changes a fight" % relic.id)
	t.check(count == 128, "the set has 128 relics")


## The relics for the SKILLs of merged heroes, on their own: the mixed teams above don't always show them.
func test_merged_skill_relics() -> void:
	var bars := []
	for relic_id: String in ["", "cross_wire_module", "two_hearts"]:
		var hero := t._hero("aegis_01", Vector2i(3, 6), 3)
		var merged: CardInstance = hero["card"]
		merged.part = t.card("cryo_frame")
		merged.origin = CardInstance.Origin.HYBRID
		for move: HeroMoveData in HeroMoveData.skills_of(merged.data.unit.unit_class).slice(0, 1):
			merged.perks.append(t.lib.perks[StringName("skill_%s" % move.id)])
		var active: Array[RelicData] = []
		if relic_id != "":
			active.append(_relic(relic_id))
		var sim := BattleSim.new(t.lib.rules, 50, 50, [hero], t.lib.encounters[&"imp_legion"], 6, active, 20)
		sim.hold_skills = true
		sim.start()
		var unit := sim.units[0]
		unit.stun_ticks = 0
		bars.append(unit.max_mana)
		if relic_id == "two_hearts":
			unit.hp = 1
			t._fill(sim, unit)
			t.check(t.cast_skill(sim, unit) and unit.hp > 1, "two_hearts heals a merged hero that uses a SKILL")
	t.check(bars[1] < bars[0], "cross_wire_module readies the SKILLs of merged heroes sooner: %s" % [bars])


## Rules that balance some relics: a third of the lifesteal for You, power for the forced merge, block
## at the start, and swapped stats that never get worse.
func test_relic_balance_rules() -> void:
	test_merged_skill_relics()
	var list: Array[RelicData] = [_relic("leeching_edge")]
	var sim := t._solo(t._you([t._plain_gear(2, 0)]), list, 20)
	sim.commander.hp = 20
	sim.units[0].hp = 100000
	t._clear_defenses(sim.units[0])
	sim.commander.strength = 0
	for i in 3:
		sim.deal_damage(sim.commander, sim.units[0], 30)
	var values: Dictionary = _relic("leeching_edge").effects[0].values
	t.check(sim.commander.hp - 20 == int(values["steal"]), "You get a third of the lifesteal: %d" % (sim.commander.hp - 20))
	var plain := _relic_sim("leeching_edge")
	var fused := _relic_sim("forced_fusion_core")
	t.check(fused.units.filter(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.PLAYER).size() <= 2, "forced fusion fields no extra hero")
	var swapped := _relic_sim("muscle_brain_swap")
	for i in 2:
		t.check(swapped.units[i].attack == plain.units[i].attack and swapped.units[i].strength > plain.units[i].strength, "the swap keeps attack and adds Strength")
	var shielded := _relic_sim("shield_to_sword_capacitor")
	shielded.start()
	t.check(shielded.units[0].block > 0, "Shield-to-Sword starts with block")


func test_trigger_relics() -> void:
	for relic: RelicData in t.lib.relics.values():
		t.check(relic.art != null and relic.art.get_width() >= 32, "%s has its own icon" % relic.id)
		t.check(relic.build_description().length() > 10, "%s: %s" % [relic.id, relic.build_description()])
	var sim := _relic_sim("venom_fang")
	var foe: BattleUnit = sim.units[2]
	foe.max_hp = 9999
	foe.hp = 9999
	sim._attack(sim.units[0], foe)
	sim._attack(sim.units[0], foe)
	t.check(foe.get_status(BattleUnit.Status.POISON) == 2, "first attack poisons once: %d" % foe.get_status(BattleUnit.Status.POISON))
	sim._attack(sim.units[1], foe)
	t.check(foe.get_status(BattleUnit.Status.POISON) == 4, "every hero has a first attack")
	sim = _relic_sim("venom_fang", 2)
	foe = sim.units[2]
	foe.hp = 9999
	sim._attack(sim.units[0], foe)
	t.check(foe.get_status(BattleUnit.Status.POISON) == 2, "Poison turns do not grow per world")
	sim = _relic_sim("assassins_eye")
	foe = sim.units[2]
	foe.hp = 9999
	sim._attack(sim.units[0], foe)
	t.check(9999 - foe.hp == int(round(sim.units[0].attack * 2.5)), "first attack crits for 250%%: %d" % (9999 - foe.hp))
	var before := foe.hp
	sim._attack(sim.units[0], foe)
	t.check(before - foe.hp == sim.units[0].attack, "the second attack is normal")
	sim = _relic_sim("burning_hourglass")
	foe = sim.units[2]
	foe.hp = 9999
	sim._attack(sim.units[0], foe)
	t.check(9999 - foe.hp == sim.units[0].attack + 14, "bonus fire damage early on: %d" % (9999 - foe.hp))
	sim.tick = 51
	before = foe.hp
	sim._attack(sim.units[0], foe)
	t.check(before - foe.hp == sim.units[0].attack, "no bonus after 5 seconds")
	sim = _relic_sim("aegis_clock")
	for unit in sim.units:
		unit.stun_ticks = 9999
	for i in 49:
		t.step(sim)
	t.check(sim.units[0].block == 0, "no shield yet")
	t.step(sim)
	t.check(sim.units[0].block == 1 and sim.units[1].block == 1 and sim.commander.block == 1 and sim.units[2].block == 0,
		"after 5 seconds your side gets a shield")
	sim = _relic_sim("thorn_crown")
	sim.start()
	t.check(sim.units[0].get_status(BattleUnit.Status.THORNS) == 3 and sim.commander.get_status(BattleUnit.Status.THORNS) == 3, "thorns for everyone")
	sim = _relic_sim("angel_wing")
	var hero: BattleUnit = sim.units[0]
	sim.deal_damage(sim.units[2], hero, 9999)
	t.check(hero.hp == 30, "angel wing saves a hero")
	sim.deal_damage(sim.units[2], hero, 9999)
	t.check(not hero.is_alive(), "only once per fight")
	sim = _relic_sim("iron_heart")
	hero = sim.units[0]
	sim.lose_hp(hero, hero.max_hp / 2 + 1, "test")
	sim.lose_hp(hero, 1, "test")
	t.check(hero.block == 1, "iron heart gives block once: %d" % hero.block)
	sim = _relic_sim("powder_keg")
	var chained: int = sim.units[3].hp
	sim.deal_damage(sim.commander, sim.units[2], 99999)
	t.check(sim.units[3].hp == chained - 24, "a dying enemy explodes")
	sim = _relic_sim("frost_bell")
	sim._attack(sim.units[0], sim.units[2])
	t.check(sim.units[2].stun_ticks > 0, "first attack stuns")
	sim = _relic_sim("spell_prism")
	sim.units[0].max_mana = 100
	sim.play_spell(CardInstance.new(t.card("war_cry")))
	t.check(sim.units[0].mana == GameRules.charge_share(15), "a card gives charge")


func _relic(id: String) -> RelicData:
	return t.lib.relics[StringName(id)]


func test_unlimited_relics() -> void:
	var run := t._fresh_run()
	var owned: Array[RelicData] = []
	for i in 12:
		var rarity: CardData.Rarity = CardData.Rarity.LEGENDARY if i < 3 else CardData.Rarity.COMMON
		owned.append(t.plain_relic("many%d" % i, rarity, i < 3))
		t.check(run.add_relic(owned[i]), "relic %d is gained" % i)
	t.check(run.relics == owned and run.bonuses() == owned, "every owned relic is active")
	t.check(not run.add_relic(owned[0]) and run.relics.size() == 12, "duplicates are ignored")
	run.lock_gear()
	var anvil := _relic("relic_forgers_anvil")
	t.check(run.add_relic(anvil) and run.bonuses().has(anvil), "a relic gained in a fight is active")

	var plain := t.plain_relic("anvil_common", CardData.Rarity.COMMON, true)
	var effect: RuleRelicEffect = plain.effects[0]
	effect.rule = &"test_rule"
	effect.values = {"amount": 2.0}
	var rules := RelicRules.create([plain, anvil] as Array[RelicData], {}, run.rng)
	t.check(anvil.effects[0].values == {"boost": 50.0}, "the Anvil only boosts, by half")
	t.check(rules.val(&"test_rule", "amount") == 3.0, "the Anvil makes Commons stronger")


func test_relic_growth() -> void:
	var run := t._fresh_run()
	var knight := CardInstance.new(t.card("ember_knight"))
	var archer := CardInstance.new(t.card("thorn_archer"))
	run.deck.assign([knight, archer])
	run.act = 2
	run.place_hero(knight, Vector2i(3, 5))
	var map_node := MapNode.new()
	map_node.type = MapNode.Type.FIGHT
	map_node.encounter = t.lib.encounters[&"slimes"]
	run.map.assign([map_node])
	run.current_node = 0
	var relics := {}
	for growth: int in range(1, RuleRelicEffect.Growth.size()):
		var relic := t.plain_relic("grow%d" % growth, CardData.Rarity.COMMON, true)
		var effect: RuleRelicEffect = relic.effects[0]
		effect.growth = growth as RuleRelicEffect.Growth
		effect.max_stacks = 3
		effect.values = {"fast": 20.0, "slow": 40.0, "gold": 7.0}
		relics[growth] = relic
		run.relics.append(relic)
	var stacks := func(growth: RuleRelicEffect.Growth) -> int: return run.relic_stacks.get(relics[growth].id, 0)
	var win := func(fell: bool, seconds: float = -1.0) -> void:
		var fallen: Array[CardInstance] = []
		if fell:
			fallen.append(archer)
		run.finish_battle("player", 50, fallen, {}, seconds)
	win.call(false)
	t.check(stacks.call(RuleRelicEffect.Growth.WIN) == 1 and stacks.call(RuleRelicEffect.Growth.WIN_KEEP_ALIVE) == 1
		and stacks.call(RuleRelicEffect.Growth.FLAWLESS) == 1 and stacks.call(RuleRelicEffect.Growth.HARD_WIN) == 0, "growth after a clean win")
	t.check(stacks.call(RuleRelicEffect.Growth.FAST_WIN) == 0, "unknown time gives nothing")
	var gold_before: int = run.gold
	win.call(false, 10.0)
	t.check(stacks.call(RuleRelicEffect.Growth.FAST_WIN) == 1 and run.gold - gold_before == run.last_gold_reward + run.last_interest,
			"a fast win stacks")
	t.check(run.last_gold_reward >= map_node.encounter.gold_min + 7, "a fast win pays gold")
	for i in 3:
		win.call(false, 10.0)
	t.check(stacks.call(RuleRelicEffect.Growth.WIN) == 3 and stacks.call(RuleRelicEffect.Growth.FAST_WIN) == 3, "stacks stop at the maximum")
	t.check(run.last_gold_reward >= map_node.encounter.gold_min + 7, "gold also at max stacks")
	win.call(false, 30.0)
	t.check(stacks.call(RuleRelicEffect.Growth.FAST_WIN) == 3, "a medium win")
	win.call(true, 50.0)
	t.check(stacks.call(RuleRelicEffect.Growth.WIN_KEEP_ALIVE) == 2 and stacks.call(RuleRelicEffect.Growth.FLAWLESS) == 1
		and stacks.call(RuleRelicEffect.Growth.HARD_WIN) == 1 and stacks.call(RuleRelicEffect.Growth.FAST_WIN) == 2, "growth after a hero fell")
	var kept: int = stacks.call(RuleRelicEffect.Growth.WIN)
	run.relic_stacks[relics[RuleRelicEffect.Growth.WIN].id] = 1
	run.relics.erase(relics[RuleRelicEffect.Growth.WIN])
	win.call(false)
	t.check(kept == 3 and stacks.call(RuleRelicEffect.Growth.WIN) == 1, "only owned relics grow")

	run = t._fresh_run()
	run.deck.assign([knight, archer])
	run.map.assign([map_node])
	run.current_node = 0
	run.finish_battle("player", 50, [] as Array[CardInstance], {knight: 0.9})
	t.check(knight.scars == 0, "no scar without Veteran's Scar")
	run.add_relic(_relic("veterans_scar"))
	run.finish_battle("player", 50, [] as Array[CardInstance], {knight: 0.9, archer: 0.5})
	t.check(knight.scars == 1 and archer.scars == 0, "a scar below the HP limit")
	for i in 9:
		run.finish_battle("player", 50, [] as Array[CardInstance], {knight: 0.9})
	t.check(knight.scars == 5, "scars are capped")
	knight.origin = CardInstance.Origin.NATURE
	archer.origin = CardInstance.Origin.MECH
	run.merges_left = 9
	t.check(run.merge_preview(archer, knight).scars == 5, "the preview keeps the most scars")
	run.merge_heroes(archer, knight)
	t.check(archer.scars == 5, "a merge keeps the most scars")
	run.pending_level_ups.clear()
	run.map.clear()
	run.current_node = -1


func test_relic_offers() -> void:
	var run := t._fresh_run()
	run.rng.seed = 11
	var all: int = t.lib.relics.size()
	var needs := func(relic: RelicData) -> bool:
		return relic.needs_heroes or relic.effects.any(func(e: RelicEffect) -> bool: return e is RuleRelicEffect and e.needs != "")
	var none: Array[RelicData] = run.random_relics(all)
	t.check(not none.is_empty() and not none.any(needs), "without heroes no relics that need them")
	var knight := CardInstance.new(t.card("ember_knight"))
	run.deck.assign([knight])
	var offered: Array[RelicData] = run.random_relics(all)
	var fitting := 0
	var wrong := 0
	for relic: RelicData in t.lib.relics.values():
		for effect in relic.effects:
			if effect is RuleRelicEffect and effect.needs != "":
				var fits: bool = Array(effect.needs.split("|")).any(func(who: String) -> bool: return not who.begins_with("cards:") and RelicRules.fits(knight, who))
				fitting += int(fits)
				wrong += int(offered.has(relic) != fits)
	t.check(fitting > 0 and wrong == 0, "needs follows your heroes (%d fit, %d wrong)" % [fitting, wrong])
	var ids := {}
	for relic in offered:
		ids[relic.id] = true
	t.check(ids.size() == offered.size(), "no doubles")
	run.add_relic(offered[0])
	run.add_relic(offered[1])
	var rest: Array[RelicData] = run.random_relics(all)
	t.check(rest.size() == offered.size() - 2 and not rest.has(offered[0]) and not rest.has(offered[1]), "owned relics are not offered")

	run = t._fresh_run()

	# Previews pass stacks, and a hero on the board is seen next to the others.
	var archer := CardInstance.new(t.card("thorn_archer"))
	run.deck.assign([knight, archer])
	run.act = 2
	run.place_hero(knight, Vector2i(3, 5))
	run.place_hero(archer, Vector2i(3, 6))
	var relic := t.plain_relic("preview", CardData.Rarity.COMMON, true)
	var effect: RuleRelicEffect = relic.effects[0]
	effect.values = {"str": 10.0, "crit": 10.0}
	effect.mods = [{"who": "all", "when": "grow", "stat": "str", "value": "str"}, {"who": "alone", "when": "always", "stat": "crit", "value": "crit"}]
	var strength: int = run.preview_unit(knight).strength
	var crit: int = run.preview_unit(knight).crit_chance
	run.add_relic(relic)
	run.relic_stacks[relic.id] = 2
	t.check(run.preview_unit(knight).strength == strength + 20, "previews use stacks")
	t.check(run.preview_unit(knight).crit_chance == crit, "a hero with a neighbour is not alone")
	run.bench_hero(archer)
	t.check(run.preview_unit(knight).crit_chance == crit + 10, "a hero without neighbours is alone")
	for x in 6:
		var other := CardInstance.new(t.card("ember_knight"))
		run.deck.append(other)
		run.place_hero(other, Vector2i(x, 9))
	t.check(run.preview_unit(knight).card == knight, "preview returns the asked hero on a full board")


func test_relic_screen() -> void:
	await t.process_frame # Before the first frame nodes are not in the tree.
	var run := t._fresh_run()
	var host := Control.new()
	t.root.add_child(host)
	var bar: Control = load("res://scripts/ui/relic_bar.gd").new()
	bar.size = Vector2(600, 34)
	bar.call("setup", host)
	host.add_child(bar)
	t.check(bar.get_child_count() == 0, "no relics: nothing in the header")
	var a := t.plain_relic("ui_a", CardData.Rarity.COMMON)
	var b := t.plain_relic("ui_b", CardData.Rarity.RARE)
	run.add_relic(a)
	run.add_relic(b)
	t.check(bar.find_child("Relic_ui_a", true, false) != null and bar.find_child("Relic_ui_b", true, false) != null, "the header follows")
	var popup: Node = load("res://scripts/ui/relic_list.gd").call("open", host)
	t.check(popup.find_child("Tile_ui_a", true, false) != null and popup.get("_name").text == a.display_name, "the first relic is explained at once")
	t._press(popup, "Tile_ui_b")
	t.check(popup.get("_selected") == b, "a click selects")
	run.add_relic(t.plain_relic("ui_c", CardData.Rarity.EPIC))
	t.check(popup.find_child("Tile_ui_c", true, false) != null, "the popup follows")
	host.free()


## Every grade has its own gem on cards, heroes, gear and relics.
func test_rarity_marks() -> void:
	var ui: GDScript = load("res://scripts/ui/ui_kit.gd")
	var view_script: GDScript = load("res://scripts/ui/card_view.gd")
	var run := t._fresh_run()
	var order: Array = [CardData.Rarity.COMMON, CardData.Rarity.UNCOMMON, CardData.Rarity.RARE, CardData.Rarity.EPIC, CardData.Rarity.LEGENDARY]
	var shapes := {}
	for i in order.size():
		var rarity: CardData.Rarity = order[i]
		t.check(ui.RARITY_GRADE[rarity] == i + 1, "Epic ranks below Legendary")
		for side: int in [11, 16, 22]:
			var picture: Image = ui.rarity_texture(rarity, side).get_image()
			t.check(picture.get_width() == 32, "gem of %d px comes from the 32 px picture" % side)
			var shape := ""
			for y in 32:
				for x in 32:
					shape += "#" if picture.get_pixel(x, y).a > 0.5 else "."
			shapes[shape] = true
		for id: String in ["fire_nova", "swift_strikes", "battle_hymn"]:
			var data: CardData = t.card(id).duplicate()
			data.rarity = rarity
			for compact: bool in [false, true]:
				var view: Control = view_script.new().setup(data, 1, true, compact)
				_check_gem(view, rarity, "%s compact %s" % [id, compact])
				if not compact:
					t.check(view.find_child("RarityName", true, false).text == CardData.rarity_name(rarity), "%s names its grade" % id)
				view.free()
		var relic := t.plain_relic("gem", rarity)
		var button: Control = ui.relic_card(relic, func() -> void: pass)
		_check_gem(button, rarity, "relic card")
		t.check(button.find_child("RarityName", true, false).text == CardData.rarity_name(rarity), "a relic card names its grade")
		button.free()
		run.relics.assign([relic])
		var popup: Control = load("res://scripts/ui/relic_list.gd").new()
		t.root.add_child(popup)
		_check_gem(popup.find_child("Tile_gem", true, false), rarity, "relic tile")
		t.check(popup.find_child("RarityName", true, false).text == CardData.rarity_name(rarity), "the relic detail names its grade")
		popup.free()
	t.check(shapes.size() == 5, "every grade has its own shape")
	for id: String in ["hex", "emberroot"]:
		var plain: Control = view_script.new().setup(t.card(id))
		t.check(plain.find_child("RarityGem", true, false) == null and plain.find_child("RarityName", true, false) == null, "%s has no grade" % id)
		plain.free()
	run.relics.clear()


func _check_gem(node: Node, rarity: CardData.Rarity, what: String) -> void:
	var gem := node.find_child("RarityGem", true, false) as TextureRect
	var grade: int = [CardData.Rarity.COMMON, CardData.Rarity.UNCOMMON, CardData.Rarity.RARE, CardData.Rarity.EPIC, CardData.Rarity.LEGENDARY].find(rarity) + 1
	t.check(gem != null and gem.texture.resource_path.ends_with("rarity_%d.png" % grade), "%s shows the gem of grade %d" % [what, grade])
