extends RefCounted
## Hearts in a fight: trust, the catch and the nine bond skills. Part of tests/run_tests.gd.

const HIGH_HP := 100000
const HEROES := ["emberroot", "briarwyn", "mosswarden", "pyroclast", "raincaller", "aegis_01", "nullwing",
	"wildspark", "solpetal"]

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_trust()
	_test_catch()
	_test_ready()
	_test_shared_flame()
	_test_two_arrows()
	_test_shoulder()
	_test_climb_on()
	_test_storm()
	_test_priority()
	_test_out_of_the_dark()
	_test_dance()
	_test_sunrise()
	_test_determinism()


## `bonds`: half hearts per hero. Everyone is stunned and without a mana bar, enemies very tough.
func _fight(ids: Array, bonds: Array, still: bool = true) -> BattleSim:
	var heroes: Array = []
	var cells := [Vector2i(3, 7), Vector2i(2, 7), Vector2i(4, 7)]
	for i in ids.size():
		var hero := CardInstance.new(t.card(ids[i]), 2)
		hero.bond = bonds[i]
		heroes.append({"card": hero, "cell": cells[i]})
	var sim: BattleSim = t._sim(heroes, "imp_legion")
	for unit in sim.units:
		if unit.team == BattleSim.Team.ENEMY:
			t._clear_defenses(unit)
			unit.max_hp = HIGH_HP
			unit.hp = HIGH_HP
		if still:
			unit.stun_ticks = HIGH_HP
			unit.max_mana = 0
	sim.commander.max_hp = 100
	sim.commander.hp = 100
	sim.take_events()
	return sim


func _foes(sim: BattleSim) -> Array[BattleUnit]:
	return sim.living(BattleSim.Team.ENEMY)


func _bond_card(id: String) -> CardInstance:
	var data := CardData.new()
	data.id = StringName("bond_" + id)
	data.display_name = id
	data.kind = CardData.Kind.PLAYER
	var effect := BondEffect.new()
	effect.bond_id = StringName(id)
	data.effects = [effect]
	return CardInstance.new(data)


## A card that does nothing.
func _blank() -> CardInstance:
	var data := CardData.new()
	data.id = &"blank"
	data.kind = CardData.Kind.PLAYER
	return CardInstance.new(data)


func _cast(sim: BattleSim, id: String) -> Array[Dictionary]:
	sim.play_spell(_bond_card(id))
	return sim.take_events()


func _steps(sim: BattleSim, seconds: float) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for i in int(round(seconds * BattleSim.TICKS_PER_SECOND)):
		events.append_array(sim.step())
	return events


func _of(events: Array[Dictionary], type: String) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e["type"] == type)


func _lost(unit: BattleUnit) -> int:
	return unit.max_hp - unit.hp


func _data(id: String) -> BondData:
	return BondData.by_id(StringName(id))


func _hurt(sim: BattleSim, target: BattleUnit, amount: int) -> void:
	sim.deal_damage(_foes(sim)[0], target, amount)


func _test_trust() -> void:
	var plain := _fight(["briarwyn", "emberroot"], [0, 0], false)
	var sim := _fight(["briarwyn", "emberroot"], [BondData.TRUST, 1], false)
	var hero := sim.units[0]
	t.check(plain.bond_rules == null and not plain.bond_ready(), "no bond rules without hearts")
	t.check(sim.bond_rules != null and hero.mana == maxi(plain.units[0].mana, hero.max_mana / 2), "trust starts half full")
	t.check(sim.units[1].mana == plain.units[1].mana, "half a heart is no trust")


