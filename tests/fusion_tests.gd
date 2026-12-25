extends RefCounted
## Fusion skills of merged heroes and perks with a fight rule. Part of tests/run_tests.gd.

const HIGH_HP := 100000

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_content()
	BattleSim.hero_pairs = true # Reactions of heroes are off in the game.
	_test_thornline()
	BattleSim.hero_pairs = false
	_test_wildfire_seed()
	_test_second_dawn()
	_test_living_fortress()
	_test_phoenix_rush()
	BattleSim.hero_pairs = true # Reactions of heroes are off in the game.
	_test_monsoon()
	BattleSim.hero_pairs = false
	_test_bastion()
	_test_siege()
	_test_void_twin()
	_test_nature()
	_test_mech()
	_test_perks()
	_test_minimalist()
	_test_determinism()


## Every unit stunned and without a mana bar, enemies without defenses and very tough.
func _fight(ids: Array, part: String = "", perks: Array = [], encounter: String = "imp_legion", still: bool = true) -> BattleSim:
	var heroes: Array = []
	var cells := [Vector2i(3, 7), Vector2i(2, 7), Vector2i(4, 7), Vector2i(3, 9)]
	for i in ids.size():
		var hero := CardInstance.new(t.card(ids[i]), 2)
		if i == 0:
			if part != "":
				hero.part = t.card(part)
				hero.origin = CardInstance.Origin.HYBRID
			for perk: String in perks:
				hero.perks.append(t.lib.perks[StringName(perk)])
		heroes.append({"card": hero, "cell": cells[i]})
	var sim: BattleSim = t._sim(heroes, encounter)
	for unit in sim.units:
		if unit.team == BattleSim.Team.ENEMY:
			t._clear_defenses(unit)
			unit.max_hp = HIGH_HP
			unit.hp = HIGH_HP
		if still:
			unit.stun_ticks = HIGH_HP
			unit.max_mana = 0
	sim.commander.hp = HIGH_HP
	sim.commander.max_hp = HIGH_HP
	sim.take_events()
	return sim


func _foes(sim: BattleSim) -> Array[BattleUnit]:
	return sim.living(BattleSim.Team.ENEMY)


func _cast(sim: BattleSim) -> Array[Dictionary]:
	sim.cast_hero_skill(sim.units[0], sim.units[0].hero_skills[0])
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


func _row_of(sim: BattleSim, id: String) -> Dictionary:
	for row in sim.source_stats():
		if String(row["id"]) == id:
			return row
	return {}


func _test_content() -> void:
	for id: String in ["briarwyn", "emberroot", "solpetal", "mosswarden", "wildspark", "raincaller", "aegis_01",
			"pyroclast", "nullwing"]:
		var unit: UnitData = t.lib.units[StringName(id)]
		var data := FusionSkillData.of(unit)
		t.check(data != null and data.id == unit.id, "%s has a fusion skill" % id)
		var text := data.describe(unit, 2, -1.0)
		t.check(text.length() > 20 and not text.contains("{"), "%s fusion text: %s" % [id, text])
	for id: StringName in FusionNature.IDS:
		var nature := FusionSkillData.of(t.lib.units[id])
		t.check(nature != null and nature.id == id and not nature.describe(t.lib.units[id], 2).contains("{"),
			"%s has a fusion skill with a full text" % id)
	t.check(FusionSkillData.of(t.lib.units[&"hydra_drive"]) == null, "other heroes have none yet")
	var sim := _fight(["briarwyn"], "hydra_drive")
	t.check(sim.units[0].hero_skills[0].has("fusion") and sim.fusion_rules != null, "the fusion skill is first")
	t.check(not _row_of(sim, "briarwyn").is_empty(), "the fusion skill has a source row")
	var plain := _fight(["briarwyn"])
	t.check(plain.fusion_rules == null and plain.perk_rules == null, "no rules without fusion heroes or rule perks")
	for perk: PerkData in t.lib.perks.values():
		if perk.rule != &"":
			t.check(perk.for_heroes and not perk.for_items and not perk.stackable, "%s is a hero perk, once" % perk.id)
	var hero_perks: Array = t.lib.perks.values().filter(func(p: PerkData) -> bool: return p.for_heroes and not p.passive and p.skill == &"" and p.card == &"")
	t.check(hero_perks.size() == 7, "4 rule perks and 3 economy ones for heroes: %d" % hero_perks.size())


func _test_thornline() -> void:
	var sim := _fight(["briarwyn"], "hydra_drive")
	var foes := _foes(sim)
	foes[0].cell = Vector2i(0, 2)
	foes[1].cell = Vector2i(6, 2)
	foes[2].cell = Vector2i(3, 0)
	foes[3].cell = Vector2i(5, 0)
	foes[1].is_boss = true
	var events := _cast(sim)
	var hits := _of(events, "damage")
	t.check(hits.map(func(e: Dictionary) -> int: return e["element"]).has(CardData.Element.WATER)
		and hits.map(func(e: Dictionary) -> int: return e["element"]).has(CardData.Element.EARTH), "the arrow hits with both elements")
	t.check(_of(events, "reaction").size() == 1, "one reaction per cast")
	# The same element twice: no reaction that reaches other rows.
	sim = _fight(["briarwyn"], "mosswarden")
	foes = _foes(sim)
	foes[0].cell = Vector2i(0, 2)
	foes[1].cell = Vector2i(6, 2)
	foes[2].cell = Vector2i(3, 0)
	foes[3].cell = Vector2i(5, 0)
	foes[1].is_boss = true
	# The fight helper parks the enemies with a long Stun.
	foes[0].stun_ticks = 0
	foes[1].stun_ticks = 0
	events = _cast(sim)
	t.check(_lost(foes[0]) > 0 and _lost(foes[1]) > 0 and _lost(foes[2]) == 0, "the arrow hits one whole row")
	t.check(foes[0].stun_ticks > foes[1].stun_ticks and foes[1].stun_ticks > 0, "Stun, shorter on bosses")
	for foe in [foes[0], foes[1]]:
		# Keep them in the thorns after the Stun.
		foe.move_cooldown = 100000
		foe.attack_cooldown = 100000.0
	t.check(_of(events, "fusion").size() == 1 and _of(events, "zone")[0]["kind"] == "thorns", "events of the thorns")
	var before := _lost(foes[0])
	events = _steps(sim, 6.0)
	t.check(_of(events, "damage").size() >= 2 and _lost(foes[0]) > before and _lost(foes[2]) == 0, "thorns hurt at the end of the turn")
	t.check(foes[0].stun_ticks == 0, "Stunned only once")
	t.check(_of(events, "zone_end").size() == 1 and _of(events, "fusion_end").size() == 1, "the thorns end")
	t.check(_of(_steps(sim, 2.0), "damage").is_empty(), "and stop hurting")


