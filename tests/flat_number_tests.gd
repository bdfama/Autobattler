extends RefCounted
## The flat numbers of cards, PASSIVEs and SKILLs (FlatHits). Part of tests/run_tests.gd.

const HIGH_HP := 100000

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_card_keys()
	_test_marks()
	_test_effect_texts()
	_test_passives()
	_test_skills()
	_test_strength()


## A level 2 hero of this card against enemies that stand still and have no defenses.
func _fight(perks: Array = [], id: String = "pyroclast") -> BattleSim:
	var hero := CardInstance.new(t.card(id), 2)
	for perk: String in perks:
		hero.perks.append(t.lib.perks[StringName(perk)])
	var sim := BattleSim.new(t.lib.rules, HIGH_HP, HIGH_HP, [{"card": hero, "cell": Vector2i(3, 9)}],
		t.lib.encounters[&"imp_legion"], 3, [] as Array[RelicData], 5)
	for unit in sim.living(BattleSim.Team.ENEMY):
		t._clear_defenses(unit)
		unit.max_hp = HIGH_HP
		unit.hp = HIGH_HP
		unit.stun_ticks = HIGH_HP
		unit.max_mana = 0
	sim.units[0].max_hp = HIGH_HP
	sim.units[0].hp = HIGH_HP / 2
	sim.units[0].crit_chance = 0
	sim.take_events()
	return sim


func _foe(sim: BattleSim) -> BattleUnit:
	return sim.living(BattleSim.Team.ENEMY)[0]


## HP one hit of the hero takes.
func _hit(sim: BattleSim, amount: float = 100.0) -> int:
	var foe := _foe(sim)
	var before := foe.hp
	sim.deal_damage(sim.units[0], foe, amount)
	return before - foe.hp


## Points as they land, under the Mult.
func _landed(sim: BattleSim, points: float) -> int:
	return roundi(points * sim.mult.hit_value())


func _spell(effects: Array, element: int = CardData.Element.NEUTRAL, group: int = CardData.SpellGroup.NONE,
		level: int = 1) -> CardInstance:
	var data := CardData.new()
	data.id = &"test_flat"
	data.kind = CardData.Kind.SPELL
	data.element = element
	data.spell_group = group
	data.effects.assign(effects)
	return CardInstance.new(data, level)


func _mod(stats: Dictionary) -> StatModEffect:
	var effect := StatModEffect.new()
	effect.stats = stats
	effect.growth = 0.5
	effect.turns_per_level = 0.0
	effect.target = Effect.Target.ALL_ALLIES
	return effect


func _test_card_keys() -> void:
	var sim := _fight()
	sim.card_power = 2.0
	var hero := sim.units[0]
	var effect := _mod({"hurt": -4.0, "hit": 2.0, "reaction_hit": 10.0, "leech": 6.0, "extra_heal": 10.0, "mend": 8.0})
	effect.apply(sim, sim.commander, 0)
	t.check(hero.mod_of("hurt") == -8.0 and hero.mod_of("hit") == 4.0 and hero.mod_of("reaction_hit") == 20.0,
		"hurt, hit and reaction_hit grow with card power")
	t.check(hero.mod_of("leech") == 6.0 and hero.mod_of("extra_heal") == 10.0 and hero.mod_of("mend") == 8.0, "healing does not")
	var text := effect.describe(0)
	t.check(text.contains("take 4 less damage from every hit") and text.contains("6 HP with every hit")
		and text.contains("+10 HP from every heal") and text.contains("+10 damage on reactions"), "words: " + text)
	effect.apply(sim, sim.commander, 2)
	t.check(hero.mod_of("hit") == 8.0 and hero.mod_of("leech") == 12.0, "and with card level")

	sim = _fight()
	hero = sim.units[0]
	_mod({"leech": 6.0}).apply(sim, sim.commander, 0)
	var before := hero.hp
	_hit(sim)
	_hit(sim)
	t.check(hero.hp == before + 12, "leech: HP with every hit, %d" % (hero.hp - before))

	sim = _fight()
	hero = sim.units[0]
	_mod({"extra_heal": 10.0}).apply(sim, sim.commander, 0)
	before = hero.hp
	sim.heal(hero, 5)
	t.check(hero.hp == before + 15, "extra_heal: %d" % (hero.hp - before))
	var block := _mod({"no_heal": 1.0})
	block.apply(sim, sim.commander, 0)
	before = hero.hp
	sim.heal(hero, 500)
	t.check(hero.hp == before and block.describe(3).contains("can't be healed"), "no_heal")


