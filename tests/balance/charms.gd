extends "res://tests/balance/runs.gd"
# Every charm in the same bot fights (with cards) with and without it. Run through charms.py.
# N = fights per act, PART of PARTS, ONLY = ids, SET.
const LEVELS := [[1, 2, 7, 3], [2, 3, 7, 4], [3, 3, 7, 4]] # act, level, floor, heroes
# The charms next to the tested one: two plain +0.2 of the script's own, so tuning data/ does not move the baseline.
const BASE: Array[float] = [2.0, 3.0] # charge seconds
func go():
	await process_frame
	run = root.get_node("RunState"); db = root.get_node("CardDB")
	for kv in OS.get_environment("SET").split(",", false): db.rules.set(kv.get_slice("=", 0), float(kv.get_slice("=", 1)))
	if not db.rules.charms_enabled:
		print("Charms are off (rules.charms_enabled); run with SET=charms_enabled=1.")
		quit()
		return
	var all: Array = db.all_charms().duplicate()
	all.sort_custom(func(a, b): return String(a.id) < String(b.id))
	var only := OS.get_environment("ONLY").split(",", false)
	var parts := maxi(int(OS.get_environment("PARTS")), 1)
	var part := int(OS.get_environment("PART"))
	OS.set_environment("PARTS", "") # runs.gd reads it as its own switch
	OS.set_environment("MERGE", "0") # the teams here are merged by hand
	var cache := {}
	var i := -1
	for c: CharmData in all:
		if only.size() and not String(c.id) in only: continue
		i += 1
		if i % parts != part: continue
		for act in [1, 2, 3]:
			var n := int(OS.get_environment("N"))
			var sum := 0.0; var square := 0.0; var wins := 0; var seconds := 0.0
			for k in n:
				var key := "%s %s %s %s %d %d" % [c.condition, c.for_class, c.window == &"detonate", c.special == &"repeat", act, k]
				if not cache.has(key): cache[key] = trial(c, act, k, false)
				var with: Array = trial(c, act, k, true)
				var d: float = with[0] - cache[key][0]
				sum += d; square += d * d; seconds += cache[key][1]; wins += int(cache[key][0] > 0.0)
			print("C %s %d %d %.4f %.4f %d %.1f" % [c.id, c.rarity, act, sum / n, sqrt(maxf(square / n - pow(sum / n, 2), 0) / n), 100 * wins / n, seconds / n])
	quit()
# One fight of a team that fits the condition of `c`: [margin, seconds]. Margin = share of the
# team's HP left after a win, minus the share of the enemy's HP left after a loss.
func trial(c: CharmData, act: int, k: int, on: bool) -> Array:
	var rng_k := RandomNumberGenerator.new(); rng_k.seed = k * 7919 + act * 101 + 17
	var cls := c.for_class if c.for_class != &"" else StringName(["warrior", "mage"][k % 2])
	run.start_run(db.get_class_data(cls), 1000 + k * 13 + act)
	var lvl: Array = LEVELS[act - 1]
	run.act = act
	run.gold = 50 + 50 * act # for Greedy Charm
	run.bosses_beaten = 0
	for a in act - 1: run.bosses_beaten += run.rules.bosses_per_act[a]
	run.deck.clear(); run.board.clear(); run.charm_offer.clear(); run.charms.clear()
	var heroes: Array = []; var skills: Array = []; var spells: Array = []
	for card in db.all_cards():
		if card.kind == CardData.Kind.HERO: heroes.append(card)
		elif card.kind == CardData.Kind.SKILL: skills.append(card)
		# The bot detonates from x2.5 and so throws charm Mult away: Detonates only for the charm about them.
		elif card.is_combat_card() and card.is_castable() and (c.window == &"detonate" or card.combo_type != CardData.ComboType.DETONATE): spells.append(card)
	var merged := 2 if c.condition == &"merged" else (0 if c.condition == &"unmerged" else act - 1)
	var count: int = maxi(lvl[3], 3) if c.condition in [&"front", &"unmerged"] else lvl[3]
	var element := 1 + rng_k.randi() % 6
	var pool := heroes.duplicate()
	if c.condition == &"mono":
		var groups := {}
		for h in heroes: groups.get_or_add(h.element, []).append(h)
		var big: Array = groups.values().filter(func(g): return g.size() >= 2)
		pool = big[rng_k.randi() % big.size()].duplicate()
		count = mini(count, pool.size())
	for j in count:
		if pool.is_empty(): break
		var fit := pool
		if c.condition == &"front" and j < 3: fit = pool.filter(func(h): return h.unit.preferred_zone == UnitData.Zone.FRONT)
		if fit.is_empty(): fit = pool
		var h: CardData = fit[rng_k.randi() % fit.size()]; pool.erase(h)
		var inst := CardInstance.new(h, lvl[1]); inst.origin = run.offered_origin(h); inst.wound = 0.0
		if j < merged:
			var others: Array = heroes.filter(func(x): return x != h and not run.deck.any(func(d): return d.data == x or d.part == x))
			if c.condition == &"front": others = others.filter(func(h): return h.unit.preferred_zone != UnitData.Zone.FRONT)
			var other: CardData = others[rng_k.randi() % others.size()]; pool.erase(other)
			inst.part = other; inst.part_level = lvl[1]; inst.origin = 3
		for s in act: inst.items.append(CardInstance.new(skills[rng_k.randi() % skills.size()], act))
		run.deck.append(inst)
		var done := false
		for y in [[5, 6], [7], [8, 9]][h.unit.preferred_zone] + [6, 7, 8, 9, 5]:
			for x in [3, 2, 4, 1, 5, 0, 6]:
				if not done: done = run.place_hero(inst, Vector2i(x, y))
	for j in 14:
		var card: CardData = spells[rng_k.randi() % spells.size()]
		run.deck.append(CardInstance.new(card, act))
	for seconds in BASE:
		var plain := CharmData.new()
		plain.id = StringName("plain%d" % int(seconds)); plain.charge_seconds = seconds; plain.add = 0.2
		run.add_charm(plain)
	if c.special == &"repeat": # Mirror needs something worth setting off again: a x1.3 next to it.
		var strong := CharmData.new()
		strong.id = &"plain_x"; strong.charge_seconds = 3.0; strong.times = 1.3; strong.rarity = CardData.Rarity.EPIC
		run.add_charm(strong)
	if on: run.add_charm(c)
	order_charms()
	var kind: int = [1, 0, 0, 2][k % 4]
	var fits: Array = db.encounters_for(kind, 99, act)
	for n in run.map.size():
		if run.map[n].floor_index == lvl[2] - 1: run.current_node = n; break
	run.map[run.current_node].encounter = fits[rng_k.randi() % fits.size()]
	fight({})
	var team := 0.0; var size := 0; var alive := 0.0; var total := 0.0
	for u in last_sim.units:
		if u.team == 0 and not u.is_commander and u.card != null: team += maxf(float(u.hp) / u.max_hp, 0); size += 1
		if u.team == 1: total += u.max_hp; alive += maxi(u.hp, 0)
	var margin: float = team / maxi(size, 1) if last_sim.winner == "player" else -alive / total
	return [margin, last_sim.tick / 10.0]
