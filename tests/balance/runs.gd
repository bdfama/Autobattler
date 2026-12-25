extends SceneTree
var run: Node
var db: Node
const BondPlay := preload("res://tests/balance/bond_play.gd")
var hits := {} # HITS=1, see note_hits
var danger := {} # DANGER=1, see note_danger
var talk_chance := int(OS.get_environment("TALK")) # % of fitting answers; 0 = never talks
var talk_rng := RandomNumberGenerator.new() # its own, so TALK=0 plays the same runs
var casts := 0
var brewed := 0 # recipes set off
var rerolls := 0
var packs := 0
var shops := 0
var heals := 0
var bought := 0 # Relics bought.
var locks := 0
var mults := []
var chests := [] # [act, class] of every boss chest; CHEST=C forces class C
## Conditions the board decides; the bot skips such a charm while its team cannot meet it.
const BOARD_CONDITIONS: Array[StringName] = [&"heroes", &"front", &"merged", &"unmerged", &"mono"]
var forced := StringName(OS.get_environment("CHARM")) # this charm from the start, never replaced
var last_sim
var bites := [] # of this fight: see play_spell
const UNUSED_SAVE := "user://balance_unused.json"
var run_seed := 0
var plan: RefCounted # BUILD=<style> (build_plan.gd); null = the plain bot.
var saves: GDScript # RunSave needs the autoloads, so it is loaded once they are there.
var meter := 0.0 # of the ultimate, kept between the fights of a run
## METER=1 (meter.py): what would fill the meter of the ultimate, per turn: {"card": 3, "kill": 1, ...}.
class MeterLog extends UltimateRules:
	var log := []
	func gain(sim: BattleSim, what: StringName) -> void:
		if _playing == null:
			while log.size() < sim.turn: log.append({})
			log[sim.turn - 1][what] = int(log[sim.turn - 1].get(what, 0)) + 1
		super(sim, what)
