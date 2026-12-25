extends RefCounted
## Hearts in a fight: trust, the catch and the bond skills. Part of tests/run_tests.gd.

const HIGH_HP := 100000
const HEROES := ["emberroot", "briarwyn", "mosswarden", "pyroclast", "raincaller", "aegis_01", "nullwing",
	"wildspark", "solpetal"]
const MORE := ["bloom_engine", "cryo_frame", "gloomorchid", "gravemind_unit", "hellcoil", "lumenleaf", "nightivy",
	"sporeveil", "stormpiercer", "tidebloom", "titan_relay", "voltstrider"]

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	var hearts: bool = t.lib.rules.hearts_enabled
	t.lib.rules.hearts_enabled = true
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
	_test_spare_parts()
	_test_cold_front()
	_test_last_waltz()
	_test_two_minds()
	_test_full_throttle()
	_test_ovation()
	_test_one_breath()
	_test_fox_fire()
	_test_blind_side()
	_test_high_tide()
	_test_stand_tall()
	_test_catch_card()
	_test_determinism()
	_test_long_fights()
	t.lib.rules.hearts_enabled = hearts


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
		events.append_array(t.step(sim))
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
	events = _steps(sim, _data("emberroot").value("turns") * 5.0 + 0.5)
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
	foes[2].attack += 50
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
	hero.block = 1
	_hurt(sim, hero, 6)
	t.check(hero.hp == hp, "and the hero")
	var events := _steps(sim, _data("mosswarden").value("turns") * 5.0 + 0.5)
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
	_steps(sim, _data("pyroclast").value("turns") * 5.0 + 0.5)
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
	var half := roundi(sim.ticks(_data("raincaller").value("turns")) / 2.0)
	t.check(not foes[1].flags.has("wake") and foes[1].stun_ticks == half, "a boss is only stunned, half as long")
	events = _steps(sim, _data("raincaller").value("turns") * 5.0 + 0.1)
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
	var events := _steps(sim, _data("aegis_01").value("turns") * 5.0 + 0.1)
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
	events = _steps(sim, _data("nullwing").value("turns") * 5.0 - 1.9)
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
	events.append_array(_steps(sim, data.value("turns") * 5.0 + 0.5))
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


func _ends(events: Array[Dictionary]) -> int:
	return _of(events, "bond_end").size()


func _test_spare_parts() -> void:
	var sim := _fight(["bloom_engine", "briarwyn"], [BondData.LOVE, 0])
	var hero := sim.units[1]
	hero.hp -= 40
	var events := _cast(sim, "bloom_engine")
	var given := hero.block
	t.check(given > 0 and sim.commander.block == given and sim.units[0].block == given
		and _of(events, "bond")[0]["targets"].size() == 2, "block for every hero and You")
	_hurt(sim, hero, 3)
	var left := hero.block
	var before := hero.hp
	events = _steps(sim, _data("bloom_engine").value("turns") * 5.0 + 0.1)
	t.check(hero.block == 0 and sim.commander.block == 0 and hero.hp >= mini(before + int(round(left * hero.max_hp * 0.08)), hero.max_hp) and _ends(events) == 1,
		"what is left turns into health")
	sim = _fight(["bloom_engine", "briarwyn"], [BondData.LOVE, 0])
	_cast(sim, "bloom_engine")
	sim.units[0].hp = 0
	events = _steps(sim, 0.1)
	t.check(sim.units[1].block == 0 and _ends(events) == 1, "it ends when the hero falls")