func _test_marks() -> void:
	# A marked enemy takes the points on top of the reaction; a level 4 damage card leaves 12.
	var lost: Array[int] = []
	for bonus: float in [0.0, 30.0]:
		var sim := _fight()
		var foe := _foe(sim)
		if bonus > 0.0:
			sim.add_mod(sim.commander, "test", {"reaction_hit": bonus}, 0.0)
		sim.set_mark(foe, CardData.Element.FIRE)
		var hit := DamageEffect.new()
		hit.amount = 100
		hit.target = Effect.Target.ALL_ENEMIES
		var events: Array[Dictionary] = []
		sim.play_spell(_spell([hit], CardData.Element.EARTH))
		events = sim.take_events()
		t.check(events.any(func(e: Dictionary) -> bool: return e["type"] == "reaction"), "a reaction")
		lost.append(foe.max_hp - foe.hp)
	t.check(lost[1] > lost[0], "reaction_hit adds to reaction damage: %s" % [lost])

	var sim := _fight()
	sim.card_power = 2.0
	var tap := DamageEffect.new()
	tap.amount = 1
	tap.target = Effect.Target.ALL_ENEMIES
	sim.play_spell(_spell([tap], CardData.Element.FIRE, CardData.SpellGroup.DAMAGE, 4))
	t.check(_foe(sim).mark_bonus == CardData.LEVEL_MARK_HIGH * 2, "mark points grow with card power: %d" % _foe(sim).mark_bonus)
	var bonus := _spell([tap], CardData.Element.FIRE, CardData.SpellGroup.DAMAGE).data.level_bonus_text(2)
	t.check(bonus.contains("marks react +6 damage"), bonus)


func _test_effect_texts() -> void:
	var heal := HealEffect.new()
	heal.amount = 20
	heal.per_level = 0
	heal.low_bonus = 50
	heal.low_bonus_per_level = 10
	t.check(heal.describe(1).contains("+60 below 40% HP"), heal.describe(1))
	var cost := HpCostEffect.new()
	cost.amount = 15
	cost.target = Effect.Target.STRONGEST_ALLY
	t.check(cost.describe(0) == "Your strongest hero loses 15 HP", cost.describe(0))
	var revive := ReviveEffect.new()
	revive.hp = 85
	revive.per_level = 20
	t.check(revive.describe(1).contains("at 105 HP"), revive.describe(1))
	var more := MultiplyStatusEffect.new()
	t.check(more.describe(0).begins_with("Double the Burn") and more.describe(1).begins_with("x2.5 Burn"), more.describe(1))


func _test_passives() -> void:
	var sim := _fight()
	var plain := _hit(sim)
	sim = _fight(["lone_hunter"])
	var level := sim.units[0].level
	t.check(absi(_hit(sim) - plain - _landed(sim, 9 * level)) <= 1, "Lone Hunter: +9 per hero level")
	var foe := _foe(sim)
	var bolt := DamageEffect.new()
	bolt.amount = 30
	bolt.target = Effect.Target.ALL_ENEMIES

	sim = _fight(["rising_tide"])
	foe = _foe(sim)
	var card := _spell([bolt], CardData.Element.WATER)
	sim.set_mark(foe, CardData.Element.WATER)
	sim.play_spell(card)
	# The second Water card against the same fight without the PASSIVE: the Mult is the same.
	var without := _fight()
	without.set_mark(_foe(without), CardData.Element.WATER)
	without.play_spell(card)
	var losses: Array[int] = []
	for each: BattleSim in [without, sim]:
		var other := _foe(each)
		var shown: int = DamagePreview.card(each, card)[other.id]["damage"]
		var before := other.hp
		each.play_spell(card)
		losses.append(before - other.hp)
		t.check(shown == losses[-1], "the preview counts Rising Tide: %d, %d" % [shown, losses[-1]])
	t.check(absi(losses[1] - losses[0] - _landed(sim, 4 * sim.units[0].level)) <= 1, "+4 per hero level for each Water card: %s" % [losses])

	sim = _fight(["reaper"])
	var hero := sim.units[0]
	foe = _foe(sim)
	foe.hp = 1
	hero.max_mana = 100
	var hp := hero.hp
	sim.deal_damage(hero, foe, 50)
	t.check(hero.hp == hp + 18 * hero.level, "Reaper heals 18 per hero level: %d" % (hero.hp - hp))

	sim = _fight(["unstable_core"])
	hero = sim.units[0]
	foe = _foe(sim)
	foe.cell = hero.cell + Vector2i(0, -1)
	sim.lose_hp(hero, HIGH_HP, "Burn")
	sim.run_turn()
	t.check(foe.max_hp - foe.hp == _landed(sim, 65 * hero.level), "Unstable Core: 65 per hero level, %d" % (foe.max_hp - foe.hp))


## A fight with a hero that has this SKILL ready.
func _ready_skill(id: String) -> BattleSim:
	var move := HeroMoveData.by_id(StringName(id))
	var heroes: Array = t.lib.cards.values().filter(func(c: CardData) -> bool:
		return c.kind == CardData.Kind.HERO and c.unit.unit_class == move.unit_class and HeroMoveData.has_kit(c.unit))
	var sim := _fight(["skill_%s" % id], String(heroes[0].id))
	sim.hold_skills = true
	for turn in move.charge + 1:
		if sim.is_holding(sim.units[0]):
			break
		sim.run_turn()
	sim.units[0].hp = HIGH_HP / 2
	return sim


