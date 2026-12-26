extends RefCounted
## The items of heroes with their own CARDs (CardData.gear_rule, gear_skill) and the relics per element.
## Part of tests/run_tests.gd.

const HIGH_HP := 100000

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_all_items()
	_test_stats()
	_test_rules()
	_test_team_rules()
	_test_skill_items()
	_test_burning_ground()
	_test_water_and_lightning()
	_test_taunt()
	_test_dark()
	_test_light()
	_test_run()
	_test_flat_hits()
	_test_item_numbers()


## heroes: [[card id, level, [perks], [items]]...]
func _fight(heroes: Array, relic: Array = [], soft := false, act := 1) -> BattleSim:
	var list: Array = []
	var cells := [Vector2i(3, 5), Vector2i(2, 5), Vector2i(4, 9)]
	for i in heroes.size():
		var hero := CardInstance.new(t.card(heroes[i][0]), heroes[i][1])
		for perk: String in heroes[i][2]:
			hero.perks.append(t.lib.perks[StringName(perk)])
		for item: String in heroes[i][3]:
			hero.items.append(CardInstance.new(t.card(item)))
		list.append({"card": hero, "cell": cells[i]})
	var relics: Array[RelicData] = []
	for id: String in relic:
		relics.append(t.lib.relics[StringName(id)])
	var sim := BattleSim.new(t.lib.rules, HIGH_HP, HIGH_HP, list, t.lib.encounters[&"imp_legion"], 3, relics, 5, act)
	if not soft:
		for foe in _foes(sim):
			t._clear_defenses(foe)
			foe.max_hp = HIGH_HP
			foe.hp = HIGH_HP
	sim.start()
	return sim


func _foes(sim: BattleSim) -> Array[BattleUnit]:
	return sim.living(BattleSim.Team.ENEMY)


func _hero(item: String, level := 2, who := "pyroclast") -> BattleUnit:
	return _fight([[who, level, [], [item] if item != "" else []]]).units[0]


## A level 2 hero outside its preferred zone, so that no zone bonus is on top.
func _off_zone(item: String) -> BattleUnit:
	var card := CardInstance.new(t.card("pyroclast"), 2)
	if item != "":
		card.items.append(CardInstance.new(t.card(item)))
	return BattleSim.new(t.lib.rules, 100, 100, [{"card": card, "cell": Vector2i(3, 9)}], t.lib.encounters[&"imp_legion"], 1,
		[] as Array[RelicData], 1).units[0]


func _items() -> Array:
	return t.lib.cards.values().filter(func(c: CardData) -> bool:
		return c.kind == CardData.Kind.SKILL and not c.shelved and c.resource_path.begins_with("res://data/"))


func _test_all_items() -> void:
	t.check(_items().size() == 36, "36 items: %d" % _items().size())
	for item: CardData in _items():
		t.check(not item.build_description(2).contains("{") and item.art != null, "%s has a full text and a picture" % item.id)
		t.check(item.gear_skill != &"" or item.bonus_strength == 0, "%s: no old stats" % item.id)
		var sim := _fight([["pyroclast", 3, ["skill_comet"], [String(item.id)]], ["cryo_frame", 2, ["guardian"], []]], [], true)
		for i in 5:
			if not sim.finished:
				sim.run_turn()
		t.check(sim.turn > 1, "%s: a whole fight" % item.id)
		# The screens show the same stats as the fight.
		var card := CardInstance.new(t.card("pyroclast"), 3)
		card.items.append(CardInstance.new(item, 2))
		var shown := HeroStats.of(card, t.lib.rules)
		var made := BattleSim.new(t.lib.rules, 100, 100, [{"card": card, "cell": Vector2i(3, 9)}], t.lib.encounters[&"imp_legion"], 1, [] as Array[RelicData], 1).units[0]
		t.check([shown[&"hp"], shown[&"attack"], shown[&"magic"], shown[&"defense"], shown[&"crit"]]
			== [made.max_hp, made.attack, made.skill_magic, made.skill_armor, made.crit_chance], "%s: shown stats %s, made %s" % [item.id, shown, [made.max_hp, made.attack, made.skill_magic, made.skill_armor, made.crit_chance]])


