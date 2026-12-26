extends RefCounted
## Spells, their effects and You in a fight. Part of tests/run_tests.gd.

const Runner := preload("res://tests/run_tests.gd")

var t: Runner ## The test run: check(), lib and the shared helpers.


func _init(tests: Runner) -> void:
	t = tests


func test_spell_screens() -> void:
	await t.process_frame
	var ui: GDScript = load("res://scripts/ui/ui_kit.gd")
	t.check(ui.spell_group_of(t.card("poison_cloud")) == CardData.SpellGroup.DEBUFF
		and ui.spell_group_of(t.card("war_cry")) == CardData.SpellGroup.BUFF
		and ui.spell_group_of(t.card("healing_potion")) == CardData.SpellGroup.HEALING
		and ui.spell_group_of(t.card("life_drain")) == CardData.SpellGroup.DAMAGE, "older spells get a group from their effects")
	var view_script: GDScript = load("res://scripts/ui/card_view.gd")
	var view: Control = view_script.new().setup(t.card("battle_hymn"), 4, true, true)
	t.root.add_child(view)
	t.check(view.find_child("TextPlate", true, false) != null and view.find_child("Rarity", true, false) != null,
		"a long spell text gets a taller box, the rarity shows")
	view.free()
	var builder: Control = load("res://scripts/screens/deck_builder_screen.gd").new()
	t.root.add_child(builder)
	var editor: Control = builder.editor
	editor.toggle_group(CardData.SpellGroup.DAMAGE)
	editor.toggle_element(CardData.Element.FIRE)
	var shown: Array = editor.shown_cards()
	var fits := func(c: CardData) -> bool:
		return c.is_castable() and c.element == CardData.Element.FIRE and ui.spell_group_of(c) == CardData.SpellGroup.DAMAGE
	t.check(not shown.is_empty() and shown.all(fits), "spell sub-filters")
	builder.free()
	var numbers: GDScript = load("res://scripts/ui/token_numbers.gd")
	t.check(numbers.short_note("+12 Strength, +10% damage taken, +15% Crit") == "+12 Strength\n+10% taken +1", "short buff notes")


func test_spells_and_relics() -> void:
	var sim := t._sim([], "slimes")
	sim.start()
	var slime := sim.units[0]
	var fireball := CardInstance.new(t.card("fireball"))
	for u in sim.units:
		t._clear_defenses(u)
	sim.play_spell(fireball, null, Vector2(slime.cell))
	t.check(slime.hp == slime.max_hp - 25, "fireball hits a slime for 25")
	var relics: Array[RelicData] = [t.lib.relics[&"phoenix_feather"]]
	var fire_sim := t._sim([], "golem_pair", 1, relics)
	fire_sim.start()
	for u in fire_sim.units:
		t._clear_defenses(u)
	for i in range(1, fire_sim.units.size()):
		fire_sim.units[i].cell = Vector2i(i - 1, 0)
	fire_sim.units[0].cell = Vector2i(3, 4)
	fire_sim.play_spell(fireball, null, Vector2(3, 4))
	var lost := 0
	for u in fire_sim.units:
		lost += u.max_hp - u.hp
	t.check(lost == 25, "phoenix feather adds no damage: %d" % lost)
	t.check(fire_sim.units.any(func(u: BattleUnit) -> bool: return u.get_status(BattleUnit.Status.BURN) == 2), "phoenix feather gives Burn")
	var guard_relic: Array[RelicData] = [t.lib.relics[&"bulwark_banner"]]
	var banner := t._sim([t._hero("tide_guardian", Vector2i(3, 5))], "slimes", 1, guard_relic)
	t.check(banner.units[0].max_hp == 223, "bulwark banner gives guardians 23 HP: %d" % banner.units[0].max_hp)
	# Win with spells only.
	var only_spells := t._sim([], "slimes", 3)
	only_spells.start()
	var casts := 0
	while not only_spells.finished and casts < 200: # HP grew with the slower fights.
		only_spells.play_spell(CardInstance.new(t.card("fireball")))
		casts += 1
	t.check(only_spells.winner == "player", "you can win with spells only (%d casts)" % casts)