func _test_wildfire_seed() -> void:
	var sim := _fight(["emberroot"], "wildspark")
	var foes := _foes(sim)
	for i in foes.size():
		foes[i].cell = Vector2i(i * 2 if i == 3 else i, 2)
	sim.units[0].target = foes[0]
	foes[0].hp = 1
	_cast(sim)
	t.check(not foes[0].is_alive() and _lost(foes[1]) == 0, "the seeded enemy dies first")
	_steps(sim, 0.1)
	t.check(_lost(foes[1]) > 0 and _lost(foes[2]) == 0, "it explodes on adjacent enemies")
	var seeds: Dictionary = sim.fusion_rules._seeds
	t.check(seeds.size() == 2 and seeds[foes[1].id]["generation"] == 1, "the seed jumps to 2 others")
	seeds[foes[1].id]["generation"] = 2
	seeds.erase(foes[2].id)
	foes[1].hp = 0
	sim._on_died(foes[1])
	_steps(sim, 0.1)
	t.check(seeds.is_empty(), "the last generation does not jump")


func _test_second_dawn() -> void:
	var sim := _fight(["solpetal", "briarwyn"], "hydra_drive")
	var foe := _foes(sim)[0]
	var hero := sim.units[1]
	_cast(sim)
	sim.deal_damage(foe, hero, 99999)
	sim.lose_hp(hero, 99999, "Burn")
	sim.lose_hp(sim.commander, 5, "Burn")
	t.check(hero.hp == 1 and sim.commander.hp == HIGH_HP - 5, "heroes stay at 1 HP, You not")
	_steps(sim, 5.0)
	t.check(hero.hp > 1, "everyone is healed at the end")
	sim.lose_hp(hero, 99999, "Burn")
	t.check(not hero.is_alive(), "afterwards they can die again")


func _test_living_fortress() -> void:
	var sim := _fight(["mosswarden", "briarwyn"], "hydra_drive")
	var tank := sim.units[0]
	var other := sim.units[1]
	var foes := _foes(sim)
	foes[1].is_boss = true
	other.hp = 1
	tank.hp = tank.max_hp
	_cast(sim)
	for foe in foes:
		foe.stun_ticks = 0
		foe.target = other
		foe.attack = 0
	_steps(sim, 0.1)
	t.check(foes[0].target == tank and foes[1].target == tank, "all enemies target it")
	var before := tank.hp
	sim.deal_damage(foes[0], tank, 20)
	var plain := before - tank.hp
	foes[1].target = other
	_steps(sim, 1.2)
	t.check(sim.fusion_rules.taunter(sim, foes[1]) == null and sim.fusion_rules.taunter(sim, foes[0]) == tank,
		"a boss is taunted for 1 s")
	t.check(plain < 20 and plain > 0, "it takes less damage: %d" % plain)
	for foe in foes:
		foe.stun_ticks = HIGH_HP
	_steps(sim, 4.0)
	t.check(other.hp > 1, "half of the damage heals the team")


func _test_phoenix_rush() -> void:
	var sim := _fight(["wildspark"], "hydra_drive")
	var unit := sim.units[0]
	var foes := _foes(sim)
	foes[0].cell = Vector2i(3, 3)
	foes[1].cell = Vector2i(3, 2)
	foes[2].cell = Vector2i(5, 1)
	foes[0].hp = 1
	var events := _cast(sim)
	t.check(_lost(foes[1]) > 0 and _lost(foes[2]) > 0, "a kill makes it charge once more")
	t.check(_of(events, "move").size() == 2 and sim.unit_at(unit.cell) == unit and unit.cell.y < BattleSim.PLAYER_FIRST_ROW,
		"it ends on a free cell")
	var cells: Array = _of(events, "zone")[0]["cells"]
	t.check(cells.has(Vector2i(3, 2)), "the line burns")
	var before := _lost(foes[1])
	_steps(sim, 5.0)
	t.check(_lost(foes[1]) > before, "burning cells hurt")


func _test_monsoon() -> void:
	var sim := _fight(["raincaller"], "emberroot")
	var foes := _foes(sim)
	var events := _cast(sim)
	t.check(_of(events, "reaction").size() == 1, "one reaction at the cast")
	events = _steps(sim, 5.0)
	t.check(_of(events, "damage").size() >= foes.size(), "rain hurts at the end of the turn")
	var foe := foes[1]
	foe.flags.erase("rain_ready")
	foe.mark_ready_tick = 0
	_steps(sim, 1.0)
	t.check(foe.mark == CardData.Element.WATER, "enemies are marked with Water again")
	sim._skill_reacted = false
	sim.mark_enemy(sim.units[0], foe, CardData.Element.FIRE)
	sim.set_mark(foe, CardData.Element.WATER)
	sim._skill_reacted = false
	sim.mark_enemy(sim.units[0], foe, CardData.Element.FIRE)
	t.check(_of(sim.take_events(), "reaction").size() == 1, "at most one reaction per turn")
	sim.tick += 50
	sim.set_mark(foe, CardData.Element.WATER)
	sim._skill_reacted = false
	sim.mark_enemy(sim.units[0], foe, CardData.Element.FIRE)
	t.check(_of(sim.take_events(), "reaction").size() == 1, "and again after that")


