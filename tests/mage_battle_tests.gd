extends RefCounted
## The fight side of the Mage: companions, totems and merged spells. Part of tests/run_tests.gd.

const HIGH_HP := 100000
const TPS := BattleSim.TICKS_PER_SECOND

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_charge()
	_test_companion_hold_and_auto()
	_test_companion_support()
	_test_companion_reach()
	_test_companion_safety()
	_test_companion_relics()
	_test_totem_piece()
	_test_solo_help()
	_test_taunt_thorns_bomb()
	_test_spell_totems()
	_test_merged_spells()
	_test_merged_combo_element()
	_test_bot_and_determinism()


# ---------------------------------------------------------------- builders

func _totem(rule: String, values: Dictionary = {}, element: int = CardData.Element.NEUTRAL, level: int = 1) -> CardInstance:
	var data := UnitData.new()
	data.id = StringName("test_" + rule)
	data.display_name = "Test " + rule
	data.element = element as CardData.Element
	data.max_hp = 200
	data.attack = 10
	data.totem = true
	data.totem_rule = StringName(rule)
	data.totem_values = values
	var made := CardData.new()
	made.id = data.id
	made.kind = CardData.Kind.HERO
	made.unit = data
	return CardInstance.new(made, level)


func _damage(amount: int, target: Effect.Target = Effect.Target.ALL_ENEMIES) -> DamageEffect:
	var effect := DamageEffect.new()
	effect.amount = amount
	effect.target = target
	return effect


func _heal(amount: int, target: Effect.Target = Effect.Target.ALL_ALLIES) -> HealEffect:
	var effect := HealEffect.new()
	effect.amount = amount
	effect.target = target
	return effect


func _spell(id: String, element: int, effects: Array[Effect], radius: float = 1.0) -> CardData:
	var made := CardData.new()
	made.id = StringName("test_" + id)
	made.display_name = id
	made.element = element as CardData.Element
	made.effects = effects
	made.aim_radius = radius
	return made


func _hero_of(unit_class: UnitData.UnitClass, level: int = 1) -> CardInstance:
	for entry: CardData in t._class_heroes():
		if entry.unit.unit_class == unit_class:
			return CardInstance.new(entry, level)
	return null


## A fight of the Mage with tough, stunned, plain enemies on `cells`. `hp` of You: 10000.
func _fight(companions: Array, totems: Dictionary = {}, cells: Array = [Vector2i(3, 2), Vector2i(3, 4)],
		relics: Array[RelicData] = [], act: int = 1) -> BattleSim:
	var pieces: Array = []
	for cell: Vector2i in totems:
		pieces.append({"card": totems[cell], "cell": cell})
	var sim := BattleSim.new(t.lib.rules, 10000, 10000, pieces, t.lib.encounters[&"imp_legion"], 1, relics, 1, act)
	var cards: Array[CardInstance] = []
	cards.assign(companions)
	sim.use_companions(cards)
	sim.hold_skills = true
	sim.start()
	var foes := sim.living(BattleSim.Team.ENEMY)
	for i in foes.size():
		t._clear_defenses(foes[i])
		foes[i].max_hp = HIGH_HP
		foes[i].hp = HIGH_HP
		foes[i].stun_ticks = HIGH_HP
		foes[i].cell = cells[i] if i < cells.size() else Vector2i(-20 - i, -20)
	return sim


func _steps(sim: BattleSim, count: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for i in count:
		events.append_array(t.step(sim))
	return events


func _of_type(events: Array[Dictionary], type: String) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e["type"] == type)


## The next skill of the companion is template `index`, and its card is ready.
func _make_ready(sim: BattleSim, unit: BattleUnit, index: int) -> void:
	unit.hero_skills[0]["index"] = index
	unit.next_skill = 0
	sim.set_bar(unit)
	unit.mana = unit.max_mana
	t.step(sim)


# ---------------------------------------------------------------- companions

