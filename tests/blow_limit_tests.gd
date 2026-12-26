extends RefCounted
## A boss or Elite never dies in one blow (BlowLimit, Davy, 2026-12-26). Part of tests/run_tests.gd.

var t ## The test run: check(), lib.


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Blow limit")
	_test_boss()
	_test_elite()
	_test_eternal_and_normal()
	_test_preview()
	_test_single_hits()
	_test_perfect()
	_test_turn_perfect()
	_test_big_play()


## Two enemies with 1000 HP: the first is the toughest type, the second a mob beside it.
func _fight(kind: EncounterData.Kind, act: int = 2, hero_ids: Array = []) -> BattleSim:
	var base: EncounterData = t.lib.encounters[&"slimes"]
	var encounter := EncounterData.new()
	encounter.id = &"blow_test"
	encounter.kind = kind
	for i in 2:
		var unit: UnitData = base.enemies[0].unit.duplicate()
		unit.max_hp = 1000 - i * 500
		var slot := EncounterSlot.new()
		slot.unit = unit
		slot.cell = Vector2i(2 + i * 2, 1)
		encounter.enemies.append(slot)
	var heroes: Array = []
	for i in hero_ids.size():
		heroes.append({"card": CardInstance.new(t.card(hero_ids[i])), "cell": Vector2i(i + 1, 6)})
	var sim := BattleSim.new(t.lib.rules, 100000, 100000, heroes, encounter, 1, [] as Array[RelicData], 3, act)
	# Only the two of the encounter, without the extras of later worlds.
	sim.units.assign(sim.living(BattleSim.Team.ENEMY).slice(0, 2) + sim.living(BattleSim.Team.PLAYER))
	for unit in sim.units:
		unit.max_hp = 1000
		unit.hp = 1000
		unit.element = CardData.Element.NEUTRAL
		unit.stun_ticks = 100000
	sim.start()
	for unit in sim.units:
		unit.block = 0
	sim.take_events()
	return sim


## A card that hits every enemy `hits` times for far more than they have.
func _card(hits: int) -> CardInstance:
	var effect := DamageEffect.new()
	effect.amount = 100000
	effect.hits = hits
	effect.target = Effect.Target.ALL_ENEMIES
	var data := CardData.new()
	data.id = &"blow_card"
	data.kind = CardData.Kind.SPELL
	data.effects = [effect] as Array[Effect]
	return CardInstance.new(data)


func _test_boss() -> void:
	var sim := _fight(EncounterData.Kind.BOSS)
	var boss := sim.units[0]
	var mob := sim.units[1]
	t.check(sim.play_spell(_card(3)), "the card plays")
	t.check(boss.hp == 250, "three huge hits in one card take 75%% of a boss (%d left)" % boss.hp)
	t.check(not mob.is_alive(), "the mob beside the boss has no limit")
	var full := sim.take_events().filter(func(e: Dictionary) -> bool: return e["type"] == "damage" and e["target"] == boss.id)
	t.check(full.size() == 3 and full.all(func(e: Dictionary) -> bool: return e["amount"] >= 100000), "the damage numbers stay whole")
	sim.play_spell(_card(1))
	t.check(not boss.is_alive() and sim.finished, "a second card finishes the boss")


func _test_elite() -> void:
	var sim := _fight(EncounterData.Kind.ELITE)
	sim.play_spell(_card(3))
	t.check(sim.units[0].hp == 100, "one card takes 90%% of an Elite (%d left)" % sim.units[0].hp)
	t.check(not sim.units[1].is_alive(), "the mob beside the Elite has no limit")
	t.check(not sim.units[0].is_boss, "an Elite is no boss")


func _test_eternal_and_normal() -> void:
	var last := _fight(EncounterData.Kind.BOSS, t.lib.rules.worlds_per_run)
	last.play_spell(_card(1))
	t.check(last.units[0].hp == 250, "the limit holds in the last world")
	var eternal := _fight(EncounterData.Kind.BOSS, t.lib.rules.worlds_per_run + 1)
	eternal.play_spell(_card(1))
	t.check(not eternal.units[0].is_alive(), "Eternal has no limit")
	var normal := _fight(EncounterData.Kind.NORMAL)
	normal.play_spell(_card(1))
	t.check(not normal.units[0].is_alive(), "a normal fight has no limit")


