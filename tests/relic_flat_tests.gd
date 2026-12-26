extends RefCounted
## The flat numbers of relics, per world (RelicPoints). Part of tests/run_tests.gd.

const HIGH_HP := 100000
const STATS: Array[String] = ["str", "crit", "block", "hp", "hurt", "hit_basic", "reaction_hit", "leech",
	"extra_heal", "heal_out", "mend", "heal", "speed", "regenp", "mregen", "maxmana", "smana"]
const NUMBERED: Array[String] = ["hurt", "hit", "status"]

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_table()
	_test_worlds()
	_test_hit_rules()
	_test_hp_rules()
	_test_heal_rules()
	_test_no_percent()


## The first hero card (by id) that `match_card` takes.
func _card_where(match_card: Callable) -> String:
	var ids: Array = t.lib.cards.keys()
	ids.sort()
	for id: StringName in ids:
		var card: CardData = t.lib.cards[id]
		if card.kind == CardData.Kind.HERO and not card.shelved and not card.is_totem() and match_card.call(card):
			return String(id)
	return ""


func _of_class(unit_class: UnitData.UnitClass) -> String:
	return _card_where(func(c: CardData) -> bool: return c.unit.unit_class == unit_class)


func _of_type(type: UnitData.HeroType) -> String:
	return _card_where(func(c: CardData) -> bool: return c.unit.hero_type == type)


## One relic in world `act`, heroes side by side, enemies that stand still and have no defenses.
func _fight(relic: String, ids: Array = ["ember_knight"], act: int = 2) -> BattleSim:
	var team: Array = []
	for i in ids.size():
		var hero := CardInstance.new(t.card(ids[i]), 2)
		hero.origin = hero.data.unit.hero_type as CardInstance.Origin
		team.append({"card": hero, "cell": Vector2i(2 + i, 9)})
	var relics: Array[RelicData] = [t.lib.relics[StringName(relic)]]
	var sim := BattleSim.new(t.lib.rules, HIGH_HP, HIGH_HP, team, t.lib.encounters[&"imp_legion"], 3, relics, 5, act)
	for unit in sim.living(BattleSim.Team.ENEMY):
		t._clear_defenses(unit)
		unit.max_hp = HIGH_HP
		unit.hp = HIGH_HP
		unit.element = CardData.Element.NEUTRAL
		unit.stun_ticks = HIGH_HP
	return sim


func _foe(sim: BattleSim) -> BattleUnit:
	return sim.living(BattleSim.Team.ENEMY)[0]


func _points(sim: BattleSim, source: BattleUnit, target: BattleUnit, element: int = CardData.Element.NEUTRAL,
		basic: bool = false, crit: bool = false) -> float:
	return RelicPoints.hit(sim, source, target, element, basic, crit)


func _test_table() -> void:
	var bad: Array[String] = []
	for relic: RelicData in t.lib.relics.values():
		for effect in relic.effects:
			var rule := effect as RuleRelicEffect
			if rule == null:
				continue
			for key in rule.per_world:
				if not rule.values.has(key):
					bad.append("%s: per_world %s is no value" % [relic.id, key])
			for mod in rule.mods:
				var stat := String(mod["stat"])
				var known := stat in STATS or (stat.contains(":") and stat.get_slice(":", 0) in NUMBERED)
				if not known or not rule.values.has(String(mod["value"]).trim_prefix("-")):
					bad.append("%s: mod %s" % [relic.id, mod])
	t.check(bad.is_empty(), "relic table: %s" % [bad])


func _test_worlds() -> void:
	for entry: Array in [["prismatic_paradox", "hurt"], ["solar_flare_overcharge", "hit:5"], ["living_chassis", "mend"],
			["leeching_edge", "leech"], ["leeching_edge", "extra_heal"], ["reaction_amplifier", "reaction_hit"]]:
		var one: float = _fight(entry[0], ["ember_knight"], 1).units[0].bonus_of(entry[1])
		var two: float = _fight(entry[0], ["ember_knight"], 2).units[0].bonus_of(entry[1])
		t.check(one != 0.0 and two == 2.0 * one, "%s: %s grows per world: %s, %s" % [entry[0], entry[1], one, two])
	var sentinel := _of_class(UnitData.UnitClass.SENTINEL)
	var plain := _fight("prismatic_paradox", [sentinel]).units[0].max_hp
	var more: Array = [1, 2].map(func(act: int) -> int: return _fight("bastion_plating", [sentinel], act).units[0].max_hp - plain)
	t.check(more == [15, 30], "hp grows per world: %s" % [more])


