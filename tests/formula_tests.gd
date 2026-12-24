extends RefCounted
## Davy's choices on the formula page: APT per class, skills that give attack or defense, skill
## power on the hero, upgrade prices per level and the Mult your heroes hit with.

var t ## The test run: check(), lib.


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Formulas")
	_test_apt()
	_test_gear_stats()
	_test_defense()
	_test_skill_power()
	_test_upgrade_prices()
	_test_hero_mult()


func _class_hero(unit_class: UnitData.UnitClass) -> CardData:
	for hero: CardData in t.lib.cards.values():
		if hero.kind == CardData.Kind.HERO and not hero.shelved and hero.unit.hero_class != null and hero.unit.unit_class == unit_class:
			return hero
	return null


func _fighter(card: CardData, gear: Array = []) -> BattleUnit:
	var hero := CardInstance.new(card)
	for id: String in gear:
		hero.items.append(CardInstance.new(t.card(id)))
	return t._sim([{"card": hero, "cell": Vector2i(2, 5)}], "slimes").units[0]


func _test_apt() -> void:
	var wanted := {UnitData.UnitClass.ASSASSIN: 4, UnitData.UnitClass.RANGER: 4, UnitData.UnitClass.WARRIOR: 3,
		UnitData.UnitClass.SENTINEL: 2, UnitData.UnitClass.CLERIC: 2, UnitData.UnitClass.MAGE: 2}
	for unit_class: int in wanted:
		var hits: float = _fighter(_class_hero(unit_class)).hits_per_turn()
		t.check(is_equal_approx(hits, wanted[unit_class]), "%s has %s APT" % [UnitData.class_name_of(unit_class), hits])


func _test_gear_stats() -> void:
	var hero := _class_hero(UnitData.UnitClass.SENTINEL)
	var plain := _fighter(hero)
	var body := _fighter(hero, ["iron_body"])
	t.check(body.max_hp == plain.max_hp + roundi(plain.max_hp * 0.15) and body.hp == body.max_hp, "Iron Body: %d HP" % body.max_hp)
	t.check(_fighter(hero, ["stone_skin"]).block_percent == plain.block_percent + 12, "Stone Skin: Block at the start")
	t.check(_fighter(hero, ["spiked_shell"]).get_status(BattleUnit.Status.THORNS) == 3, "Spiked Shell: Thorns")
	var oath := _fighter(hero, ["guardians_oath"])
	t.check(oath.mod_of("taken") == -10.0 and oath.strength_total() == plain.strength_total() - 10, "Guardian's Oath: less damage, less Strength")
	var instinct := _fighter(hero, ["killer_instinct"])
	t.check(instinct.crit_chance == plain.crit_chance + 8 and instinct.mod_of("crit_damage") == 25.0, "Killer Instinct: Crit")
	var text: String = t.card("guardians_oath").build_description(2)
	t.check(text.contains("+20% HP") and text.contains("-20 Strength") and text.contains("-20% damage taken"), "text at level 2: " + text)


func _test_defense() -> void:
	for unit_class: int in [UnitData.UnitClass.SENTINEL, UnitData.UnitClass.CLERIC]:
		var hero_class: HeroClassData = _class_hero(unit_class).unit.hero_class
		t.check(hero_class.defense_factor > 1.0 and HeroSkill.shield_amount(hero_class, 100.0, 1.0)
			== roundi(100.0 * hero_class.defense_factor * hero_class.support_share), "more Block from skills")


func _test_skill_power() -> void:
	var unit := _fighter(_class_hero(UnitData.UnitClass.WARRIOR))
	t.check(is_equal_approx(unit.total_skill_power(t.lib.rules), unit.skill_power(false)), "an unmerged hero: its own power")
	var panel: GDScript = load("res://scripts/ui/hero_panel.gd") # Not by name: UI needs the autoloads first.
	var rows: Array = panel.stat_rows(unit, false).filter(func(row: Array) -> bool: return row[0] == "magic")
	t.check(rows.size() == 1 and rows[0][1] == str(roundi(unit.skill_power(false))), "one Skill power number on the hero")
	t.check(panel.stat_tip("magic", unit).contains("of its attack"), "and where it comes from")


func _test_upgrade_prices() -> void:
	var run: Node = t._fresh_run()
	var spell := CardInstance.new(t.card("fire_strike"))
	run.deck.assign([spell])
	for wanted: int in [50, 70, 90]:
		t.check(run.upgrade_price(spell.data) == wanted and run.cheapest_upgrade() == wanted, "level %d costs %d" % [spell.level, wanted])
		spell.level += 1
	spell.level = 2
	run.gold = 60
	var picker: Control = load("res://scripts/ui/deck_picker.gd").new()
	picker.price_of = func(card: CardInstance) -> int: return run.upgrade_price(card.data)
	picker.setup(2, "Upgrade which spell?") # Mode.UPGRADE
	t.check(picker.find_child("Price", true, false).get_node("Value").text == "70", "the picker shows the price under the card")
	picker.free()


func _test_hero_mult() -> void:
	var turn: Control = load("res://scripts/ui/turn_control.gd").new()
	turn.show_hero_mult(2.2)
	var words: Label = turn.get_node("HeroMult")
	t.check(words.visible and words.text == "Heroes hit at x2.2", "End turn says with what your heroes hit")
	turn.show_hero_mult(0.0)
	t.check(not words.visible, "nothing without heroes")
	turn.free()