func _test_catch() -> void:
	var sim := _fight(["briarwyn"], [BondData.CLOSE])
	var hero := sim.units[0]
	sim.commander.block = 5
	_hurt(sim, sim.commander, 8)
	t.check(sim.commander.hp == 100 and _of(sim.take_events(), "bond_catch").is_empty(), "block first: nothing to catch")
	sim.commander.block = 0
	_hurt(sim, sim.commander, 2)
	t.check(sim.commander.hp < 100, "a light hit goes through")
	var before := sim.commander.hp
	var hero_hp := hero.hp
	_hurt(sim, sim.commander, 80)
	var events := sim.take_events()
	t.check(sim.commander.hp == before and hero.hp < hero_hp and _of(events, "bond_catch").size() == 1, "a heavy hit is caught")
	_hurt(sim, sim.commander, 80)
	t.check(sim.commander.hp < before, "only once")
	sim = _fight(["briarwyn"], [BondData.CLOSE])
	_hurt(sim, sim.commander, 100000)
	t.check(sim.commander.hp == 100 and sim.units[0].hp == 1, "the catch never takes the last HP")
	sim = _fight(["briarwyn", "emberroot"], [BondData.CLOSE, 0])
	sim.units[0].hp = 0
	_hurt(sim, sim.commander, 100000)
	t.check(sim.commander.hp == 100 and not sim.units[0].is_alive() and _of(sim.take_events(), "bond_catch").size() == 1,
		"a fallen hero makes the hit disappear")


func _test_ready() -> void:
	var sim := _fight(["briarwyn"], [BondData.CLOSE])
	t.check(not sim.bond_ready(), "close is not love")
	sim = _fight(["briarwyn", "emberroot"], [BondData.LOVE, 0])
	t.check(sim.bond_ready(), "ready in love")
	t.check(_of(_cast(sim, "emberroot"), "bond").is_empty() and sim.bond_ready(), "nothing without the right caster")
	t.check(_of(_cast(sim, "briarwyn"), "bond").size() == 1 and not sim.bond_ready(), "once per fight")
	t.check(_of(_cast(sim, "briarwyn"), "bond").is_empty(), "not twice")
	sim = _fight(["briarwyn", "emberroot"], [BondData.LOVE, 0])
	sim.units[0].hp = 0
	t.check(not sim.bond_ready(), "not when the beloved has fallen")


func _test_shared_flame() -> void:
	var sim := _fight(["emberroot"], [BondData.LOVE])
	var events := _cast(sim, "emberroot")
	t.check(_of(events, "bond").size() == 1 and _of(events, "damage").size() == 1, "a fireball at once")
	sim.play_spell(_blank())
	events = sim.take_events()
	t.check(_of(events, "bond_hit").size() == 1 and _of(events, "damage").size() == 1, "and one per card")
	events = _steps(sim, _data("emberroot").value("seconds") + 0.5)
	sim.play_spell(_blank())
	t.check(_of(events, "bond_end").size() == 1 and _of(sim.take_events(), "damage").is_empty(), "the flame ends")
	t.check(sim.source_stats().any(func(r: Dictionary) -> bool: return r["kind"] == &"bond" and r["damage"] > 0),
		"damage is booked for the bond skill")
	sim = _fight(["emberroot", "briarwyn"], [BondData.LOVE, 0])
	_cast(sim, "emberroot")
	sim.units[0].hp = 0
	t.check(_of(_steps(sim, 0.1), "bond_end").size() == 1, "ends when the hero falls")


func _test_two_arrows() -> void:
	var sim := _fight(["briarwyn"], [BondData.LOVE])
	var foes := _foes(sim)
	foes[2].attack += 5
	var events := _cast(sim, "briarwyn")
	t.check(_of(events, "damage").size() == 2 and _lost(foes[2]) > 0 and _lost(foes[0]) == 0
		and _of(events, "bond_hit").is_empty(), "two arrows at the strongest, no jump while it stands")
	sim = _fight(["briarwyn"], [BondData.LOVE])
	foes = _foes(sim)
	for foe in foes:
		foe.hp = 2
	events = _cast(sim, "briarwyn")
	t.check(_of(events, "bond_hit").size() == 1 and _of(events, "died").size() == 1 + int(_data("briarwyn").value("jumps")),
		"the arrows fly on when it falls")