func test_you_fights() -> void:
	var plain := t._solo(null)
	t.check(plain.commander.max_hp == 50 and plain.commander.strength == 0, "no You: nothing changes")
	var bare := t._solo(t._you([]))
	t.check(bare.commander.max_hp == 50 and bare.commander.strength == 0 and bare.commander.attack == 0,
		"no heroes and no gear: no bonus by itself")
	var sim := t._solo(t._you([t._plain_gear(2, 10), "fire_nova"]), [], 30)
	var you := sim.commander
	t.check(you.max_hp == 60 and you.hp == 36, "gear HP keeps the same share of the bar: %d/%d" % [you.hp, you.max_hp])
	t.check(you.attack == t.lib.rules.you_attack + 2 and you.strength == 5, "you attack %d, Strength %d" % [you.attack, you.strength])
	t.check(you.element == CardData.Element.FIRE and you.max_mana > 0, "gear gives element and mana")
	for u in sim.units:
		u.hp = 100000
		u.attack = mini(u.attack, 1) # You must live to act; a hit of world 1 kills 60 points at once.
	sim.start()
	var seen := {}
	for i in 600:
		you.hp = you.max_hp
		for e in t.step(sim):
			if e.get("unit", "") == "player":
				seen[e["type"]] = true
		if sim.finished:
			break
	t.check(seen.has("attack") and seen.has("mana") and seen.has("skill"), "you attack and cast: %s" % [seen.keys()])
	var end := t._solo(t._you([]), [], 50)
	end.start()
	end.commander.hp = end.commander.max_hp / 2 + 1
	for u in end.units:
		u.hp = 0
	end._check_end()
	t.check(t._events_of(end.take_events(), "battle_end")[0]["player_hp"] == 26, "HP goes back to the run scale, rounded up")
	var healer := t._solo(t._you([]))
	healer.commander.hp = 10
	healer.play_spell(CardInstance.new(t.card("healing_potion")))
	t.check(healer.commander.hp > 10, "a solo player can heal with ally cards")


func test_prepared_cards() -> void:
	t.check(t.card("barrier").needs_target() and not t.card("fireball").needs_target(), "needs_target")
	var sim := t._sim([t._hero("ember_knight", Vector2i(3, 5))], "slimes")
	var knight := sim.units[0]
	sim.play_spell(CardInstance.new(t.card("barrier")), knight)
	t.check(knight.shield > 0 and sim.commander.shield == 0, "SELF goes to the focus")
	t.check(sim.command_log[-1]["focus"] == knight.id, "the focus is logged")
	sim.play_spell(CardInstance.new(t.card("barrier")))
	t.check(sim.commander.shield > 0, "without focus it is yours")


