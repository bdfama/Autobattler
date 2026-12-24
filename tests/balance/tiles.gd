extends SceneTree
# What each buff tile adds: the same random teams of 4 and seeds with and without the tile
# under a hero of its zone. PART/PARTS split the tiles, N fights per tile.
var lib
func _initialize():
	lib = load("res://scripts/data/content_library.gd").new(); lib.load_all()
	var part := int(OS.get_environment("PART")); var parts := maxi(int(OS.get_environment("PARTS")), 1)
	var heroes := []; var encs := []
	for c in lib.active_cards(): if c.kind == 0: heroes.append(c)
	heroes.sort_custom(func(a, b): return String(a.id) < String(b.id))
	for e in lib.encounters.values(): if e.kind != 0: encs.append(e)
	encs.sort_custom(func(a, b): return String(a.id) < String(b.id))
	var ids: Array = lib.buff_tiles.keys(); ids.sort()
	for i in ids.size():
		if i % parts != part: continue
		var tile = lib.buff_tiles[ids[i]]
		if OS.get_environment("TILE") != "" and not String(tile.id) in OS.get_environment("TILE").split(","): continue
		var same := 0
		var sum := 0.0; var square := 0.0; var base := 0.0; var wins := [0, 0]
		var n := int(OS.get_environment("N"))
		for s in n:
			var a := fight(null, tile, heroes, encs, s); var b := fight(tile, tile, heroes, encs, s)
			same += int(a == b)
			sum += b - a; square += (b - a) * (b - a); base += a
			wins[0] += int(a > 0.0); wins[1] += int(b > 0.0)
		var mean := sum / n
		print("T%d %s %-24s %+.3f +-%.3f base %+.2f win %d -> %d%% no change in %d%%" % [tile.tier, ["front", "mid", "back"][tile.zone], tile.id, mean,
			sqrt(maxf(square / n - mean * mean, 0.0) / n), base / n, 100 * wins[0] / n, 100 * wins[1] / n, 100 * same / n])
	quit()
## Result from -1 (lost, enemies unhurt) to 1 (won, heroes unhurt).
func fight(tile, zone_of, heroes: Array, encs: Array, s: int) -> float:
	var rng := RandomNumberGenerator.new(); rng.seed = 7919 * (s + 1)
	var setup: Array = [[], [3, 2, 3], [4, 2, 8], [4, 2, 14]][zone_of.tier] # level, act, floor
	var layout := BoardLayout.plain()
	var cells := {0: [Vector2i(3, 6), Vector2i(2, 5), Vector2i(4, 5), Vector2i(1, 5)], 1: [Vector2i(3, 7), Vector2i(2, 7), Vector2i(4, 7), Vector2i(1, 7)],
		2: [Vector2i(3, 8), Vector2i(2, 9), Vector2i(4, 9), Vector2i(1, 9)]}
	if tile != null: layout.tiles[cells[tile.zone][0]] = tile
	var team := []; var pool := heroes.duplicate()
	for k in 4:
		var fits := pool.filter(func(c): return k > 0 or c.unit.preferred_zone == zone_of.zone)
		var c = fits[rng.randi() % fits.size()]; pool.erase(c)
		team.append({"card": CardInstance.new(c, setup[0]), "cell": cells[c.unit.preferred_zone].pop_front()})
	var none: Array[RelicData] = []
	var sim = BattleSim.new(lib.rules, 50, 50, team, encs[rng.randi() % encs.size()], setup[2], none, rng.randi(), setup[1], null, {}, layout)
	var foes = sim.units.filter(func(u): return u.team == 1); var full := 0.0
	for f in foes: full += f.max_hp
	sim.start()
	while not sim.finished and sim.living(0).size() > 0:
		sim.end_turn()
		sim.step()
	var left := 0.0
	if sim.winner == "player":
		for u in sim.units: if u.team == 0: left += maxf(float(u.hp) / u.max_hp, 0) / team.size()
		return maxf(left, 0.001)
	for f in foes: left += maxi(f.hp, 0)
	return -left / full