func _test_shoulder() -> void:
	var sim := _fight(["mosswarden"], [BondData.LOVE])
	var hero := sim.units[0]
	var foe := _foes(sim)[0]
	_cast(sim, "mosswarden")
	_hurt(sim, sim.commander, 6)
	t.check(sim.commander.hp == 100 and _lost(foe) > 0, "the shield covers You and hits back")
	var hp := hero.hp
	_hurt(sim, hero, 6)
	t.check(hero.hp == hp, "and the hero")
	var events := _steps(sim, _data("mosswarden").value("seconds") + 0.5)
	_hurt(sim, sim.commander, 6)
	t.check(_of(events, "bond_end").size() == 1 and sim.commander.hp < 100, "until it ends")


func _test_climb_on() -> void:
	var sim := _fight(["pyroclast"], [BondData.LOVE])
	var hero := sim.units[0]
	var foe := _foes(sim)[0]
	_cast(sim, "pyroclast")
	_hurt(sim, sim.commander, 50)
	t.check(sim.commander.hp == 100, "nothing hits You")
	sim._attack(hero, foe)
	t.check(_of(sim.take_events(), "attack").size() == int(_data("pyroclast").value("attacks")), "its attacks hit more often")
	_steps(sim, _data("pyroclast").value("seconds") + 0.5)
	_hurt(sim, sim.commander, 5)
	t.check(sim.commander.hp < 100, "until it ends")


func _test_storm() -> void:
	var sim := _fight(["raincaller"], [BondData.LOVE])
	var foes := _foes(sim)
	for i in foes.size():
		foes[i].cell = Vector2i(i, 0)
		foes[i].stun_ticks = 0
	foes[0].cell = Vector2i(0, 3)
	foes[1].cell = Vector2i(1, 2)
	foes[2].cell = Vector2i(2, 2)
	foes[1].is_boss = true
	var events := _cast(sim, "raincaller")
	t.check(foes[0].flags.has("wake") and foes[2].flags.has("wake") and not foes[3].flags.has("wake"), "the front rows go up")
	var half := int(_data("raincaller").value("seconds") * BattleSim.TICKS_PER_SECOND / 2.0)
	t.check(not foes[1].flags.has("wake") and foes[1].stun_ticks == half, "a boss is only stunned, half as long")
	events = _steps(sim, _data("raincaller").value("seconds") + 0.1)
	t.check(_lost(foes[0]) > 0 and _lost(foes[1]) > 0 and _lost(foes[3]) == 0 and not foes[0].flags.has("wake"),
		"they crash down once")
	t.check(_of(events, "bond_hit").size() == 1 and _of(events, "bond_end").size() == 1, "events of the storm")
	sim = _fight(["raincaller", "briarwyn"], [BondData.LOVE, 0])
	_cast(sim, "raincaller")
	sim.units[0].hp = 0
	events = _steps(sim, 0.1)
	t.check(_of(events, "bond_hit").size() == 1 and _of(events, "bond_end").size() == 1, "the crash still happens")


func _test_priority() -> void:
	var sim := _fight(["aegis_01", "briarwyn"], [BondData.LOVE, 0])
	var guard := sim.units[0]
	var other := sim.units[1]
	_cast(sim, "aegis_01")
	var other_hp := other.hp
	var guard_hp := guard.hp
	_hurt(sim, other, 20)
	_hurt(sim, sim.commander, 20)
	t.check(other.hp == other_hp and sim.commander.hp == 100 and guard.hp < guard_hp, "it takes the hits of your side")
	_hurt(sim, sim.commander, 100000)
	t.check(guard.hp == 1 and sim.commander.hp == 100, "and cannot fall")
	var events := _steps(sim, _data("aegis_01").value("seconds") + 0.1)
	t.check(_of(events, "bond_hit").size() == 1 and _foes(sim).any(func(u: BattleUnit) -> bool: return _lost(u) > 0),
		"the beam fires it back")
	_hurt(sim, guard, 100000)
	t.check(not guard.is_alive(), "afterwards it can fall")


