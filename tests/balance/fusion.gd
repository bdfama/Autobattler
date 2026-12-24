extends SceneTree
# What each fusion skill and each rule perk adds: the same random teams of 4, encounters and seeds with
# and without it. Skills: a merged hero with and without the fusion skill in its cycle. Perks: the first
# hero with and without the perk. PART/PARTS split the list, N fights per entry, ONLY=id,id.
var lib
const CELLS := {0: [Vector2i(3, 6), Vector2i(2, 6), Vector2i(4, 6), Vector2i(1, 6)], 1: [Vector2i(3, 7), Vector2i(2, 7), Vector2i(4, 7), Vector2i(1, 7)],
	2: [Vector2i(3, 8), Vector2i(2, 8), Vector2i(4, 8), Vector2i(1, 8)]}
const SETUPS := [[2, 1, 8], [3, 2, 14], [3, 2, 20]] # level, act, floor
func _initialize():
	lib = load("res://scripts/data/content_library.gd").new(); lib.load_all()
	var part := int(OS.get_environment("PART")); var parts := maxi(int(OS.get_environment("PARTS")), 1)
	var heroes := []; var encs := []
	for c in lib.active_cards(): if c.kind == 0: heroes.append(c)
	heroes.sort_custom(func(a, b): return String(a.id) < String(b.id))
	for e in lib.encounters.values(): encs.append(e)
	encs.sort_custom(func(a, b): return String(a.id) < String(b.id))
	var entries := []
	for c in heroes: if FusionSkillData.of(c.unit) != null: entries.append(["skill", c])
	var perks: Array = lib.perks.values().filter(func(p): return p.rule != &"")
	perks.sort_custom(func(a, b): return String(a.id) < String(b.id))
	for p in perks: entries.append(["perk", p])
	var n := int(OS.get_environment("N")) if OS.get_environment("N") != "" else 300
	for i in entries.size():
		var id := String(entries[i][1].id if entries[i][0] == "perk" else entries[i][1].unit.id)
		if i % parts != part or (OS.get_environment("ONLY") != "" and not id in OS.get_environment("ONLY").split(",")): continue
		var sum := 0.0; var square := 0.0; var base := 0.0; var wins := [0, 0]
		for s in n:
			var a := fight(entries[i], false, heroes, encs, s); var b := fight(entries[i], true, heroes, encs, s)
			sum += b - a; square += (b - a) * (b - a); base += a
			wins[0] += int(a > 0.0); wins[1] += int(b > 0.0)
		var mean := sum / n
		print("%s %-14s %+.3f +-%.3f base %+.2f win %d -> %d%%" % [entries[i][0], id, mean,
			sqrt(maxf(square / n - mean * mean, 0.0) / n), base / n, 100 * wins[0] / n, 100 * wins[1] / n])
	quit()
## Result from -1 (lost, enemies unhurt) to 1 (won, heroes unhurt).
func fight(entry: Array, with: bool, heroes: Array, encs: Array, s: int) -> float:
	var rng := RandomNumberGenerator.new(); rng.seed = 7919 * (s + 1)
	var setup: Array = SETUPS[s % SETUPS.size()]
	var fitting := encs.filter(func(e): return e.min_act <= setup[1])
	var pool := heroes.duplicate(); var team := []; var cells := CELLS.duplicate(true)
	for k in 4:
		var c = entry[1] if k == 0 and entry[0] == "skill" else pool[rng.randi() % pool.size()]
		pool.erase(c)
		var card := CardInstance.new(c, setup[0])
		if k == 0 and entry[0] == "skill":
			var others := pool.filter(func(o): return o.unit.hero_type != c.unit.hero_type)
			card.part = others[rng.randi() % others.size()]
			card.part_level = setup[0] - 1
			card.origin = CardInstance.Origin.HYBRID
			pool.erase(card.part)
		elif k == 0 and with:
			card.perks.append(entry[1])
		team.append({"card": card, "cell": cells[c.unit.preferred_zone].pop_front()})
	var none: Array[RelicData] = []
	var enc = fitting[rng.randi() % fitting.size()]
	var sim = BattleSim.new(lib.rules, 50, 50, team, enc, setup[2], none, rng.randi(), setup[1])
	if entry[0] == "skill" and not with:
		for u in sim.units:
			if u.team == 0 and not u.hero_skills.is_empty() and u.hero_skills[0].has("fusion"):
				u.hero_skills.remove_at(0)
	var foes = sim.units.filter(func(u): return u.team == 1); var full := 0.0
	for f in foes: full += f.max_hp
	sim.start()
	while not sim.finished and sim.living(0).size() > 0:
		sim.end_turn()
		sim.step()
	var left := 0.0
	if sim.winner == "player":
		for u in sim.units: if u.team == 0 and u.card != null: left += maxf(float(u.hp) / u.max_hp, 0) / team.size()
		return maxf(left, 0.001)
	for f in foes: left += maxi(f.hp, 0)
	return -left / full