func _test_bastion() -> void:
	var sim := _fight(["aegis_01", "briarwyn"], "hydra_drive")
	var foe := _foes(sim)[0]
	var hero := sim.units[1]
	_cast(sim)
	for i in 5:
		sim.deal_damage(foe, hero, 5)
	t.check(hero.hp == hero.max_hp, "5 hits do nothing")
	t.check(_of(sim.take_events(), "fusion_end").size() == 1, "then the wall is gone")
	sim.deal_damage(foe, hero, 5)
	t.check(hero.hp < hero.max_hp, "the 6th hits")
	_cast(sim)
	_steps(sim, 10.0)
	var before := hero.hp
	sim.deal_damage(foe, hero, 5)
	t.check(hero.hp < before, "it ends after 2 turns")


func _test_siege() -> void:
	var sim := _fight(["pyroclast"], "wildspark")
	var unit := sim.units[0]
	var foes := _foes(sim)
	foes[0].cell = Vector2i(3, 1)
	foes[1].cell = Vector2i(4, 1)
	foes[2].cell = Vector2i(0, 4)
	foes[3].cell = Vector2i(6, 4)
	_cast(sim)
	unit.stun_ticks = 0
	unit.target = foes[0]
	unit.attack_cooldown = 0
	var events := _steps(sim, 0.1)
	t.check(unit.cell == Vector2i(3, 7) and _of(events, "attack").size() == 1, "it stands still and shoots far")
	t.check(_lost(foes[1]) > 0 and _lost(foes[2]) == 0 and _lost(foes[0]) > _lost(foes[1]), "a mortar shot hits 3x3")
	_steps(sim, 10.0)
	t.check(unit.cell != Vector2i(3, 7), "afterwards it walks again")


func _test_void_twin() -> void:
	var sim := _fight(["nullwing"], "hydra_drive")
	var unit := sim.units[0]
	var foe := _foes(sim)[0]
	_cast(sim)
	unit.next_skill = 1
	sim.cast_all(unit)
	var casts := _of(sim.take_events(), "skill")
	t.check(casts.size() == 2 and casts[0]["name"] == casts[1]["name"], "the twin repeats the skill")
	sim._attack(unit, foe)
	var twin_hits := _of(sim.take_events(), "damage").map(func(e: Dictionary) -> int: return e["element"])
	t.check(twin_hits.has(CardData.Element.NEUTRAL) and twin_hits.has(CardData.Element.DARK) and twin_hits.has(CardData.Element.WATER),
			"a neutral attack, and the twin hits with both elements")
	_steps(sim, 15.0)
	sim.cast_all(unit)
	t.check(_of(sim.take_events(), "skill").size() <= 1, "gone after 3 turns")


func _perk_fight(perk: String, ids: Array = ["briarwyn"], encounter: String = "imp_legion") -> BattleSim:
	var sim := _fight(ids, "", [perk], encounter)
	t.check(sim.perk_rules != null, "%s has rules" % perk)
	return sim


func _fired(sim: BattleSim, rule: String) -> int:
	return _of(sim.take_events(), "perk").filter(func(e: Dictionary) -> bool: return e["rule"] == rule).size()


