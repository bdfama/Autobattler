extends RefCounted
## Skills that put extra cards in your deck (CardData.granted_card), such as Earth Spike.
## Part of tests/run_tests.gd.

var t: SceneTree


func _init(tests: SceneTree) -> void:
	t = tests


func run() -> void:
	var run_state: Node = t._fresh_run()
	run_state.you = t._you([])
	_test_thorns_follow_def(run_state)
	_test_fight_deck(run_state)
	_test_cast(run_state)
	_test_no_pairs_of_heroes(run_state)
	run_state.board.clear()
	run_state.deck.clear()


func _wear(run_state: Node, hero_id: String, level: int = 1) -> CardInstance:
	var hero := CardInstance.new(t.card(hero_id))
	var spike := CardInstance.new(t.card("earth_spike"), level)
	run_state.board.clear()
	run_state.deck.assign([hero, spike])
	for i in 12:
		run_state.deck.append(CardInstance.new(t.card("fireball")))
	run_state.equip(spike, hero)
	run_state.place_hero(hero, Vector2i(3, 5))
	return spike


func _thorns(card: CardInstance) -> int:
	for effect: Effect in card.data.effects:
		if effect is ApplyStatusEffect:
			return (effect as ApplyStatusEffect).get_stacks(card.level - 1)
	return 0


func _of_class(unit_class: UnitData.UnitClass) -> String:
	for card: CardData in t.lib.active_cards():
		if card.kind == CardData.Kind.HERO and card.unit.hero_class != null and card.unit.unit_class == unit_class:
			return String(card.id)
	return ""


func _test_thorns_follow_def(run_state: Node) -> void:
	var got := {}
	for unit_class: int in [UnitData.UnitClass.SENTINEL, UnitData.UnitClass.WARRIOR, UnitData.UnitClass.MAGE]:
		_wear(run_state, _of_class(unit_class))
		var cards: Array = run_state.granted_cards()
		t.check(cards.size() == 2, "Earth Spike gives two cards")
		got[unit_class] = _thorns(cards[0])
	t.check(got[UnitData.UnitClass.SENTINEL] > got[UnitData.UnitClass.WARRIOR] and got[UnitData.UnitClass.WARRIOR] > got[UnitData.UnitClass.MAGE],
		"more DEF, more Thorns: %s" % got)
	t.check(_thorns(CardInstance.new(t.card("stone_spike"))) == 3, "the card itself keeps its numbers")
	_wear(run_state, _of_class(UnitData.UnitClass.SENTINEL), 2)
	var card: CardInstance = run_state.granted_cards()[0]
	t.check(card.level == 2 and _thorns(card) > got[UnitData.UnitClass.SENTINEL], "a higher skill level gives a stronger card")
	t.check(card.get_description().contains("%d Thorns" % _thorns(card)), "the text shows the real number: " + card.get_description())
	var skill: String = t.card("earth_spike").build_description(1)
	t.check(skill.contains("Stone Spike") and not skill.to_lower().contains("fus"), "the skill says what it gives: " + skill)


func _test_fight_deck(run_state: Node) -> void:
	var spike := _wear(run_state, _of_class(UnitData.UnitClass.SENTINEL))
	var cards: Array[CardInstance] = run_state.granted_cards()
	t.check(cards == run_state.granted_cards(), "the same cards while nothing changes")
	t.check(not run_state.deck.has(cards[0]) and run_state.draw_pile().size() == 12, "they are no part of the deck itself")
	var fight: FightDeck = run_state.fight_deck()
	t.check(fight.all_cards().size() == 14, "both are in the fight")
	t.check(fight.hand.filter(func(c: CardInstance) -> bool: return cards.has(c)).size() >= 1, "one starts in the hand")
	fight.set_granted(cards)
	t.check(fight.all_cards().size() == 14, "giving them again changes nothing")
	var none: Array[CardInstance] = []
	run_state.unequip(spike)
	t.check(run_state.granted_cards() == none, "no skill, no cards")
	fight.set_granted(none)
	t.check(fight.all_cards().size() == 12 and fight.held() >= fight.hand_size, "they leave again and the hand stays full")
	run_state.equip(spike, run_state.you)
	t.check(run_state.granted_cards().size() == 2 and _thorns(run_state.granted_cards()[0]) == 3, "worn by you: no DEF on top")
	run_state.unequip(spike)
	var hero: CardInstance = run_state.heroes()[0]
	run_state.equip(spike, hero)
	run_state.board.clear()
	t.check(run_state.granted_cards() == none and run_state.granted_cards(false).size() == 2, "a hero on the bench gives them only in the deck list")


