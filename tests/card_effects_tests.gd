extends RefCounted
## Once per battle, heal of missing HP, SKILL sooner, Burn and leech on hits, Block removal, doubled and
## jumping damage, Silence on Dark hits, rise, Rage in the opening, David's own effects. Part of tests/run_tests.gd.

var t ## The test run: check(), _sim(), _hero(), _spell_of().


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Card effects")
	_test_once_per_battle()
	_test_heal_missing()
	_test_skill_sooner()
	_test_burn_and_leech()
	_test_block_and_damage()
	_test_silence()
	_test_rise()
	_test_opening_rage()
	_test_on_david()
	_test_counts_and_texts()
	_test_card_words()
	_test_from_level()


func _fight(heroes: int = 2) -> BattleSim:
	var entries := [t._hero("mosswarden", Vector2i(3, 5)), t._hero("aegis_01", Vector2i(2, 6))].slice(0, heroes)
	var sim: BattleSim = t._sim(entries, "slimes")
	sim.start()
	for unit in sim.units:
		unit.max_hp = 1000
		unit.hp = 500
		unit.block = 0
		unit.crit_chance = 0
	sim.commander.max_hp = 500
	sim.commander.hp = 300
	return sim


func _heroes(sim: BattleSim) -> Array[BattleUnit]:
	return sim.living(BattleSim.Team.PLAYER)


func _foe(sim: BattleSim) -> BattleUnit:
	return sim.living(BattleSim.Team.ENEMY)[0]


func _effect(script: GDScript, target: Effect.Target, values: Dictionary = {}) -> Effect:
	var effect: Effect = script.new()
	effect.target = target
	for key: String in values:
		effect.set(key, values[key])
	return effect


func _damage(values: Dictionary = {}) -> Effect:
	var all := {"amount": 15.0, "per_level": 0.0}
	all.merge(values)
	return _effect(DamageEffect, Effect.Target.ENEMY, all)


func _mod(stats: Dictionary, target: Effect.Target = Effect.Target.ALLY, turns: float = 1.0) -> Effect:
	return _effect(StatModEffect, target, {"stats": stats, "turns": turns, "turns_per_level": 0.0})


func _text(effects: Array, level: int = 1) -> String:
	return t._spell_of(effects, 0, level).data.build_description(level)


func _test_once_per_battle() -> void:
	var once: CardInstance = t._spell_of([_damage()])
	once.data.once_per_battle = true
	var other: CardInstance = t._spell_of([_damage()])
	var cards: Array[CardInstance] = [once, other]
	var deck := FightDeck.new(t.lib.rules, cards, 2, 9, RandomNumberGenerator.new())
	deck.start()
	t.check(deck.pay(once), "played")
	deck.put_away(once)
	t.check(not deck.all_cards().has(once), "gone for the fight")
	t.check(deck.return_card({"card": once.uid, "hero": 0}) == null, "nothing gives it back")
	t.check(deck.pay(other), "the other one is played")
	deck.put_away(other)
	t.check(deck.all_cards().has(other), "others come back")
	t.check(FightDeck.new(t.lib.rules, cards, 2, 9, RandomNumberGenerator.new()).all_cards().has(once), "back next fight")
	t.check(once.data.build_description().ends_with("Once per battle."), once.data.build_description())


func _test_heal_missing() -> void:
	var sim := _fight()
	sim.card_power = 3.0
	var hero := _heroes(sim)[0]
	var heal := _effect(HealEffect, Effect.Target.ALLY, {"missing_percent": 25})
	sim.play_spell(t._spell_of([heal]), hero)
	t.check(hero.hp == 625, "a quarter of 500 missing, whatever the world: %d" % hero.hp)
	var data: CardData = t._spell_of([heal]).data
	data.not_on_player = true
	t.check(data.build_description() == "Heal a hero or totem for a quarter of its missing HP.", data.build_description())


func _test_skill_sooner() -> void:
	var sim := _fight()
	sim.hold_skills = true
	var hero := _heroes(sim)[0]
	hero.max_mana = 300
	hero.mana = 0
	var sooner := _effect(ManaEffect, Effect.Target.ALLY, {"turns_sooner": 1})
	sim.play_spell(t._spell_of([sooner]), hero)
	t.check(hero.mana == 100, "one turn sooner: %d" % hero.mana)
	var ready := _effect(ManaEffect, Effect.Target.ALL_ALLIES, {"ready": true})
	sim.play_spell(t._spell_of([ready]))
	t.check(sim._held.has(hero), "ready at once")
	t.check(DavidTarget.hero_only(sooner), "not for David")
	t.check(_text([sooner]) == "A hero's SKILL is ready 1 turn sooner.", _text([sooner]))
	t.check(_text([ready]) == "All heroes' SKILLs are ready at once.", _text([ready]))