func _test_perks() -> void:
	# Echo
	var sim := _perk_fight("echo")
	var unit := sim.units[0]
	var skills := 0
	for i in 6:
		sim.cast_all(unit)
	var events := sim.take_events()
	skills = _of(events, "skill").size()
	t.check(skills == 9 and _of(events, "perk").size() == 3, "every 2nd skill is repeated: %d" % skills)
	# Last Stand
	sim = _perk_fight("last_stand", ["briarwyn", "hydra_drive"])
	unit = sim.units[0]
	var ticks := sim._attack_interval(unit)
	sim.lose_hp(unit, 99999, "Burn")
	t.check(unit.hp == 1 and sim._attack_interval(unit) == ticks / 2, "it fights on, twice as fast")
	sim.heal(unit, 999, unit)
	_steps(sim, 4.9)
	t.check(unit.is_alive(), "for a turn")
	_steps(sim, 0.1)
	t.check(not unit.is_alive(), "then dies, healed or not")
	# Executioner
	sim = _perk_fight("executioner")
	var foe := _foes(sim)[0]
	foe.hp = foe.max_hp * 16 / 100 + 1
	sim.deal_damage(sim.units[0], foe, 2)
	t.check(not foe.is_alive(), "under 16% it dies")
	var boss := _foes(sim)[0]
	boss.is_boss = true
	boss.hp = 100
	sim.deal_damage(sim.units[0], boss, 2)
	t.check(boss.is_alive(), "no execute on a boss")
	# Ricochet
	sim = _perk_fight("ricochet")
	sim._attack(sim.units[0], _foes(sim)[0])
	var hits := _of(sim.take_events(), "damage")
	t.check(hits.size() == 2 and hits[1]["target"] != hits[0]["target"] and hits[1]["amount"] < hits[0]["amount"], "attacks bounce")
	t.check(_row_of(sim, "ricochet").get("damage", 0) > 0, "the bounce has its own row")
	# Reaper
	sim = _perk_fight("reaper")
	unit = sim.units[0]
	unit.stun_ticks = 0
	unit.max_mana = 60
	unit.mana = 0
	unit.hp = 1
	foe = _foes(sim)[0]
	foe.hp = 1
	sim.deal_damage(unit, foe, 5)
	t.check(unit.mana == unit.max_mana, "a kill fills the bar")
	t.check(unit.hp > 1, "and heals")
	unit.attack_cooldown = 1000
	unit.move_cooldown = 1000
	events = _steps(sim, 0.1)
	t.check(_of(events, "skill").size() == 1 and unit.mana < unit.max_mana, "and it casts")
	# Giant Slayer
	sim = _perk_fight("giant_slayer")
	foe = _foes(sim)[0]
	sim._attack(sim.units[0], foe)
	t.check(_fired(sim, "giant_slayer") == 0, "nothing extra on a normal enemy")
	foe.is_boss = true
	var before := foe.hp
	sim._attack(sim.units[0], foe)
	events = sim.take_events()
	var extra: int = roundi(135 * sim.units[0].level * sim.mult.hit_value() * sim.mult.damage_share)
	t.check(_of(events, "lose_hp").size() == 1 and _of(events, "lose_hp")[0]["amount"] == extra and foe.hp < before,
		"135 damage per hero level on a boss: %d" % extra)
	# Slow Burn
	sim = _perk_fight("slow_burn")
	foe = _foes(sim)[0]
	sim.deal_damage(sim.units[0], foe, 5)
	t.check(foe.get_status(BattleUnit.Status.BURN) == 0, "nothing on an enemy without Burn")
	sim.add_status(foe, BattleUnit.Status.BURN, 1)
	sim.deal_damage(sim.units[0], foe, 5)
	t.check(foe.get_status(BattleUnit.Status.BURN) == 3, "a hit on a burning enemy adds 2 Burn")
	# Static
	sim = _perk_fight("static")
	foe = _foes(sim)[0]
	foe.hp = 100000
	for i in 3:
		t.check(foe.get_status(BattleUnit.Status.SHOCK) == 0, "no Shock before the 3rd attack")
		sim._attack(sim.units[0], foe)
	t.check(foe.get_status(BattleUnit.Status.SHOCK) == 1, "the 3rd attack gives Shock")
	# First Blood
	sim = _perk_fight("first_blood")
	foe = _foes(sim)[0]
	foe.stun_ticks = 0
	sim._attack(sim.units[0], foe)
	t.check(_of(sim.take_events(), "damage")[0]["crit"] and foe.stun_ticks == 25, "first attack crits and stuns half a turn")
	# Phase Step
	sim = _perk_fight("phase_step")
	unit = sim.units[0]
	unit.stun_ticks = 0
	foe = _foes(sim)[0]
	foe.cell = Vector2i(3, 4)
	sim._attack(foe, unit)
	t.check(unit.hp == unit.max_hp and sim.cells_apart(unit.cell, foe.cell) == 1, "dodges and steps behind")
	sim.deal_damage(foe, unit, 5)
	t.check(unit.hp < unit.max_hp, "not again within 2 turns")
	sim.tick += 100
	before = unit.hp
	sim.deal_damage(foe, unit, 5)
	t.check(unit.hp == before, "again after 2 turns")
	# Guardian
	sim = _perk_fight("guardian", ["briarwyn", "hydra_drive"])
	unit = sim.units[0]
	var friend := sim.units[1]
	friend.hp = 3
	sim.deal_damage(_foes(sim)[0], friend, 10)
	t.check(friend.hp == 3 and unit.hp < unit.max_hp, "takes the killing blow")
	t.check(unit.block > 0, "and gains block")
	sim.deal_damage(_foes(sim)[0], friend, 10)
	t.check(not friend.is_alive(), "only once")
	# Mana Thief
	sim = _perk_fight("mana_thief")
	unit = sim.units[0]
	unit.max_mana = 100
	unit.stun_ticks = 0
	foe = _foes(sim)[0]
	foe.max_mana = 100
	foe.mana = 30
	unit.mana = 0
	sim._attack(unit, foe)
	t.check(foe.mana == 30 - GameRules.charge_share(6) and unit.mana == GameRules.charge_share(6), "steals mana: %d, %d" % [foe.mana, unit.mana])
	# Unstable Core
	sim = _perk_fight("unstable_core", ["briarwyn", "hydra_drive"])
	unit = sim.units[0]
	var foes := _foes(sim)
	foes[0].cell = unit.cell + Vector2i(0, -1)
	foes[1].cell = Vector2i(0, 0)
	sim.lose_hp(unit, 99999, "Burn")
	_steps(sim, 0.1)
	t.check(_lost(foes[0]) > 0 and _lost(foes[1]) == 0, "explodes on adjacent enemies")


## Minimalist Core keeps a merged hero's own first skill, not the fusion skill.
func _test_minimalist() -> void:
	var hero := CardInstance.new(t.card("briarwyn"), 2)
	hero.part = t.card("hydra_drive")
	hero.origin = CardInstance.Origin.HYBRID
	var relics: Array[RelicData] = [t.lib.relics[&"minimalist_core"]]
	var sim: BattleSim = t._sim([{"card": hero, "cell": Vector2i(3, 7)}], "imp_legion", 1, relics)
	var skills := sim.units[0].hero_skills
	t.check(skills.size() == 1 and not skills[0].has("fusion") and not skills[0]["part"]
		and skills[0]["index"] == hero.active_skills(false)[0], "Minimalist Core keeps the own first skill")


## Whole fights with fusion heroes and every rule perk: same seed, same fight.
func _test_determinism() -> void:
	var rule_ids: Array = t.lib.perks.values().filter(func(p: PerkData) -> bool: return p.rule != &"").map(
		func(p: PerkData) -> String: return String(p.id))
	rule_ids.sort()
	var fusions := ["briarwyn", "emberroot", "solpetal", "mosswarden", "wildspark", "raincaller", "aegis_01",
		"pyroclast", "nullwing"]
	for id: StringName in FusionNature.IDS:
		fusions.append(String(id))
	var encounters: Array = t.lib.encounters.keys()
	encounters.sort()
	for run_index in 30:
		var logs: Array[String] = []
		for twice in 2:
			var heroes: Array = []
			for i in 3:
				var hero := CardInstance.new(t.card(fusions[(run_index + i * 3) % fusions.size()]), 3)
				hero.part = t.card(fusions[(run_index + i * 3 + 1) % fusions.size()])
				hero.origin = CardInstance.Origin.HYBRID
				for k in 4:
					hero.perks.append(t.lib.perks[StringName(rule_ids[(run_index + i * 4 + k) % rule_ids.size()])])
				heroes.append({"card": hero, "cell": Vector2i(2 + i, 5 + i)})
			var sim: BattleSim = t._sim(heroes, String(encounters[run_index % encounters.size()]), run_index)
			var events := sim.start()
			while not sim.finished:
				events.append_array(t.step(sim))
			t.check(sim.turn <= t.lib.rules.world_end_turn + t.lib.rules.world_end_steps.size() - 1, "fight %d ends" % run_index)
			var taken_cells: Dictionary = {}
			for unit in sim.units:
				if unit.is_alive():
					t.check(not taken_cells.has(unit.cell), "fight %d: one unit per cell" % run_index)
					taken_cells[unit.cell] = true
			var summary := "%s %d %d" % [sim.winner, sim.tick, events.size()]
			for unit in sim.units:
				summary += " %d" % unit.hp
			logs.append(summary)
		t.check(logs[0] == logs[1], "fight %d is the same twice" % run_index)