func _test_stats() -> void:
	var plain := _hero("")
	t.check(_hero("arcane_mind").skill_magic == plain.skill_magic + 20, "Arcane Mind: 10 MAGIC per hero level")
	var reckless := _off_zone("reckless_blood")
	t.check(reckless.attack == _off_zone("").attack + 16 and reckless.mod_of("hurt") == 6.0, "Reckless Blood: ATTACK and hurt per hero level")
	t.check(_hero("glass_heart").skill_magic == plain.skill_magic * 2 and _hero("glass_heart").max_hp == plain.max_hp / 2, "Glass Heart")
	var stone := _hero("duality_stone")
	t.check(stone.attack == plain.attack + plain.skill_magic and stone.skill_magic == stone.attack, "Duality Stone")
	var plate := _hero("colossus_plate")
	t.check(plate.attack == plain.attack + plate.skill_armor, "Colossus Plate")
	var you := CardInstance.new(null)
	you.is_you = true
	you.items.append(CardInstance.new(t.card("arcane_mind")))
	var sim := BattleSim.new(t.lib.rules, 100, 100, [], t.lib.encounters[&"imp_legion"], 1, [] as Array[RelicData], 1, 1, you)
	t.check(sim.commander.strength == 10, "Arcane Mind on you: Strength %d" % sim.commander.strength)
	t.check(CardData.gear_points(10, 1, 2) == 20 and CardData.gear_points(10, 3, 2) == 40, "half as much again per item level")
	t.check(_hero("arcane_mind", 3).skill_magic == _hero("", 3).skill_magic + 30, "items grow with the hero level")


func _test_rules() -> void:
	var sim := _fight([["pyroclast", 2, [], ["inferno_blade"]]])
	var foe := _foes(sim)[0]
	sim._attack(sim.units[0], foe)
	t.check(foe.get_status(BattleUnit.Status.BURN) == 10, "Inferno Blade: 10 Burn a hit: %d" % foe.get_status(BattleUnit.Status.BURN))
	sim = _fight([["pyroclast", 2, [], ["fire_attack"]]])
	foe = _foes(sim)[0]
	sim.units[0].crit_chance = 0
	sim._attack(sim.units[0], foe)
	var both := HIGH_HP - foe.hp
	sim.units[0].gear_rules.clear()
	foe.hp = HIGH_HP
	sim._attack(sim.units[0], foe)
	t.check(both > HIGH_HP - foe.hp, "Fire Attack adds MAGIC: %d > %d" % [both, HIGH_HP - foe.hp])
	sim = _fight([["pyroclast", 2, [], ["frost_edge", "spiked_shell"]]])
	foe = _foes(sim)[0]
	for i in 2:
		sim._attack(sim.units[0], foe)
	t.check(foe.get_status(BattleUnit.Status.SILENCE) == 1, "Frost Edge: only the first hit")
	for i in 2:
		sim.deal_damage(foe, sim.units[0], 5, true)
	t.check(sim.units[0].get_status(BattleUnit.Status.THORNS) == 2, "Spiked Shell: 1 Thorns a hit")
	sim = _fight([["pyroclast", 2, [], ["life_leech"]], ["cryo_frame", 2, [], []]])
	var other := sim.units[1]
	other.hp = 10
	sim._attack(sim.units[0], _foes(sim)[0])
	t.check(other.hp > 10, "Life Leech at full HP heals the weakest hero")
	sim = _fight([["pyroclast", 2, [], ["crown_of_ash"]]])
	foe = _foes(sim)[0]
	sim._caster = sim.units[0]
	sim.add_status(foe, BattleUnit.Status.BURN, 7)
	sim._caster = null
	sim.run_turn()
	t.check(foe.get_status(BattleUnit.Status.BURN) >= 7, "Crown of Ash: Burn stays: %d" % foe.get_status(BattleUnit.Status.BURN))


func _test_team_rules() -> void:
	var sim := _fight([["pyroclast", 2, ["guardian"], ["heart_of_the_team"]], ["cryo_frame", 2, [], []]])
	t.check(sim.units[1].perk_rules.has(&"guardian"), "Heart of the Team shares its PASSIVEs")
	sim = _fight([["pyroclast", 2, [], ["soul_chain"]], ["cryo_frame", 2, [], []]])
	var before := sim.units[1].get_status(BattleUnit.Status.STRENGTH)
	sim.add_status(sim.units[0], BattleUnit.Status.STRENGTH, 10)
	t.check(sim.units[1].get_status(BattleUnit.Status.STRENGTH) == before + 10, "Soul Chain gives a buff to the neighbour")
	sim = _fight([["pyroclast", 2, ["skill_comet"], ["archmages_core", "storm_coil"]]])
	var hero := sim.units[0]
	var magic := hero.skill_magic
	var last := _foes(sim).back() as BattleUnit
	sim.cast_hero_skill(hero, hero.hero_skills[0])
	t.check(hero.skill_magic > magic, "Archmage's Core grows with a SKILL")
	t.check(last.hp < HIGH_HP, "Storm Coil strikes all enemies")