func _test_cast(run_state: Node) -> void:
	_wear(run_state, _of_class(UnitData.UnitClass.SENTINEL))
	var card: CardInstance = run_state.granted_cards()[0]
	var sim: BattleSim = t._sim([t._hero("ember_knight", Vector2i(3, 5)), t._hero("ember_knight", Vector2i(2, 5))], "slimes")
	sim.start()
	var foes := sim.units.filter(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.ENEMY)
	for foe: BattleUnit in foes:
		t._clear_defenses(foe)
	var before: Array = foes.map(func(u: BattleUnit) -> int: return u.hp)
	sim.play_spell(card, foes[0])
	var hit := 0
	for i in foes.size():
		hit += int(foes[i].hp < before[i])
	t.check(hit == 1, "one enemy is hit: %d" % hit)
	var team := sim.units.filter(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.PLAYER)
	if not team.has(sim.commander):
		team.append(sim.commander)
	t.check(team.size() == 3 and team.all(func(u: BattleUnit) -> bool: return u.statuses.get(BattleUnit.Status.THORNS, 0) == _thorns(card)),
		"your whole team has the Thorns")


## Only merged spells mix elements: a hero's skill card casts no pair skill and gear doesn't fuse.
func _test_no_pairs_of_heroes(run_state: Node) -> void:
	var entry: Dictionary = t._hero("thorn_archer", Vector2i(3, 5), 3)
	for id: String in ["fire_nova", "frost_shard"]:
		entry["card"].items.append(CardInstance.new(t.card(id)))
	var sim: BattleSim = t._sim([entry], "slimes")
	t.check(sim.units[0].skill_casts.size() == 2, "two skills on a hero stay two skills")
	var a := CardInstance.new(t.card("fire_nova"))
	var b := CardInstance.new(t.card("frost_shard"))
	run_state.deck.assign([a, b])
	t.check(not run_state.can_fuse_skills(a, b), "loose skills don't fuse")
	sim.start()
	sim.take_events()
	for kind: StringName in [&"break", &"bridge"]:
		sim.mult.last_element = CardData.Element.FIRE
		sim.mult.bridged = kind == &"bridge"
		t.check(sim._outlook(CardData.Element.EARTH, 0, CardData.ComboType.CHAIN, false)["skill_name"] == "", "nothing is announced")
		t.check(sim._outlook(CardData.Element.EARTH, 1, CardData.ComboType.CHAIN)["skill_name"] != "", "a card from the hand still does")
		sim._count_card(CardData.Element.EARTH, 0, CardData.ComboType.CHAIN, false)
		t.check(not sim.take_events().any(func(e: Dictionary) -> bool: return e["type"] == "skill"), "and nothing goes off")
	var steam: RelicData = t.lib.relics[&"steam_engine_core"]
	sim = BattleSim.new(t.lib.rules, 50, 50, [t._hero("ember_knight", Vector2i(3, 5))], t.lib.encounters[&"slimes"], 1, [steam] as Array[RelicData], 1)
	sim.start()
	var blast: SkillComboData = sim._combo_for(CardData.Element.FIRE, CardData.Element.WATER)
	sim._cast_pair(blast, &"break")
	t.check(sim.units[0].bonus_of("taken") < 0.0, "Steam Blast from your cards feeds the Steam Engine")