func _test_hit_rules() -> void:
	var light := CardData.Element.LIGHT
	for entry: Array in [["stormglass_halo", "element", 38.0], ["lights_verdict", "mark", 64.0], ["thermal_superconductor", "burn", 28.0]]:
		var sim := _fight(entry[0])
		var foe := _foe(sim)
		match entry[1]:
			"element":
				foe.element = CardData.Element.DARK
			"mark":
				foe.mark = CardData.Element.DARK
			"burn":
				foe.change_status(BattleUnit.Status.BURN, 2)
		var points := _points(sim, sim.units[0], foe, light)
		t.check(points == entry[2], "%s: %s" % [entry[0], points])

	var sim := _fight("flanking_beacon")
	sim.units[0].flags["flank"] = true
	sim.units[0].attacks_made = 1
	t.check(_points(sim, sim.units[0], _foe(sim), CardData.Element.NEUTRAL, true) == 18.0, "Flanking Beacon: first hit")
	sim = _fight("crit_failure_dice")
	t.check(_points(sim, sim.units[0], _foe(sim), 0, true) == -6.0 and _points(sim, sim.units[0], _foe(sim), 0, true, true) == 0.0,
		"Crit Failure Dice: less without a Crit")
	sim = _fight("executioners_bounty", [_of_class(UnitData.UnitClass.ASSASSIN)])
	t.check(_points(sim, sim.units[0], _foe(sim)) == -4.0, "Executioner's Bounty: less on the healthy")
	sim = _fight("elemental_thief")
	sim.units[0].flags.merge({"thief_until": HIGH_HP, "thief_foe": _foe(sim).id}, true)
	t.check(_points(sim, sim.units[0], _foe(sim)) == 18.0, "Elemental Thief: more on the robbed")
	sim = _fight("chain_reaction_catalyst")
	t.check(_points(sim, sim.units[0], _foe(sim)) == -10.0, "Catalyst: other hits are weaker")
	sim = _fight("wild_deck")
	t.check(_points(sim, sim.units[0], _foe(sim)) == -8.0 and _points(sim, _foe(sim), sim.units[0]) == 0.0,
		"Wild Deck: your hits are weaker")
	sim = _fight("metronome_core")
	sim.turn = 1
	sim.relic_rules.refresh(sim)
	t.check(sim.units[0].bonus_of("hurt") == -6.0, "Metronome Core: odd turns")


func _test_hp_rules() -> void:
	var sim := _fight("borrowed_time_fuse")
	var hero := sim.units[0]
	sim.tick = sim.relic_rules.opening_end
	var hp := hero.hp
	sim.relic_rules.on_tick(sim)
	t.check(hp - hero.hp == 20, "Borrowed Time: %d" % (hp - hero.hp))

	sim = _fight("endless_fuse")
	hp = sim.commander.hp
	sim.relic_rules.elements.on_detonate(sim, sim.relic_rules)
	t.check(hp - sim.commander.hp == 8, "Endless Fuse: %d" % (hp - sim.commander.hp))

	sim = _fight("blood_mana_inverter")
	hero = sim.units[0]
	hp = hero.hp
	sim.relic_rules.on_cast(sim, hero, {"unit": hero.data, "index": 0, "part": false}, [] as Array[BattleUnit], 10.0)
	t.check(hp - hero.hp == 20, "Blood Mana: %d" % (hp - hero.hp))

	var plain := _fight("prismatic_paradox").units[0].max_hp
	var nature := _of_type(UnitData.HeroType.NATURE)
	var mech := _of_type(UnitData.HeroType.MECH)
	var fused := _fight("forced_fusion_core", [nature, mech])
	t.check(fused.units[0].bonus_of("hp") == 220.0, "Forced Fusion: %s HP" % fused.units[0].bonus_of("hp"))
	t.check(_fight("glass_cannon_protocol").units[0].max_hp == plain - 8, "a max HP penalty is points")

	for entry: Array in [["glass_shield_generator", "blast", 46.0], ["overgrowth_detonator", "damage", 60.0],
			["chain_conductor", "more", 24.0]]:
		sim = _fight(entry[0])
		var rule := (t.lib.relics[StringName(entry[0])].effects[0] as RuleRelicEffect).rule
		t.check(sim.relic_rules.val(rule, entry[1]) == entry[2], "%s: %s" % [entry[0], sim.relic_rules.val(rule, entry[1])])