func _test_skill_items() -> void:
	for id: String in ["fire_nova", "frost_shard", "holy_ray", "shadow_bolt"]:
		var sim := _fight([["cryo_frame", 2, [], [id]]])
		var hero := sim.units[0]
		t.check(hero.hero_skills.size() == 1 and hero.skill_casts.is_empty() and hero.max_mana > 0, "%s is a SKILL of the hero: %d %d %d" % [id, hero.hero_skills.size(), hero.skill_casts.size(), hero.max_mana])
		hero.skill_magic = 100
		sim.cast_hero_skill(hero, hero.hero_skills[0])
		var hurt := _foes(sim).filter(func(u: BattleUnit) -> bool: return u.hp < HIGH_HP)
		t.check(hurt.size() == (_foes(sim).size() if id == "fire_nova" else 1), "%s hits: %d" % [id, hurt.size()])
		t.check(sim.next_cast(hero)["element"] == t.card(id).element, "%s keeps its element" % id)


func _test_burning_ground() -> void:
	var sim := _fight([["pyroclast", 1, [], []]], ["scorched_trail"])
	var foe := _foes(sim)[0]
	for unit in sim.units:
		unit.stun_ticks = 100000
	sim._caster = sim.units[0]
	sim.add_status(foe, BattleUnit.Status.BURN, 1)
	sim._caster = null
	t.check(sim.fusion_rules.moves._ground.has(foe.cell), "Scorched Trail: the ground burns")
	sim.run_turn()
	t.check(HIGH_HP - foe.hp == 5 * BattleUnit.BURN_POWER, "4 Burn from the ground, on top of the 1: %d" % (HIGH_HP - foe.hp))
	for i in 3:
		sim.run_turn()
	t.check(sim.fusion_rules.moves._ground.is_empty() and foe.get_status(BattleUnit.Status.BURN) == 0, "it goes out after 2 turns")
	sim = _fight([["pyroclast", 1, [], []]], ["scorched_trail", "hellmouth"])
	foe = _foes(sim)[0]
	for unit in sim.units:
		unit.stun_ticks = 100000
	sim._caster = sim.units[0]
	sim.add_status(foe, BattleUnit.Status.BURN, 1)
	sim._caster = null
	sim.run_turn()
	t.check(HIGH_HP - foe.hp == 9 * BattleUnit.BURN_POWER, "Hellmouth doubles it: %d" % (HIGH_HP - foe.hp))


func _test_water_and_lightning() -> void:
	var sim := _fight([["cryo_frame", 1, [], []]], ["cryo_freeze_switch"])
	var foe := _foes(sim)[0]
	var frozen := 0
	for i in 400:
		foe.stun_ticks = 0
		sim.relic_rules.after_hit(sim, sim.units[0], foe, 10, 0, false, CardData.Element.WATER)
		frozen += int(foe.stun_ticks > 0)
	t.check(frozen > 30 and frozen < 95, "Frozen Tide: about 15%%: %d of 400" % frozen)
	foe.stun_ticks = 0
	for i in 100:
		sim.relic_rules.after_hit(sim, sim.units[0], foe, 10, 0, false, CardData.Element.FIRE)
	t.check(foe.stun_ticks == 0, "only Water")
	sim = _fight([["cryo_frame", 1, [], []]], ["chain_conductor", "storm_engine"])
	foe = _foes(sim)[0]
	sim.relic_rules.after_hit(sim, sim.units[0], foe, 100, 0, false, CardData.Element.LIGHTNING)
	var hurt := _foes(sim).filter(func(u: BattleUnit) -> bool: return u.hp < HIGH_HP)
	t.check(hurt.size() == 1 and hurt[0] != foe and hurt[0].hp == HIGH_HP - 112, "Chain Conductor: one more enemy, 12 more")
	sim.take_events()
	for i in 3:
		sim.relic_rules.elements.on_card(sim, sim.relic_rules, CardData.Element.LIGHTNING)
	var kinds := sim.take_events().map(func(e: Dictionary) -> String: return e["type"])
	t.check(kinds.any(func(k: String) -> bool: return k.contains("energy")) and kinds.any(func(k: String) -> bool: return k.contains("draw")),
		"Storm Engine: energy and a card: %s" % [kinds])