func _test_burn_and_leech() -> void:
	var sim := _fight()
	var hero := _heroes(sim)[0]
	var foe := _foe(sim)
	foe.max_hp = 100000
	foe.hp = 100000
	var burns := _mod({"burn_hits": 3.0})
	sim.play_spell(t._spell_of([burns]), hero)
	HitRules.attack(sim, hero, foe)
	t.check(foe.get_status(BattleUnit.Status.BURN) == 3, "an attack burns")
	sim.deal_damage(hero, foe, 5.0)
	t.check(foe.get_status(BattleUnit.Status.BURN) == 3, "a skill does not")
	t.check(foe.status_sources[BattleUnit.Status.BURN] == hero.id, "credited to the attacker")
	var both := _mod({"leech_both": 7.0})
	sim.play_spell(t._spell_of([both]), hero)
	hero.hp = 500
	sim.deal_damage(hero, foe, 5.0)
	t.check(hero.hp == 507, "heals on a hit given: %d" % hero.hp)
	sim.deal_damage(foe, hero, 20.0, true)
	t.check(hero.hp == 500 - 20 + 14 or hero.hp > 487, "heals on a hit taken: %d" % hero.hp)
	var crit := _mod({"crit": 100.0})
	var dodge := _mod({"dodge": 50.0})
	sim.play_spell(t._spell_of([crit], 0, 4), hero)
	t.check(hero.mod_of("crit") == 100.0, "crit does not grow")
	t.check(_text([crit], 4) == "A hero's attacks always Crit for 1 turn.", _text([crit], 4))
	t.check(_text([dodge], 4).ends_with("or a hero dodges half of all attacks for 1 turn."), _text([dodge], 4))
	t.check(_text([burns]) == "A hero applies 3 Burn with every attack for 1 turn.", _text([burns]))
	t.check(_text([both]).contains("heals 7 HP for every hit it gives or takes"), _text([both]))
	var back := _mod({"burn_attackers": 4.0}, Effect.Target.ALL_ALLIES, 2.0)
	t.check(_text([back]) == "For 2 turns every enemy that attacks a hero gets 4 Burn.", _text([back]))
	sim = _fight()
	var mend := _mod({"mend": 5.0}, Effect.Target.ALL_ALLIES, 0.0)
	sim.play_spell(t._spell_of([mend]))
	sim._tick_regen(sim.commander)
	t.check(sim.commander.hp == 300 + PlayerHp.to_points(5), "mend reaches David in HP: %d" % sim.commander.hp)