func _test_out_of_the_dark() -> void:
	var sim := _fight(["nullwing"], [BondData.LOVE])
	var hero := sim.units[0]
	var foe := _foes(sim)[0]
	foe.stun_ticks = 0
	_cast(sim, "nullwing")
	var hp := hero.hp
	_hurt(sim, hero, 50)
	var events := _steps(sim, 2.0)
	t.check(hero.hp == hp and sim.commander.hp == 100 and _of(events, "attack").is_empty(), "gone: the enemies wait")
	events = _steps(sim, _data("nullwing").value("seconds") - 1.9)
	var strikes := _of(events, "damage").filter(func(e: Dictionary) -> bool: return e["source"] == hero.id)
	t.check(strikes.size() >= 2 and strikes[0]["crit"] and strikes[1]["crit"] and not hero.flags.has("wake"),
		"two sure crits")


func _test_dance() -> void:
	var sim := _fight(["wildspark"], [BondData.LOVE])
	var cell := sim.units[0].cell
	var data := _data("wildspark")
	var events := _cast(sim, "wildspark")
	events.append_array(_steps(sim, 2.5))
	var hits := _of(events, "bond_hit")
	var targets: Dictionary = {}
	for hit: Dictionary in hits:
		targets[hit["targets"][0]] = true
	t.check(hits.size() == int(data.value("jumps")) and targets.size() == mini(hits.size(), _foes(sim).size()),
		"it jumps to new enemies first")
	t.check(sim.units[0].cell == cell and _of(events, "bond_end").size() == 1, "and ends on its own cell")
	var lost := _lost(_foes(sim)[0])
	events.append_array(_steps(sim, data.value("seconds") + 0.5))
	t.check(_lost(_foes(sim)[0]) > lost and _of(events, "zone").size() == _of(events, "zone_end").size(), "the fire burns and ends")


func _test_sunrise() -> void:
	var sim := _fight(["solpetal", "briarwyn", "emberroot"], [BondData.LOVE, 0, 0])
	sim.lose_hp(sim.units[1], HIGH_HP, "Test")
	sim.lose_hp(sim.units[2], HIGH_HP, "Test")
	var events := _cast(sim, "solpetal")
	var percent := _data("solpetal").value("revive") / 100.0
	t.check(not sim.units[1].is_alive() and sim.units[2].hp == int(round(sim.units[2].max_hp * percent)),
		"the latest fallen gets up")
	t.check(_of(events, "damage").size() == _foes(sim).size(), "light on all enemies")
	sim = _fight(["solpetal", "briarwyn"], [BondData.LOVE, 0])
	sim.units[1].hp = 1
	_cast(sim, "solpetal")
	t.check(sim.units[1].hp == 1 + int(round(sim.units[1].max_hp * percent)), "else the weakest heals")


## Whole fights with every bond skill: same seed, same fight.
func _test_determinism() -> void:
	for i in HEROES.size():
		var logs: Array[String] = []
		for twice in 2:
			var sim := _fight([HEROES[i], HEROES[(i + 1) % HEROES.size()]], [BondData.LOVE, BondData.CLOSE], false)
			for unit in _foes(sim):
				unit.max_hp = 60
				unit.hp = 60
			var events := sim.start()
			events.append_array(_steps(sim, 3.0))
			events.append_array(_cast(sim, HEROES[i]))
			while not sim.finished:
				events.append_array(sim.step())
			var summary := "%s %d %d" % [sim.winner, sim.tick, events.size()]
			for unit in sim.units:
				summary += " %d" % unit.hp
			logs.append(summary)
		t.check(logs[0] == logs[1], "bond fight %d is the same twice" % i)
