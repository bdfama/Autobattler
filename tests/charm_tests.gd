extends RefCounted
## The timed charms (CharmRules) with the data/charms files, and what they do to the Mult.
## Part of tests/run_tests.gd.

const FIRE := CardData.Element.FIRE
const WATER := CardData.Element.WATER
const EARTH := CardData.Element.EARTH
const LIGHTNING := CardData.Element.LIGHTNING
const LIGHT := CardData.Element.LIGHT
const DARK := CardData.Element.DARK
const NEUTRAL := CardData.Element.NEUTRAL
const CHAIN := CardData.ComboType.CHAIN
const BRIDGE := CardData.ComboType.BRIDGE
const DETONATE := CardData.ComboType.DETONATE

var t ## The test run: check(), card(), lib and its sim helpers.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	var had_charms_enabled: bool = t.lib.rules.charms_enabled
	t.lib.rules.charms_enabled = true
	var bridge_card: float = t.lib.rules.mult_bridge_card
	t.lib.rules.mult_bridge_card = 0.0 # These count what charms give; a Bridge is only the card they count.
	_test_each_charm()
	_test_times_and_wipes()
	_test_guards()
	_test_jumps()
	_test_windows()
	_test_mirror()
	_test_order_and_determinism()
	t.lib.rules.mult_bridge_card = bridge_card
	t.lib.rules.charms_enabled = had_charms_enabled


## A fight with these charms (ids of data/charms) in which only the charms move.
func _fight(ids: Array, context: Dictionary = {}, merged: int = 0) -> BattleSim:
	var sim: BattleSim = t._spell_sim()
	for i in merged:
		sim.units[i].merged = true
	var seats: Array[CharmData] = []
	for id: String in ids:
		seats.append(t.lib.charms[StringName(id)])
	sim.use_charms(seats, context)
	return sim


## Advances the charms `seconds`; returns the events.
func _wait(sim: BattleSim, seconds: float) -> Array[Dictionary]:
	for i in roundi(seconds * BattleSim.TICKS_PER_SECOND):
		sim.tick += 1
		sim.charm_rules.on_tick(sim)
	return sim.take_events()


func _play(sim: BattleSim, element: int, type: int = CHAIN, cost: int = 1) -> void:
	sim._count_card(element, cost, type)
	sim.mult.end_detonate()


func _is(sim: BattleSim, value: float) -> bool:
	return is_equal_approx(sim.mult.value(), value)


## The values after each of the `charm` events that worked.
func _worked(events: Array[Dictionary]) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e["type"] == "charm").map(
		func(e: Dictionary) -> bool: return e["worked"])