func _test_taunt() -> void:
	var sim := _fight([["cryo_frame", 1, [], []], ["pyroclast", 1, [], []], ["briarwyn", 1, [], []]], ["challengers_mark"])
	var elements := sim.relic_rules.elements
	t.check(elements.marked == sim.units[0], "the toughest hero to begin with")
	t.check(elements.choose(sim, sim.relic_rules, sim.units[2]), "you choose another")
	for foe in _foes(sim):
		t.check(sim.fusion_rules.taunter(sim, foe) == sim.units[2], "everyone goes for it")
	sim.run_turn()
	t.check(sim.fusion_rules.taunter(sim, _foes(sim)[0]) == sim.units[2], "also next turn")
	t.check(not elements.choose(sim, sim.relic_rules, _foes(sim)[0]), "never an enemy")
	elements.choose_next(sim, sim.relic_rules)
	t.check(elements.marked == sim.units[0], "the button goes round")


func _test_dark() -> void:
	for act: int in [1, 3]:
		var sim := _fight([["cryo_frame", 1, [], ["shadow_bolt"]]], ["restless_dead"], false, act)
		var hero := sim.units[0]
		sim.take_events()
		sim.cast_hero_skill(hero, hero.hero_skills[0])
		var casts := sim.take_events().filter(func(e: Dictionary) -> bool: return e["type"] == "fusion").size()
		t.check(casts == 1 + act, "Restless Dead in world %d: %d casts" % [act, casts])


func _test_light() -> void:
	var sim := _fight([], ["halo_bridge"])
	var bridge := CardData.ComboType.BRIDGE
	var top := maxf(maxf(t.lib.rules.mult_same, t.lib.rules.mult_bridge), t.lib.rules.mult_opposite)
	t.check(is_equal_approx(sim.mult.preview(CardData.Element.FIRE, 1, bridge), 1.0 + top), "Halo Bridge: the highest gain")
	sim.mult.count_card(CardData.Element.FIRE, 1, bridge)
	t.check(is_equal_approx(sim.mult.value(), 1.0 + top), "and it counts")
	sim = _fight([], ["path_of_light"])
	sim.mult.count_card(CardData.Element.FIRE, 1)
	var value := sim.mult.value()
	t.check(not sim.mult.breaks(CardData.Element.LIGHT), "Path of Light: a Light card never breaks")
	sim.mult.count_card(CardData.Element.LIGHT, 1)
	t.check(sim.mult.value() >= value and sim.mult.fits(CardData.Element.EARTH), "and opens every element")


func _test_run() -> void:
	var run: Node = t._fresh_run()
	run.start_run(t.lib.classes[&"warrior"], 5)
	run.pending_picks.clear()
	var hero := CardInstance.new(t.card("cryo_frame"), 3)
	run.deck.append(hero)
	var gear := {}
	for id: String in ["fire_nova", "shadow_bolt", "holy_ray", "glass_heart"]:
		gear[id] = CardInstance.new(t.card(id))
		run.deck.append(gear[id])
	t.check(run.equip(gear["fire_nova"], hero) and run.equip(gear["shadow_bolt"], hero) and run.equip(gear["holy_ray"], hero),
		"items bring SKILLs on top of its own two")
	t.check(not run.equip(gear["glass_heart"], run.you) and run.gear_refusal(gear["glass_heart"], run.you) != "", "only heroes use rules")
	t.check(not run.can_acquire(t.card("glass_heart")), "no second Glass Heart")
	run.pending_level_ups.clear()
	for id: StringName in [&"skill_provoke", &"skill_battle_roar"]:
		var options: Array[PerkData] = [t.lib.perks[id]]
		run.pending_level_ups.append({"card": hero, "options": options})
		run.choose_perk(0)
	t.check(hero.move_skills().size() == 2 and hero.item_moves().size() == 3 and hero.items.size() == 3,
		"learning throws no item off")
	t.check(run.equip(gear["glass_heart"], hero, 0) and run.equip(gear["fire_nova"], hero, 0), "swapping stays free")
	var other := CardInstance.new(t.card("pyroclast"), 3)
	other.origin = CardInstance.Origin.MECH
	hero.origin = CardInstance.Origin.NATURE
	run.deck.append(other)
	var own: Array[PerkData] = [t.lib.perks[&"skill_provoke"]]
	other.perks.assign(own)
	run.merges_left = 1
	run.merge_heroes(hero, other)
	t.check(hero.part == other.data and hero.items.size() == 3 and hero.item_moves().size() == 3, "merging throws no item off")