func _test_block_and_damage() -> void:
	var sim := _fight()
	var foe := _foe(sim)
	foe.block = 2
	var card: CardInstance = t._spell_of([_effect(ApplyStatusEffect, Effect.Target.ENEMY, {"status": BattleUnit.Status.SLOW}),
		_effect(RemoveBlockEffect, Effect.Target.ENEMY)])
	t.check(card.data.build_description() == "Slow an enemy for 1 turn. Remove its Block.", card.data.build_description())
	sim.play_spell(card, foe)
	t.check(foe.block == 0 and foe.get_status(BattleUnit.Status.SLOW) == 1, "Block goes first, then Slow lands")
	var burning := _damage({"double_if": DamageEffect.DoubleIf.BURNING})
	t.check(_text([burning]) == "Deal 15 damage. Double on a Burning enemy.", _text([burning]))
	var low: DamageEffect = _damage({"double_if": DamageEffect.DoubleIf.BELOW_HALF})
	t.check(low.amount_against(sim, foe, 0) == 15.0 or foe.hp * 2 < foe.max_hp, "not above half")
	foe.hp = foe.max_hp / 2 - 1
	t.check(low.amount_against(sim, foe, 0) == 30.0, "double below half")
	var poisoned: DamageEffect = _damage({"double_if": DamageEffect.DoubleIf.POISONED})
	sim.add_status(foe, BattleUnit.Status.POISON, 1)
	t.check(poisoned.amount_against(sim, foe, 0) == 30.0, "double on Poisoned")
	sim = _fight()
	foe = _foe(sim)
	foe.max_hp = 1000
	foe.hp = 1000
	var fire: CardInstance = t._spell_of([_effect(ApplyStatusEffect, Effect.Target.ENEMY), burning])
	var seen: int = DamagePreview.card(sim, fire, BattleSim.NO_AIM, foe)[foe.id]["lost"]
	t.check(foe.hp == 1000 and foe.get_status(BattleUnit.Status.BURN) == 0, "the preview changes nothing")
	sim.play_spell(fire, foe)
	t.check(1000 - foe.hp == seen, "preview %d matches the hit %d" % [seen, 1000 - foe.hp])
	sim = _fight()
	var foes := sim.living(BattleSim.Team.ENEMY)
	var jump: DamageEffect = _damage({"jumps": 1})
	var picked := foes[-1]
	var rest := foes.duplicate()
	rest.erase(picked)
	var near := TargetRules.closest_to(rest, Vector2(picked.cell))
	var one: Array[BattleUnit] = [picked]
	t.check(jump.chain(sim, one) == ([picked, near] as Array[BattleUnit]), "jumps to the nearest of the clicked one")
	var preview := DamagePreview.card(sim, t._spell_of([jump]), BattleSim.NO_AIM, picked)
	t.check(preview.size() == 2 and preview.has(near.id), "the preview jumps too")
	t.check(_text([jump]) == "Deal 15 damage. It jumps to 1 more enemy.", _text([jump]))
	var pull := _effect(PullEffect, Effect.Target.ALL_ENEMIES)
	var spread := _spread(sim)
	sim.play_spell(t._spell_of([pull]))
	t.check(_spread(sim) < spread, "pulled to the middle")


func _spread(sim: BattleSim) -> float:
	var foes := sim.living(BattleSim.Team.ENEMY)
	var middle := Vector2.ZERO
	for foe in foes:
		middle += Vector2(foe.cell) / foes.size()
	return foes.reduce(func(total: float, u: BattleUnit) -> float: return total + middle.distance_to(Vector2(u.cell)), 0.0)


func _test_silence() -> void:
	var sim := _fight()
	var foe := _foe(sim)
	foe.max_hp = 1000
	foe.hp = 1000
	var silence := _effect(ApplyStatusEffect, Effect.Target.ENEMY, {"status": BattleUnit.Status.SILENCE, "dark_adds": 1})
	t.check(_text([silence]) == "Silence an enemy for 1 turn. Each Dark hit on it adds 1 turn (at most 3).", _text([silence]))
	sim.play_spell(t._spell_of([silence]), foe)
	for i in 4:
		sim.isolated_hit(_heroes(sim)[0], foe, 1.0, CardData.Element.DARK, true, {}, false, false)
	t.check(foe.get_status(BattleUnit.Status.SILENCE) == 3, "at most 3: %d" % foe.get_status(BattleUnit.Status.SILENCE))
	for i in 3:
		StatusRules._count_down_statuses(sim)
	sim.add_status(foe, BattleUnit.Status.SILENCE, 1)
	sim.isolated_hit(_heroes(sim)[0], foe, 1.0, CardData.Element.DARK, true, {}, false, false)
	t.check(foe.get_status(BattleUnit.Status.SILENCE) == 1, "another Silence does not grow")


func _test_rise() -> void:
	var sim := _fight()
	var hero := _heroes(sim)[0]
	var rise := _effect(RiseEffect, Effect.Target.ALLY)
	t.check(_text([rise]) == "The next time the chosen hero would die this fight, it rises with 30 HP.", _text([rise]))
	t.check(DavidTarget.hero_only(rise), "not for David")
	sim.play_spell(t._spell_of([rise]), hero)
	sim.lose_hp(hero, 100000, "Burn")
	t.check(hero.is_alive() and hero.hp == 30, "rises: %d" % hero.hp)
	sim.lose_hp(hero, 100000, "Burn")
	t.check(not hero.is_alive(), "only once")


func _test_opening_rage() -> void:
	var rage := _effect(ApplyStatusEffect, Effect.Target.ALL_ALLIES, {"status": BattleUnit.Status.RAGE, "opening_turns": 2})
	t.check(_text([rage]) == "All heroes get Rage for 1 turn. In the first 2 turns of a fight: 2 turns.", _text([rage]))
	var sim := _fight()
	sim.play_spell(t._spell_of([rage]))
	t.check(_heroes(sim)[0].get_status(BattleUnit.Status.RAGE) == 2, "longer in the opening")
	sim = _fight()
	sim.tick = sim.ticks(BattleSim.OPENING_TURNS)
	sim.play_spell(t._spell_of([rage]))
	t.check(_heroes(sim)[0].get_status(BattleUnit.Status.RAGE) == 1, "not later")