func _test_charge() -> void:
	var sim := _fight([_hero_of(UnitData.UnitClass.ASSASSIN), _hero_of(UnitData.UnitClass.SENTINEL)])
	var rules: GameRules = t.lib.rules
	var first := sim.companions[0]
	var full: int = sim.charge_turns(first) * GameRules.CHARGE_PER_TURN
	t.check(first.max_mana == full and first.mana == 0, "a companion charges like a hero")
	t.check(not first in sim.units and sim.find_unit("companion_0") == first and sim.living(BattleSim.Team.PLAYER).is_empty(),
		"a companion is not on the board")
	var rows := sim.skill_cards()
	t.check(rows.size() == 2 and rows[0]["companion"] and rows[0]["turns"] == sim.charge_turns(first),
		"its row counts down")
	sim.gain_mana(first, 50)
	sim.add_mana(first, 50)
	sim.drain_mana(first, 5)
	t.check(first.mana == 0, "only turns charge a companion")
	for i in sim.charge_turns(first) - 1:
		sim.run_turn()
	t.check(not sim.is_holding(first), "not ready a turn early")
	t.check(not _of_type(sim.run_turn(), "skill_ready").is_empty() and sim.is_holding(first), "ready exactly on time")
	var hero_sim: BattleSim = t._sim([t._hero("nullwing", Vector2i(3, 5))], "imp_legion")
	t.check(not hero_sim.skill_cards()[0]["companion"], "heroes on the board are no companions")


func _test_companion_hold_and_auto() -> void:
	var sim := _fight([_hero_of(UnitData.UnitClass.MAGE)])
	var unit := sim.companions[0]
	_make_ready(sim, unit, 0)
	for i in 3:
		sim.run_turn()
	var row: Dictionary = sim.ready_skills()[0]
	t.check(row["time_left"] == 1.0 and row["turns"] == 0 and row["playable"], "a companion's card does not expire")
	var before: float = sim.mult.value()
	var second: Dictionary = sim._hero_entry(unit, 1)
	t.check(t.cast_skill(sim, unit) and sim.mult.value() > before, "its card raises the Mult")
	t.check(unit.mana == 0 and not sim.is_holding(unit) and unit.stats["damage"] > 0, "it hits and charges from 0")
	t.check(sim.next_cast(unit)["id"] == sim._skill_id(second["unit"], second["index"]), "the next card is its next skill")
	t.check(sim.team_stats().any(func(r: Dictionary) -> bool: return r["unit"] == unit and r["damage"] > 0)
		and sim.source_stats().any(func(r: Dictionary) -> bool: return r["unit"] == unit and r["damage"] > 0), "booked on the hero")
	t.check(not sim.nothing_left_to_do([] as Array[CardInstance]), "a companion is something left to do")
	# Without held cards it casts at once.
	sim.hold_skills = false
	unit.mana = unit.max_mana
	t.check(not _of_type(t.step(sim), "skill").is_empty() and unit.mana == 0, "without held cards it casts at once")
	# Skipping casts what waits.
	sim = _fight([_hero_of(UnitData.UnitClass.MAGE)])
	unit = sim.companions[0]
	_make_ready(sim, unit, 0)
	sim.commander.hp = HIGH_HP
	sim.commander.max_hp = HIGH_HP
	sim.skip_to_end()
	t.check(sim.finished and unit.next_skill > 3, "skip_to_end casts them: %d" % unit.next_skill)