func test_aimed_spells() -> void:
	var fireball := CardInstance.new(t.card("fireball"))
	var potion := CardInstance.new(t.card("golden_clover"))
	t.check(fireball.data.is_aimed() and fireball.data.aims_at_enemies() and not potion.data.aims_at_enemies(), "aimed sides")
	t.check(not t.card("barrier").is_aimed() and t.card("barrier").needs_target(), "player cards stay unaimed")
	var sim := t._sim([], "imps")
	sim.start()
	t.check(sim.units.size() >= 3, "three enemies to aim at")
	var cells: Array[Vector2i] = [Vector2i(0, 0), Vector2i(4, 2), Vector2i(5, 2)]
	for i in range(3, sim.units.size()):
		sim.units[i].hp = 0
	for i in 3:
		t._clear_defenses(sim.units[i])
		sim.units[i].cell = cells[i]
	var best := sim.best_aim(fireball)
	var picked := sim.aim_targets(fireball, best)
	t.check(picked.size() == 2 and picked.has(sim.units[1]) and picked.has(sim.units[2]), "best_aim picks the group: %s" % best)
	var edge := sim.units[1].cell.x - fireball.data.aim_radius
	t.check(sim.aim_targets(fireball, Vector2(edge, 2)).has(sim.units[1]), "the edge of the radius hits")
	t.check(not sim.aim_targets(fireball, Vector2(edge - 0.1, 2)).has(sim.units[1]), "past the radius misses")
	sim.play_spell(fireball, null, Vector2(2, 9))
	t.check(sim.units.slice(0, 3).all(func(u: BattleUnit) -> bool: return u.hp == u.max_hp), "an empty circle does nothing")
	sim.take_events()
	sim.play_spell(fireball)
	var event: Dictionary = t._events_of(sim.take_events(), "spell")[0]
	t.check(event["aim"] == best and event["radius"] == fireball.data.aim_radius and sim.command_log[-1]["aim"] == best, "no aim means best_aim")
	t.check(sim.units[0].hp == sim.units[0].max_hp and sim.units[1].hp < sim.units[1].max_hp
		and sim.units[2].hp < sim.units[2].max_hp, "inside is hit, outside is not")

	# What lights up while aiming is what gets hit: a small circle takes both, a single hit one.
	var sweep := t._spell_of([t.make_effect(DamageEffect.new(), {"target": Effect.Target.ALL_ENEMIES, "amount": 5})], 0, 1, 0.8)
	for data: CardData in [sweep.data, t.card("sunken_pearl"), t.card("eclipse_execution")]:
		var blow := CardInstance.new(data)
		var pair := t._sim([], "imps")
		pair.start()
		for i in pair.units.size():
			t._clear_defenses(pair.units[i])
			pair.units[i].max_hp = 100000
			pair.units[i].hp = 100000 if i < 3 else 0
			pair.units[i].cell = cells[i % 3]
		var between := Vector2(4.5, 2)
		var lit := pair.aim_targets(blow, between)
		var both := data == sweep.data
		t.check(lit.size() == (2 if both else 1), "%s lights up %d" % [data.id, lit.size()])
		if both:
			t.check(pair.aim_targets(blow, pair.best_aim(blow)).size() == 2, "best_aim takes both")
		pair.play_spell(blow, null, between)
		for unit in pair.units.slice(0, 3):
			t.check((unit.hp < unit.max_hp) == lit.has(unit), "%s hits exactly what lit up" % data.id)

	# Lines: full width or length, `aim_radius` is half the thickness.
	for shape: CardData.AimShape in [CardData.AimShape.ROW, CardData.AimShape.COLUMN]:
		var row := shape == CardData.AimShape.ROW
		var line := t._spell_of([t.make_effect(DamageEffect.new(), {"target": Effect.Target.ALL_ENEMIES, "amount": 5})], 0, 1, 0.9)
		line.data.aim_shape = shape
		var lines := t._sim([], "imps")
		lines.start()
		for i in lines.units.size():
			t._clear_defenses(lines.units[i])
			lines.units[i].hp = lines.units[i].max_hp if i < 3 else 0
		var spots: Array[Vector2i] = [Vector2i(0, 1), Vector2i(6, 2), Vector2i(3, 4)]
		for i in 3:
			lines.units[i].cell = spots[i] if row else Vector2i(spots[i].y, spots[i].x)
		var aim := lines.best_aim(line)
		t.check((aim.y if row else aim.x) == 1.5, "best_aim puts a line between cells: %s" % aim)
		var caught := lines.aim_targets(line, aim)
		t.check(caught == [lines.units[0], lines.units[1]], "a line hits from end to end")
		lines.play_spell(line)
		var cast: Dictionary = t._events_of(lines.take_events(), "spell")[0]
		t.check(cast["shape"] == shape and cast["aim"] == aim, "the spell event carries the shape")
		t.check(lines.units[0].hp < lines.units[0].max_hp and lines.units[1].hp < lines.units[1].max_hp
			and lines.units[2].hp == lines.units[2].max_hp, "only the line is hit")
		t.check(line.data.build_description(1).contains("in the row" if row else "in the column"), "line text: " + line.data.build_description(1))

	var heal := t._sim([t._hero("ember_knight", Vector2i(0, 5)), t._hero("thorn_archer", Vector2i(6, 9))], "slimes")
	heal.start()
	var near := heal.living(BattleSim.Team.PLAYER)[0]
	var far := heal.living(BattleSim.Team.PLAYER)[1]
	near.hp = near.max_hp - 1
	far.hp = 1
	t.check(heal.best_aim(potion).distance_to(Vector2(far.cell)) <= potion.data.aim_radius, "best_aim heals the most hurt")
	near.hp = 10
	heal.play_spell(potion, null, Vector2(near.cell))
	t.check(near.hp > 10 and far.hp == 1, "a heal only reaches its circle")
	var before := near.hp
	heal.mult.last_element = CardData.Element.NEUTRAL # Water after Earth would set off a combo that heals.
	heal.play_spell(CardInstance.new(t.card("golden_clover")), null, Vector2(3, 0))
	t.check(near.hp == before and far.hp == 1 and heal.commander.hp == heal.commander.max_hp, "an empty heal circle does nothing")

	var solo := t._solo(t._you([]))
	solo.commander.hp = 10
	t.check(solo.aim_targets(potion, Vector2.ZERO) == [solo.commander], "a solo player is in every ally circle")
	solo.play_spell(potion, null, Vector2.ZERO)
	t.check(solo.commander.hp > 10, "solo ally card heals You")

	var fight := func() -> String:
		var run := t._sim([t._hero("ember_knight", Vector2i(3, 5)), t._hero("thorn_archer", Vector2i(2, 9))], "imps", 42)
		run.start()
		while not run.finished:
			t.step(run)
			if run.tick == 30:
				run.play_spell(CardInstance.new(t.card("fireball")), null, Vector2(3, 3))
			elif run.tick == 60:
				run.play_spell(CardInstance.new(t.card("inferno")))
		return str([run.tick, run.commander.hp, run.units.map(func(u: BattleUnit) -> int: return u.hp), run.command_log])
	t.check(fight.call() == fight.call(), "same seed and aims give the same fight")

	t.check(t.card("nano_repair").build_description(1).contains("Heal 10"), "heal text")
	var drain := t.card("life_drain").build_description(1)
	t.check(drain.contains("Deal 15 damage") and drain.contains("DAVID heals 15"), "drain text: " + drain)