func _initialize(): go.call_deferred()
func fight(stat: Dictionary, swap: EncounterData = null) -> String:
	var enc = run.current_encounter() if swap == null else swap
	if swap == null and OS.has_environment("SNAP") and run.is_final_boss():
		saves.file_path = "%s/%s_%d.json" % [OS.get_environment("SNAP"), OS.get_environment("CLS"), run_seed]
		saves.checkpoint("battle")
		saves.file_path = UNUSED_SAVE
		return "snap"
	var energy: int = run.energy_per_hand()
	var used := {}
	var solo := OS.get_environment("SOLO") == "1"
	var caster := is_caster() # Places totems, merges spells, wears its own gear.
	if caster and OS.get_environment("MERGE") != "0": merge_spells()
	var merge_floor: int = plan.merge_floor() if plan != null else 3
	if not caster and not solo and (OS.get_environment("MERGE") != "0" or (plan != null and plan.always_merges())):
		var again := true
		while again and run.heroes().size() > merge_floor:
			again = false
			for a in run.heroes():
				for b in run.heroes():
					if not again and run.can_merge_heroes(a, b) and a.level >= b.level: run.merge_heroes(a, b); again = true
			level_ups()
	if run.bag().size() > 3:
		var bg: Array = run.bag()
		if run.can_fuse_skills(bg[0], bg[1]): run.fuse_skills(bg[0], bg[1])
		level_ups()
	run.settle_board()
	var layout = run.board_layout() if OS.get_environment("PLAIN") != "1" else null
	if caster: energy = place_totems(energy, layout)
	if plan != null: plan.before_placing()
	var cap: int = run.board_limit() if plan == null else mini(run.board_limit(), plan.hero_cap())
	var waiting: Array = [] if solo or caster else run.bench()
	waiting.sort_custom(func(a, b): return a.level > b.level)
	if plan != null: plan.order(waiting)
	for h in waiting:
		if run.place_cost(h) <= energy and run.board.values().filter(func(c): return not c.data.is_totem()).size() < cap:
			var rows := {0: [5, 6], 1: [7], 2: [8, 9]}
			var done := false
			for y in rows[h.data.unit.preferred_zone] + [6, 7, 8, 9, 5]:
				if done: break
				for x in [3, 2, 4, 1, 5, 0, 6]:
					if (layout == null or layout.has_cell(Vector2i(x, y))) and run.place_hero(h, Vector2i(x, y)): done = true; break
				if done: break
			energy -= run.place_cost(h)
	if solo or caster or OS.get_environment("YOU") == "1":
		for g in run.bag():
			if run.you.has_free_item_slot(): run.equip(g, run.you)
	for g in run.bag():
		for h in run.board.values():
			if h.has_free_item_slot(): run.equip(g, h); break
	var hs := []
	for c in run.board: hs.append({"card": run.board[c], "cell": c})
	var sim = load("res://scripts/battle/battle_sim.gd").new(run.rules, PlayerHp.to_points(run.hp), PlayerHp.to_points(run.max_hp), hs, enc, run.floor_number(), run.bonuses(), run.next_battle_seed(), run.act, run.you, run.relic_stacks, layout, run.player_class.enemy_hp_factor(run.act), run.player_class.enemy_attack_factor(run.act))
	sim.use_charms(run.charms, run.charm_context())
	sim.card_power = run.player_class.card_power(run.act)
	if "damage_taken" in sim: sim.damage_taken = run.player_class.damage_taken
	if OS.get_environment("RECIPES") != "0": sim.use_recipes(run.recipes())
	sim.recipes.known.assign(sim.recipes.list().map(func(r): return r.id))
	sim.use_gold(run.player_class.recipe_gold, run.player_class.recipe_gold_per_right)
	sim.hold_skills = true
	sim.ultimates = MeterLog.new()
	sim.use_player_skills(run.player_skills, meter)
	run.prepare_sim(sim) # Bans, Ban Breaker and purse.
	if sim.has_method(&"use_companions"): sim.use_companions(run.companions())
	sim.set_bench(run.bench())
	# ORDER = share of the choices made for the best card order: 1 (default) perfect, 0 = cards in hand order, skill cards run out.
	var order: float = float(OS.get_environment("ORDER")) if OS.has_environment("ORDER") else 1.0
	var dice := RandomNumberGenerator.new()
	dice.seed = run.floor_number() * 1000 + run.act
	var ignored := {} # Skill cards this player misjudges: played at once, whatever the order.
	run.lock_gear()
	var final: bool = plan != null and swap == null and run.is_final_boss()
	if final: plan.final_hp = run.hp
	var deck: FightDeck = run.fight_deck()
	var hand: Array = deck.hand
	deck.bind(sim) # Extra cost, refusals and hand size of bans and tricks.
	var ev: Array = sim.start()
	var played := 0
	# PARTS=1 prints per fight: act, peak and average of the combo, Mult added by charms, their factor, hand cards, combo cards, breaks, seconds.
	last_sim = sim
	var peak := 0.0
	var average := 0.0
	var ticks := 0.0
	var combos := 0
	var broken := 0
	var biggest := 0
	bites = []
	var love: CardInstance = run.bond_card() if talk_chance > 0 else null
	var brewed_before := brewed
	var planned := 0 # the last turn whose cards were played
	while not sim.finished:
		for e in ev:
			if e["type"] in ["energy_request", "energy_regen"]: deck.add_energy(e["amount"])
			if e["type"] == "return_card": deck.return_card(e)
			if e["type"] == "draw_request":
				for c in deck.draw(e["count"]):
					if c.data.kind == CardData.Kind.CURSE and not sim.finished: sim.trigger_curse(c)
			if e["type"] == "add_curse":
				var curse: CardData = db.get_card(StringName(e["card_id"]))
				# A trick's curse is in the draw pile for this fight only, not in the run's deck.
				deck.shuffle_in(CardInstance.new(curse) if e.get("fight_only", false) else run.add_curse_card(curse))
		if sim.planning:
			if sim.turn > planned:
				planned = sim.turn
				if planned > 1: deck.new_hand()
				for c in deck.last_drawn:
					if c.data.kind == CardData.Kind.CURSE and not sim.finished: sim.trigger_curse(c)
				freeze(sim, deck)
			var keep := 0 # energy held back for the bond card
			if love != null and sim.bond_ready():
				keep = love.get_cost()
				if keep <= deck.energy and BondPlay.moment(sim, love.data.effects[0].bond_id):
					deck.energy -= keep; keep = 0; sim.play_spell(love); casts += 1
			# The player's commands of this turn: cards while they are worth it, skills in between.
			if order >= 1.0 and not sim.finished: BattleBot.play_skills(sim, deck)
			while not sim.finished:
				var next: CardInstance = guard_card(sim, deck, deck.energy - keep)
				if next == null: next = BattleBot.pick_card(sim, kit_order(hand), deck.energy - keep)
				var smart := next == null or order >= 1.0 or dice.randf() < order
				# A good player leaves a card that breaks the combo badly, unless the next draw would not fit.
				var crowded: bool = deck.held() + deck.hand_size > run.rules.max_hand_size
				if smart and not crowded and next != null and guard_card(sim, deck, deck.energy - keep) != next and BattleBot.worth(sim, next.data.combo_type, sim.outlook(next)) < -0.35: next = null
				if not smart and guard_card(sim, deck, deck.energy - keep) != next:
					next = null
					for c in hand:
						if c.data.is_castable() and deck.cost_of(c) <= deck.energy - keep and deck.refusal(c) == "":
							next = c
							break
				if next == null or deck.cost_of(next) > deck.energy - keep or not deck.pay(next): break
				var before := {}
				for u in sim.living(1): before[u] = u.hp
				sim.play_spell(next); played += 1
				var bite := 0.0 # the biggest part of an enemy's bar that this card took
				for u in before: bite = maxf(bite, float(before[u] - maxi(u.hp, 0)) / u.max_hp)
				if bite > 0.0: bites.append(snappedf(bite, 0.001))
				deck.put_away(next)
				if order >= 1.0 and not sim.finished: BattleBot.play_skills(sim, deck)
			if not sim.finished: brewed += slot_leftovers(sim, deck)
			if order >= 1.0 and not sim.finished: BattleBot.play_skills(sim, deck)
			elif order > 0.0 and not sim.finished:
				for card in sim.ready_skills():
					if not ignored.has(card["unit"]): ignored[card["unit"]] = dice.randf() >= order
				for unit in ignored.keys():
					if not sim.ready_skills().any(func(card): return card["unit"] == unit): ignored.erase(unit)
				for card in sim.ready_skills():
					if ignored.get(card["unit"], false) and card["playable"] and not sim.finished: sim.play_skill(card["unit"])
				if not sim.finished and not ignored.values().has(true): BattleBot.play_skills(sim, deck)
			note_hand(sim, deck)
			deck.end_turn()
			sim.end_turn()
		ev = sim.step()
		ticks += 1.0; average += sim.mult.value(); peak = maxf(peak, sim.mult.value())
		note_hits(sim, enc, ev)
		for e in ev:
			if e["type"] == "damage" and str(e["target"]).begins_with("enemy"): biggest = maxi(biggest, e["amount"])
			if e["type"] == "mult":
				if e["id"] == TeamMult.BREAK: broken += 1
				elif e["id"] == &"cards": combos += 1
	if OS.get_environment("METER") == "1":
		print("M ", JSON.stringify({"seed": run_seed, "act": run.act, "kind": enc.kind, "floor": run.floor_number(), "turns": sim.turn, "log": sim.ultimates.log,
			"before": meter, "after": sim.ultimate_charge, "used": sim.command_log.filter(func(c): return sim.player_skills[0].data.id == StringName(c.get("card", ""))).size()}))
	meter = sim.ultimate_charge
	mults.append([run.act, sim.mult.best])
	if final: plan.final_left = PlayerHp.to_hp(sim.commander.hp) if sim.winner == "player" else 0
	if plan != null and sim.winner != "player": plan.lost = "w%dk%dt%d" % [run.act, enc.kind, sim.turn]
	if swap != null: return "%d %.1f" % [int(sim.winner == "player"), sim.tick / 10.0]
	if OS.get_environment("PARTS") == "1":
		var added := 0.0
		var factor := 1.0
		for row in sim.mult.rows():
			if row["id"] == &"cards": continue
			if row["op"] == &"add": added += row["amount"]
			else: factor *= row["amount"]
		print("PARTS %d %.2f %.2f %.2f %.2f %d %d %d %.1f" % [run.act, peak, average / maxf(ticks, 1.0), added, factor, played, combos, broken, sim.tick / 10.0])
	var fallen: Array[CardInstance] = []
	var wounds := {}
	for u in sim.units:
		if u.team == 0 and u.card != null:
			if u.is_alive(): wounds[u.card] = 1.0 - float(u.hp) / u.max_hp
			else: fallen.append(u.card)
	if OS.get_environment("RAW") == "1": # one line per fight: seed act kind floor won seconds biggest hit encounter
		print("R %d %d %d %d %d %.1f %d %s" % [run_seed, run.act, enc.kind, run.floor_number(), int(sim.winner == "player"), sim.tick / 10.0, biggest, enc.id])
	if OS.get_environment("DMG") == "1": # act floor kind won seconds, damage of You / heroes / all enemy HP, biggest hit, best Mult, hero levels, fallen
		var you := 0; var team := 0; var pool := 0
		for row in sim.team_stats(0):
			if row["unit"] == sim.commander: you += row["damage"]
			else: team += row["damage"]
		for u in sim.units: if u.team == 1: pool += u.max_hp
		print("D %d %d %d %d %.1f %d %d %d %d %.1f %d %d" % [run.act, run.floor_number(), enc.kind, int(sim.winner == "player"), sim.tick / 10.0, you, team, pool, biggest, sim.mult.best, run.board.values().reduce(func(a, h): return a + h.level, 0), fallen.size()])
	if OS.get_environment("RUNLOG") == "1": print_fight(sim, enc, played, brewed - brewed_before, biggest, fallen)
	for k in ["a%d k%d" % [run.act, enc.kind]] + (["first fight"] if run.act == 1 and run.floor_number() == 1 else []):
		if not stat.has(k): stat[k] = {"t": [], "turns": [], "w": 0, "n": 0, "p": 0, "hit": []}
		stat[k].turns.append(sim.turn)
		stat[k].t.append(sim.tick / 10.0); stat[k].n += 1; stat[k].p += played; stat[k].hit.append(biggest)
		if sim.winner == "player": stat[k].w += 1
	var last_act: int = run.act
	var earned: int = sim.gold_earned() if sim.has_method(&"gold_earned") else 0
	if sim.winner == "player": run.roll_battle_gold(earned)
	if sim.winner == "player": run.note_pace(sim.turn, sim.turn * 25.0) # A player takes about 25 s a turn.
	var held: int = run.gold
	var next: String = run.finish_battle(sim.winner, sim.commander.hp, fallen, wounds, sim.tick / 10.0)
	if plan != null: plan.earned += maxi(run.gold - held, 0)
	if not run.boss_chest.is_empty(): chests.append([last_act, run.boss_chest["grade"]])
	if OS.get_environment("GOLD") == "1": # seed act kind won, gold of the fight, interest, gold earned by kills, attacks and cards, fast win, chest
		print("G %d %d %d %d %d %d %d %d %d" % [run_seed, last_act, enc.kind, int(sim.winner == "player"), run.last_gold_reward, run.last_interest, earned, run.last_fast_gold, run.boss_chest.get("gold", 0)])
	if talk_chance == 0: # the old game: no hearts from hard fights either
		for c in run.deck: c.bond = 0
	return next