func _test_cold_front() -> void:
	var sim := _fight(["cryo_frame"], [BondData.LOVE])
	var foes := _foes(sim)
	for foe in foes:
		foe.stun_ticks = 0
	foes[1].is_boss = true
	_cast(sim, "cryo_frame")
	var freeze := sim.ticks(_data("cryo_frame").value("freeze"))
	sim.deal_damage(foes[0], sim.units[0], 5)
	sim.deal_damage(foes[1], sim.commander, 5)
	t.check(foes[0].stun_ticks == freeze and foes[1].stun_ticks == roundi(freeze / 2.0)
		and _of(sim.take_events(), "bond_hit").size() == 2, "who hits freezes, bosses half")
	foes[0].stun_ticks = 0
	foes[0].stun_immune_ticks = 0
	sim.deal_damage(foes[0], sim.units[0], 5)
	t.check(foes[0].stun_ticks == 0, "once per enemy")
	for foe in foes:
		foe.stun_ticks = HIGH_HP
	var events := _steps(sim, _data("cryo_frame").value("turns") * 5.0 + 0.1)
	sim.deal_damage(foes[2], sim.units[0], 5)
	t.check(_ends(events) == 1 and _of(sim.take_events(), "bond_hit").is_empty(), "the front passes")
	sim = _fight(["cryo_frame", "briarwyn"], [BondData.LOVE, 0])
	_cast(sim, "cryo_frame")
	sim.units[0].hp = 0
	t.check(_ends(_steps(sim, 0.1)) == 1, "and ends when the hero falls")


func _test_last_waltz() -> void:
	var sim := _fight(["gloomorchid"], [BondData.LOVE], false)
	var hero := sim.units[0]
	var foes := _foes(sim)
	for foe in foes.slice(1):
		foe.hp = 0
	var foe := foes[0]
	var seconds := _data("gloomorchid").value("turns") * 5.0
	_cast(sim, "gloomorchid")
	_hurt(sim, hero, 50)
	sim.deal_damage(hero, foe, 50)
	var events := _steps(sim, seconds - 0.1)
	t.check(hero.hp == hero.max_hp and foe.hp == HIGH_HP and _of(events, "attack").is_empty() and not sim.finished,
		"both are out of the fight")
	events = _steps(sim, 0.2)
	t.check(_lost(foe) > 0 and not hero.flags.has("wake") and not foe.flags.has("wake") and _of(events, "bond_hit").size() == 1
		and _ends(events) == 1, "then it takes the damage")
	sim = _fight(["gloomorchid", "briarwyn"], [BondData.LOVE, 0])
	foe = _foes(sim)[0]
	foe.is_boss = true
	foe.attack = 1000
	_cast(sim, "gloomorchid")
	events = _steps(sim, seconds / 2.0 + 0.1)
	t.check(_lost(foe) > 0 and _ends(events) == 1, "half as long with a boss")
	sim = _fight(["gloomorchid", "briarwyn"], [BondData.LOVE, 0])
	_cast(sim, "gloomorchid")
	sim.units[0].hp = 0
	events = _steps(sim, 0.1)
	t.check(_of(events, "bond_hit").size() == 1 and _ends(events) == 1
		and not _foes(sim).any(func(u: BattleUnit) -> bool: return u.flags.has("wake")), "a fallen hero ends the dance")


func _test_two_minds() -> void:
	var sim := _fight(["gravemind_unit"], [BondData.LOVE])
	var foes := _foes(sim)
	foes[0].attack = 300
	foes[1].attack = 200
	for foe in foes:
		foe.stun_ticks = 0
		foe.attack_range = 20
	var events := _cast(sim, "gravemind_unit")
	t.check(_of(events, "bond")[0]["targets"] == [foes[0].id, foes[1].id], "the two strongest")
	var seconds := int(_data("gravemind_unit").value("turns") * 5.0)
	events = _steps(sim, seconds - 0.1)
	t.check(not _of(events, "attack").any(func(e: Dictionary) -> bool: return e["unit"] in [foes[0].id, foes[1].id]),
		"they leave you alone")
	events.append_array(_steps(sim, 0.1))
	t.check(_lost(foes[0]) == 200 * 5 and _lost(foes[1]) == 300 * 5 and _of(events, "bond_hit").size() == 1
		and _ends(events) == 1, "they hit each other at the end of the turn: %d %d %d %d" % [_lost(foes[0]), _lost(foes[1]), _of(events, "bond_hit").size(), _ends(events)])
	t.check(_of(_steps(sim, 3.0), "attack").any(func(e: Dictionary) -> bool: return e["unit"] == foes[0].id), "afterwards not")
	sim = _fight(["gravemind_unit"], [BondData.LOVE])
	foes = _foes(sim)
	for foe in foes.slice(1):
		foe.hp = 0
	foes[0].attack = 10
	foes[0].is_boss = true
	_cast(sim, "gravemind_unit")
	events = _steps(sim, seconds)
	t.check(_lost(foes[0]) == 10 * 5 / 2 and _ends(events) == 1, "a lone boss hits itself, half as long: %d %d %s" % [_lost(foes[0]), _ends(events), seconds])
	sim = _fight(["gravemind_unit", "briarwyn"], [BondData.LOVE, 0])
	_cast(sim, "gravemind_unit")
	sim.units[0].hp = 0
	t.check(_ends(_steps(sim, 0.1)) == 1 and not sim.bond_rules.entranced(sim, _foes(sim)[0]), "a fallen hero frees them")