func _test_companion_support() -> void:
	for unit_class: UnitData.UnitClass in [UnitData.UnitClass.WARRIOR, UnitData.UnitClass.SENTINEL, UnitData.UnitClass.CLERIC,
			UnitData.UnitClass.MAGE, UnitData.UnitClass.RANGER, UnitData.UnitClass.ASSASSIN]:
		var hero := _hero_of(unit_class)
		var sim := _fight([hero], {Vector2i(3, 6): _totem("taunt")})
		var unit := sim.companions[0]
		var totem := sim.units[0]
		_make_ready(sim, unit, 4) # Shield.
		t.cast_skill(sim, unit)
		var single: bool = hero.data.unit.hero_class.support_reach == HeroClassData.Reach.WEAKEST_ALLY
		t.check(sim.commander.block > 0 and (totem.block > 0) != single, "%s: shields You and the totems" % hero.data.id)
		t.check(unit.stats["shield"] > 0 and unit.block == 0, "%s: booked on the companion" % hero.data.id)
		sim.commander.block = 0
		totem.block = 0
		totem.hp = 1
		_make_ready(sim, unit, 4)
		t.cast_skill(sim, unit)
		t.check(totem.block > 0 and (sim.commander.block > 0) != single, "%s: the weakest pick takes the lowest share" % hero.data.id)
	# Every kind of buff raises the companion, and You only where it works.
	for buff: HeroSkill.Buff in HeroSkill.BUFF_NAMES:
		var sim := _fight([_hero_of(UnitData.UnitClass.MAGE)], {Vector2i(3, 6): _totem("taunt")})
		var unit := sim.companions[0]
		unit.data = unit.data.duplicate()
		unit.data.skill_buffs[2] = buff
		unit.hero_skills[0]["unit"] = unit.data
		_make_ready(sim, unit, 2)
		t.cast_skill(sim, unit)
		match buff:
			HeroSkill.Buff.STRENGTH:
				t.check(unit.buffs.size() == 1 and sim.commander.buffs.size() == 1, "buff %d" % buff)
			HeroSkill.Buff.CRIT:
				t.check(unit.buffs.size() == 1 and sim.commander.buffs.is_empty(), "buff %d" % buff)
			HeroSkill.Buff.BLOCK:
				t.check(sim.commander.block > 0 and unit.block == 0, "buff %d" % buff)
			HeroSkill.Buff.REGEN:
				t.check(sim.commander.get_status(BattleUnit.Status.REGEN) > 0, "buff %d" % buff)
			HeroSkill.Buff.THORNS:
				t.check(sim.commander.get_status(BattleUnit.Status.THORNS) > 0, "buff %d" % buff)
		_steps(sim, (HeroSkill.BUFF_TURNS + 1) * sim.turn_ticks())
		t.check(unit.buffs.is_empty() and sim.commander.buffs.is_empty(), "buff %d wears off" % buff)


func _test_companion_reach() -> void:
	# The far corner, with every class and damaging skill.
	for unit_class in UnitData.UnitClass.values():
		var hero := _hero_of(unit_class)
		if hero == null:
			continue
		for index in HeroSkill.TEMPLATES.size():
			if not HeroSkill.TEMPLATES[index].has("damage"):
				continue
			var sim := _fight([hero], {}, [Vector2i(6, 0)])
			var unit := sim.companions[0]
			_make_ready(sim, unit, index)
			t.check(sim.skill_aim_targets(unit, sim.best_skill_aim(unit)).size() == 1 and t.cast_skill(sim, unit)
				and unit.stats["damage"] > 0, "%s skill %d reaches the far corner" % [hero.data.id, index])


## Things that would hurt or lock a caster on the board do nothing to a companion.
func _test_companion_safety() -> void:
	var sim := _fight([_hero_of(UnitData.UnitClass.ASSASSIN)])
	var unit := sim.companions[0]
	for foe in sim.living(BattleSim.Team.ENEMY):
		sim.add_status(foe, BattleUnit.Status.THORNS, 50)
		sim.add_mod(foe, "test", {"burn_attackers": 3.0}, 0.0)
	_make_ready(sim, unit, 0)
	t.cast_skill(sim, unit)
	sim.stun(unit, 50)
	sim.add_status(unit, BattleUnit.Status.WEAK, 5)
	t.check(unit.hp == unit.max_hp and unit.statuses.is_empty() and unit.stun_ticks == 0, "nothing touches a companion")
	# Perks: each rule on a companion, a whole fight.
	for perk: PerkData in t.lib.perks.values():
		if not perk.for_heroes:
			continue
		var card := _hero_of(UnitData.UnitClass.RANGER, 3)
		card.perks.append(perk)
		sim = BattleSim.new(t.lib.rules, 3000, 3000, [], t.lib.encounters[&"imp_legion"], 1, [], 3)
		sim.use_companions([card] as Array[CardInstance])
		sim.run_to_end()
		t.check(sim.finished and sim.companions[0].is_alive(), "perk %s on a companion" % perk.id)