## GUARD=1: a player who looks at who goes for You: Shield or Block that lowers it goes first once 10% of your HP is at stake.
func guard_card(sim, deck: FightDeck, energy: int) -> CardInstance:
	if OS.get_environment("GUARD") != "1": return null
	var coming := EnemyPlans.on_you(EnemyPlans.all(sim), sim)
	if coming["loss"] < sim.commander.max_hp * 0.1: return null
	for c in typed_hand(deck.hand):
		if not c.data.is_castable() or deck.cost_of(c) > energy or deck.refusal(c) != "": continue
		for e in c.data.effects:
			if e is ShieldEffect and e.covers_player() and coming["attacks"] > coming["shield"] or e is BlockEffect and e.covers_player() and coming["skills"] > 0: return c
	return null
## HITS=1: what one attack and one skill of an enemy take of the bar they hit (before Block), per act and kind of fight.
func note_hits(sim, enc, events: Array) -> void:
	note_danger(sim, enc, events)
	if OS.get_environment("HITS") != "1": return
	var key := "a%d k%d%s" % [run.act, enc.kind, "" if enc.kind != 0 else " early" if run.floor_number() <= 4 else " late"]
	if not hits.has(key): hits[key] = {"basic": [], "skill": [], "stopped": 0.0, "lost_basic": 0.0, "lost_skill": 0.0}
	var casts_now := {}
	for e in events:
		if e["type"] != "damage" or not str(e["source"]).begins_with("enemy") or str(e["target"]).begins_with("enemy"): continue
		var target = sim.find_unit(e["target"])
		if target == null or target.summoned: continue
		var share: float = float(e["amount"] + e["blocked"]) / target.max_hp
		hits[key]["stopped"] += float(e["blocked"]) / target.max_hp
		hits[key]["lost_basic" if e["basic"] else "lost_skill"] += float(e["amount"]) / target.max_hp
		if e["basic"]: hits[key]["basic"].append(share)
		else: casts_now[[e["source"], e["target"]]] = casts_now.get([e["source"], e["target"]], 0.0) + share
	hits[key]["skill"].append_array(casts_now.values())
