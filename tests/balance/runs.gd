extends SceneTree
var run: Node
var db: Node
const BondPlay := preload("res://tests/balance/bond_play.gd")
var talk_chance := int(OS.get_environment("TALK")) # % of fitting answers; 0 = never talks
var talk_rng := RandomNumberGenerator.new() # its own, so TALK=0 plays the same runs
var casts := 0
var rerolls := 0
var packs := 0
func _initialize(): go.call_deferred()
func fight(stat: Dictionary) -> String:
	var enc = run.current_encounter()
	var energy: int = run.energy_per_fight()
	var used := {}
	var solo := OS.get_environment("SOLO") == "1"
	if not solo and OS.get_environment("MERGE") != "0":
		var again := true
		while again and run.heroes().size() > 3:
			again = false
			for a in run.heroes():
				for b in run.heroes():
					if not again and run.can_merge_heroes(a, b) and a.level >= b.level: run.merge_heroes(a, b); again = true
			while run.has_pending_level_up(): run.choose_perk(0)
	if run.bag().size() > 3:
		var bg: Array = run.bag()
		if run.can_fuse_skills(bg[0], bg[1]): run.fuse_skills(bg[0], bg[1])
		while run.has_pending_level_up(): run.choose_perk(0)
	run.settle_board()
	var layout = run.board_layout() if OS.get_environment("PLAIN") != "1" else null
	for cell in (layout.tiles if layout != null else {}): # heroes keep their cells: step onto a new tile of your zone
		for from in run.board.keys():
			if not run.board.has(cell) and not layout.tiles.has(from) and run.board[from].data.unit.preferred_zone == layout.tiles[cell].zone:
				run.move_hero(from, cell)
	for h in ([] if solo else run.bench()):
		if h.get_cost() <= energy and run.board.size() < 12:
			var rows := {0: [5, 6], 1: [7], 2: [8, 9]}
			var done := false
			for cell in (layout.tiles if layout != null else {}): # a free buff tile of its zone first
				if not done and layout.tiles[cell].zone == h.data.unit.preferred_zone and not run.board.has(cell):
					done = run.place_hero(h, cell)
			for y in rows[h.data.unit.preferred_zone] + [6, 7, 8, 9, 5]:
				if done: break
				for x in [3, 2, 4, 1, 5, 0, 6]:
					if (layout == null or layout.has_cell(Vector2i(x, y))) and run.place_hero(h, Vector2i(x, y)): done = true; break
				if done: break
			energy -= h.get_cost()
	if solo or OS.get_environment("YOU") == "1":
		for g in run.bag():
			if run.you.has_free_item_slot(): run.equip(g, run.you)
	for g in run.bag():
		for h in run.board.values():
			if h.has_free_item_slot(): run.equip(g, h); break
	var hs := []
	for c in run.board: hs.append({"card": run.board[c], "cell": c})
	var sim = load("res://scripts/battle/battle_sim.gd").new(run.rules, run.hp, run.max_hp, hs, enc, run.floor_number(), run.bonuses(), run.next_battle_seed(), run.act, run.you, run.relic_stacks, layout)
	run.lock_gear()
	var hand: Array = run.draw_hand()
	var ev: Array = sim.start()
	var played := 0
	var love: CardInstance = run.bond_card() if talk_chance > 0 else null
	while not sim.finished:
		for e in ev:
			if e["type"] in ["energy_request", "energy_regen"]: energy = mini(energy + e["amount"], run.rules.max_energy)
			if e["type"] == "add_curse": run.add_curse_card(db.get_card(StringName(e["card_id"])))
		var keep := 0 # energy held back for the bond card
		if love != null and sim.bond_ready():
			keep = love.get_cost()
			if keep <= energy and BondPlay.moment(sim, love.data.effects[0].bond_id):
				energy -= keep; keep = 0; sim.play_spell(love); casts += 1
		for c in hand.duplicate():
			if c.data.is_castable() and c.get_cost() <= energy - keep and (sim.tick > 20 or solo) and not sim.finished:
				energy -= c.get_cost(); hand.erase(c); sim.play_spell(c); run.use_spell(c); played += 1; break
		ev = sim.take_events() if false else sim.step()
	var fallen: Array[CardInstance] = []
	var wounds := {}
	for u in sim.units:
		if u.team == 0 and u.card != null:
			if u.is_alive(): wounds[u.card] = 1.0 - float(u.hp) / u.max_hp
			else: fallen.append(u.card)
	var k := "a%d k%d" % [run.act, enc.kind]
	if not stat.has(k): stat[k] = {"t": [], "w": 0, "n": 0, "p": 0}
	stat[k].t.append(sim.tick / 10.0); stat[k].n += 1; stat[k].p += played
	if sim.winner == "player": stat[k].w += 1
	var next: String = run.finish_battle(sim.winner, sim.commander.hp, fallen, wounds, sim.tick / 10.0)
	if talk_chance == 0: # the old game: no hearts from hard fights either
		for c in run.deck: c.bond = 0
	return next