func test_light_root_shock() -> void:
	var light := CardData.Element.LIGHT
	t.check(BattleSim.element_factor(t.lib.rules, light, CardData.Element.DARK) == t.lib.rules.element_strong, "Light is strong against Dark")
	t.check(BattleSim.element_factor(t.lib.rules, CardData.Element.DARK, light) == t.lib.rules.element_strong, "Dark is strong against Light")
	t.check(BattleSim.element_factor(t.lib.rules, light, CardData.Element.FIRE) == 1.0, "Light is neutral to Fire")
	var sim := t._sim([t._hero("ember_knight", Vector2i(3, 9))], "slimes")
	var slime := sim.units[1]
	t._clear_defenses(slime)
	slime.element = CardData.Element.NEUTRAL
	sim._current_element = CardData.Element.NEUTRAL
	var before := slime.hp
	sim.add_status(slime, BattleUnit.Status.SHOCK, 2)
	sim.deal_damage(sim.units[0], slime, 8)
	t.check(before - slime.hp == int(round(8 * t.lib.rules.shock_factor)), "a shocked enemy takes more damage")
	var cell := slime.cell
	sim.add_status(slime, BattleUnit.Status.STUN, 5)
	sim.start()
	for i in 20:
		t.step(sim)
	t.check(slime.cell == cell, "a stunned enemy does not walk")
	# A skill that hits every enemy sets off one reaction.
	var cleric := t._sim([t._hero("solpetal", Vector2i(3, 5), 1)], "goblins")
	for unit in cleric.living(BattleSim.Team.ENEMY):
		unit.mark = CardData.Element.FIRE
	cleric.cast_hero_skill(cleric.units[0], {"unit": t.card("solpetal").unit, "index": 0, "part": false})
	t.check(not cleric._take_events().any(func(e: Dictionary) -> bool: return e["type"] in ["reaction", "mark"]), "heroes neither mark nor react")
	BattleSim.hero_pairs = true
	cleric.cast_hero_skill(cleric.units[0], {"unit": t.card("solpetal").unit, "index": 0, "part": false})
	BattleSim.hero_pairs = false
	var reactions := cleric._take_events().filter(func(e: Dictionary) -> bool: return e["type"] == "reaction")
	t.check(reactions.size() == 1, "one reaction per cast: %d" % reactions.size())


# ---------------------------------------------------------------- spell building blocks