func _test_companion_relics() -> void:
	var stat := ClassStatRelicEffect.new()
	stat.all_classes = true
	stat.strength_per_world = 50
	var relic := RelicData.new()
	relic.id = &"test_stat"
	relic.effects = [stat]
	var plain := _fight([_hero_of(UnitData.UnitClass.WARRIOR)]).companions[0]
	var strong := _fight([_hero_of(UnitData.UnitClass.WARRIOR)], {}, [], [relic] as Array[RelicData]).companions[0]
	t.check(strong.strength == plain.strength + 50, "hero relics work on companions")
	# Every relic with companions and totems in one fight.
	for id: StringName in t.lib.relics:
		var sim := BattleSim.new(t.lib.rules, 2000, 2000, [{"card": _totem("thorns", {"damage": 50}), "cell": Vector2i(3, 5)},
			{"card": _totem("bomb", {"damage": 50, "radius": 2}), "cell": Vector2i(2, 5)}], t.lib.encounters[&"imp_legion"], 1,
			[t.lib.relics[id]] as Array[RelicData], 5, 1, CardInstance.new())
		sim.use_companions([_hero_of(UnitData.UnitClass.CLERIC), _hero_of(UnitData.UnitClass.ASSASSIN)] as Array[CardInstance])
		sim.run_to_end()
		t.check(sim.finished and sim._hero_count == 0, "relic %s with companions and totems" % id)


# ---------------------------------------------------------------- totems

func _test_totem_piece() -> void:
	var sim := _fight([], {Vector2i(3, 6): _totem("taunt", {}, 0, 2)}, [Vector2i(3, 5)], [], 3)
	var totem := sim.units[0]
	var wanted := int(round(int(round(200 * t.lib.rules.level_multiplier(2))) * pow(t.lib.rules.totem_hp_per_act, 2)))
	t.check(totem.max_hp == wanted and totem.hp == wanted and totem.attack == 0, "totem HP grows with level and world")
	var before := sim.living(BattleSim.Team.ENEMY)[0].hp
	totem.stun_ticks = 3
	var events := _steps(sim, 100)
	t.check(sim.living(BattleSim.Team.ENEMY)[0].hp == before and totem.cell == Vector2i(3, 6) and totem.mana == 0
		and _of_type(events, "attack").is_empty() and totem.stun_ticks == 0, "a totem does nothing")
	t.check(sim._hero_count == 0 and sim.nothing_left_to_do([] as Array[CardInstance]), "a totem is no hero")
	sim.use_charms([] as Array[CharmData], {})
	t.check(sim.charm_rules._facts["heroes"] == 0, "charms do not count it")
	sim = _fight([], {Vector2i(3, 6): _totem("")})
	t.check(sim.totem_rules == null, "no rules without a rule")
	# Enemies take it down before they walk to You.
	sim = BattleSim.new(t.lib.rules, 100000, 100000, [{"card": _totem("taunt"), "cell": Vector2i(6, 9)}], t.lib.encounters[&"imp_legion"], 1, [], 1)
	sim.start()
	while sim.units[0].is_alive() and not sim.finished:
		t.step(sim)
	t.check(not sim.units[0].is_alive() and sim.commander.hp == sim.commander.max_hp, "You are safe while a totem stands")


func _test_solo_help() -> void:
	for target: Effect.Target in [Effect.Target.ALL_ALLIES, Effect.Target.WEAKEST_ALLY, Effect.Target.STRONGEST_ALLY, Effect.Target.ALLY]:
		var sim := _fight([], {Vector2i(3, 6): _totem("taunt")})
		sim.commander.hp = 100
		sim.units[0].hp = 100
		var card := CardInstance.new(_spell("mend_%d" % target, CardData.Element.LIGHT, [_heal(50, target)]))
		t.check(sim.aim_targets(card, Vector2(3, 6)).has(sim.commander), "the preview shows You")
		sim.play_spell(card, null, Vector2(3, 6))
		t.check(sim.commander.hp == 150 and sim.units[0].hp == 150, "help reaches You next to a totem: %d" % target)
		sim.play_spell(card, null, Vector2(0, 0))
		t.check(sim.commander.hp == 200 and sim.units[0].hp == 150, "You are in every ally circle: %d" % target)
	var mixed: BattleSim = t._sim([t._hero("nullwing", Vector2i(3, 5)), {"card": _totem("taunt"), "cell": Vector2i(3, 6)}], "imp_legion")
	t.check(not mixed.get_targets(mixed.commander, Effect.Target.ALL_ALLIES).has(mixed.commander), "with a hero the old rule stays")