# ---------------------------------------------------------------- Nature, second batch

func _test_nature() -> void:
	_test_tide()
	_test_strangle()
	_test_glass_garden()
	_test_orchid()
	_test_turrets()
	_test_faultline()
	_test_ember_shell()
	_test_thousand_eyes()
	_test_prism_split()
	_test_mushrooms()
	_test_devour()
	_test_ashes()
	_test_moon_bond()
	_test_rainbow()


func _stepped(events: Array[Dictionary], name: String) -> Array:
	return _of(events, "fusion_step").filter(func(e: Dictionary) -> bool: return e["step"] == name)


func _test_tide() -> void:
	var sim := _fight(["tidebloom", "briarwyn"], "hydra_drive")
	var other := sim.units[1]
	var home := other.cell
	sim.lose_hp(other, 99999, "Burn")
	var events := _cast(sim)
	t.check(other.is_alive() and other.hp == int(round(other.max_hp * 0.3)) and _stepped(events, "revive").size() == 1,
		"the wave brings a fallen hero back with 30%")
	t.check(other.cell == home, "on its place")
	other.hp = 1
	events = _cast(sim)
	t.check(other.hp > 1 and _stepped(events, "wave").size() == 1, "afterwards it heals")
	sim.lose_hp(other, 99999, "Burn")
	_cast(sim)
	t.check(not other.is_alive(), "only one revival per fight")


func _test_strangle() -> void:
	var sim := _fight(["vesperthorn"], "hydra_drive")
	var foes := _foes(sim)
	for i in foes.size():
		foes[i].cell = Vector2i(i, 3)
	foes[0].cell = Vector2i(2, 0)
	foes[0].stun_ticks = 0
	var events := _cast(sim)
	t.check(foes[0].cell.y == 3 and sim.unit_at(foes[0].cell) == foes[0] and _stepped(events, "pull").size() == 1,
		"the rearmost enemy is pulled to the front")
	t.check(_lost(foes[0]) > 0 and foes[0].stun_ticks > 0, "damaged and Stunned")
	sim = _fight(["vesperthorn"], "hydra_drive")
	var boss := _foes(sim)[0]
	for foe in _foes(sim):
		foe.cell.y = 3
	boss.cell = Vector2i(0, 0)
	boss.is_boss = true
	boss.stun_ticks = 0
	_cast(sim)
	t.check(boss.cell == Vector2i(0, 0) and boss.stun_ticks > 0 and boss.stun_ticks <= sim.turn_ticks() / 4 + 1, "no pull on a boss, half a Stun")


func _test_glass_garden() -> void:
	var sim := _fight(["frostfern"], "hydra_drive")
	var foes := _foes(sim)
	for i in foes.size():
		foes[i].stun_ticks = 0
		foes[i].cell = Vector2i(i, 2)
	foes[0].is_boss = true
	var events := _cast(sim)
	var frozen: Array = _of(events, "fusion")[0]["targets"]
	t.check(frozen.size() == 3, "3 enemies freeze")
	for id: String in frozen:
		var foe := sim.find_unit(id)
		t.check(foe.stun_ticks == (10 if foe.is_boss else 25), "for half a turn, a boss shorter: %d" % foe.stun_ticks)
	var first := sim.find_unit(frozen[0])
	sim.deal_damage(sim.units[0], first, 1)
	events = _steps(sim, 0.1)
	t.check(first.stun_ticks == 0 and _stepped(events, "shatter").size() >= 1 and _of(events, "damage").size() >= 1,
		"the first hit breaks the ice, the shards hurt around it")
	events = _steps(sim, 3.0)
	t.check(_stepped(events, "shatter").size() <= 2 and _of(events, "fusion_end").size() == 1, "each ice breaks once")


func _test_orchid() -> void:
	var sim := _fight(["gloomorchid"], "hydra_drive")
	var prey := _foes(sim)[2]
	prey.max_hp = HIGH_HP * 2
	prey.hp = prey.max_hp
	var events := _cast(sim)
	t.check(_of(events, "fusion")[0]["targets"] == [prey.id], "the strongest is marked")
	sim.deal_damage(sim.units[0], prey, 100)
	var before := _lost(prey)
	events = _steps(sim, 4.9)
	t.check(_lost(prey) == before, "nothing yet")
	events = _steps(sim, 0.2)
	t.check(_stepped(events, "bloom").size() == 1 and _lost(prey) - before >= before * 0.3, "40%% again: %d of %d" % [_lost(prey) - before, before])
	sim = _fight(["gloomorchid"], "hydra_drive")
	_cast(sim)
	prey = sim.fusion_rules._active[0]["victim"]
	sim.lose_hp(prey, HIGH_HP * 3, "Burn")
	t.check(_stepped(_steps(sim, 5.1), "bloom").is_empty(), "nothing on a dead enemy")


func _test_turrets() -> void:
	var sim := _fight(["dawnseeder"], "hydra_drive")
	var units := sim.units.size()
	var events := _cast(sim)
	var spots: Array = _of(events, "fusion")[0]["cells"]
	t.check(spots.size() == 3 and sim.units.size() == units, "3 flowers, no units")
	t.check(spots.all(func(c: Vector2i) -> bool: return BattleSim.is_player_cell(c) and sim.unit_at(c) == null), "on free own cells")
	events = _steps(sim, 6.0)
	t.check(_stepped(events, "shot").size() == 3, "each shoots once a turn: %d" % _stepped(events, "shot").size())
	t.check(_of(events, "fusion_end").size() == 1 and _of(events, "zone_end").size() == 1, "they wilt after a turn")


func _test_faultline() -> void:
	var sim := _fight(["rootquake"], "mosswarden")
	var foes := _foes(sim)
	for i in foes.size():
		foes[i].stun_ticks = 0
		foes[i].cell = Vector2i(2 if i < 2 else i + 1, i)
	foes[1].is_boss = true
	_cast(sim)
	t.check(_lost(foes[0]) > 0 and _lost(foes[1]) > 0 and _lost(foes[2]) == 0, "one column is hit")
	t.check(foes[0].stun_ticks == 25 and foes[1].stun_ticks == 13 and foes[2].stun_ticks == 0, "stunned half a turn, a boss half of that")