func _test_full_throttle() -> void:
	var sim := _fight(["hellcoil"], [BondData.LOVE])
	var hero := sim.units[0]
	var foe := _foes(sim)[0]
	hero.attack_ticks = 20
	_cast(sim, "hellcoil")
	hero.attack_cooldown = sim._attack_interval(hero)
	sim._attack(hero, foe)
	var first := hero.attack_cooldown
	hero.attack_cooldown = sim._attack_interval(hero)
	sim._attack(hero, foe)
	t.check(first < sim._attack_interval(hero) and hero.attack_cooldown < first, "every hit is faster")
	var events := _steps(sim, _data("hellcoil").value("turns") * 5.0 + 0.1)
	hero.attack_cooldown = sim._attack_interval(hero)
	sim._attack(hero, foe)
	t.check(_ends(events) == 1 and hero.attack_cooldown == sim._attack_interval(hero), "until time is up")
	sim = _fight(["hellcoil", "briarwyn"], [BondData.LOVE, 0])
	_cast(sim, "hellcoil")
	sim.units[0].hp = 0
	t.check(_ends(_steps(sim, 0.1)) == 1, "or the hero falls")


func _test_ovation() -> void:
	for holding: bool in [false, true]:
		var sim := _fight(["lumenleaf", "briarwyn", "emberroot"], [BondData.LOVE, 0, 0])
		sim.hold_skills = holding
		for hero in sim.living(BattleSim.Team.PLAYER):
			hero.max_mana = 100
			hero.mana = 0
			hero.stun_ticks = 0
		sim.units[2].mana = 50
		var events := _cast(sim, "lumenleaf")
		var mana := int(_data("lumenleaf").value("mana"))
		t.check(sim.units[0].mana == 0 and sim.units[1].mana == mana and _of(events, "skill").is_empty()
			and _of(events, "bond")[0]["targets"].size() == 2, "mana for the others, no cast")
		t.check(sim.is_holding(sim.units[2]) == holding and sim.units[2].mana == (100 if holding else 99),
			"a full bar waits as a skill card")


func _test_one_breath() -> void:
	var sim := _fight(["nightivy"], [BondData.LOVE])
	var foes := _foes(sim)
	for foe in foes:
		foe.stun_ticks = 0
	foes[1].is_boss = true
	foes[2].hp -= 100
	var data := _data("nightivy")
	var events := _cast(sim, "nightivy")
	var ticks := int(data.value("turns") * 5.0 * BattleSim.TICKS_PER_SECOND)
	t.check(foes[0].stun_ticks == ticks and foes[1].stun_ticks == roundi(ticks / 2.0), "all stand still, bosses half")
	events = _steps(sim, data.value("turns") * 5.0 + 0.1)
	var hits := _of(events, "bond_hit")
	t.check(hits.size() == int(data.value("arrows")) and hits.all(func(e: Dictionary) -> bool: return e["targets"] == [foes[2].id])
		and _ends(events) == 1 and foes[0].stun_ticks == 0, "arrows at the weakest")
	sim = _fight(["nightivy", "briarwyn"], [BondData.LOVE, 0])
	_cast(sim, "nightivy")
	sim.units[0].hp = 0
	events = _steps(sim, 1.0)
	t.check(_of(events, "bond_hit").is_empty() and _ends(events) == 1, "no arrows from a fallen hero")