## DANGER=1: how You are doing. One line per fight: seed act kind won turns, hits on You / on heroes, HP % at the start, lowest
## and at the end, % of max HP lost to attacks / skills, stopped by Shield and Block (hits), hardest turn (% lost).
func note_danger(sim, enc, events: Array) -> void:
	if OS.get_environment("DANGER") != "1": return
	var you = sim.commander
	if danger.get("sim") != sim: danger = {"sim": sim, "start": you.hp, "low": you.hp, "you": 0, "heroes": 0, "basic": 0.0, "skill": 0.0, "stopped": 0, "turn": {}}
	for e in events:
		if e["type"] != "damage" or not str(e["source"]).begins_with("enemy") or str(e["target"]).begins_with("enemy"): continue
		if e["target"] != you.id: danger["heroes"] += 1; continue
		danger["you"] += 1
		danger["stopped"] += int(e["amount"] <= 0)
		danger["basic" if e["basic"] else "skill"] += 100.0 * e["amount"] / you.max_hp
		danger["turn"][sim.turn] = danger["turn"].get(sim.turn, 0.0) + 100.0 * e["amount"] / you.max_hp
	danger["low"] = mini(danger["low"], you.hp)
	if sim.finished:
		print("Y %d %d %d %d %d %d %d %d %d %d %.1f %.1f %d %.1f" % [run_seed, run.act, enc.kind, int(sim.winner == "player"), sim.turn, danger["you"], danger["heroes"],
			100 * danger["start"] / you.max_hp, 100 * maxi(danger["low"], 0) / you.max_hp, 100 * maxi(you.hp, 0) / you.max_hp, danger["basic"], danger["skill"], danger["stopped"], danger["turn"].values().reduce(func(a, b): return maxf(a, b), 0.0)])
func print_hits() -> void:
	var keys := hits.keys(); keys.sort()
	for key in keys:
		var h: Dictionary = hits[key]
		var line := "HITS %-10s" % key
		for kind in ["basic", "skill"]:
			h[kind].sort()
			var n: int = h[kind].size()
			line += " %s n=%d" % [kind, n]
			if n > 0: line += " p25 %.0f%% median %.0f%% p75 %.0f%% p95 %.0f%%" % [h[kind][n / 4] * 100, h[kind][n / 2] * 100, h[kind][n * 3 / 4] * 100, h[kind][n * 95 / 100] * 100]
			line += " |"
		print("%s bars lost to attacks %.0f, skills %.0f, stopped %.0f" % [line, h["lost_basic"], h["lost_skill"], h["stopped"]])
## The Freezer picks from the hand once it is drawn.
func freeze(sim, deck: FightDeck) -> void:
	if sim.trick_rules != null:
		sim.trick_rules.freeze(typed_hand(deck.hand))
## The cards left in the hand go in the recipe slot while they keep a recipe possible (RECIPES=0: never).
## This player knows the whole book, so a new one is weaker. Returns the recipes set off.
func slot_leftovers(sim, deck: FightDeck) -> int:
	while true:
		var card := BattleBot.pick_slot(sim, typed_hand(deck.hand))
		if card == null or sim.slot_refusal(card) != "": return 0
		var elements: Array[int] = sim.recipes.elements()
		elements.append(int(card.data.element))
		if not sim.recipes.list().any(func(r): return r.missing(elements) != null and not sim.recipes.eaten.has(r.id)): return 0
		if not sim.recipes.slot_card(card): return 0
		deck.take(card)
		# A curse burns in the slot: it leaves the run with the brew, not into the discard.
		if card.data.kind != CardData.Kind.CURSE: deck.put_away(card)
		if sim.recipes.is_full():
			var curses: Array = sim.recipes.slot.filter(func(e): return e["card"] != null and e["card"].data.kind == CardData.Kind.CURSE)
			BattleBot.brew_slot(sim)
			for entry in curses: run.remove_card(entry["card"])
			return 1
	return 0
## Every pending level-up: the first option, or what the build likes best.
func level_ups():
	while run.has_pending_level_up():
		if plan != null: plan.choose()
		else: run.choose_perk(first_of_kind())
## PERK=card|skill: the plain bot takes that kind of level-up first (else the first option).
func first_of_kind() -> int:
	var want := OS.get_environment("PERK")
	if want == "": return 0
	var entry: Dictionary = run.pending_level_ups[0]
	if entry.has("detonates") or entry.has("drop") or entry.has("replace_with"): return 0
	var options: Array = entry["options"]
	for i in options.size():
		if options[i].get(want) != &"": return i
	return 0
## HAND=1, per turn before the hand ends: "T seed turn energy_left played_this_turn id:cost:why,..." (why: e energy, r refused, w not worth it, c curse).
func note_hand(sim, deck: FightDeck) -> void:
	if OS.get_environment("HAND") != "1": return
	var left := []
	for c in deck.hand:
		var why := "c" if not c.data.is_castable() else "e" if deck.cost_of(c) > deck.energy else "r" if deck.refusal(c) != "" else "w"
		left.append("%s:%d:%s:%d" % [c.data.id, deck.cost_of(c), why, int(run.deck.has(c))])
	print("T %d %d %d %s" % [run_seed, sim.turn, deck.energy, ",".join(left) if not left.is_empty() else "-"])
## KIT=first: ties go to the hero CARDs; KIT=never: they are not played. A hero CARD is one that is not in the deck.
func kit_order(hand: Array) -> Array[CardInstance]:
	var want := OS.get_environment("KIT")
	if want == "": return typed_hand(hand)
	var kit: Array = hand.filter(func(c): return c.hero != null)
	var rest: Array = hand.filter(func(c): return c.hero == null)
	return typed_hand(rest if want == "never" else kit + rest)
## Every waiting pick: a hero or skill you own (a level up) first, else the rarest.
func take_picks():
	if plan != null:
		plan.take_picks()
		return
	while not run.next_pick().is_empty():
		if run.next_pick()["kind"] == &"relic": # START_RELIC=<id> forces one, else the rarest.
			var forced_start: Array[RelicData] = []
			for r in db.all_relics():
				if String(r.id) == OS.get_environment("START_RELIC"): forced_start.append(r)
			if not forced_start.is_empty(): run.offer_start_relics(forced_start)
			var relics: Array = run.next_pick()["options"]
			var top := 0
			for i in relics.size():
				if run._rarity_rank(relics[i].rarity) > run._rarity_rank(relics[top].rarity): top = i
			run.take_pick(top)
			continue
		var options: Array = run.next_pick()["options"]
		var worth := func(c) -> int: return run._rarity_rank(c.rarity) + (10 if run.find_instance(c) != null else 0)
		var best := 0
		for i in options.size():
			if worth.call(options[i]) > worth.call(options[best]): best = i
		run.take_pick(best)
		level_ups()