func _test_each_charm() -> void:
	t.check(t.lib.charms.size() == 29, "29 charms")
	var sim := _fight(["alloy"], {}, 2)
	sim.units[0].max_mana = 100
	_wait(sim, 5.0)
	t.check(_is(sim, 1.8) and sim.units[0].mana == 50, "alloy: x1.8 and half a bar for merged heroes")
	sim = _fight(["alloy"], {}, 1)
	_wait(sim, 5.0)
	t.check(_is(sim, 1.0), "alloy needs two merged heroes")

	sim = _fight(["anchor"])
	_wait(sim, 5.0)
	t.check(sim.units[0].block == 1 and sim.commander.block == 1
		and sim.charm_rules.guards()[0]["kind"] == &"soften", "anchor: team shield and a soften guard")

	sim = _fight(["candle"])
	_wait(sim, 3.0)
	_play(sim, FIRE, CHAIN, 1)
	_play(sim, FIRE, CHAIN, 2)
	t.check(_is(sim, 2.4), "candle: only a card of 2 or more takes the +1")

	sim = _fight(["coin"], {"gold": 149})
	_wait(sim, 3.0)
	t.check(_is(sim, 1.3), "greedy: +0.15 per 50 gold")

	sim = _fight(["dawn"])
	sim.add_status(sim.units[0], BattleUnit.Status.BURN, 3)
	_wait(sim, 5.0)
	t.check(_is(sim, 1.5) and sim.mult.last_element == LIGHT and sim.units[0].get_status(BattleUnit.Status.BURN) == 0,
		"dawn: +0.5, cleanse, jump to Light")

	sim = _fight(["dusk"])
	sim.commander.block = 100
	var hp := sim.commander.hp
	_wait(sim, 3.0)
	t.check(_is(sim, 2.0) and sim.mult.last_element == DARK and hp - sim.commander.hp == roundi(sim.commander.max_hp * 0.03)
		and sim.commander.block == 100, "dusk: x2, costs HP past block, jump to Dark")
	sim.commander.hp = 1
	_wait(sim, 15.0)
	t.check(sim.commander.hp == 1, "dusk never takes the last HP")

	sim = _fight(["earthheart"])
	_wait(sim, 5.0)
	t.check(_is(sim, 2.0) and sim.units[1].block == 1 and sim.mult.last_element == EARTH, "earthheart")

	sim = _fight(["echo"])
	_wait(sim, 2.0)
	t.check(sim.charm_rules.windows()[0]["kind"] == &"same" and sim.charm_rules.windows()[0]["seconds_left"] == 5.0, "echo opens")

	sim = _fight(["eclipse"])
	_wait(sim, 3.0)
	var first := sim.mult.last_element
	_wait(sim, 15.0)
	t.check(_is(sim, 2.0) and first == DARK and sim.mult.last_element == LIGHT, "eclipse: +0.5 and Dark, then Light")

	sim = _fight(["firecracker"])
	var events := _wait(sim, 2.0)
	_play(sim, FIRE)
	_play(sim, LIGHTNING)
	events = _wait(sim, 15.0)
	t.check(_worked(events) == [false] and _is(sim, 1.0) and not sim.charm_rules.would_work(0), "firecracker works once")

	sim = _fight(["fuse"])
	_wait(sim, 3.0)
	sim.mult.count_card(FIRE, 1, DETONATE)
	t.check(is_equal_approx(sim.mult.hit_value(), 4.0), "fuse: the next Detonate uses 4x")
	sim.mult.end_detonate()
	sim.mult.count_card(FIRE, 1, DETONATE)
	t.check(is_equal_approx(sim.mult.hit_value(), t.lib.rules.detonate_factor), "only the next one")

	sim = _fight(["jolt", "coin"])
	events = _wait(sim, 2.0)
	var jumps := events.filter(func(e: Dictionary) -> bool: return e["type"] == "charm" and e["element"] == LIGHTNING)
	t.check(sim.mult.last_element == LIGHTNING and jumps.size() == 1, "jolt jumps to Lightning")
	_wait(sim, 1.5)
	t.check(sim.charm_rules._fired[1] == 1, "jolt: the next charm charges twice as fast")

	sim = _fight(["keen_eye"])
	_wait(sim, 2.0)
	var hero := sim.units[0]
	var foe := sim.units[2]
	hero.attacks_made = 5
	for i in 2:
		sim.deal_damage(hero, foe, 10, true)
	var crits := sim.take_events().filter(func(e: Dictionary) -> bool: return e["type"] == "damage").map(
		func(e: Dictionary) -> bool: return e["crit"])
	t.check(_is(sim, 1.3) and crits == [true, false], "keen eye: +0.3 and one sure crit: %s" % [crits])

	sim = _fight(["kindle"])
	_wait(sim, 2.0)
	t.check(_is(sim, 1.3) and sim.units[2].get_status(BattleUnit.Status.BURN) == CharmRules.BURN_STACKS
		and sim.units[2].mark == NEUTRAL and sim.mult.last_element == FIRE, "kindle: +0.3, burn without a mark, jump to Fire")

	sim = _fight(["lily"])
	sim.units[0].hp = 500
	_wait(sim, 3.0)
	_play(sim, WATER)
	_play(sim, EARTH)
	t.check(sim.units[0].hp == 580 and _is(sim, 1.0 + t.lib.rules.mult_same + t.lib.rules.mult_bridge), "lily: heal and Water to Earth")

	sim = _fight(["patience"])
	_wait(sim, 5.0)
	var lap := sim.mult.value()
	_wait(sim, 15.0)
	t.check(is_equal_approx(lap, 1.5) and _is(sim, 2.5), "patience: +0.5, then +1")

	sim = _fight(["prism"])
	_wait(sim, 2.0)
	t.check(sim.charm_rules.windows()[0]["kind"] == &"opposite", "prism opens")

	sim = _fight(["purebred", "purebred"])
	t.check(not sim.charm_rules.would_work(0), "purebred needs three heroes")
	sim = _fight(["purebred"])
	sim.charm_rules._facts["heroes"] = 3
	_wait(sim, 5.0)
	t.check(_is(sim, 2.0), "purebred: x2")

	sim = _fight(["purity"])
	_wait(sim, 5.0)
	var mono: bool = sim.charm_rules._facts["elements"] == 1 and sim.charm_rules._facts["neutral"] == 0
	t.check(_is(sim, 1.7 if mono else 1.0), "purity only with one element")
	sim = _fight(["purity"])
	sim.charm_rules._facts.merge({"elements": 1, "neutral": 0, "element": WATER}, true)
	_wait(sim, 5.0)
	t.check(_is(sim, 1.7) and sim.mult.last_element == WATER, "purity: x1.7 and jump to the heroes' element")

	sim = _fight(["rainbow"])
	var elements: int = sim.charm_rules._facts["elements"]
	_wait(sim, 3.0)
	t.check(_is(sim, 1.0 + 0.2 * elements), "rainbow counts elements")

	sim = _fight(["safety"])
	_wait(sim, 5.0)
	t.check(sim.units[0].block == 1 and sim.charm_rules.guards()[0]["kind"] == &"forgive", "safety: shield and forgive")

	sim = _fight(["scroll"])
	_play(sim, FIRE)
	_play(sim, FIRE, BRIDGE)
	_wait(sim, 3.0)
	var after := sim.mult.value()
	_wait(sim, 15.0)
	t.check(is_equal_approx(after, 1.5) and _is(sim, 1.5), "scroll: +0.15 per card since last time")

	sim = _fight(["spark"])
	sim.charm_rules.on_reaction(sim.tick)
	_wait(sim, 2.0)
	var reacted := sim.mult.value()
	_wait(sim, 15.0)
	t.check(is_equal_approx(reacted, 1.6) and _is(sim, 1.9), "spark: +0.3 more only after a fresh reaction")

	sim = _fight(["storm"])
	_play(sim, FIRE, BRIDGE)
	_play(sim, FIRE, BRIDGE)
	_wait(sim, 5.0)
	t.check(_is(sim, 1.0), "storm needs three cards")
	for i in 3:
		_play(sim, FIRE, BRIDGE)
	t.check(sim.charm_rules.would_work(0), "storm ready")
	_wait(sim, 15.0)
	t.check(_is(sim, 2.5), "storm: x2.5")

	sim = _fight(["tide"])
	sim.units[0].hp = 500
	_wait(sim, 5.0)
	t.check(_is(sim, 1.4) and sim.units[0].hp == 600 and sim.mult.last_element == WATER, "tide")

	sim = _fight(["trophy"], {"bosses": 4})
	_wait(sim, 8.0)
	t.check(_is(sim, 3.0), "trophy: +0.5 per boss")

	sim = _fight(["vanguard"])
	sim.charm_rules._facts["front"] = 3
	_wait(sim, 5.0)
	t.check(_is(sim, 1.4) and sim.units[0].block == 1 and sim.units[1].block == 0 and sim.commander.block == 0,
		"vanguard: x1.4 and a shield in front")

	sim = _fight(["wildfire"])
	_wait(sim, 3.0)
	_play(sim, FIRE)
	_play(sim, EARTH)
	t.check(_is(sim, 1.4 + t.lib.rules.mult_same + t.lib.rules.mult_bridge), "wildfire: +0.4 and Fire to Earth")