func _test_fox_fire() -> void:
	var sim := _fight(["sporeveil"], [BondData.LOVE])
	var foes := _foes(sim)
	var data := _data("sporeveil")
	_cast(sim, "sporeveil")
	_hurt(sim, sim.commander, 2)
	_hurt(sim, sim.units[0], 2)
	t.check(_lost(foes[0]) == 0, "the strike waits a tick")
	var events := _steps(sim, 0.1)
	t.check(_lost(foes[0]) > 0 and _of(events, "bond_hit").size() == 1, "one per enemy per second")
	for i in int(data.value("count")):
		events.append_array(_steps(sim, 1.0))
		_hurt(sim, sim.units[0], 1)
	events.append_array(_steps(sim, 0.1))
	t.check(_of(events, "bond_hit").size() == int(data.value("count")) and _ends(events) == 1, "until the charges are gone")
	sim = _fight(["sporeveil"], [BondData.LOVE])
	_cast(sim, "sporeveil")
	t.check(_ends(_steps(sim, data.value("turns") * 5.0 + 0.1)) == 1, "or time is up")
	sim = _fight(["sporeveil", "briarwyn"], [BondData.LOVE, 0])
	_cast(sim, "sporeveil")
	sim.units[0].hp = 0
	t.check(_ends(_steps(sim, 0.1)) == 1, "or the hero falls")


func _test_blind_side() -> void:
	var sim := _fight(["stormpiercer"], [BondData.LOVE])
	var hero := sim.units[0]
	var foes := _foes(sim)
	hero.crit_chance = 0
	_cast(sim, "stormpiercer")
	sim._attack(hero, foes[0])
	var events := sim.take_events()
	var hits := _of(events, "damage")
	t.check(hits.size() == 2 and hits[0]["crit"] and hits[1]["crit"] and hits[1]["target"] != foes[0].id
		and hits[1]["amount"] < hits[0]["amount"] and _of(events, "bond_hit").size() == 1, "sure crits and a second enemy")
	events = _steps(sim, _data("stormpiercer").value("turns") * 5.0 + 0.1)
	sim._attack(hero, foes[0])
	hits = _of(sim.take_events(), "damage")
	t.check(_ends(events) == 1 and hits.size() == 1 and not hits[0]["crit"], "until time is up")
	sim = _fight(["stormpiercer", "briarwyn"], [BondData.LOVE, 0])
	_cast(sim, "stormpiercer")
	sim.units[0].hp = 0
	t.check(_ends(_steps(sim, 0.1)) == 1, "or the hero falls")


func _test_high_tide() -> void:
	var sim := _fight(["tidebloom", "briarwyn"], [BondData.LOVE, 0])
	var hero := sim.units[1]
	_steps(sim, 2.0)
	sim.lose_hp(hero, 30, "Test")
	sim.lose_hp(sim.commander, 30, "Test")
	_steps(sim, 2.0)
	var events := _cast(sim, "tidebloom")
	t.check(hero.hp == hero.max_hp and sim.commander.hp == 100 and _of(events, "bond")[0]["targets"].size() == 2,
		"the health comes back")
	sim = _fight(["tidebloom", "briarwyn"], [BondData.LOVE, 0])
	sim.lose_hp(sim.units[1], 30, "Test")
	sim.lose_hp(sim.commander, HIGH_HP / 2, "Test")
	sim.commander.hp = 10
	_steps(sim, _data("tidebloom").value("turns") * 5.0 + 1.0)
	var low := sim.units[1].hp
	_cast(sim, "tidebloom")
	t.check(sim.units[1].hp == low and sim.commander.hp == 10, "only the last seconds")
	sim = _fight(["tidebloom", "briarwyn"], [BondData.LOVE, 0])
	sim.lose_hp(sim.units[1], HIGH_HP, "Test")
	_cast(sim, "tidebloom")
	t.check(not sim.units[1].is_alive(), "never revives")