func _test_heal_rules() -> void:
	var sim := _fight("phoenix_memory_chip")
	var hero := sim.units[0]
	hero.hp = 0
	t.check(sim.relic_rules.save(sim, hero), "Phoenix Chip saves")
	sim.tick += sim.ticks(2.0)
	sim.relic_rules.on_tick(sim)
	var back := mini(90, hero.max_hp)
	t.check(hero.hp == back, "Phoenix Chip: returns with %d HP" % hero.hp)
	sim.relic_rules.on_turn_end(sim)
	t.check(back - hero.hp == 38, "Phoenix Chip: drains %d" % (back - hero.hp))

	sim = _fight("stasis_pod", [_of_class(UnitData.UnitClass.MAGE)])
	hero = sim.units[0]
	hero.hp = 0
	sim.relic_rules.save(sim, hero)
	sim.tick += sim.ticks(2.0)
	sim.relic_rules.on_tick(sim)
	t.check(hero.hp == mini(31, hero.max_hp), "Stasis Pod: %d" % hero.hp)

	sim = _fight("necrotic_compost")
	hero = sim.units[0]
	hero.hp = 1
	var foe := _foe(sim)
	foe.change_status(BattleUnit.Status.POISON, 1)
	sim.relic_rules.on_died(sim, foe, null)
	t.check(hero.hp == 25, "Necrotic Compost: %d" % hero.hp)
	t.check(sim.living(BattleSim.Team.ENEMY).any(func(u: BattleUnit) -> bool:
		return u != foe and u.get_status(BattleUnit.Status.POISON) == 1), "Necrotic Compost passes the turns on")

	sim = _fight("bio_overclock")
	hero = sim.units[0]
	hero.merged = true
	hero.hp = 1
	sim.relic_rules.on_start(sim)
	t.check(hero.hp == 31, "Bio Overclock: %d" % hero.hp)

	sim = _fight("tidal_heart", [_card_where(func(c: CardData) -> bool: return c.element == CardData.Element.WATER)])
	hero = sim.units[0]
	hero.hp = 1
	sim.relic_rules.on_cast(sim, hero, {"unit": hero.data, "index": 0, "part": false}, [] as Array[BattleUnit], 10.0)
	t.check(hero.hp == 21, "Tidal Heart: %d" % hero.hp)

	sim = _fight("photosynthesis_plate", [_card_where(func(c: CardData) -> bool:
		return c.element == CardData.Element.LIGHT and c.unit.hero_type == UnitData.HeroType.NATURE)])
	hero = sim.units[0]
	sim.relic_rules.on_cast(sim, hero, {"unit": hero.data, "index": 0, "part": false}, [] as Array[BattleUnit], 10.0)
	t.check(hero.bonus_of("mend") == 12.0, "Photosynthesis Plate: %s" % hero.bonus_of("mend"))

	sim = _fight("last_stand_relay")
	hero = sim.units[0]
	hero.hp = 1
	sim.relic_rules.after_hit(sim, _foe(sim), hero, 5, 0, true, CardData.Element.NEUTRAL)
	t.check(hero.bonus_of("mend") == 54.0, "Last Stand Relay: %s" % hero.bonus_of("mend"))

	sim = _fight("overheal_detonator", ["ember_knight", "ember_knight"])
	hero = sim.units[0]
	hero.hp = 1
	var healed := sim.relic_rules.heal_amount(sim, sim.units[1], hero, 10)
	t.check(healed == 6, "Overheal Detonator: %d" % healed)

	sim = _fight("sanctuary_coil", [_of_class(UnitData.UnitClass.CLERIC), "ember_knight"])
	healed = sim.relic_rules.heal_amount(sim, sim.units[0], sim.units[1], 10)
	t.check(healed == 26, "Sanctuary Coil: %d" % healed)

	sim = _fight("overtime_panic_button")
	sim.tick = sim.relic_rules.opening_end
	sim.relic_rules.on_turn_end(sim)
	t.check(sim.units[0].bonus_of("hurt") == 2.0 and _foe(sim).bonus_of("hurt") == 32.0
		and sim.units[0].bonus_of("extra_heal") == -2.0, "Overtime Panic Button")
	t.check(sim.relic_rules.heal_amount(sim, _foe(sim), _foe(sim), 10) == 8, "enemies heal less too")

	sim = _fight("scrap_reclaimer", [_of_type(UnitData.HeroType.MECH), _of_type(UnitData.HeroType.NATURE)])
	sim.relic_rules.on_died(sim, sim.units[0], null)
	t.check(sim.units[1].bonus_of("extra_heal") == -12.0, "Scrap Reclaimer: %s" % sim.units[1].bonus_of("extra_heal"))

	sim = _fight("toxic_asset")
	sim.units[0].change_status(BattleUnit.Status.POISON, 1)
	sim.relic_rules.refresh(sim)
	t.check(sim.units[0].bonus_of("leech") == 2.0, "Toxic Asset: %s" % sim.units[0].bonus_of("leech"))

	sim = _fight("umbral_mercy")
	hero = sim.units[0]
	var target := _foe(sim)
	hero.hp = 1
	sim.relic_rules.after_hit(sim, hero, target, 5, 0, true, CardData.Element.DARK)
	var plain := hero.hp - 1
	hero.hp = 1
	target.change_status(BattleUnit.Status.POISON, 1)
	sim.relic_rules.after_hit(sim, hero, target, 5, 0, true, CardData.Element.DARK)
	t.check(plain > 0 and hero.hp - 1 == 2 * plain, "Umbral Mercy: double on a Poisoned enemy, %d and %d" % [plain, hero.hp - 1])

	sim = _fight("leeching_edge")
	hero = sim.units[0]
	hero.hp = 1
	sim.relic_rules.after_hit(sim, hero, _foe(sim), 5, 0, true, CardData.Element.NEUTRAL)
	t.check(hero.hp == 5, "a leech takes no heal penalty: %d" % hero.hp)