func is_caster() -> bool:
	return not run.player_class.places_heroes
## Totems on the front rows, the ones that draw attacks first. Returns the energy left.
func place_totems(energy: int, layout) -> int:
	var waiting: Array = run.bench()
	waiting.sort_custom(func(a, b): return int(a.data.unit.totem_rule == &"taunt") * 10 + a.level > int(b.data.unit.totem_rule == &"taunt") * 10 + b.level)
	for totem in waiting:
		if totem.get_cost() > energy: continue
		var done := false
		for y in [5, 6, 7, 8, 9]:
			for x in [3, 2, 4, 1, 5, 0, 6]:
				if not done and (layout == null or layout.has_cell(Vector2i(x, y))): done = run.place_hero(totem, Vector2i(x, y))
		if done: energy -= totem.get_cost()
	return energy
## Merges the two highest damage spells (never the Player's own cards) while at least 6 combat cards stay.
func merge_spells():
	while run.draw_pile().size() > 6:
		var best := []
		var hits: Array = run.deck.filter(func(c): return c.data.is_castable() and c.data.effects.any(func(e): return e is DamageEffect))
		for i in hits.size():
			for j in range(i + 1, hits.size()):
				var a = hits[i]; var b = hits[j]
				if run.can_merge_spells(a, b) \
						and (best.is_empty() or a.level + b.level > best[0].level + best[1].level): best = [a, b]
		if best.is_empty(): return
		run.merge_spells(best[0], best[1])
		level_ups()
## A totem you own (a level up), else the rarest.
func take_totem():
	if run.totem_offer.is_empty(): return
	var best := 0
	for i in run.totem_offer.size():
		var worth := func(c) -> int: return run._rarity_rank(c.rarity) + (10 if run.find_instance(c) != null else 0)
		if worth.call(run.totem_offer[i]) > worth.call(run.totem_offer[best]): best = i
	run.take_totem_offer(best)
func typed_hand(hand: Array) -> Array[CardInstance]:
	var result: Array[CardInstance] = []
	result.assign(hand)
	return result
func usable(c: CharmData) -> bool:
	if not c.condition in BOARD_CONDITIONS: return true
	var sim = run._preview_sim(run._board_entries(), run.total_floor())
	var seat: Array[CharmData] = [c]
	sim.use_charms(seat, run.charm_context())
	return sim.charm_rules.would_work(0)
func rank(c: CharmData) -> int:
	return run._rarity_rank(c.rarity)
# The rarest usable charm of `offer`: fills a free seat, else replaces the lowest rarity if it is rarer.
# Returns {"index", "replace"}, or {} to skip.
func pick_charm(offer: Array[CharmData]) -> Dictionary:
	if OS.get_environment("CHARMS") == "0": return {}
	var best := -1
	for i in offer.size():
		if usable(offer[i]) and (best < 0 or rank(offer[i]) > rank(offer[best])): best = i
	if best < 0: return {}
	if run.charms.size() < run.rules.charm_seats: return {"index": best, "replace": -1}
	var low := -1
	for i in run.charms.size():
		if run.charms[i].id != forced and (low < 0 or rank(run.charms[i]) < rank(run.charms[low])): low = i
	return {"index": best, "replace": low} if rank(offer[best]) > rank(run.charms[low]) else {}
# Adds (and windows) first, then hurry and guards, then the x charms. Mirror goes behind the
# rarest x charm, else behind the rarest add charm.
func order_charms():
	var first := []; var guards := []; var times := []; var mirrors := []
	for c: CharmData in run.charms:
		if c.special == &"repeat": mirrors.append(c)
		elif c.times != 1.0: times.append(c)
		elif c.special == &"hurry" or c.guard != &"": guards.append(c)
		else: first.append(c)
	var order: Array = first + guards + times
	var target: CharmData = null
	for c: CharmData in (times if not times.is_empty() else first.filter(func(c): return c.add > 0.0)):
		if target == null or rank(c) > rank(target): target = c
	for m in mirrors: order.insert(order.find(target) + 1 if target != null else order.size(), m)
	for i in order.size(): run.move_charm(run.charms.find(order[i]), i)
func take_charm():
	if run.charm_offer.is_empty(): return
	var pick := pick_charm(run.charm_offer)
	if pick.is_empty() or not run.take_charm_offer(pick["index"], pick["replace"]): run.skip_charm_offer()
	order_charms()
## What the fight earned: the free offers before the shop.
func take_free(free: Array):
	for offer: Dictionary in free:
		var options: Array = offer["options"].duplicate()
		if plan != null and offer["kind"] in [&"relic", &"card"]:
			plan.take_free(offer)
			continue
		match offer["kind"]:
			&"totem": take_totem()
			&"relic": # Takes the rarest of a boss chest.
				if not run.boss_chest.is_empty():
					options.sort_custom(func(a, b): return run._rarity_rank(a.rarity) > run._rarity_rank(b.rarity))
				run.add_relic(options[0])
				run.pending_relic_choice = false
			&"card":
				options.sort_custom(func(a, b): return val(a) > val(b))
				for i in mini(offer["picks"], options.size()): run.acquire(options[i])
			&"charm": take_charm()
	level_ups()