func _test_stand_tall() -> void:
	var sim := _fight(["titan_relay"], [BondData.LOVE])
	var hero := sim.units[0]
	var foes := _foes(sim)
	sim.place_unit(foes[0], Vector2i(3, 2))
	sim.place_unit(foes[1], Vector2i(4, 2))
	sim.place_unit(foes[2], Vector2i(0, 0))
	var strength := hero.strength
	_cast(sim, "titan_relay")
	t.check(hero.strength == strength + int(_data("titan_relay").value("more")), "more Strength")
	hero.crit_chance = 0
	sim._attack(hero, foes[0])
	t.check(_lost(foes[1]) == _lost(foes[0]) and _lost(foes[2]) == 0 and _of(sim.take_events(), "bond_hit").size() == 1,
		"neighbours are hit as hard")
	var events := _steps(sim, _data("titan_relay").value("turns") * 5.0 + 0.1)
	t.check(hero.strength == strength and _ends(events) == 1, "back to normal")
	sim = _fight(["titan_relay", "briarwyn"], [BondData.LOVE, 0])
	strength = sim.units[0].strength
	_cast(sim, "titan_relay")
	sim.units[0].hp = 0
	t.check(_ends(_steps(sim, 0.1)) == 1 and sim.units[0].strength == strength, "also when the hero falls")


func _test_catch_card() -> void:
	var sim := _fight(["voltstrider"], [BondData.LOVE])
	var events := _cast(sim, "voltstrider")
	t.check(_of(events, "draw_request")[0]["count"] == int(_data("voltstrider").value("cards"))
		and _of(events, "energy_request")[0]["amount"] == int(_data("voltstrider").value("energy")), "cards and energy")


## A 30 s fight for each skill of the second batch, with the card played.
func _test_long_fights() -> void:
	for id: String in MORE:
		var sim := _fight([id, "briarwyn"], [BondData.LOVE, BondData.CLOSE], false)
		sim.hold_skills = false
		sim.commander.max_hp = 100000
		sim.commander.hp = 100000
		for unit in sim.living(BattleSim.Team.PLAYER):
			unit.max_hp = 5000
			unit.hp = 5000
		for unit in _foes(sim):
			unit.max_hp = 600
			unit.hp = 600
		var events := sim.start()
		events.append_array(_steps(sim, 2.0))
		events.append_array(_cast(sim, id))
		events.append_array(_steps(sim, 28.0))
		t.check(_of(events, "bond").size() == 1 and (sim.finished or sim.tick == 300), "%s: the fight goes on" % id)
		if not sim.finished:
			t.check(not sim.living(BattleSim.Team.ENEMY).any(func(u: BattleUnit) -> bool: return u.flags.has("wake")),
				"%s: nothing stays hidden" % id)


## Whole fights with every bond skill: same seed, same fight.
func _test_determinism() -> void:
	var all: Array = HEROES + MORE
	for i in all.size():
		var logs: Array[String] = []
		for twice in 2:
			var sim := _fight([all[i], all[(i + 1) % all.size()]], [BondData.LOVE, BondData.CLOSE], false)
			for unit in _foes(sim):
				unit.max_hp = 60
				unit.hp = 60
			var events := sim.start()
			events.append_array(_steps(sim, 3.0))
			events.append_array(_cast(sim, all[i]))
			while not sim.finished:
				events.append_array(t.step(sim))
			var summary := "%s %d %d" % [sim.winner, sim.tick, events.size()]
			for unit in sim.units:
				summary += " %d" % unit.hp
			logs.append(summary)
		t.check(logs[0] == logs[1], "bond fight %d is the same twice" % i)