func _test_times_and_wipes() -> void:
	var sim := _fight(["earthheart"])
	_wait(sim, 5.0)
	sim.units[0].block = 0
	_wait(sim, 15.0)
	t.check(_is(sim, 2.0) and sim.units[0].block > 0, "x once per combo, the rest every time")
	_play(sim, FIRE)
	t.check(_is(sim, 1.0) and sim.mult.rows().is_empty(), "a break wipes the Mult")
	_wait(sim, 15.0)
	t.check(_is(sim, 2.0), "the sequence goes on and x counts again")
	_play(sim, EARTH, DETONATE)
	t.check(_is(sim, 1.0), "a Detonate wipes the Mult")
	_wait(sim, 15.0)
	t.check(_is(sim, 2.0) and sim.charm_rules.sequence.lap_number() == 4, "x again after a Detonate")
	_play(sim, EARTH)
	_play(sim, EARTH)
	var rows := sim.mult.rows()
	t.check(rows.size() == 2 and rows[0]["op"] == &"times" and rows[1] == {"id": &"cards", "op": &"add", "amount": 0.4, "count": 2},
		"rows are the breakdown in order: %s" % [rows])


func _test_guards() -> void:
	var sim := _fight(["safety"])
	_wait(sim, 5.0)
	_play(sim, FIRE)
	_play(sim, LIGHTNING)
	var events := sim.take_events()
	t.check(_is(sim, 1.2) and sim.mult.last_element == LIGHTNING and sim.charm_rules.guards().is_empty()
		and events.any(func(e: Dictionary) -> bool: return e["type"] == "mult" and e["id"] == &"safety" and e["gain"] == 0.0),
		"forgive saves the combo once")
	_play(sim, FIRE)
	t.check(_is(sim, 1.0), "then it breaks")
	_wait(sim, 15.0)
	_wait(sim, 15.0)
	t.check(sim.charm_rules.guards().size() == 1, "at most one save per seat")
	_play(sim, LIGHTNING)
	t.check(sim.charm_rules.guards().size() == 1, "nothing to lose, the save stays")

	sim = _fight(["anchor"])
	_wait(sim, 5.0)
	_play(sim, FIRE)
	_play(sim, FIRE)
	var expected := sim.mult.preview(LIGHTNING, 1)
	_play(sim, LIGHTNING)
	t.check(_is(sim, 1.2) and is_equal_approx(expected, 1.2) and sim.mult.streak == 1, "soften keeps half")