func _test_on_david() -> void:
	var card: CardInstance = t._spell_of([_effect(HealEffect, Effect.Target.ALL_ALLIES)], 0, 1, 1.0)
	card.data.linger_turns = 2
	card.data.linger_effects.assign([_effect(HealEffect, Effect.Target.ALL_ALLIES)])
	card.data.you_effects.assign([_effect(ApplyStatusEffect, Effect.Target.SELF, {"status": BattleUnit.Status.REGEN,
		"stacks": 3, "per_level": 0})])
	var name := PlayerClassData.card_name()
	t.check(card.data.build_description().ends_with("On %s: gain 3 Regen." % name), card.data.build_description())
	var sim := _fight()
	t.check(DavidTarget.can(sim, card), "David can be chosen")
	t.check(sim.aim_targets(card, Vector2(0, 0), sim.commander) == ([sim.commander] as Array[BattleUnit]), "hovering David")
	sim.play_spell(card, sim.commander)
	t.check(sim.commander.get_status(BattleUnit.Status.REGEN) == 3 and sim.commander.hp == 300, "his own effects")
	t.check(sim.lingering().is_empty() and _heroes(sim)[0].hp == 500, "nothing else")
	t.check(BattleBot.pick_focus(sim, card) == null, "the bot waits until David is low")
	sim.commander.hp = 50
	t.check(BattleBot.pick_focus(sim, card) == sim.commander, "then picks him")
	var heal := _effect(HealEffect, Effect.Target.YOU, {"amount": float(PlayerHp.to_points(10)), "per_level": 0.0})
	t.check(_text([heal]) == "%s heals 10." % name, _text([heal]))


func _test_card_words() -> void:
	var strike: String = t.card("fire_strike").build_description()
	t.check(strike == "Deal 10 damage twice. Apply 2 Burn each time.", strike)
	var name := PlayerClassData.card_name()
	var spiked: String = t.card("spiked_armor").build_description()
	t.check(spiked == "%s gains 5 Thorns and 10 Shield." % name, spiked)
	var flush: String = t.card("ember_cauterize").build_description()
	t.check(flush.ends_with("Heal 10 to it. Apply 5 Burn to it."), flush)
	var venom: CardData = t.card("thorn_prick")
	t.check((venom.effects[0] as ApplyStatusEffect).get_stacks(5) == 5, "Poison stops at 5 turns")
	var sim := _fight()
	t.check(sim.card_picks(CardInstance.new(t.card("open_vein"))).is_empty(), "drawing picks no enemy")
	var hp := _heroes(sim)[0].hp
	sim.play_spell(t._spell_of([_mod({"mend": 5.0}, Effect.Target.ALL_ALLIES)]))
	sim.run_turn()
	t.check(_heroes(sim)[0].hp > hp, "a heal for 1 turn lands at the end of it")


func _test_counts_and_texts() -> void:
	var sim := _fight()
	t.check(sim.counts.of(FightCounts.Kind.FIGHTERS, sim, null) == 2.0, "heroes without totems")
	t.check(sim.counts.of(FightCounts.Kind.OPEN_PLACES, sim, null) == maxi(sim.rules.slots_after(sim.world - 1) - 2, 0), "empty places")
	var bonus := _effect(KillBonusEffect, Effect.Target.SELF, {"draw": 1, "energy": 1})
	t.check(bonus.describe(0) == "If this kills: gain 1 energy and draw 1 card", bonus.describe(0))


## An effect with `from_level` neither works nor shows below that card level.
func _test_from_level() -> void:
	var shield := _effect(ShieldEffect, Effect.Target.YOU, {"amount": 0.0, "per_level": 7.0, "from_level": 2})
	for level in [1, 2]:
		var sim := _fight()
		var card: CardInstance = t._spell_of([_effect(BlockEffect, Effect.Target.YOU), shield])
		card.level = level
		t.check(sim.play_spell(card) and (sim.commander.shield > 0) == (level == 2), "from_level works at level %d" % level)
		t.check(card.data.build_description(level).contains("Shield") == (level == 2), "from_level shows at level %d" % level)
