extends SceneTree
# Every relic in the same fights with and without it. N, SHARD (of 4), ONLY, SOLO, SET
const NEEDS := {"static_overgrowth": ["element:5", "element:2"], "steam_engine_core": ["element:3", "element:1"], "thermal_superconductor": ["element:3", "element:5"]}
const LEVELS := [[1, 2, 10, 3], [2, 3, 10, 4], [3, 3, 9, 4]] # act, level, floor, heroes
var lib
var heroes := []
var skills := []
var plain := {} # fights without a relic, shared by relics with the same team
var encs := []
var CI = load("res://scripts/data/card_instance.gd")
var BS = load("res://scripts/battle/battle_sim.gd")
var RR = load("res://scripts/battle/relic_rules.gd")
func _initialize():
	lib = load("res://scripts/data/content_library.gd").new(); lib.load_all()
	for kv in OS.get_environment("SET").split(",", false): lib.rules.set(kv.get_slice("=", 0), float(kv.get_slice("=", 1)))
	for c in lib.active_cards():
		if c.kind == 0: heroes.append(c)
		elif c.kind == 5: skills.append(c)
	heroes.sort_custom(func(a, b): return String(a.id) < String(b.id))
	skills.sort_custom(func(a, b): return String(a.id) < String(b.id))
	for e in lib.encounters.values(): encs.append(e)
	encs.sort_custom(func(a, b): return String(a.id) < String(b.id))
	var all: Array = lib.relics.values()
	BS.relic_pool.assign(all)
	all.sort_custom(func(a, b): return String(a.id) < String(b.id))
	var only := OS.get_environment("ONLY").split(",", false)
	var solo := OS.get_environment("SOLO") == "1"
	var shard := int(OS.get_environment("SHARD"))
	for i in all.size():
		var r: RelicData = all[i]
		if i % 4 != shard or (only.size() and not String(r.id) in only) or (solo and r.needs_heroes): continue
		var n := int(OS.get_environment("N")); var d := []; var won := 0; var lost := 0; var base := 0
		for k in n:
			var a: float = without(r, k, solo); var b: float = fight(r, k, true, solo)
			d.append(b - a); base += int(a > 0)
			if a <= 0 and b > 0: won += 1
			if a > 0 and b <= 0: lost += 1
		var mean := 0.0; for x in d: mean += x / n
		var dev := 0.0; for x in d: dev += (x - mean) * (x - mean) / n
		print("R %s %d %.3f %.3f %d %d %d" % [r.id, r.rarity, mean, sqrt(dev / n), 100 * base / n, 100 * won / n, 100 * lost / n])
	quit()
func without(r: RelicData, k: int, solo: bool) -> float:
	var special: bool = NEEDS.has(String(r.id)) or String(r.id) in ["pacifists_vow", "flanking_beacon", "purist_manifesto", "monochrome_engine", "forced_fusion_core", "lonely_wolf_chip", "domino_chassis"]
	var key := String(r.id) if special and not solo else ""
	for e in r.effects: if e is RuleRelicEffect and not solo: key += e.needs
	key += " %d" % k
	if not plain.has(key): plain[key] = fight(r, k, false, solo)
	return plain[key]
func fight(r: RelicData, k: int, on: bool, solo: bool) -> float:
	var rng := RandomNumberGenerator.new(); rng.seed = k * 7919 + 17
	var lvl: Array = LEVELS[k % 3]; var act: int = lvl[0]
	var rule = null
	for e in r.effects: if e is RuleRelicEffect: rule = e
	var id := String(r.id)
	var team := []
	if not solo:
		var wanted := Array(NEEDS.get(id, rule.needs.split("|", false) if rule else []))
		if wanted.size() == 1 and id != "pacifists_vow": wanted.append(wanted[0])
		var pool := heroes.duplicate(); var picks := []
		var mono: int = rng.randi_range(1, 5)
		for j in lvl[3]:
			var fit := pool
			if id == "monochrome_engine": fit = pool.filter(func(c): return c.element == mono)
			elif j < wanted.size() and wanted[j] != "merged":
				fit = pool.filter(func(c): var t = CI.new(c, 1); t.origin = c.unit.hero_type; return RR.fits(t, wanted[j]))
			var c = fit[rng.randi() % fit.size()]; pool.erase(c)
			var inst = CI.new(c, lvl[1]); inst.origin = c.unit.hero_type; inst.scars = 2
			# From act 2 on (or when the relic asks for it) the first two heroes are merged ones.
			var merge: bool = ("merged" in wanted and j < 2) or (act > 1 and j < act - 1 and not id in ["purist_manifesto", "monochrome_engine", "forced_fusion_core"])
			if merge:
				var others := pool.filter(func(o): return o.unit.hero_type != c.unit.hero_type)
				var o = others[rng.randi() % others.size()]; pool.erase(o); inst.part = o; inst.part_level = lvl[1]; inst.origin = 3
			for s in act: inst.items.append(CI.new(skills[rng.randi() % skills.size()], act))
			picks.append(inst)
		for inst in picks:
			var row: int = {0: 5, 1: 7, 2: 9}[inst.data.unit.preferred_zone]
			if id == "flanking_beacon" and inst.data.unit.unit_class == 0: row = 7
			var cell := Vector2i(-1, -1)
			for y in [row, row - 1, 7, 6, 8]:
				for x in ([1, 3, 5] if id == "lonely_wolf_chip" else [3, 2, 4, 1, 5]):
					if cell.x < 0 and y >= 5 and not team.any(func(t): return t["cell"] == Vector2i(x, y)): cell = Vector2i(x, y)
			team.append({"card": inst, "cell": cell})
		if id == "domino_chassis": # pairs behind each other
			for j in team.size(): team[j]["cell"] = Vector2i(2 + j / 2, 5 + j % 2)
	var you = CI.new(heroes[0], 1) if solo else null
	if solo:
		you = CI.new(null, 1); you.is_you = true
		for s in 1 + act: you.items.append(CI.new(skills[rng.randi() % skills.size()], act))
	var list: Array[RelicData] = []; var stacks := {}
	if on:
		list.append(r)
		if rule and rule.growth != 0: stacks[r.id] = int(ceil(rule.max_stacks / 2.0))
	var fits_act := encs.filter(func(e): return e.kind == [1, 0, 0, 2][k % 4] and e.min_act <= act)
	var sim = BS.new(lib.rules, 50, 50, team, fits_act[rng.randi() % fits_act.size()], lvl[2] - (5 if solo else 0), list, rng.randi(), act, you, stacks)
	var foes = sim.units.filter(func(u): return u.team == 1); var fhp := 0.0
	for f in foes: fhp += f.max_hp
	sim.start()
	while not sim.finished and (solo or sim.living(0).size() > 0):
		sim.end_turn()
		sim.step()
	if sim.winner == "player":
		if solo: return float(sim.commander.hp) / sim.commander.max_hp
		var left := 0.0
		for u in sim.units: if u.team == 0 and not u.is_commander: left += maxf(float(u.hp) / u.max_hp, 0) / team.size()
		return left
	var alive := 0.0
	for f in foes: alive += maxi(f.hp, 0)
	return -alive / fhp