func _test_jumps() -> void:
	var sim := _fight(["tide"])
	_play(sim, FIRE)
	_play(sim, FIRE, BRIDGE)
	_wait(sim, 5.0)
	t.check(_is(sim, 1.6) and sim.mult.streak == 1 and not sim.mult.bridged, "a jump keeps value and streak, ends the Bridge")
	_play(sim, WATER)
	t.check(_is(sim, 1.8), "a fitting card after a jump")
	_wait(sim, 15.0)
	_play(sim, LIGHTNING)
	t.check(_is(sim, 1.0), "a card that does not fit the jump breaks")


func _test_windows() -> void:
	var same: float = t.lib.rules.mult_same
	var opposite: float = t.lib.rules.mult_opposite
	var sim := _fight(["echo"])
	_play(sim, FIRE)
	_wait(sim, 2.0)
	_play(sim, FIRE, BRIDGE)
	t.check(sim.charm_rules.windows().size() == 1, "a card that does not fit leaves the window")
	var expected := sim.mult.preview(FIRE, 1)
	t.check(sim.charm_rules.windows().size() == 1 and _is(sim, 1.0 + same), "preview changes nothing")
	_play(sim, FIRE)
	t.check(_is(sim, 1.0 + 4 * same) and is_equal_approx(expected, sim.mult.value()) and sim.charm_rules.windows().is_empty(),
		"same window: triple, once, as previewed")
	sim = _fight(["echo"])
	_play(sim, FIRE)
	_wait(sim, 7.0)
	_play(sim, FIRE)
	t.check(_is(sim, 1.0 + 2 * same), "an expired window does nothing")
	sim = _fight(["echo"])
	_play(sim, FIRE)
	_wait(sim, 6.9)
	_play(sim, FIRE)
	t.check(_is(sim, 1.0 + 4 * same), "still open just before the end")

	sim = _fight(["prism", "candle"])
	_play(sim, FIRE)
	_wait(sim, 7.0)
	t.check(sim.charm_rules.windows().size() == 1 and sim.charm_rules.windows()[0]["kind"] == &"big_card", "prism expired")
	sim = _fight(["prism", "candle"])
	_play(sim, FIRE)
	_wait(sim, 2.0)
	sim.mult.open_window(&"big_card", 1, &"candle", 40, 0.5, [], 2)
	expected = sim.mult.preview(WATER, 2)
	_play(sim, WATER, CHAIN, 2)
	t.check(is_equal_approx(expected, 1.0 + same + 3 * opposite + 0.5) and _is(sim, expected), "windows side by side")

	sim = _fight(["fuse"])
	_play(sim, FIRE)
	_wait(sim, 3.0)
	var card: CardInstance = t._spell_of([])
	card.data.element = FIRE
	card.data.combo_type = DETONATE
	var outlook := sim.outlook(card)
	t.check(is_equal_approx(outlook["mult"], 4.0 * (1.0 + same)) and outlook["after"] == 1.0
		and sim.charm_rules.windows().size() == 1, "the outlook shows the x4 Detonate")
	_wait(sim, 5.0)
	t.check(is_equal_approx(sim.outlook(card)["mult"], 2.0 * (1.0 + same)), "expired")

	sim = _fight(["lily"])
	_play(sim, WATER)
	_wait(sim, 3.0)
	t.check(sim.mult.fits(EARTH) and sim.mult.link_of(EARTH).is_empty(), "a link window stops the break")
	_play(sim, EARTH)
	t.check(sim.charm_rules.windows().size() == 1, "a link is not used up")
	_wait(sim, 5.0)
	t.check(sim.mult.breaks(WATER), "a link expires")