func _test_preview() -> void:
	var sim := _fight(EncounterData.Kind.BOSS)
	var boss := sim.units[0]
	var card := _card(3)
	var shown: Dictionary = DamagePreview.card(sim, card)[boss.id]
	t.check(shown["lost"] == 750 and not shown["kills"] and shown["damage"] >= 300000, "the preview shows the real loss and the whole number")
	t.check(boss.hp == 1000, "the preview changes nothing")
	sim.play_spell(card)
	t.check(1000 - boss.hp == shown["lost"], "and the card does what it showed")
	t.check(DamagePreview.card(sim, card)[boss.id]["kills"], "the next card shows the kill")


func _test_single_hits() -> void:
	var sim := _fight(EncounterData.Kind.BOSS)
	var boss := sim.units[0]
	sim.lose_hp(boss, 100000, "Burn")
	t.check(boss.hp == 250, "a Burn tick is its own blow")
	var events := sim.take_events().filter(func(e: Dictionary) -> bool: return e["type"] == "lose_hp")
	t.check(events.size() == 1 and events[0]["amount"] >= 100000, "its number stays whole")
	sim.lose_hp(boss, 100000, "Burn")
	t.check(not boss.is_alive(), "the next tick finishes")


func _perfects(sim: BattleSim) -> Array:
	return sim.take_events().filter(func(e: Dictionary) -> bool: return e["type"] == "perfect").map(
			func(e: Dictionary) -> String: return e["target"])


func _test_perfect() -> void:
	var sim := _fight(EncounterData.Kind.BOSS)
	var small := _card(1)
	(small.data.effects[0] as DamageEffect).amount = 10
	sim.play_spell(small)
	t.check(_perfects(sim).is_empty(), "a small hit is not PERFECT")
	sim.play_spell(_card(3))
	t.check(_perfects(sim) == [sim.units[0].id], "a card that reaches the limit is PERFECT once, for the boss only")
	var normal := _fight(EncounterData.Kind.NORMAL)
	normal.play_spell(_card(1))
	t.check(_perfects(normal).is_empty(), "no PERFECT in a normal fight")
	var tick := _fight(EncounterData.Kind.ELITE)
	tick.lose_hp(tick.units[0], 5000, "Burn")
	t.check(_perfects(tick).is_empty(), "a hit outside of a card is not PERFECT")


## A fight like _fight() with two heroes; units[0] is still the one with the limit.
func _team_fight(kind: EncounterData.Kind, act: int = 2) -> BattleSim:
	var sim := _fight(kind, act, ["tide_guardian", "tide_guardian"])
	for unit in sim.units:
		unit.crit_chance = 0
	return sim


func _attack(sim: BattleSim, hero: int = 0) -> void:
	sim.deal_damage(sim.living(BattleSim.Team.PLAYER)[hero], sim.units[0], 400, true)


func _burn(sim: BattleSim, hero: int = 0) -> void:
	sim.lose_hp(sim.units[0], 400, "Burn", sim.living(BattleSim.Team.PLAYER)[hero])


func _test_turn_perfect() -> void:
	var attacks := _team_fight(EncounterData.Kind.BOSS)
	_attack(attacks)
	t.check(_perfects(attacks).is_empty(), "one attack below the line is not PERFECT")
	_attack(attacks)
	t.check(_perfects(attacks) == [attacks.units[0].id], "the attacks of one hero over the line are PERFECT")
	var both := _team_fight(EncounterData.Kind.BOSS)
	_attack(both)
	_burn(both)
	t.check(_perfects(both) == [both.units[0].id], "attacks plus the Burn of the same hero are PERFECT")
	var split := _team_fight(EncounterData.Kind.BOSS)
	_attack(split, 0)
	_burn(split, 1)
	t.check(_perfects(split).is_empty(), "two heroes together are not PERFECT")
	var turns := _team_fight(EncounterData.Kind.BOSS)
	_attack(turns)
	turns.run_turn()
	turns.take_events()
	_burn(turns)
	t.check(_perfects(turns).is_empty(), "spread over two turns is not PERFECT")
	var card := _team_fight(EncounterData.Kind.BOSS)
	card.play_spell(_card(3))
	t.check(_perfects(card).size() == 1, "the card is PERFECT")
	_attack(card)
	_burn(card)
	t.check(_perfects(card).is_empty(), "no second PERFECT that turn")
	for plain: BattleSim in [_team_fight(EncounterData.Kind.NORMAL), _team_fight(EncounterData.Kind.BOSS, t.lib.rules.worlds_per_run + 1)]:
		_attack(plain)
		_burn(plain)
		t.check(_perfects(plain).is_empty(), "no PERFECT for a turn in a normal fight or Eternal")
	var shown := _team_fight(EncounterData.Kind.BOSS)
	_attack(shown)
	DamagePreview.card(shown, _card(3))
	t.check(_perfects(shown).is_empty(), "a preview shows no PERFECT")
	_burn(shown)
	t.check(_perfects(shown) == [shown.units[0].id], "and leaves the tally as it was")
	var without := _team_fight(EncounterData.Kind.NORMAL)
	_attack(without)
	_burn(without)
	t.check(without.units[0].hp == both.units[0].hp and both.units[0].hp < 1000, "the tally leaves HP as it is")