# Buys offers and relics, one surprise pack (REROLL=0 / PACK=0 turn parts off), and rerolls while KEEP gold (default a relic) is left after it.
func shop():
	var relics: Array[RelicData] = run.random_relics(run.rules.shop_relics)
	var offers: Dictionary = run.shop_offers()
	var pack: StringName = run.shop_pack() if OS.get_environment("PACK") != "0" else &""
	var keep := int(OS.get_environment("KEEP")) if OS.has_environment("KEEP") else int(run.rules.relic_price)
	while true:
		var shown: Array[CardData] = []
		shown.assign(offers["heroes"] + offers["gear"] + offers["cards"])
		for c in shown:
			if val(c) >= 2 and run.spend_gold(c.get_shop_price()): run.acquire(c)
		if OS.get_environment("SHOPRELIC") != "0":
			for r in relics:
				if run.spend_gold(run.rules.relic_price): run.add_relic(r)
		if pack != &"":
			var picks: Array = run.open_pack(pack)
			if picks.size():
				picks.sort_custom(func(a, b): return val(a) > val(b))
				run.acquire(picks[0]); packs += 1; pack = &""
		if OS.get_environment("REROLL") == "0" or run.gold < run.reroll_price() + keep or not run.reroll_shop(): return
		rerolls += 1
		relics = run.random_relics(run.rules.shop_relics, relics)
		offers = run.shop_offers(shown)