func _test_mirror() -> void:
	var sim := _fight(["mirror", "tide"])
	var events := _wait(sim, 2.0)
	t.check(_worked(events) == [false] and not sim.charm_rules.would_work(0), "a Mirror in the first seat does nothing")

	sim = _fight(["earthheart", "mirror"])
	events = _wait(sim, 7.0)
	var repeats := events.filter(func(e: Dictionary) -> bool: return e["type"] == "charm" and e["repeats"] == 0)
	t.check(_is(sim, 4.0) and repeats.size() == 1, "a Mirror repeats x, with its own once per combo")
	_wait(sim, 15.0)
	t.check(_is(sim, 4.0), "once per combo each")

	sim = _fight(["coin", "mirror", "mirror"], {"gold": 50})
	_wait(sim, 7.0)
	t.check(_is(sim, 1.45), "Mirrors chain")

	sim = _fight(["firecracker", "mirror"])
	t.check(sim.charm_rules.would_work(1), "a Mirror behind Firecracker works")
	_wait(sim, 2.0)
	t.check(sim.charm_rules.would_work(1), "also right after Firecracker")
	_wait(sim, 2.0)
	t.check(_is(sim, 9.0) and not sim.charm_rules.would_work(1), "in the first lap")
	events = _wait(sim, 15.0)
	t.check(_worked(events) == [false, false], "and only then")

	sim = _fight(["scroll", "mirror"])
	_play(sim, FIRE, BRIDGE)
	_play(sim, FIRE, BRIDGE)
	_wait(sim, 5.0)
	t.check(_is(sim, 1.6), "a Mirror uses the cards the copied charm counted")

	sim = _fight(["eclipse", "mirror"])
	_wait(sim, 5.0)
	t.check(sim.mult.last_element == DARK, "a Mirror jumps where the copied charm went")

	sim = _fight(["patience", "mirror"])
	_wait(sim, 7.0)
	t.check(_is(sim, 2.0), "a Mirror uses the laps of the copied charm")


func _test_order_and_determinism() -> void:
	var sim := _fight(["rainbow", "earthheart"])
	sim.charm_rules._facts["elements"] = 4
	_wait(sim, 8.0)
	t.check(_is(sim, 3.6), "Rainbow then Earthheart: 1.8 x 2")
	sim = _fight(["earthheart", "rainbow"])
	sim.charm_rules._facts["elements"] = 4
	_wait(sim, 8.0)
	t.check(_is(sim, 2.8), "Earthheart then Rainbow: 2 + 0.8")
	var runs: Array = []
	for i in 2:
		var fight: BattleSim = t._sim([t._hero("ember_knight", Vector2i(3, 5)), t._hero("thorn_archer", Vector2i(2, 9))], "slimes", 5)
		var seats: Array[CharmData] = [t.lib.charms[&"kindle"], t.lib.charms[&"keen_eye"], t.lib.charms[&"mirror"]]
		fight.use_charms(seats, {})
		fight.run_to_end()
		runs.append([fight.tick, fight.winner, fight.mult.value(), fight.mult.best, fight.commander.hp])
	t.check(runs[0] == runs[1] and runs[0][3] > 1.0, "charm fights are deterministic: %s" % [runs])