func test_spell_effects() -> void:
	var target := Effect.Target
	t.check(target.WEAKEST_ALLY == 5 and target.WEAKEST_ENEMY == 6 and target.ALLY == 10, "target order")
	var sim := t._spell_sim()
	var hero := sim.units[0]
	var other := sim.units[1]
	var foe := sim.units[2]
	var foes := sim.living(BattleSim.Team.ENEMY)

	# Targets.
	foes[1].hp = 100
	foes[0].attack = 500
	other.attack = 900
	t.check(sim.get_targets(sim.commander, target.WEAKEST_ENEMY) == [foes[1]] and sim.get_targets(sim.commander, target.STRONGEST_ENEMY) == [foes[0]]
		and sim.get_targets(sim.commander, target.STRONGEST_ALLY) == [other], "ranked targets")
	foes[1].max_mana = 100
	foes[1].mana = 90
	t.check(sim.get_targets(sim.commander, target.FULLEST_ENEMY) == [foes[1]], "fullest enemy")
	t.check(sim.get_targets(sim.commander, target.RANDOM_ENEMY, null, 9).size() == foes.size(), "distinct random targets")
	t.check(sim.get_targets(sim.commander, target.ENEMY, null, 2).size() == 2 and sim.get_targets(sim.commander, target.ALLY).size() == 1, "counts")
	t.check(sim.get_targets(foe, target.ALLY) == [foe], "an enemy's ally is an enemy")
	var solo := t._solo(t._you([]))
	t.check(solo.get_targets(solo.commander, target.STRONGEST_ALLY) == [solo.commander] and solo.get_targets(solo.commander, target.ALLY) == [solo.commander], "solo is its own ally")

	# Stat mods: every field, renewal, adding up, expiry.
	var all := {"strength": 50.0, "crit": 5.0}
	var fields := func() -> Array: return [hero.strength, hero.crit_chance]
	hero.strength = 100
	var before: Array = fields.call()
	var buff := t._spell_of([t.make_effect(StatModEffect.new(), {"target": target.STRONGEST_ALLY, "stats": all, "turns": 1.0, "growth": 0.0})])
	other.attack = 1
	sim.play_spell(buff)
	t.check(fields.call() == [150, before[1] + 5], "stat keys: %s" % str(fields.call()))
	sim.play_spell(buff)
	t.check(hero.strength == 150 and hero.mods.size() == 1, "the same card renews")
	sim.add_mod(hero, "second", {"strength": 10.0}, 0.5)
	t.check(hero.strength == 160, "different cards add up")
	hero.change_stat(HeroSkill.Buff.CRIT, 5)
	sim.tick = sim.turn_ticks()
	sim._tick_mods()
	t.check(hero.strength == 150, "still active on its last tick")
	sim.tick = sim.turn_ticks() + 1
	sim._tick_mods()
	hero.change_stat(HeroSkill.Buff.CRIT, -5)
	t.check(fields.call() == before and hero.mods.is_empty(), "expiry restores: %s" % str(fields.call()))

	var grown: StatModEffect = t.make_effect(StatModEffect.new(), {"stats": {"attack": 10.0, "undying": 1.0}, "turns": 1.0, "turns_per_level": 0.2})
	t.check(grown.get_stats(2) == {"attack": 15.0, "undying": 1.0} and grown.get_turns(2) == 1.0 and grown.get_turns(3) == 2.0, "growth per level: %s %s" % [grown.get_stats(2), grown.get_turns(2)])
	t.check(grown.describe_in(0, true).contains("can't drop below 1 HP") and grown.describe_in(0, true).ends_with("for 1 turn"), "mod text")
	var weakest: Effect = t.make_effect(HealEffect.new(), {"target": target.WEAKEST_ALLY, "target_count": 3})
	t.check(weakest.describe_in(0, true).contains("to the 3 weakest heroes in the circle"), "count text")

	sim = t._spell_sim()
	sim.tick = 0
	sim.add_mod(sim.units[0], "o", {"strength": 5.0}, 0.0, StatModEffect.When.OPENING)
	sim.add_mod(sim.units[0], "l", {"crit": 5.0}, 0.0, StatModEffect.When.LATE)
	t.check(sim.units[0].strength == 5 and sim.units[0].crit_chance == 0, "opening mod")
	sim.tick = sim.ticks(BattleSim.OPENING_TURNS)
	sim._tick_mods()
	t.check(sim.units[0].strength == 0 and sim.units[0].crit_chance == 5, "late mod")

	# Combat keys.
	sim = t._spell_sim()
	hero = sim.units[0]
	foe = sim.units[2]
	hero.element = CardData.Element.NEUTRAL
	var hit := func(amount: int) -> int:
		var hp := foe.hp
		sim.deal_damage(hero, foe, amount)
		return hp - foe.hp
	sim.add_mod(hero, "a", {"strength": 50.0}, 0.0)
	sim.add_mod(foe, "b", {"taken": 100.0}, 0.0)
	t.check(hit.call(10) == 70, "dealt and taken, Strength on top")
	sim.add_mod(foe, "b", {"taken": -90.0}, 0.0)
	t.check(hit.call(100) == 90, "taken is capped")
	foe.mods.clear()
	sim.add_mod(foe, "d", {"dodge": 100.0, "speed": -9.0, "extra_heal": -50.0}, 0.0)
	t.check(foe.mod_of("dodge") == 60.0 and is_equal_approx(foe.hits_per_turn(), BattleUnit.MIN_HITS), "caps and speed floor")
	sim.add_mod(hero, "m", {"miss": 60.0}, 0.0)
	sim.take_events()
	for i in 30:
		sim._attack(hero, foe)
	t.check(not t._events_of(sim.take_events(), "miss").is_empty(), "attacks can miss")
	foe.hp = 500
	sim.heal(foe, 100)
	t.check(foe.hp == 550, "less from every heal")
	foe.max_mana = 100
	foe.mana = 0
	sim.add_mod(foe, "mana", {"mana": 50.0, "endless_burn": 1.0, "undying": 1.0, "unstoppable": 1.0, "burn_attackers": 2.0, "mend": 60.0}, 0.0)
	sim.gain_mana(foe, 10)
	t.check(foe.mana == 15, "mana gain")
	for status in [BattleUnit.Status.STUN]:
		sim.add_status(foe, status, 2)
		t.check(foe.get_status(status) == 0, "unstoppable")
	sim.stun(foe, 10)
	t.check(foe.stun_ticks == 0, "no stun")
	sim.add_status(sim.units[1], 9 as BattleUnit.Status, 2)
	t.check(sim.units[1].statuses.get(9, 0) == 0, "a retired status number does nothing")
	sim.add_status(foe, BattleUnit.Status.BURN, 3)
	sim._turn_statuses(foe)
	t.check(foe.get_status(BattleUnit.Status.BURN) == 3, "endless burn")
	var hp_before := foe.hp
	sim._tick_regen(foe)
	t.check(foe.hp == hp_before + 10, "mend, less 50 from every heal: %d" % (foe.hp - hp_before))
	sim.deal_damage(hero, foe, 5)
	t.check(hero.get_status(BattleUnit.Status.BURN) == 2, "attackers burn")
	sim.deal_damage(hero, foe, 99999)
	sim.lose_hp(foe, 99999, "Burn")
	t.check(foe.hp == 1, "undying")
	hero.mods.clear()
	sim._refresh_mods(hero)
	hero.hp = 500
	sim.add_mod(hero, "ls", {"leech": 20.0, "crit_damage": 100.0}, 0.0)
	sim.deal_damage(hero, sim.units[3], 40)
	t.check(hero.hp == 520, "healing per hit: %d" % hero.hp)

	# Damage, heal and block fields.
	sim = t._spell_sim()
	hero = sim.units[0]
	foe = sim.units[2]
	foe.block = 30
	sim.play_spell(t._spell_of([t.make_effect(DamageEffect.new(), {"amount": 100, "pierce": 50, "strip_block": true})]), null)
	var struck: Array = sim.units.filter(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.ENEMY and u.hp < u.max_hp)
	t.check(struck.size() == 1, "one enemy hit")
	var mark: BattleUnit = struck[0]
	mark.hp = 100
	mark.block = 30
	mark.element = CardData.Element.NEUTRAL
	sim.deal_damage(sim.commander, mark, 20, false, {"true": true, "strip_block": true})
	t.check(mark.hp == 80 and mark.block == 0, "true damage, strip: %d" % mark.hp)
	var finisher: DamageEffect = t.make_effect(DamageEffect.new(), {"amount": 20, "per_level": 0, "execute_below": 50,
		"execute_bonus": 15, "execute_bonus_per_level": 5})
	mark.hp = mark.max_hp
	t.check(finisher.amount_against(sim, mark, 1) == 20.0, "no execute above the line")
	mark.hp = 1
	t.check(finisher.amount_against(sim, mark, 1) == 40.0 and finisher.describe(1).contains("+20 below 50% HP"), "execute points")
	mark.hp = 60
	hero.hp = 200
	sim.play_spell(t._spell_of([t.make_effect(HealEffect.new(), {"amount": 10, "target": target.WEAKEST_ALLY, "low_bonus": 30, "low_bonus_per_level": 9})]))
	t.check(hero.hp == 200 + 10 + 30, "low heal: %d" % hero.hp)
	hero.block = 0
	sim.play_spell(t._spell_of([t.make_effect(BlockEffect.new(), {"target": target.ALL_ALLIES})]))
	t.check(hero.block == 1, "Block is a count: %d" % hero.block)
	hero.strength = 10

	# Mana, cleanse, corrupt, HP cost, pull, revive.
	hero.max_mana = 100
	hero.mana = 90
	sim.play_spell(t._spell_of([t.make_effect(ManaEffect.new(), {"amount": 50, "target": target.ALL_ALLIES})]))
	t.check(hero.mana == 99, "given mana never casts")
	sim.play_spell(t._spell_of([t.make_effect(ManaEffect.new(), {"amount": -20, "per_level": 5, "target": target.ALL_ALLIES})], 0, 2))
	t.check(hero.mana == 99 - GameRules.charge_share(25), "drain grows with level")
	sim.play_spell(t._spell_of([t.make_effect(ManaEffect.new(), {"empty": true, "target": target.ALL_ALLIES})]))
	t.check(hero.mana == 0, "empty")
	sim.add_status(hero, BattleUnit.Status.POISON, 3)
	sim.add_status(hero, BattleUnit.Status.STUN, 2)
	sim.add_mod(hero, "bad", {"strength": -20.0, "crit": 3.0}, 0.0)
	sim.play_spell(t._spell_of([t.make_effect(CleanseEffect.new(), {"count": 1, "target": target.ALL_ALLIES})]))
	t.check(hero.stun_ticks == 0 and hero.get_status(BattleUnit.Status.POISON) == 3, "cleanse counts")
	sim.take_events()
	sim.play_spell(t._spell_of([t.make_effect(CleanseEffect.new(), {"target": target.ALL_ALLIES})]))
	t.check(hero.get_status(BattleUnit.Status.POISON) == 0 and hero.mod_of("strength") == 0.0 and hero.mod_of("crit") == 3.0, "cleanse all, also Poison")
	t.check(not t._events_of(sim.take_events(), "cleanse").is_empty(), "cleanse event")
	foe.block = 10
	sim.add_status(foe, BattleUnit.Status.STRENGTH, 2)
	sim.add_mod(foe, "good", {"crit": 5.0}, 0.0)
	sim.corrupt(foe, 2)
	t.check(foe.block == 0 and foe.get_status(BattleUnit.Status.STRENGTH) == 0 and foe.mod_of("crit") == 0.0
		and foe.get_status(BattleUnit.Status.WEAK) == 6, "corrupt")
	hero.hp = 100
	sim.play_spell(t._spell_of([t.make_effect(HpCostEffect.new(), {"amount": 30, "target": target.ALL_ALLIES})]))
	t.check(hero.hp == 70, "hp cost")
	hero.hp = 1
	sim.play_spell(t._spell_of([t.make_effect(HpCostEffect.new(), {"amount": 100, "target": target.ALL_ALLIES})]))
	t.check(hero.hp == 1, "never deadly")
	var boss := sim.units[3]
	boss.is_boss = true
	foe.cell = Vector2i(0, 2)
	boss.cell = Vector2i(6, 2)
	sim.play_spell(t._spell_of([PullEffect.new()], 0, 1, 3.7), null, Vector2(3, 2))
	t.check(Vector2(foe.cell).distance_to(Vector2(3, 2)) <= 1.5 and boss.cell == Vector2i(6, 2), "pull: %s" % foe.cell)

	var revive := t._spell_of([ReviveEffect.new()])
	hero.hp = 1000
	sim.units[1].hp = 100
	sim.play_spell(revive)
	t.check(sim.units[1].hp == 120, "revive fallback heals")
	sim.add_mod(hero, "x", {"strength": 5.0}, 0.0)
	sim.lose_hp(hero, 99999, "Burn")
	sim.take_events()
	sim.units[1].cell = hero.cell
	sim.play_spell(revive)
	t.check(hero.is_alive() and hero.hp == 60 and hero.strength == 10 and hero.cell != sim.units[1].cell, "revive")
	t.check(not t._events_of(sim.take_events(), "revived").is_empty(), "revived event")

	# Level bonuses.
	var damage_group := CardData.SpellGroup.DAMAGE
	sim = t._spell_sim()
	sim._spell = {"group": damage_group, "level": 3, "card": "x"}
	t.check(sim.hit_options(DamageEffect.new())["pierce"] == 15 and sim.hit_options(DamageEffect.new())["crit"] == 0, "damage Lv3")
	sim._spell["level"] = 4
	t.check(sim.hit_options(DamageEffect.new())["crit"] == 20, "damage Lv4")
	sim._spell = {}
	var fire := t._spell_of([t.make_effect(DamageEffect.new(), {"amount": 1, "target": target.ALL_ENEMIES})], damage_group, 2)
	fire.data.element = CardData.Element.FIRE
	sim.play_spell(fire)
	t.check(sim.units[2].mark_bonus == CardData.LEVEL_MARK, "marks react stronger")

	sim = t._spell_sim()
	hero = sim.units[0]
	hero.hp = 400
	sim.add_status(hero, BattleUnit.Status.BURN, 3)
	sim.play_spell(t._spell_of([t.make_effect(HealEffect.new(), {"amount": 100, "per_level": 0, "target": target.WEAKEST_ALLY})], CardData.SpellGroup.HEALING, 4))
	t.check(hero.hp == 508 and hero.get_status(BattleUnit.Status.BURN) == 0 and hero.mod_of("mend") == 8.0, "healing bonuses: %d %s" % [hero.hp, hero.mod_of("mend")])
	sim.play_spell(t._spell_of([t.make_effect(HealEffect.new(), {"amount": 2000, "target": target.ALL_ALLIES})], CardData.SpellGroup.HEALING, 4))
	t.check(hero.hp == hero.max_hp and hero.block == 1, "overheal becomes 1 Block")

	sim = t._spell_sim()
	hero = sim.units[0]
	hero.max_mana = 100
	hero.mana = 0
	sim.play_spell(t._spell_of([t.make_effect(StatModEffect.new(), {"target": target.ALL_ALLIES, "stats": {"crit": 1.0}, "turns": 1.0})],
		CardData.SpellGroup.BUFF, 4))
	t.check(hero.mana == GameRules.charge_share(10), "buff Lv3 charge")
	sim.tick = 40
	sim.deal_damage(hero, sim.units[2], 99999)
	t.check(hero.mods[0]["until"] == 40 + sim.ticks(2), "a kill renews the buff: %d" % hero.mods[0]["until"])

	sim = t._spell_sim()
	foes = sim.living(BattleSim.Team.ENEMY)
	sim.play_spell(t._spell_of([t.make_effect(ApplyStatusEffect.new(), {"status": BattleUnit.Status.POISON, "stacks": 5, "per_level": 0,
		"target": target.STRONGEST_ENEMY})], CardData.SpellGroup.DEBUFF, 4))
	var cursed: BattleUnit = foes.filter(func(u: BattleUnit) -> bool: return u.get_status(BattleUnit.Status.POISON) > 0)[0]
	t.check(cursed.mod_of("extra_heal") == -10.0, "debuff Lv3")
	sim.lose_hp(cursed, 99999, "Burn")
	var heirs := sim.living(BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool: return u.get_status(BattleUnit.Status.POISON) == 5)
	t.check(heirs.size() == 1 and heirs[0].mod_of("extra_heal") == -10.0 and heirs[0].spread.is_empty(), "debuffs jump once")

	var texts := t._spell_of([t.make_effect(DamageEffect.new(), {})], damage_group)
	t.check(not texts.data.build_description(1).contains("Bonus") and texts.data.build_description(4).contains("20% Crit"), "bonus text")

	# A fight with an expired mod ends like one without.
	var fight := func(with_mod: bool) -> String:
		var run := t._sim([t._hero("ember_knight", Vector2i(3, 5)), t._hero("thorn_archer", Vector2i(2, 9))], "imps", 42)
		run.start()
		if with_mod:
			run.add_mod(run.units[0], "none", {"crit": 0.0}, 2.0)
		run.run_to_end()
		return str([run.tick, run.commander.hp, run.units.map(func(u: BattleUnit) -> int: return u.hp), run.rng.state])
	t.check(fight.call(false) == fight.call(true), "no working mods, same fight")
