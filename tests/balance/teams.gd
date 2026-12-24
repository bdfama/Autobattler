extends SceneTree
# MODE hero|pair, LV, ACT, FLOOR, N, SEED
var lib
func _initialize():
	lib = load("res://scripts/data/content_library.gd").new(); lib.load_all()
	for kv in OS.get_environment("SET").split(",", false): lib.rules.set(kv.get_slice("=", 0), float(kv.get_slice("=", 1)))
	var lv := int(OS.get_environment("LV")); var act := int(OS.get_environment("ACT")); var fl := int(OS.get_environment("FLOOR"))
	var pair := OS.get_environment("MODE") == "pair"
	var rng := RandomNumberGenerator.new(); rng.seed = int(OS.get_environment("SEED")) * 7919 + lv
	var heroes := []; var encs := []
	for c in lib.active_cards(): if c.kind == 0: heroes.append(c)
	heroes.sort_custom(func(a, b): return String(a.id) < String(b.id))
	for e in lib.encounters.values(): if e.kind == 0: encs.append(e)
	var CI = load("res://scripts/data/card_instance.gd"); var BS = load("res://scripts/battle/battle_sim.gd")
	for i in int(OS.get_environment("N")):
		var pool := heroes.duplicate(); var team := []; var names := []
		for k in (3 if pair else 4):
			var c = pool.pop_at(rng.randi() % pool.size()); var inst = CI.new(c, lv); names.append(String(c.id))
			inst.origin = c.unit.hero_type
			if pair:
				var others := pool.filter(func(o): return o.unit.hero_type != c.unit.hero_type)
				var o = others[rng.randi() % others.size()]; pool.erase(o); inst.part = o; inst.part_level = lv; inst.origin = 3; names[-1] += "+" + String(o.id)
			var rows = {0: [5], 1: [7], 2: [9]}[c.unit.preferred_zone]
			var cell := Vector2i(-1, -1)
			for x in [3, 2, 4, 1, 5]:
				if cell.x < 0 and not team.any(func(t): return t["cell"] == Vector2i(x, rows[0])): cell = Vector2i(x, rows[0])
			team.append({"card": inst, "cell": cell})
		var none: Array[RelicData] = []
		var sim = BS.new(lib.rules, 50, 50, team, encs[rng.randi() % encs.size()], fl, none, rng.randi(), act)
		var foes = sim.units.filter(func(u): return u.team == 1); var fhp := 0.0
		for f in foes: fhp += f.max_hp
		sim.start()
		while not sim.finished and sim.living(0).size() > 0:
			sim.end_turn()
			sim.step()
		var left := 0.0; var m := 0.0
		if sim.winner == "player":
			for u in sim.units: if u.team == 0 and not u.is_commander: left += maxf(float(u.hp) / u.max_hp, 0) / team.size()
			m = left
		else:
			for f in foes: left += maxi(f.hp, 0)
			m = -left / fhp
		print("R ", m, " ", sim.tick / 10.0, " ", ",".join(names))
	quit()