## The stat mods "hit", "hit:N", "hurt" and "mend".
func _test_flat_hits() -> void:
	var sim := _fight([["pyroclast", 2, [], []]])
	var hero := sim.units[0]
	var foe := _foes(sim)[0]
	hero.crit_chance = 0
	var hit := func(amount: float) -> int:
		var before := foe.hp
		sim.deal_damage(hero, foe, amount)
		return before - foe.hp
	var element := int(hero.element)
	var plain: int = hit.call(40.0)
	sim.add_mod(hero, "test_hit", {"hit": 4.0, "hit:%d" % element: 3.0}, 0.0)
	var factor := sim.mult.hit_value()
	t.check(hit.call(40.0) == roundi(plain + 7 * factor), "hit: points on every hit, before the Mult")
	t.check(hit.call(0.0) == 0, "no damage stays none")
	sim.add_mod(hero, "test_hit", {"hit": -500.0}, 0.0)
	t.check(hit.call(40.0) == maxi(roundi(factor), 1), "a hit does at least 1")
	sim.add_mod(hero, "test_hit", {"hit": 4.0}, 0.0)
	sim.add_mod(foe, "test_hurt", {"hurt": -3.0}, 0.0)
	t.check(hit.call(40.0) == roundi(plain + 1 * factor), "hurt: less on every hit taken")

	var data := CardData.new()
	data.id = &"test_bolt"
	data.kind = CardData.Kind.SPELL
	var bolt := DamageEffect.new()
	bolt.amount = 30
	bolt.target = Effect.Target.ALL_ENEMIES
	data.effects.assign([bolt])
	var card := CardInstance.new(data)
	sim.add_mod(sim.commander, "test_hit", {"hit": 9.0}, 0.0)
	var shown: int = DamagePreview.card(sim, card)[foe.id]["damage"]
	var before := foe.hp
	sim.play_spell(card)
	t.check(shown == before - foe.hp, "the preview is the real hit: %d, %d" % [shown, before - foe.hp])

	var planned := EnemyPlans.hit(sim, foe, hero, 50.0, true)
	sim.add_mod(hero, "test_hurt", {"hurt": 5.0}, 0.0)
	t.check(EnemyPlans.hit(sim, foe, hero, 50.0, true) == planned + 5, "enemy plans count hurt")

	t.check(_healed(6.0) == _healed(0.0) + 6, "mend heals at the end of the turn: %d, %d" % [_healed(6.0), _healed(0.0)])

	var effect := StatModEffect.new()
	effect.growth = 0.0
	effect.turns_per_level = 0.0
	effect.stats = {"hurt": -3}
	t.check(effect.covers_player() and effect.describe(0).contains("takes 3 less damage from every hit"), "text: " + effect.describe(0))
	t.check(StatModEffect.stat_text({"hit": 4.0, "hit:%d" % CardData.Element.FIRE: 4.0, "mend": 6.0})
		== "+4 damage on every hit, +4 Fire damage on every hit, heals 6 HP at the end of each turn", "words of the keys")


## HP a hurt hero has gained after one quiet turn.
func _healed(mend: float) -> int:
	var sim := _fight([["pyroclast", 2, [], []]])
	var hero := sim.units[0]
	for foe in _foes(sim):
		foe.stun_ticks = 100000
	if mend > 0.0:
		sim.add_mod(hero, "test_mend", {"mend": mend}, 0.0)
	hero.hp = 10
	sim.run_turn()
	return hero.hp - 10


## The numbers of gear rules grow with the level of the hero, on a fused item too.
func _test_item_numbers() -> void:
	var leech := _hero("life_leech", 3)
	t.check(leech.gear_amounts[&"life_leech"] == 12 and _hero("fire_attack").gear_amounts[&"fire_attack"] == 16
		and _hero("archmages_core").gear_amounts[&"archmages_core"] == 4, "rule numbers per hero level")
	t.check(_hero("living_roots").mod_of("mend") == 12.0, "Living Roots: mend")
	var card := CardInstance.new(t.card("pyroclast"), 2)
	var fused := CardInstance.new(t.card("arcane_mind"))
	fused.part = t.card("life_leech")
	fused.part_level = 1
	card.items.append(fused)
	var unit := BattleSim.new(t.lib.rules, 100, 100, [{"card": card, "cell": Vector2i(3, 9)}], t.lib.encounters[&"imp_legion"],
		1, [] as Array[RelicData], 1).units[0]
	t.check(unit.gear_amounts.get(&"life_leech", 0) == 8, "a fused item keeps both numbers")