func _test_ember_shell() -> void:
	var sim := _fight(["cinderbark"], "emberroot")
	var unit := sim.units[0]
	var foes := _foes(sim)
	foes[0].cell = unit.cell + Vector2i(0, -1)
	foes[1].cell = Vector2i(0, 0)
	_cast(sim)
	sim.deal_damage(foes[1], unit, 30)
	t.check(unit.is_alive() and unit.max_hp - unit.hp < 30, "it takes less")
	var events := _steps(sim, 5.0)
	t.check(_stepped(events, "burst").size() == 1 and _lost(foes[0]) > 0 and _lost(foes[1]) == 0, "then explodes around itself")
	_cast(sim)
	sim.deal_damage(foes[1], unit, 50)
	sim.lose_hp(unit, 99999, "Burn")
	t.check(_stepped(sim.take_events(), "burst").is_empty(), "no burst from a dead hero")


func _test_thousand_eyes() -> void:
	var sim := _fight(["nightivy"], "hydra_drive")
	var events := _cast(sim)
	t.check(_stepped(events, "arrow").size() == 5, "5 arrows without kills")
	sim = _fight(["nightivy"], "hydra_drive")
	var foes := _foes(sim)
	foes[2].hp = 1
	events = _cast(sim)
	t.check(_stepped(events, "arrow")[0]["targets"] == [foes[2].id] and _stepped(events, "arrow").size() == 6,
		"least HP first, a kill gives one more")
	sim = _fight(["nightivy"], "hydra_drive")
	for foe in _foes(sim):
		foe.hp = 1
	events = _cast(sim)
	t.check(sim.finished and sim.winner == "player" and _stepped(events, "arrow").size() <= 10, "stops when all are dead")


func _test_prism_split() -> void:
	var sim := _fight(["lumenleaf", "briarwyn"], "hydra_drive", ["echo"])
	var other := sim.units[1]
	_cast(sim)
	t.check(other.flags.has("split") and not sim.units[0].flags.has("split"), "the other heroes are flagged")
	sim.cast_all(other)
	var events := sim.take_events()
	var casts := _of(events, "skill")
	t.check(casts.size() == 2 and casts[0]["name"] == casts[1]["name"] and other.next_skill == 1, "the next skill is cast twice")
	t.check(_stepped(events, "split").size() == 1 and not other.flags.has("split"), "only once")
	sim.cast_all(other)
	t.check(_of(sim.take_events(), "skill").size() == 1, "then normal again")


func _test_mushrooms() -> void:
	var sim := _fight(["sporeveil"], "hydra_drive")
	var foes := _foes(sim)
	_cast(sim)
	t.check(foes.all(func(u: BattleUnit) -> bool: return _lost(u) > 0), "the spores hurt every enemy")
	foes[0].is_boss = true
	sim.lose_hp(foes[0], HIGH_HP * 2, "Burn")
	t.check(_stepped(_steps(sim, 0.1), "sprout").is_empty(), "no mushroom from a boss")
	for i in range(1, foes.size() - 1):
		sim.lose_hp(foes[i], HIGH_HP * 2, "Burn")
	var events := _steps(sim, 0.1)
	var shrooms := sim.units.filter(func(u: BattleUnit) -> bool: return u.summoned)
	t.check(shrooms.size() == mini(foes.size() - 2, 3) and _stepped(events, "sprout").size() == shrooms.size(), "mushrooms sprout")
	t.check(shrooms.all(func(u: BattleUnit) -> bool: return sim.unit_at(u.cell) == u), "each on its own cell")
	t.check(sim.living(BattleSim.Team.PLAYER).size() == 1 and sim.team_stats().size() == 2, "they are no heroes")
	var shroom: BattleUnit = shrooms[0]
	var foe := foes[foes.size() - 1]
	foe.cell = shroom.cell + Vector2i(0, -1)
	shroom.target = foe
	shroom.attack_cooldown = 0
	var before := foe.hp
	_steps(sim, 0.1)
	t.check(foe.hp < before, "it fights for you")
	sim.lose_hp(sim.units[0], 99999, "Burn")
	foe.stun_ticks = 0
	foe.target = null
	foe.attack_cooldown = 0
	before = shroom.hp
	var you := sim.commander.hp
	_steps(sim, 0.2)
	t.check(shroom.hp < before and sim.commander.hp == you, "enemies attack it instead of You")
	sim.lose_hp(shroom, 99999, "Burn")
	t.check(not shroom.is_alive() and not sim.finished and sim.revive(BattleSim.Team.PLAYER, 30) == sim.units[0],
		"a dead mushroom is not a fallen hero")
	sim.lose_hp(foe, HIGH_HP * 2, "Burn")
	t.check(sim.finished and sim.winner == "player", "the fight is won")


func _test_devour() -> void:
	var sim := _fight(["thornmaw"], "hydra_drive")
	var unit := sim.units[0]
	var foes := _foes(sim)
	var events := _cast(sim)
	t.check(_stepped(events, "bite").size() == 1 and unit.get_status(BattleUnit.Status.STRENGTH) == 0, "nobody low: a bite")
	foes[2].hp = foes[2].max_hp / 10
	unit.hp = 1
	_cast(sim)
	t.check(not foes[2].is_alive() and unit.hp > 1 and unit.get_status(BattleUnit.Status.STRENGTH) > 0, "eats, heals, grows")
	foes[1].is_boss = true
	foes[1].hp = 10
	t.check(_stepped(_cast(sim), "devour").is_empty(), "a boss is not eaten")


