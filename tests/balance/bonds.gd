extends SceneTree
# What the hearts of each hero with BondData add: the same random teams of 4, encounters and seeds with no
# hearts, Trust, Close, and love with the bond card played. Each column is the change in margin of that step;
# "you" = change in your HP (% of max) of the same step, which the margin does not count.
# The test plays no hand, so Shared Flame gets an empty card every 4 s after the cast (about what a run plays).
# PART/PARTS split the heroes, N fights per hero, ONLY=id,id, LOVE=1 only the love step (twice as fast).
const BondPlay := preload("res://tests/balance/bond_play.gd")
var hearts_of := [4, 6] if OS.get_environment("LOVE") == "1" else [0, 2, 4, 6]
var lib
const CELLS := {0: [Vector2i(3, 6), Vector2i(2, 6), Vector2i(4, 6), Vector2i(1, 6)], 1: [Vector2i(3, 7), Vector2i(2, 7), Vector2i(4, 7), Vector2i(1, 7)],
	2: [Vector2i(3, 8), Vector2i(2, 8), Vector2i(4, 8), Vector2i(1, 8)]}
const SETUPS := [[2, 1, 8], [3, 2, 14], [3, 2, 20]] # level, act, floor
func _initialize():
	lib = load("res://scripts/data/content_library.gd").new(); lib.load_all()
	lib.rules.hearts_enabled = true
	var part := int(OS.get_environment("PART")); var parts := maxi(int(OS.get_environment("PARTS")), 1)
	var heroes := []; var encs := []
	for c in lib.cards.values(): if c.kind == 0: heroes.append(c)
	heroes.sort_custom(func(a, b): return String(a.id) < String(b.id))
	for e in lib.encounters.values(): encs.append(e)
	encs.sort_custom(func(a, b): return String(a.id) < String(b.id))
	var entries := heroes.filter(func(c): return BondData.of(c.unit) != null)
	var n := int(OS.get_environment("N")) if OS.get_environment("N") != "" else 300
	for i in entries.size():
		var id := String(entries[i].unit.id)
		if i % parts != part or (OS.get_environment("ONLY") != "" and not id in OS.get_environment("ONLY").split(",")): continue
		var steps := hearts_of.size() - 1
		var sum := [0.0, 0.0, 0.0]; var square := [0.0, 0.0, 0.0]; var you := [0.0, 0.0, 0.0]; var wins := [0, 0, 0, 0]; var cast := 0
		for s in n:
			var res := []
			for hearts in hearts_of: res.append(fight(entries[i], hearts, heroes, encs, s))
			for k in res.size(): wins[k] += int(res[k][0] > 0.0)
			cast += int(res[steps][2])
			for k in steps:
				var d: float = res[k + 1][0] - res[k][0]
				sum[k] += d; square[k] += d * d; you[k] += res[k + 1][1] - res[k][1]
		var text := "%-12s" % id
		for k in steps:
			var mean: float = sum[k] / n
			text += " %s %+.3f +-%.3f (you %+.1f)" % [["trust", "close", "love"][k + 3 - steps], mean, sqrt(maxf(square[k] / n - mean * mean, 0.0) / n), 100.0 * you[k] / n]
		print("%s cast %d%% win %s%%" % [text, 100 * cast / n, "/".join(wins.slice(0, steps + 1).map(func(w): return str(100 * w / n)))])
	quit()
## [margin from -1 (lost, enemies unhurt) to 1 (won, heroes unhurt), your HP share, bond card played].
func fight(hero, hearts: int, heroes: Array, encs: Array, s: int) -> Array:
	var rng := RandomNumberGenerator.new(); rng.seed = 7919 * (s + 1)
	var setup: Array = SETUPS[s % SETUPS.size()]
	var fitting := encs.filter(func(e): return e.min_act <= setup[1])
	var pool := heroes.duplicate(); var team := []; var cells := CELLS.duplicate(true)
	for k in 4:
		var c = hero if k == 0 else pool[rng.randi() % pool.size()]
		pool.erase(c)
		var card := CardInstance.new(c, setup[0])
		if k == 0: card.bond = hearts
		team.append({"card": card, "cell": cells[c.unit.preferred_zone].pop_front()})
	var none: Array[RelicData] = []
	var enc = fitting[rng.randi() % fitting.size()]
	var sim = BattleSim.new(lib.rules, 50, 50, team, enc, setup[2], none, rng.randi(), setup[1])
	var love: CardInstance = null
	if hearts >= BondData.LOVE:
		var data := CardData.new()
		data.id = StringName("bond_%s" % hero.unit.id)
		data.kind = CardData.Kind.PLAYER
		data.element = hero.unit.element
		var effect := BondEffect.new()
		effect.bond_id = hero.unit.id
		data.effects.append(effect)
		love = CardInstance.new(data)
	var foes = sim.units.filter(func(u): return u.team == 1); var full := 0.0
	for f in foes: full += f.max_hp
	sim.start()
	var cast := false
	var blank := CardData.new(); blank.id = &"blank"; blank.kind = CardData.Kind.SPELL
	var next_card := 0
	var margin = null # taken when the last hero falls, as in fusion.gd; You fight on for "you"
	while not sim.finished:
		if margin == null and sim.living(0).is_empty():
			margin = -foes.reduce(func(sum, f): return sum + maxi(f.hp, 0), 0) / full
		if love != null and not cast and sim.planning and sim.bond_ready() and BondPlay.moment(sim, hero.unit.id):
			sim.play_spell(love); cast = true; next_card = sim.tick + 40
		if cast and sim.planning and hero.unit.id == &"emberroot" and sim.tick >= next_card and not sim.finished:
			sim.play_spell(CardInstance.new(blank)); next_card += 40
		if not sim.finished:
			sim.end_turn()
			sim.step()
	var you: float = maxf(float(sim.commander.hp) / sim.commander.max_hp, 0.0)
	var left := 0.0
	if margin != null: return [margin, you, cast]
	if sim.winner == "player":
		for u in sim.units: if u.team == 0 and u.card != null: left += maxf(float(u.hp) / u.max_hp, 0) / team.size()
		return [maxf(left, 0.001), you, cast]
	for f in foes: left += maxi(f.hp, 0)
	return [-left / full, you, cast]