## A % only stands where the number stays a percentage: chances, thresholds, skill speed and power,
## shares of one hit, durations.
func _test_no_percent() -> void:
	var allowed := RegEx.create_from_string(
		"(?i)crit|chance|dodge|miss|below|above|under|more than|on a boss|skill|ready|ignores Block|Mult|of the damage")
	# Open: content still writes these two as percentages.
	var open: Array[String] = ["relic status_mirror", "perk skill_tidebloom"]
	var texts := {}
	for relic: RelicData in t.lib.relics.values() + t.lib.blessings.values() + t.lib.afflictions.values():
		texts["relic %s" % relic.id] = relic.build_description()
	for player_class: PlayerClassData in t.lib.classes.values():
		if player_class.passive != null:
			texts["passive %s" % player_class.id] = player_class.passive.build_description()
	for perk: PerkData in t.lib.perks.values():
		texts["perk %s" % perk.id] = perk.build_description()
	for card: CardData in t.lib.cards.values():
		# Left out: shelved cards, enemy curses and Gwyn's own cards.
		var gwyn := card.for_class == &"mage" or (card.kind == CardData.Kind.PLAYER and String(card.id).ends_with("_light"))
		if not card.shelved and card.kind != CardData.Kind.CURSE and not gwyn:
			texts["card %s" % card.id] = card.build_description(2)
	var bad: Array[String] = []
	for id: String in texts:
		for sentence: String in String(texts[id]).split(". "):
			if sentence.contains("%") and allowed.search(sentence) == null and not id in open:
				bad.append("%s: %s" % [id, sentence])
	t.check(bad.is_empty(), "no %% in these texts: %s" % [bad])