func _test_ashes() -> void:
	# Enemies that hunt heroes; imps fly on to You whoever hides.
	var sim := _fight(["ashblossom"], "hydra_drive", [], "bone_legion")
	var unit := sim.units[0]
	var foes := _foes(sim)
	for i in foes.size():
		foes[i].cell = Vector2i(i, 2)
		foes[i].stun_ticks = 0
		foes[i].attack_range = 20
	foes[1].hp = 50
	unit.stun_ticks = 0
	unit.max_mana = 0
	_cast(sim)
	var hp := unit.hp
	var you := sim.commander.hp
	sim.deal_damage(foes[0], unit, 99)
	sim.add_status(unit, BattleUnit.Status.BURN, 9)
	sim.stun(unit, 50)
	var events := _steps(sim, 4.9)
	t.check(unit.hp == hp and unit.get_status(BattleUnit.Status.BURN) == 0 and unit.stun_ticks == 0,
		"nothing reaches the ashes: %d/%d %d %d" % [unit.hp, hp, unit.get_status(BattleUnit.Status.BURN), unit.stun_ticks])
	t.check(sim.commander.hp == you and _of(events, "attack").is_empty(), "enemies wait, You are not hit")
	events = _steps(sim, 0.1)
	t.check(_stepped(events, "return").size() == 1 and not unit.flags.has("wake"), "it returns")
	t.check(BattleSim.cells_apart(unit.cell, foes[1].cell) == 1 and sim.unit_at(unit.cell) == unit and _lost(foes[1]) > 0,
		"behind the weakest enemy, with an explosion")


func _test_moon_bond() -> void:
	var sim := _fight(["moonwillow", "briarwyn"], "hydra_drive")
	var unit := sim.units[0]
	var other := sim.units[1]
	var foe := _foes(sim)[0]
	other.hp = 5
	_cast(sim)
	sim.deal_damage(foe, other, 20)
	sim.lose_hp(other, 3, "Burn")
	t.check(other.hp == 5 and unit.hp < unit.max_hp, "the damage moves over")
	sim.deal_damage(foe, unit, 99999)
	t.check(not unit.is_alive(), "its own damage can still kill it")
	sim = _fight(["moonwillow", "briarwyn"], "hydra_drive")
	unit = sim.units[0]
	other = sim.units[1]
	foe = _foes(sim)[0]
	other.hp = 5
	_cast(sim)
	sim.deal_damage(foe, other, 99999)
	t.check(unit.hp == 1 and other.hp == 5, "the taken damage never kills it")
	_steps(sim, 5.0)
	t.check(unit.hp > 1 and other.hp > 5, "then both are healed")


func _test_rainbow() -> void:
	var sim := _fight(["prismroot"], "hydra_drive")
	var events := _cast(sim)
	var bounces := _stepped(events, "bounce")
	t.check(bounces.size() == 5 and bounces[0]["targets"] != bounces[1]["targets"], "5 bounces")
	var elements: Array = _of(events, "damage").map(func(e: Dictionary) -> int: return e["element"])
	t.check(elements.has(CardData.Element.LIGHT) and elements.has(CardData.Element.WATER) and elements.has(CardData.Element.FIRE),
		"with changing elements")
	sim = _fight(["prismroot"], "hydra_drive")
	var foes := _foes(sim)
	for i in range(1, foes.size()):
		sim.lose_hp(foes[i], HIGH_HP * 2, "Burn")
	t.check(_stepped(_cast(sim), "bounce").size() == 5, "repeats with one enemy")


func _test_mech() -> void:
	for id: StringName in FusionMech.IDS:
		var data := FusionSkillData.of(t.lib.units[id])
		t.check(data != null and data.id == id and not data.describe(t.lib.units[id], 2).contains("{"),
			"%s has a fusion skill with a full text" % id)
	_test_absolute_zero()
	_test_storm()
	_test_swarm()
	_test_titanfall()
	_test_overheat()
	_test_takeover()
	_test_blink()
	_test_mech_determinism()


func _one_per_cell(sim: BattleSim) -> bool:
	var cells: Dictionary = {}
	for unit in sim.units:
		if unit.is_alive():
			if cells.has(unit.cell) or not sim.layout.has_cell(unit.cell):
				return false
			cells[unit.cell] = true
	return true


func _test_absolute_zero() -> void:
	var sim := _fight(["cryo_frame"], "hydra_drive", [], "imp_legion", false)
	var foes := _foes(sim)
	foes[1].is_boss = true
	_cast(sim)
	t.check(foes[0].stun_ticks == 25 and foes[1].stun_ticks == 13 and _lost(foes[0]) > 0, "all frozen, bosses half as long")
	var events := _steps(sim, 5.0)
	t.check(_stepped(events, "thaw").size() == 1 and _of(events, "fusion_end").size() == 1, "thaw at the end")


func _test_storm() -> void:
	var sim := _fight(["stormpiercer"], "hydra_drive")
	var foes := _foes(sim)
	for i in foes.size():
		foes[i].cell = Vector2i([0, 6, 0, 6, 3, 1, 5][i % 7], [0, 0, 4, 4, 2, 2, 2][i % 7])
	foes[0].is_boss = true
	var boss := foes[0].cell
	var before := foes[1].cell
	var events := _cast(sim)
	t.check(_stepped(events, "pull").size() == 1 and foes[0].cell == boss and foes[1].cell != before, "pulled, bosses stay")
	t.check(_one_per_cell(sim) and _lost(foes[0]) > 0 and _lost(foes[1]) > 0, "one per cell, all damaged")


func _test_swarm() -> void:
	var sim := _fight(["bloom_engine", "briarwyn"], "hydra_drive")
	var other := sim.units[1]
	other.hp = other.max_hp - 1
	var events := _cast(sim)
	t.check(other.hp == other.max_hp and other.block > 0 and sim.wants_heal(other), "overheal becomes block")
	t.check(_stepped(events, "overheal").size() <= sim.living(BattleSim.Team.PLAYER).size(), "one overheal step per hero")
	other.hp = 10
	sim.heal(other, 5, sim.units[0])
	t.check(other.hp == 20 and _stepped(sim.take_events(), "overheal").is_empty(), "healing is doubled")
	_steps(sim, 5.0)
	other.hp = 10
	sim.heal(other, 5, sim.units[0])
	t.check(other.hp == 15, "only for 5 s")