func _test_taunt_thorns_bomb() -> void:
	var sim := _fight([], {Vector2i(0, 9): _totem("taunt"), Vector2i(3, 5): _totem("")}, [Vector2i(3, 4)])
	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	foe.stun_ticks = 0
	var events: Array[Dictionary] = t.step(sim)
	t.check(foe.target == sim.units[0] and _of_type(events, "totem")[0]["targets"] == [foe.id], "taunted past a nearer piece")
	t.check(_of_type(_steps(sim, 5), "totem").is_empty(), "one event per choice")
	sim.lose_hp(sim.units[0], HIGH_HP, "Test")
	t.step(sim)
	t.check(foe.target == sim.units[1], "a fallen totem taunts nobody")
	sim = _fight([], {Vector2i(0, 9): _totem("taunt"), Vector2i(3, 5): _totem("")}, [Vector2i(3, 4)])
	foe = sim.living(BattleSim.Team.ENEMY)[0]
	foe.stun_ticks = 0
	foe.is_boss = true
	t.step(sim)
	t.check(foe.target == sim.units[0], "a boss gives in")
	_steps(sim, TPS)
	t.check(foe.target == sim.units[1], "for a second")

	for act in [1, 2]:
		sim = _fight([], {Vector2i(3, 5): _totem("thorns", {"damage": 40, "damage_up": 10}, CardData.Element.EARTH, 2)}, [Vector2i(3, 4)], [], act)
		foe = sim.living(BattleSim.Team.ENEMY)[0]
		sim._attack(foe, sim.units[0])
		var wanted := int(round(50 * pow(t.lib.rules.totem_hp_per_act, act - 1)))
		t.check(HIGH_HP - foe.hp == wanted and sim.units[0].stats["damage"] == wanted and foe.mark == 0, "thorns: %d" % (HIGH_HP - foe.hp))
	t.check(sim.source_stats().any(func(r: Dictionary) -> bool: return r["kind"] == &"totem" and r["damage"] > 0), "booked on the totem")

	sim = _fight([], {Vector2i(3, 5): _totem("bomb", {"damage": 70, "radius": 2}, CardData.Element.FIRE)}, [Vector2i(3, 3), Vector2i(3, 2)])
	var foes := sim.living(BattleSim.Team.ENEMY)
	sim.take_events()
	sim.lose_hp(sim.units[0], HIGH_HP, "Test")
	t.check(foes[0].hp == HIGH_HP, "the bomb waits a tick")
	events = t.step(sim)
	t.check(foes[0].hp == HIGH_HP - 70 and foes[1].hp == HIGH_HP and _of_type(events, "totem")[0]["targets"] == [foes[0].id],
		"then hits within its radius")


func _test_spell_totems() -> void:
	var fire := CardInstance.new(_spell("fire", CardData.Element.FIRE, [_damage(100)]))
	var water := CardInstance.new(_spell("water", CardData.Element.WATER, [_damage(100)]))
	var cells: Array = [Vector2i(3, 2), Vector2i(5, 2)]
	var aim := Vector2(3, 2)
	var values := {"area": 100, "power": 30}
	var sim := _fight([], {Vector2i(3, 6): _totem("attune", values, CardData.Element.FIRE)}, cells)
	var foes := sim.living(BattleSim.Team.ENEMY)
	t.check(sim.spell_radius(fire) == 2.0 and sim.spell_radius(water) == 1.0 and sim.aim_targets(fire, aim).size() == 2, "a wider area")
	t.check(sim.aim_targets(fire, sim.best_aim(fire)).size() == 2, "the best aim knows it")
	sim.take_events()
	sim.play_spell(fire, null, aim)
	var hit := int(round(130 * sim.mult.value()))
	t.check(HIGH_HP - foes[0].hp == hit and foes[1].hp < HIGH_HP, "and more damage: %d" % (HIGH_HP - foes[0].hp))
	t.check(_of_type(sim.take_events(), "spell")[0]["radius"] == 2.0, "the event has the radius")
	sim.lose_hp(sim.units[0], HIGH_HP, "Test")
	t.check(sim.spell_radius(fire) == 1.0, "gone with the totem")

	sim = _fight([], {Vector2i(3, 6): _totem("echo", {"count": 2})}, cells)
	foes = sim.living(BattleSim.Team.ENEMY)
	var losses: Array[int] = []
	for i in 3:
		var before := foes[0].hp
		sim.play_spell(fire, null, aim)
		losses.append(roundi((before - foes[0].hp) / sim.mult.value()))
	t.check(losses == [200, 200, 100] and sim.mult.streak == 3, "two spells twice, each one card: %s" % [losses])

	sim = _fight([], {Vector2i(3, 6): _totem("prism", {"power": 50}, CardData.Element.LIGHT)}, cells)
	foes = sim.living(BattleSim.Team.ENEMY)
	var wheel: float = sim.rules.element_strong
	foes[0].element = CardData.Element.FIRE # Water is strong against it.
	sim.take_events()
	sim.play_spell(fire, null, aim)
	var events := sim.take_events()
	t.check(_of_type(events, "totem")[0]["targets"] == [foes[0].id], "the prism follows the spell")
	t.check(sim.units[0].stats["damage"] >= int(round(50 * wheel * sim.mult.value())), "half the damage in the opposite element")
	t.check(_of_type(events, "reaction").size() == 1, "it may react")
	var soft := CardInstance.new(_spell("soft", CardData.Element.LIGHT, [_heal(10)]))
	sim.play_spell(soft)
	t.check(_of_type(sim.take_events(), "totem").is_empty(), "no prism without damage")