# The shop after a fight (starts the next world after a boss). Locks a relic it can't pay yet (LOCK=0: never).
# Buys offers and relics, one surprise pack (REROLL=0 / PACK=0 turn parts off), and rerolls while KEEP gold (default a relic) is left after it.
func shop():
	var act_before: int = run.act
	var gold_before: int = run.gold
	var offers: Dictionary = run.open_shop()
	while offers["service"] == &"heal" and hurt_share() > 0.3 and run.buy_heal(): heals += 1
	if run.gold > 150: run.buy_ban_breaker()
	var relics: Array[RelicData] = offers["relics"]
	var for_sale: Array[StringName] = []
	if OS.get_environment("PACK") != "0": for_sale.assign(offers["packs"])
	var keep := int(OS.get_environment("KEEP")) if OS.has_environment("KEEP") else int(run.rules.relic_prices[CardData.Rarity.RARE])
	if plan != null:
		var charm_pack := func() -> bool:
			if OS.get_environment("CHARMS") == "0": return false
			var found: Array[CharmData] = run.open_charm_pack()
			if found.is_empty(): return false
			var pick := pick_charm(found)
			if not pick.is_empty(): run.add_charm(found[pick["index"]], pick["replace"])
			order_charms()
			return true
		var had: int = run.relics.size()
		var did: Array = plan.shop(offers, keep, OS.get_environment("REROLL") != "0", OS.get_environment("PACK") != "0", charm_pack)
		rerolls += did[1]; packs += did[2]; bought += run.relics.size() - had
		leave(did[0], act_before, gold_before)
		return
	while true:
		var unsold := {"heroes": [], "gear": [], "cards": [], "relics": [], "packs": for_sale}
		for h: CardInstance in offers["fallen"]: run.buy_back(h) # First: buy_back refuses what it can't pay.
		var shown: Array[CardData] = []
		shown.assign(offers["heroes"] + offers["gear"] + offers["cards"])
		for c in shown:
			if val(c) >= 2 and run.spend_gold(c.get_shop_price()): run.acquire(c)
		if OS.get_environment("SHOPRELIC") != "0":
			for r in relics:
				if run.spend_gold(run.relic_price(r)):
					run.add_relic(r)
					bought += 1
				else: unsold["relics"].append(r)
		for pack: StringName in for_sale.duplicate():
			if pack == &"charms":
				if OS.get_environment("CHARMS") == "0": continue
				var found: Array[CharmData] = run.open_charm_pack()
				if found.size():
					var pick := pick_charm(found)
					if not pick.is_empty(): run.add_charm(found[pick["index"]], pick["replace"])
					order_charms(); packs += 1; for_sale.erase(pack)
			else:
				var picks: Array = run.open_pack(pack)
				if picks.size():
					picks.sort_custom(func(a, b): return val(a) > val(b))
					run.acquire(picks[0]); packs += 1; for_sale.erase(pack)
		if OS.get_environment("REROLL") == "0" or run.gold < run.reroll_price() + keep or not run.reroll_shop():
			leave(unsold, act_before, gold_before)
			return
		rerolls += 1
		relics = run.shop_relics(relics)
		offers = run.shop_offers(shown)
## Locks an unsold relic (LOCK=0: never) and leaves.
func leave(unsold: Dictionary, act_before: int, gold_before: int) -> void:
	run.shop_locked = OS.get_environment("LOCK") != "0" and not unsold["relics"].is_empty()
	locks += int(run.shop_locked)
	run.leave_shop(unsold)
	if OS.get_environment("GOLD") == "1": # seed act, gold spent in this shop
		print("S %d %d %d" % [run_seed, act_before, gold_before - run.gold])
## How much HP the heroes miss (the Player, for a class that places none).
func hurt_share() -> float:
	if is_caster(): return 1.0 - float(run.hp) / run.max_hp
	var hurt := 0.0
	for h in run.heroes(): hurt += h.wound
	return maxf(hurt / maxf(run.heroes().size(), 1), 1.0 - float(run.hp) / run.max_hp)