func _test_titanfall() -> void:
	var sim := _fight(["titan_relay"], "hydra_drive")
	var unit := sim.units[0]
	var foes := _foes(sim)
	for i in foes.size():
		foes[i].cell = Vector2i([2, 3, 4, 3, 0, 6, 0][i % 7], [2, 2, 2, 1, 0, 0, 4][i % 7])
	var events := _cast(sim)
	t.check(_stepped(events, "land").is_empty() and _lost(foes[0]) == 0, "no damage while it is in the air")
	for foe in foes:
		foe.stun_ticks = HIGH_HP
	events.append_array(_steps(sim, 0.7))
	var crater: Vector2i = _stepped(events, "land")[0]["cells"][0]
	t.check(_stepped(events, "launch").size() == 1 and unit.cell == crater, "it lands on the crater")
	t.check(_one_per_cell(sim) and _lost(foes[0]) > 0, "one per cell, damage")
	t.check(BattleSim.cells_apart(foes[0].cell, crater) > 1 or BattleSim.cells_apart(foes[2].cell, crater) > 1, "knocked away")


func _test_overheat() -> void:
	var sim := _fight(["hellcoil"], "hydra_drive")
	var unit := sim.units[0]
	unit.hp_regen = 0.0
	var ticks := sim._attack_interval(unit)
	_cast(sim)
	t.check(sim._attack_interval(unit) == maxi(int(round(ticks / 3.0)), 1), "3x as fast")
	unit.stun_ticks = HIGH_HP
	var full := unit.hp
	_steps(sim, 4.9)
	t.check(unit.hp == full, "nothing burned before the turn ends")
	var events := _steps(sim, 0.1)
	t.check(unit.hp < full and _stepped(events, "cooldown").size() == 1, "it burns HP at the end")
	t.check(sim._attack_interval(unit) == ticks, "normal again")
	_cast(sim)
	unit.hp = 2
	unit.stats["kills"] += 1
	t.check(_stepped(_steps(sim, 5.0), "refuel").size() == 1 and unit.hp == 2, "a kill makes it free")
	_cast(sim)
	unit.hp = 1
	_steps(sim, 5.0)
	t.check(unit.hp == 1, "never dies of it")


func _test_takeover() -> void:
	var sim := _fight(["gravemind_unit"], "hydra_drive")
	var unit := sim.units[0]
	var foes := _foes(sim)
	var prey := foes[1]
	prey.hp = 5000
	var events := _cast(sim)
	t.check(_stepped(events, "takeover").size() == 1 and prey.team == BattleSim.Team.PLAYER and not _foes(sim).has(prey)
		and not sim.living(BattleSim.Team.PLAYER).has(prey), "the weakest fights for you, not as a hero")
	sim.gain_mana(prey, 999)
	var damage: int = unit.stats["damage"]
	prey.stun_ticks = 0
	prey.attack_range = 20
	events = _steps(sim, 2.0)
	t.check(unit.stats["damage"] > damage and _of(events, "attack").any(
		func(e: Dictionary) -> bool: return e["unit"] == prey.id), "its hits count for the caster")
	var hp := prey.hp
	var dealt: int = unit.stats["damage"]
	sim.lose_hp(prey, 10, "Burn", unit)
	t.check(prey.hp == hp - 10 and unit.stats["damage"] == dealt + 10, "statuses of heroes still count")
	events = _steps(sim, 3.0)
	t.check(_stepped(events, "release").size() == 1 and prey.team == BattleSim.Team.ENEMY and _foes(sim).has(prey)
		and not prey.summoned and unit.target != prey, "given back")
	# Dying while taken over.
	sim = _fight(["gravemind_unit"], "hydra_drive")
	unit = sim.units[0]
	prey = _foes(sim)[1]
	prey.hp = 5000
	_cast(sim)
	var kills: int = unit.stats["kills"]
	sim.deal_damage(_foes(sim)[0], prey, HIGH_HP * 2)
	t.check(not prey.is_alive() and prey.team == BattleSim.Team.ENEMY and unit.stats["kills"] == kills + 1
		and sim.revive(BattleSim.Team.PLAYER, 30) == null, "a dead one is a dead enemy, the kill is the caster's")
	# Only taken-over enemies left.
	sim = _fight(["gravemind_unit"], "hydra_drive")
	foes = _foes(sim)
	foes[1].hp = 5000
	_cast(sim)
	for foe in _foes(sim):
		sim.lose_hp(foe, HIGH_HP * 2, "Burn")
	t.check(sim.finished and sim.winner == "player", "the fight is won")
	# Only a boss.
	sim = _fight(["gravemind_unit"], "hydra_drive")
	foes = _foes(sim)
	for i in range(1, foes.size()):
		sim.lose_hp(foes[i], HIGH_HP * 2, "Burn")
	foes[0].is_boss = true
	foes[0].stun_ticks = 0
	events = _cast(sim)
	t.check(_stepped(events, "stun").size() == 1 and foes[0].team == BattleSim.Team.ENEMY and foes[0].stun_ticks == 13,
		"a boss is stunned a quarter turn: %d" % foes[0].stun_ticks)


func _test_blink() -> void:
	var sim := _fight(["voltstrider"], "hydra_drive")
	var unit := sim.units[0]
	var cell := unit.cell
	var events := _cast(sim)
	var blinks := _stepped(events, "blink")
	t.check(blinks.size() == mini(4, _foes(sim).size()) and blinks[0]["cells"][0] == cell, "one blink per target")
	t.check(_stepped(events, "home").size() == 1 and unit.cell == cell and unit.block > 0 and _of(events, "move").is_empty(),
		"back on its cell with block")


func _test_mech_determinism() -> void:
	for id: StringName in FusionMech.IDS:
		var logs: Array[String] = []
		for i in 2:
			var sim := _fight([String(id), "briarwyn"], "hydra_drive", [], "imp_legion", false)
			sim.units[0].max_mana = 10
			var log: Array = []
			log.append_array(sim.start())
			var cast := false
			while not sim.finished and sim.tick < 600:
				var events: Array[Dictionary] = t.step(sim)
				cast = cast or not _of(events, "fusion").is_empty()
				log.append_array(events)
				if not _one_per_cell(sim):
					log.append("stacked")
			t.check(cast and not log.has("stacked"), "%s casts in a real fight, one per cell" % id)
			logs.append(str(log))
		t.check(logs[0] == logs[1], "%s is deterministic" % id)