func go():
	await process_frame
	run = root.get_node("RunState"); db = root.get_node("CardDB")
	for kv in OS.get_environment("SET").split(",", false):
		db.rules.set(kv.get_slice("=", 0), float(kv.get_slice("=", 1)))
	var loved := [0, 0, 0]; var talks := 0
	var stat := {}; var reached := []; var gold := []; var cls := OS.get_environment("CLS")
	for s in int(OS.get_environment("N")):
		run.start_run(db.get_class_data(StringName(cls)), s + 1 + int(OS.get_environment("SEED")))
		talk_rng.seed = 31 * (s + 1 + int(OS.get_environment("SEED")))
		var had_love := false
		for id in OS.get_environment("RELIC").split(",", false):
			for r in db.all_relics(): if String(r.id) == id: run.add_relic(r)
		while run.active and run.act <= 3:
			var opts: Array = run.available_nodes()
			var hurt := 0.0
			for h in run.heroes(): hurt += h.wound
			hurt /= maxf(run.heroes().size(), 1)
			opts.sort_custom(func(a, b): return score(run.map[a].type, hurt) > score(run.map[b].type, hurt))
			var scr: String = run.enter_node(opts[0])
			if scr == "battle": scr = fight(stat)
			if scr == "reward":
				if run.map[run.current_node].is_battle():
					var elite: bool = run.is_elite_node()
					var cards: Array = run.reward_cards(5 if elite else 4)
					cards.sort_custom(func(a, b): return val(a) > val(b))
					for i in (2 if elite else 1): run.acquire(cards[i])
				if run.tile_offer.size(): # the zone with most heroes
					var most = run.tile_offer[0]
					var in_zone := func(t) -> int: return run.board.values().filter(func(h): return h.data.unit.preferred_zone == t.zone).size()
					for t in run.tile_offer:
						if in_zone.call(t) > in_zone.call(most): most = t
					run.add_buff_tile(most)
				if run.pending_relic_choice:
					var r: Array = run.random_relics(1)
					if r.size(): run.add_relic(r[0])
					run.pending_relic_choice = false
			elif scr == "rest":
				if talk_chance > 0 and talk():
					talks += 1
					if not had_love and run.beloved() != null:
						had_love = true; loved[run.act - 1] += 1
				var miss := 0
				for c in run.deck + run.spent:
					if c.uses_left >= 0: miss += c.max_uses_now() - c.uses_left
				if OS.get_environment("REF") == "1" and hurt < 0.35 and miss >= 6 and &"meditate" in run.rest_options(): run.refill_spells() # meditate
				elif hurt > 0.2 or run.upgradable_spells().is_empty(): run.rest_heal()
				elif &"study" in run.rest_options(): run.upgrade_spell(run.upgradable_spells()[0].data)
			elif scr == "well": run.well_heal()
			elif scr == "shop":
				shop()
			while run.has_pending_level_up(): run.choose_perk(0)
			if run.pending_next_act: run.start_next_act()
		reached.append(run.total_floor()); gold.append(run.gold)
	reached.sort(); gold.sort()
	print(OS.get_environment("SET"), "\n", cls, " floors reached ", reached)
	var n := float(reached.size())
	print("shop end gold mean %.0f median %d, per run rerolls %.2f packs %.2f" % [gold.reduce(func(a, b): return a + b, 0) / n, gold[gold.size() / 2], rerolls / n, packs / n])
	for k in stat:
		var t: Array = stat[k].t; t.sort()
		print("%s n=%d win %d%% median %.0fs p90 %.0fs cards %.1f" % [k, stat[k].n, 100 * stat[k].w / stat[k].n, t[t.size() / 2], t[int(t.size() * 0.9)], float(stat[k].p) / stat[k].n])
	if talk_chance > 0:
		print("love %d of %d runs, in act 1/2/3: %d/%d/%d, talks %d, bond cards %d" % [loved[0] + loved[1] + loved[2], reached.size(), loved[0], loved[1], loved[2], talks, casts])
	quit()
## Talks to the hero with the most hearts, else the strongest one; "love" in the love scene.
func talk() -> bool:
	var best: CardInstance = null
	for h in run.heroes():
		if run.can_talk(h) and (best == null or [h.bond, h.level, h.get_cost()] > [best.bond, best.level, best.get_cost()]):
			best = h
	if best == null: return false
	var shown: Dictionary = run.start_talk(best)
	var pick := 0
	if not shown["love"]:
		var fitting := -1
		for chat in BondData.of(best.data.unit).chats:
			if chat["line"] == shown["line"]: fitting = shown["answers"].find(chat["answers"][0])
		pick = fitting if talk_rng.randi() % 100 < talk_chance else (fitting + 1 + talk_rng.randi() % 2) % 3
	return not run.answer_talk(best, pick).is_empty()
func score(t, hurt):
	match t:
		3: return 5.0 if hurt > 0.25 else 1.5 # rest
		6: return 4.0 if hurt > 0.3 and run.gold >= 40 else 0.5
		2: return 3.0 if run.gold >= 60 else 0.6
		4: return 6.0
		1: return 2.5 if hurt < 0.15 else 0.2
	return 2.0
func val(c): 
	if OS.get_environment("SOLO") == "1": return 0 if c.kind == 0 else (4 if c.is_gear() else (3 if run.find_instance(c) else 2))
	if c.kind == 0: return 4 if run.heroes().size() < 6 or run.find_instance(c) else 1
	if c.is_gear(): return 3
	return 2 if run.find_instance(c) else 0