func go():
	await process_frame
	run = root.get_node("RunState"); db = root.get_node("CardDB")
	var sets := OS.get_environment("SET").split(",", false)
	for kv in sets: # First, so that the other settings win over the plan.
		if kv.begins_with("worlds_per_run="): db.rules.use_worlds(int(kv.get_slice("=", 1)))
	for kv in sets:
		if kv.begins_with("worlds_per_run="): continue
		var list_key: String = {"hp_start": "enemy_hp_start", "hp_end": "enemy_hp_end", "attack_start": "enemy_attack_start",
			"attack_end": "enemy_attack_end"}.get(kv.get_slice("=", 0), "") # hp_end=16/60/170, one per world
		if list_key != "":
			db.rules.get(list_key).assign(Array(kv.get_slice("=", 1).split("/")).map(func(v): return float(v)))
			continue
		if kv.begins_with("class="): # class=4/3/2.3 -> enemy_hp_per_act of the class played
			db.get_class_data(StringName(OS.get_environment("CLS"))).enemy_hp_per_act.assign(Array(kv.trim_prefix("class=").split("/")).map(func(v): return float(v)))
			continue
		if kv.begins_with("cards="): # cards=1/3 -> card_power_per_act of the class played
			db.get_class_data(StringName(OS.get_environment("CLS"))).card_power_per_act.assign(Array(kv.trim_prefix("cards=").split("/")).map(func(v): return float(v)))
			continue
		if kv.begins_with("bosshp=") or kv.begins_with("bossattack="): # bosshp=0.8/0.6 -> factor on the forms 1 and 3 of every boss
			var steps := Array(kv.get_slice("=", 1).split("/")).map(func(v): return float(v))
			for id in db.FINAL_BOSSES:
				var rule = db.final_boss_encounter(id).rule
				var list: Array = rule.hp_factors if kv.begins_with("bosshp") else rule.attack_factors
				list[0] *= steps[0]; list[2] *= steps[1]
			continue
		if kv.begins_with("mark_damage="): # per world
			db.rules.mark_damage.assign(Array(kv.trim_prefix("mark_damage=").split("/")).map(func(v): return float(v)))
			continue
		if kv.begins_with("marks="): # normal/Epic/boss
			db.get_class_data(StringName(OS.get_environment("CLS"))).marks.assign(Array(kv.trim_prefix("marks=").split("/")).map(func(v): return int(v)))
			continue
		if kv.begins_with("class_attack="): # class_attack=1/1.5/2 -> enemy_attack_per_act of the class played
			db.get_class_data(StringName(OS.get_environment("CLS"))).enemy_attack_per_act.assign(Array(kv.trim_prefix("class_attack=").split("/")).map(func(v): return float(v)))
			continue
		if kv.begins_with("gain="): # gain=1/1.5/2 -> mult_gain_per_act
			db.rules.mult_gain_per_act.assign(Array(kv.trim_prefix("gain=").split("/")).map(func(v): return float(v)))
			continue
		if kv.begins_with("gains="): # gains=card:4/detonate:8 -> ultimate_gains of the class played
			var gains: Dictionary = db.get_class_data(StringName(OS.get_environment("CLS"))).ultimate_gains
			gains.clear()
			for part in kv.trim_prefix("gains=").split("/"): gains[part.get_slice(":", 0)] = float(part.get_slice(":", 1))
			continue
		db.rules.set(kv.get_slice("=", 0), float(kv.get_slice("=", 1)))
	if OS.has_environment("MAXHAND"): db.rules.max_hand_size = int(OS.get_environment("MAXHAND"))
	if OS.get_environment("CHEST") == "C": db.rules.chest_limits.assign([-1.0, -1.0, -1.0])
	saves = load("res://scripts/autoload/run_save.gd")
	saves.file_path = UNUSED_SAVE
	if OS.has_environment("REPLAY"):
		replay()
		return
	if OS.get_environment("BUILD") != "":
		plan = load("res://tests/balance/build_plan.gd").new()
		if not plan.setup(run, db, root.get_node("SaveManager"), OS.get_environment("BUILD")):
			push_error("Unknown BUILD: " + OS.get_environment("BUILD"))
			quit(1)
			return
	var loved := [0, 0, 0, 0]; var talks := 0
	var cleared := 0
	var stat := {}; var reached := []; var gold := []; var cls := OS.get_environment("CLS")
	for s in int(OS.get_environment("N")):
		run_seed = s + 1 + int(OS.get_environment("SEED"))
		if s % maxi(int(OS.get_environment("PARTS_N")), 1) != int(OS.get_environment("PART_N")): continue
		start(db.get_class_data(StringName(cls)))
		meter = 0.0
		if OS.has_environment("BOSS") and not run.set_final_boss(StringName(OS.get_environment("BOSS"))):
			push_error("Unknown BOSS: " + OS.get_environment("BOSS"))
			quit(1)
			return
		if plan != null and not OS.has_environment("BOSS"): # Headless it does not rotate: every build meets all four.
			run.set_final_boss(db.FINAL_BOSSES[run_seed % db.FINAL_BOSSES.size()])
		talk_rng.seed = 31 * (s + 1 + int(OS.get_environment("SEED")))
		var had_love := false
		for id in OS.get_environment("RELIC").split(",", false):
			for r in db.all_relics(): if String(r.id) == id: run.add_relic(r)
		for id in OS.get_environment("CARDS").split(",", false): run.acquire(db.get_card(StringName(id)))
		if forced != &"":
			for c in db.all_charms(): if c.id == forced: run.add_charm(c)
		take_charm()
		take_picks()
		while run.active and run.act <= (int(OS.get_environment("MAXACT")) if OS.has_environment("MAXACT") else run.rules.worlds_per_run):
			var opts: Array = run.available_nodes()
			var hurt := 0.0
			for h in run.heroes(): hurt += h.wound
			hurt /= maxf(run.heroes().size(), 1)
			if is_caster(): hurt = 1.0 - float(run.hp) / run.max_hp
			opts.sort_custom(func(a, b): return score(run.map[a].type, hurt) > score(run.map[b].type, hurt))
			var scr: String = run.enter_node(opts[0])
			if scr == "battle": scr = fight(stat)
			if scr == "snap": break
			if scr == "reward":
				var found: Array = run.random_relics(1) # A treasure.
				if found.size(): run.add_relic(found[0])
				run.pending_relic_choice = false
			elif scr == "rest":
				if talk_chance > 0 and talk():
					talks += 1
					if not had_love and run.beloved() != null:
						had_love = true; loved[run.act - 1] += 1
				if plan != null: plan.rest(hurt)
				elif hurt <= 0.2 and &"recruit" in run.rest_options() and run.heroes().size() <= run.board_limit(): run.rest_recruit()
				elif hurt > 0.2 or run.upgradable_spells().is_empty(): run.rest_heal()
				elif &"study" in run.rest_options(): run.upgrade_spell(run.upgradable_spells()[0].data)
			elif scr == "well": run.buy_heal()
			elif scr == "rewards" or scr == "shop":
				take_free(run.open_rewards())
				if plan != null: plan.raise()
				run.leave_rewards()
				take_picks()
				shop()
				shops += 1
			take_picks()
			level_ups()
		if plan != null: plan.report(run_seed)
		reached.append(run.total_floor()); gold.append(run.gold)
		cleared += int(run.act > run.rules.worlds_per_run)
		if OS.get_environment("RUNLOG") == "1": print_run()
	reached.sort(); gold.sort()
	print_hits()
	print(OS.get_environment("SET"), "\n", cls, " floors reached ", reached)
	var n := float(reached.size())
	print("shop end gold mean %.0f median %d, per run rerolls %.2f packs %.2f shops %.1f relics %.1f locks %.1f heals %.1f" % [gold.reduce(func(a, b): return a + b, 0) / n, gold[gold.size() / 2], rerolls / n, packs / n, shops / n, bought / n, locks / n, heals / n])
	for act in [1, 2, 3, 4]:
		var b: Array = mults.filter(func(m): return m[0] == act).map(func(m): return m[1])
		b.sort()
		if b.size(): print("best mult act %d median %.1f p90 %.1f max %.1f" % [act, b[b.size() / 2], b[int(b.size() * 0.9)], b[-1]])
	var share := []
	for act in [1, 2, 3, 4]:
		var grades: Array = chests.filter(func(c): return c[0] == act).map(func(c): return c[1])
		if grades.size(): share.append("world %d n=%d S %d A %d B %d C %d%%" % ([act, grades.size()] + [3, 2, 1, 0].map(func(g): return roundi(100.0 * grades.count(g) / grades.size()))))
	print("chest ", " | ".join(share), "\ncleared %d%%" % roundi(100.0 * cleared / n))
	print("recipes per run %.1f" % (brewed / n))
	for k in stat:
		var t: Array = stat[k].t; t.sort()
		print("%s n=%d win %d%% median %.0fs p90 %.0fs cards %.1f biggest hit %d turns %d" % [k, stat[k].n, 100 * stat[k].w / stat[k].n, t[t.size() / 2], t[int(t.size() * 0.9)], float(stat[k].p) / stat[k].n, median(stat[k].hit), median(stat[k].turns)])
	if talk_chance > 0:
		print("love %d of %d runs, in act 1/2/3: %d/%d/%d, talks %d, bond cards %d" % [loved[0] + loved[1] + loved[2], reached.size(), loved[0], loved[1], loved[2], talks, casts])
	quit()