# ---------------------------------------------------------------- merged spells

func _test_merged_spells() -> void:
	var fire := _spell("m_fire", CardData.Element.FIRE, [_damage(100)])
	var fire_b := _spell("m_fire_b", CardData.Element.FIRE, [_damage(40)])
	var earth := _spell("m_earth", CardData.Element.EARTH, [_damage(60)])
	var light := _spell("m_light", CardData.Element.LIGHT, [_heal(50)])
	var cells: Array = [Vector2i(3, 2), Vector2i(6, 0)]
	var aim := Vector2(3, 2)
	var sim := _fight([], {}, cells)
	var foes := sim.living(BattleSim.Team.ENEMY)
	sim.play_spell(CardInstance.new(CardData.merge_of(fire, fire_b)), null, aim)
	t.check(HIGH_HP - foes[0].hp == roundi(150 * sim.mult.value()) + roundi(60 * sim.mult.value()), "same element: half as much again")
	t.check(_of_type(sim.take_events(), "skill").is_empty(), "and no combo")

	sim = _fight([], {}, cells)
	foes = sim.living(BattleSim.Team.ENEMY)
	sim.take_events()
	sim.play_spell(CardInstance.new(CardData.merge_of(fire, earth)), null, aim)
	var events := sim.take_events()
	var elements := _of_type(events, "damage").filter(func(e: Dictionary) -> bool: return e["target"] == foes[0].id) \
		.map(func(e: Dictionary) -> int: return e["element"])
	t.check(elements.slice(0, 1) == [CardData.Element.FIRE] and CardData.Element.EARTH in elements, "each half in its element")
	var skills := _of_type(events, "skill")
	t.check(skills.size() == 1 and skills[0]["kind"] == &"merge"
		and skills[0]["name"] == CardData.merge_of(fire, earth).merge_combo().display_name, "the combo of both")
	t.check(sim.mult.streak == 1, "one card")
	# The combo is as strong as the card and comes before the Detonate ends.
	var nova := CardData.merge_of(_spell("m_nova", CardData.Element.FIRE, [_damage(100)]), earth)
	nova.combo_type = CardData.ComboType.DETONATE
	var totals: Array[int] = []
	for level in [1, 4]:
		sim = _fight([], {}, cells)
		sim.mult.add(1.0, &"test")
		sim.take_events()
		sim.play_spell(CardInstance.new(nova, level), null, aim)
		events = sim.take_events()
		var kinds := events.map(func(e: Dictionary) -> String: return e["type"])
		t.check(kinds.find("skill") >= 0 and kinds.find("skill") < kinds.rfind("mult") and sim.mult.value() == 1.0, "inside the Detonate")
		for row in sim.source_stats():
			if row["kind"] == &"reaction" and row["id"] == nova.merge_combo().id:
				totals.append(row["damage"] + row["healing"] + row["shield"])
	t.check(totals.size() == 2 and totals[1] >= totals[0], "the combo grows with the card: %s" % [totals])

	# One half attacks in the circle, the other still helps everyone.
	for pair: Array in [[fire_b, light], [light, fire_b]]:
		sim = _fight([], {Vector2i(0, 9): _totem("taunt")}, cells)
		foes = sim.living(BattleSim.Team.ENEMY)
		sim.commander.hp = 100
		sim.units[0].hp = 100
		var both := CardInstance.new(CardData.merge_of(pair[0], pair[1]))
		var spell_only := _fight([], {Vector2i(0, 9): _totem("taunt")}, cells)
		t.check(spell_only.aim_targets(both, aim) == [spell_only.living(BattleSim.Team.ENEMY)[0]], "aimed at enemies")
		sim.play_spell(both, null, aim)
		t.check(foes[0].hp < HIGH_HP and sim.commander.hp >= 150 and sim.units[0].hp >= 150, "the healing half reaches your side")
	# Buffs of two equal halves add up.
	var buff := StatModEffect.new()
	buff.stats = {"strength": 20.0}
	buff.target = Effect.Target.SELF
	var focus := _spell("m_focus", CardData.Element.LIGHT, [buff], 0.0)
	sim = _fight([])
	var strength := sim.commander.strength
	sim.play_spell(CardInstance.new(CardData.merge_of(focus, focus)))
	t.check(sim.commander.strength == strength + 40, "both copies of a merged buff count")