func _big_plays(sim: BattleSim) -> Array:
	return sim.take_events().filter(func(e: Dictionary) -> bool: return e["type"] == "big_play").map(
			func(e: Dictionary) -> int: return e["kills"])


func _test_big_play() -> void:
	var double := _fight(EncounterData.Kind.NORMAL)
	DamagePreview.card(double, _card(1))
	t.check(_big_plays(double).is_empty(), "a preview cheers nothing")
	double.play_spell(_card(1))
	t.check(_big_plays(double) == [2], "two kills in one card are one big_play, also after a preview")
	var apart := _fight(EncounterData.Kind.NORMAL)
	var small := _card(1)
	(small.data.effects[0] as DamageEffect).amount = 10
	apart.units[0].hp = 10
	apart.play_spell(small)
	t.check(not apart.units[0].is_alive() and _big_plays(apart).is_empty(), "one kill is no big_play")
	apart.units[1].hp = 10
	apart.play_spell(small)
	t.check(not apart.units[1].is_alive() and _big_plays(apart).is_empty(), "two kills by two cards are no big_play")
	var rounds := BattleSim.new(t.lib.rules, 100000, 100000, [t._hero(String(t._class_heroes()[0].id), Vector2i(2, 5), 2)],
			t.lib.encounters[&"slimes"], 4, [] as Array[RelicData], 3, 1)
	rounds.use_next_round(t.lib.encounters[&"slimes"])
	rounds.start()
	rounds.take_events()
	var strip := _card(1)
	(strip.data.effects[0] as DamageEffect).strip_block = true
	rounds.play_spell(strip)
	t.check(rounds.round == 2 and _big_plays(rounds).size() == 1, "the first round cheers")
	rounds.play_spell(strip)
	t.check(rounds.finished and _big_plays(rounds).is_empty(), "no second big_play in round 2")
	var perfect := _fight(EncounterData.Kind.BOSS)
	perfect.units[1].hp = 10
	perfect.units[0].hp = 10
	perfect.play_spell(small)
	t.check(perfect.finished and _big_plays(perfect) == [2], "two kills without a PERFECT cheer in a boss fight too")
	var shown := _fight(EncounterData.Kind.BOSS)
	shown.units[0].hp = 800
	shown.play_spell(_card(1))
	var events := shown.take_events()
	t.check(events.any(func(e: Dictionary) -> bool: return e["type"] == "perfect") and not shown.units[1].is_alive()
			and shown.units[0].is_alive(), "a PERFECT blow with one kill")
	var both := _fight(EncounterData.Kind.BOSS)
	both.units[0].hp = 750
	both.play_spell(_card(1))
	t.check(both.finished and _big_plays(both).is_empty(), "no big_play with a PERFECT in that blow")
	var enemy := _fight(EncounterData.Kind.NORMAL)
	var effect := _card(1).data.effects[0] as DamageEffect
	effect.target = Effect.Target.ALL_ALLIES
	var caster := enemy.units[0]
	caster.ability_effects = [effect] as Array[Effect]
	enemy.cast_all(caster)
	t.check(enemy.living(BattleSim.Team.ENEMY).is_empty() and _big_plays(enemy).is_empty(), "an enemy blow cheers nothing")