## DECK=<name of a ready deck> starts with it. The save gets its own deck back right away.
func start(player_class: PlayerClassData) -> void:
	var name := OS.get_environment("DECK")
	if name == "" and plan == null:
		run.start_run(player_class, run_seed)
		return
	var saves_node: Node = root.get_node("SaveManager")
	var cards: Array = plan.deck(player_class, run_seed) if plan != null else saves_node.ready_deck(player_class, name)
	if cards.is_empty():
		push_error("Unknown DECK: " + name)
		quit(1)
		return
	var kept: Dictionary = saves_node.saved_decks.duplicate()
	saves_node.saved_decks[String(player_class.id)] = PackedStringArray(cards.map(func(c): return String(c.id)))
	run.start_run(player_class, run_seed)
	saves_node.saved_decks = kept
## RUNLOG=1 (for tests/balance/ai_workbook.py): one JSON line per fight, before its result is booked.
func print_fight(sim, enc: EncounterData, played: int, recipes: int, biggest: int, fallen: Array) -> void:
	var foes: Array = sim.units.filter(func(u): return u.team == 1)
	var by_kind := {}; var sources := []
	for row in sim.source_stats():
		by_kind[row["kind"]] = by_kind.get(row["kind"], 0) + row["damage"]
		if row["damage"] + row["healing"] + row["shield"] + row["uses"] == 0: continue
		var id := String(row["id"])
		if id == "": id = "player" if row["unit"].data == null else String(row["unit"].data.id) # basic attacks
		sources.append([row["kind"], id, row["damage"], row["healing"], row["shield"], row["uses"]])
	print("FIGHT ", JSON.stringify({"seed": run_seed, "player": run.player_class.id, "world": run.act, "floor": run.floor_number(), "kind": enc.kind,
		"encounter": enc.id, "won": int(sim.winner == "player"), "turns": ceili(sim.tick / float(sim.turn_ticks())),
		"best_mult": snappedf(sim.mult.best, 0.01), "biggest_hit": biggest, "enemies": foes.size(),
		"enemy_hp": foes.reduce(func(sum, u): return sum + u.max_hp, 0), "hp_before": run.hp, "hp_after": PlayerHp.to_hp(sim.commander.hp),
		"heroes": run.board.size(), "hero_levels": run.board.values().reduce(func(sum, h): return sum + h.level, 0), "heroes_lost": fallen.size(),
		"levels_lost": fallen.map(func(c): return c.level), "best_level": run.board.values().reduce(func(top, h): return maxi(top, h.level), 0),
		"wounds": snappedf(_wounds(sim), 0.01),
		"cards_played": played, "bites": bites, "recipes": recipes, "damage": by_kind, "sources": sources}))
## Share of all hero HP that is gone at the end of the fight.
func _wounds(sim) -> float:
	var team: Array = sim.units.filter(func(u): return u.team == 0 and u.card != null)
	return team.reduce(func(sum, u): return sum + 1.0 - float(maxi(u.hp, 0)) / u.max_hp, 0.0) / maxf(team.size(), 1.0)
## RUNLOG=1: one JSON line per run with what it ended with.
func print_run() -> void:
	var levels := func(cards: Array) -> Dictionary:
		var best := {}
		for c in cards:
			for data in [c.data] + ([c.part] if c.part != null else []):
				for id in String(data.id).split("+"): best[id] = maxi(best.get(id, 0), c.level)
		return best
	var gear := []
	for card in run.deck + [run.you]: gear += card.items
	print("RUN ", JSON.stringify({"seed": run_seed, "player": run.player_class.id, "cleared": int(run.act > run.rules.worlds_per_run), "world": run.act,
		"floors": run.total_floor(), "gold": run.gold, "heroes": levels.call(run.heroes()),
		"spells": levels.call(run.deck.filter(func(c): return c.data.is_castable())), "skill_cards": levels.call(gear + run.bag()),
		"relics": run.relics.map(func(r): return String(r.id))}))
func median(list: Array) -> int:
	list.sort()
	return list[list.size() / 2]
## The final fight of every saved team (SNAP=dir) against each of VS, REPS battle seeds each: "F file encounter win seconds".
func replay():
	var dir := OS.get_environment("REPLAY")
	var files: Array = Array(DirAccess.get_files_at(dir)).filter(func(f): return f.ends_with(".json"))
	files.sort()
	var parts := maxi(int(OS.get_environment("PARTS_N")), 1)
	var vs := OS.get_environment("VS") if OS.has_environment("VS") else "hollow_queen,worldeater,first_champion,moth_empress,shade_knight,ember_tyrant,tide_leviathan"
	for i in range(int(OS.get_environment("PART_N")), files.size(), parts):
		for id in vs.split(",", false):
			for r in maxi(int(OS.get_environment("REPS")), 1):
				saves.file_path = dir.path_join(files[i])
				var ok: bool = saves.resume() != ""
				saves.file_path = UNUSED_SAVE
				if not ok:
					push_error("Broken snapshot " + files[i])
					continue
				for k in r: run.next_battle_seed()
				print("F %s %s %s" % [files[i], id, fight({}, load("res://data/encounters/%s.tres" % id))])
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
		4: return 6.0
		1: return 2.5 if hurt < 0.15 else 0.2
	return 2.0
func val(c): 
	if OS.get_environment("SOLO") == "1": return 0 if c.kind == 0 else (4 if c.is_gear() else (3 if run.find_instance(c) else 2))
	if is_caster(): # c.kind 0 = totem or companion
		var known: bool = run.find_instance(c) != null
		if c.is_totem(): return 4 if known or run.totems().size() < run.rules.max_totems else 1
		if c.kind == 0: return 4 if known or run.heroes().size() < run.companion_limit() else 1
		if c.is_gear(): return 3 if known or run.you.has_free_item_slot() else 1
		return 3 if known else 2
	if c.kind == 0: return 4 if run.heroes().size() < 6 or run.find_instance(c) else 1
	if c.is_gear(): return 3
	return 2 if run.find_instance(c) else 0