func _test_merged_combo_element() -> void:
	var both := CardInstance.new(CardData.merge_of(_spell("c_fire", CardData.Element.FIRE, [_damage(10)]),
		_spell("c_earth", CardData.Element.EARTH, [_damage(10)])))
	# Last element -> what the merged card counts as.
	for entry: Array in [[CardData.Element.NEUTRAL, CardData.Element.FIRE], [CardData.Element.FIRE, CardData.Element.FIRE],
			[CardData.Element.EARTH, CardData.Element.EARTH], [CardData.Element.LIGHTNING, CardData.Element.EARTH],
			[CardData.Element.DARK, CardData.Element.FIRE]]:
		var sim := _fight([])
		sim.mult.last_element = entry[0]
		var outlook := sim.outlook(both)
		t.check(outlook["breaks"] == (entry[0] == CardData.Element.DARK), "breaks after %d" % entry[0])
		sim.play_spell(both)
		t.check(sim.mult.last_element == entry[1] and sim.mult.value() == outlook["after"], "counts as the half that fits: %d" % entry[0])


# ---------------------------------------------------------------- whole fights

func _test_bot_and_determinism() -> void:
	var logs: Array[String] = []
	var spells: Array[CardInstance] = [
		CardInstance.new(CardData.merge_of(_spell("b_fire", CardData.Element.FIRE, [_damage(120)], 1.5),
			_spell("b_dark", CardData.Element.DARK, [_damage(60)], 1.0)), 2),
		CardInstance.new(_spell("b_light", CardData.Element.LIGHT, [_heal(200)], 1.5))]
	for run in 2:
		var pieces := [{"card": _totem("taunt"), "cell": Vector2i(3, 5)},
			{"card": _totem("prism", {"power": 40}, CardData.Element.LIGHT), "cell": Vector2i(2, 6)}]
		var sim := BattleSim.new(t.lib.rules, 5000, 5000, pieces, t.lib.encounters[&"imp_legion"], 2, [], 11, 1, CardInstance.new())
		sim.use_companions([_hero_of(UnitData.UnitClass.MAGE), _hero_of(UnitData.UnitClass.WARRIOR), _hero_of(UnitData.UnitClass.CLERIC)] as Array[CardInstance])
		sim.hold_skills = true
		var events := sim.start()
		var longest := 0
		while not sim.finished:
			for row in sim.ready_skills():
				longest = maxi(longest, row["waited"])
			BattleBot.play_skills(sim)
			var card := BattleBot.pick_card(sim, spells)
			if card != null:
				sim.play_spell(card)
			events.append_array(sim.run_turn())
		var played := sim.command_log.filter(func(c: Dictionary) -> bool: return c.has("skill")).size()
		t.check(played >= 3 and longest <= BattleBot.PATIENCE + 1, "the bot plays companions: %d, waited %d turns" % [played, longest])
		logs.append(str(events) + str(sim.command_log))
	t.check(logs[0] == logs[1], "same seed, same fight")
