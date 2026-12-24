extends SceneTree
# Every spell in the same fights with and without one cast of it. N, SHARD (of 4), ONLY, LVL, SET
const LEVELS := [[1, 2, 10], [2, 3, 10], [3, 3, 9]] # act, hero level, floor
var lib
var heroes := []
var skills := []
var encs := []
var plain := {} # fight index -> margin without a cast
var CI = load("res://scripts/data/card_instance.gd")
var BS = load("res://scripts/battle/battle_sim.gd")
func _initialize():
	lib = load("res://scripts/data/content_library.gd").new(); lib.load_all()
	for kv in OS.get_environment("SET").split(",", false): lib.rules.set(kv.get_slice("=", 0), float(kv.get_slice("=", 1)))
	var spells := []
	for c in lib.active_cards():
		if c.kind == 0: heroes.append(c)
		elif c.kind == 5: skills.append(c)
		elif c.kind == 1 or (c.kind == 3 and c.id != &"focus"): spells.append(c) # focus only gives energy
	for list in [heroes, skills, spells]: list.sort_custom(func(a, b): return String(a.id) < String(b.id))
	for e in lib.encounters.values(): encs.append(e)
	encs.sort_custom(func(a, b): return String(a.id) < String(b.id))
	var only := OS.get_environment("ONLY").split(",", false)
	var shard := int(OS.get_environment("SHARD"))
	var level := maxi(int(OS.get_environment("LVL")), 1)
	var n := int(OS.get_environment("N"))
	for i in spells.size():
		var c = spells[i]
		if i % 4 != shard or (only.size() and not String(c.id) in only): continue
		var d := []; var casts := 0
		for k in n:
			if not plain.has(k): plain[k] = fight(null, k, level)[0]
			var r := fight(c, k, level)
			if r[1]: casts += 1; d.append(r[0] - plain[k])
		var mean := 0.0; for x in d: mean += x / d.size()
		var dev := 0.0; for x in d: dev += (x - mean) * (x - mean) / d.size()
		var cost := maxi(c.cost, 1)
		print("S %s %d %d %d %.4f %.4f %d" % [c.id, c.spell_group, c.rarity, c.cost, mean / cost, sqrt(dev / maxi(d.size(), 1)) / cost, 100 * casts / n])
	var won := 0; for k in plain: won += int(plain[k] > 0)
	if plain.size(): print("BASE %d" % (100 * won / plain.size()))
	quit()
# Is this a good moment for the card? Heals wait for a hero under 60%, revives for a death.
func ready(c, sim) -> bool:
	var t: int = sim.tick
	var revive := false; var heal: bool = c.spell_group == 2 or c.id in [&"healing_potion", &"mending_light"]
	var drain := false
	for e in c.effects: # finishers wait for a low enemy
		if e is DamageEffect and e.execute_bonus > 0 and t < 150: return sim.living(1).any(func(u): return u.hp * 100 < e.execute_below * u.max_hp)
	for e in c.effects:
		if e is ReviveEffect: revive = true
		if (e is ManaEffect and (e.amount < 0 or e.empty)) or (e is ApplyStatusEffect and e.status == BattleUnit.Status.SILENCE): drain = true
	var side: Array = sim.units.filter(func(u): return u.team == 0 and not u.is_commander)
	if revive:
		if side.any(func(u): return not u.is_alive()): return true
		return side.any(func(u): return u.is_alive() and u.hp < 0.3 * u.max_hp)
	if heal: return t >= 10 and side.any(func(u): return u.is_alive() and u.hp < 0.6 * u.max_hp)
	if drain: return t >= 60 or (t >= 20 and sim.living(1).any(func(u): return u.max_mana > 0 and u.mana >= 0.6 * u.max_mana))
	if c.spell_group == 3 or c.id in [&"war_cry", &"barrier", &"second_skin", &"spiked_armor"]: return t >= 20
	return t >= 30
# [margin, was the card cast]
func fight(card, k: int, level: int) -> Array:
	var rng := RandomNumberGenerator.new(); rng.seed = k * 7919 + 17
	var lvl: Array = LEVELS[k % 3]; var act: int = lvl[0]
	var pool := heroes.duplicate(); var team := []
	for j in 4:
		var c = pool[rng.randi() % pool.size()]; pool.erase(c)
		var inst = CI.new(c, lvl[1]); inst.origin = c.unit.hero_type; inst.scars = 2
		if act > 1 and j < act - 1:
			var others := pool.filter(func(o): return o.unit.hero_type != c.unit.hero_type)
			var o = others[rng.randi() % others.size()]; pool.erase(o); inst.part = o; inst.part_level = lvl[1]; inst.origin = 3
		for s in act: inst.items.append(CI.new(skills[rng.randi() % skills.size()], act))
		inst.wound = rng.randf_range(0.0, 0.35) # wounds carry over in a run
		var row: int = {0: 5, 1: 7, 2: 9}[inst.data.unit.preferred_zone]
		var cell := Vector2i(-1, -1)
		for y in [row, row - 1, 7, 6, 8]:
			for x in [3, 2, 4, 1, 5]:
				if cell.x < 0 and y >= 5 and not team.any(func(t): return t["cell"] == Vector2i(x, y)): cell = Vector2i(x, y)
		team.append({"card": inst, "cell": cell})
	var fits_act := encs.filter(func(e): return e.kind == [1, 0, 0, 2][k % 4] and e.min_act <= act)
	var none: Array[RelicData] = []
	var sim = BS.new(lib.rules, 50, 50, team, fits_act[rng.randi() % fits_act.size()], lvl[2], none, rng.randi(), act, null, {})
	var foes = sim.units.filter(func(u): return u.team == 1); var fhp := 0.0
	for f in foes: fhp += f.max_hp
	sim.start()
	var cast := false
	while not sim.finished and sim.living(0).size() > 0:
		if card != null and not cast and sim.planning and ready(card, sim):
			var focus = null # player cards go on the front hero
			if card.kind == 3:
				for u in sim.living(0):
					if not u.is_commander and (focus == null or u.cell.y < focus.cell.y): focus = u
			sim.play_spell(CI.new(card, level), focus); cast = true
			if sim.finished: break
		sim.end_turn()
		sim.step()
	if sim.winner == "player":
		var left := 0.0
		for u in sim.units: if u.team == 0 and not u.is_commander: left += maxf(float(u.hp) / u.max_hp, 0) / team.size()
		return [left, cast]
	var alive := 0.0
	for f in foes: alive += maxi(f.hp, 0)
	return [-alive / fhp, cast]