func _test_skills() -> void:
	var sim := _ready_skill("cinderbark")
	var hero := sim.units[0]
	var foe := _foe(sim)
	foe.cell = hero.cell + Vector2i(0, -1)
	foe.hp = HIGH_HP
	var planned := EnemyPlans.hit(sim, foe, hero, 200.0, false)
	t.check(t.cast_skill(sim, hero), "Ember Shell is used")
	t.check(EnemyPlans.hit(sim, foe, hero, 200.0, false) == planned - 8 * hero.level, "8 less per hero level")
	var before := hero.hp
	sim.deal_damage(foe, hero, 200)
	var taken := before - hero.hp
	hero.hp = HIGH_HP / 2
	sim.run_turn()
	t.check(foe.max_hp - foe.hp >= _landed(sim, taken * 1.5), "then 1.5 x the damage taken: %d of %d" % [foe.max_hp - foe.hp, taken])

	# The CARDs of Hellcoil that cost HP.
	for entry: Array in [["blood_fuel", 14], ["overdrive", 9]]:
		var move := HeroMoveData.by_id(StringName(entry[0]))
		sim = _fight([], String(move.owner))
		hero = sim.units[0]
		var card := CardInstance.new(move.make_card(hero.data, HeroMoveData.stats_of(hero)), 1)
		card.hero = hero.card
		var picks := sim.card_picks(card)
		before = hero.hp
		t.check(sim.play_spell(card, picks[0] if not picks.is_empty() else null), "%s is used" % entry[0])
		t.check(before - hero.hp == entry[1] * hero.level, "%s costs %d per hero level: %d" % [entry[0], entry[1], before - hero.hp])


func _test_strength() -> void:
	var sim := _fight()
	var hero := sim.units[0]
	var small := _hit(sim, 10.0)
	var big := _hit(sim, 100.0)
	hero.strength = 10
	sim.add_status(hero, BattleUnit.Status.STRENGTH, 15)
	t.check(absi(_hit(sim, 10.0) - small - _landed(sim, 25)) <= 1 and absi(_hit(sim, 100.0) - big - _landed(sim, 25)) <= 1,
		"Strength: +1 damage per point, once per hit")
	hero.statuses.clear()
	hero.strength = -500
	t.check(_hit(sim, 100.0) == maxi(_landed(sim, 1), 1), "negative Strength leaves 1 damage")

	sim = _fight()
	sim.commander.strength = 40
	var bolt := DamageEffect.new()
	bolt.amount = 100
	bolt.target = Effect.Target.ALL_ENEMIES
	var card := _spell([bolt])
	var foe := _foe(sim)
	var shown: int = DamagePreview.card(sim, card)[foe.id]["damage"]
	var before := foe.hp
	sim.play_spell(card)
	t.check(shown == before - foe.hp, "the preview counts Strength: %d, %d" % [shown, before - foe.hp])

	sim = _fight()
	sim.card_power = 3.0
	hero = sim.units[0]
	var stacks := ApplyStatusEffect.new()
	stacks.status = BattleUnit.Status.STRENGTH
	stacks.stacks = 2
	stacks.per_level = 0
	stacks.target = Effect.Target.ALL_ALLIES
	sim.play_spell(_spell([stacks]))
	t.check(hero.get_status(BattleUnit.Status.STRENGTH) == 6, "card Strength grows with card power")
	_mod({"strength": 4.0}).apply(sim, sim.commander, 0)
	t.check(hero.strength == 12, "the stat mod of a card too: %d" % hero.strength)
	sim.apply_relic_effects([stacks] as Array[Effect], sim.commander, CardData.Element.NEUTRAL)
	t.check(hero.get_status(BattleUnit.Status.STRENGTH) == 8, "a relic's Strength does not")

	var heroes_get := ClassStatRelicEffect.new()
	heroes_get.all_classes = true
	heroes_get.hp_per_world = 0
	heroes_get.strength_per_world = 5
	var you_get := YouRelicEffect.new()
	you_get.strength_per_world = 9
	var relic := RelicData.new()
	relic.effects.assign([heroes_get, you_get])
	for world: int in [1, 3]:
		var made := BattleSim.new(t.lib.rules, HIGH_HP, HIGH_HP, [{"card": CardInstance.new(t.card("pyroclast"), 2), "cell": Vector2i(3, 9)}],
			t.lib.encounters[&"imp_legion"], 3, [relic] as Array[RelicData], 5, world, t._you([]))
		t.check(made.units[0].strength == 5 * world and made.commander.strength == 9 * world,
			"relic Strength per world %d: %d, %d" % [world, made.units[0].strength, made.commander.strength])

	for level: int in [1, 3]:
		var perk := PerkData.new()
		perk.strength_per_level = 4
		var unit := BattleUnit.new()
		unit.level = level
		perk.apply_to_unit(unit)
		t.check(unit.strength == 4 * level, "perk Strength per hero level %d: %d" % [level, unit.strength])

	sim = _fight(["battle_flame"])
	hero = sim.units[0]
	var nothing := HealEffect.new()
	nothing.amount = 1
	sim.play_spell(_spell([nothing], CardData.Element.FIRE))
	t.check(hero.get_status(BattleUnit.Status.STRENGTH) == 2 * hero.level, "PASSIVE Strength per hero level: %d" % hero.get_status(BattleUnit.Status.STRENGTH))
