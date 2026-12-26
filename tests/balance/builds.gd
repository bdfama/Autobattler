extends SceneTree
## Plays the 12 example builds (builds.json) against normal fights and a boss of a world.
## N fights per build (default 24), ACT 1 or 2, BUILD=<id> for one. Per build three decks: "own" as
## written, "strike" with the payoff swapped for a basic attack of the same Player. Columns: fights
## won, turns (median) of normal fights and of the boss, the share of an enemy bar one payoff takes.

const Bot := preload("res://scripts/battle/battle_bot.gd")
const ROWS := {0: 5, 1: 7, 2: 9}

var lib := ContentLibrary.new()
var act := 1


func _initialize() -> void:
	lib.load_all()
	act = int(OS.get_environment("ACT")) if OS.has_environment("ACT") else 1
	var count := int(OS.get_environment("N")) if OS.has_environment("N") else 24
	var builds: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/balance/builds.json"))
	print("world %d, %d fights per deck, 1 in 4 a boss" % [act, count])
	for build: Dictionary in builds:
		if OS.has_environment("BUILD") and OS.get_environment("BUILD") != build["id"]:
			continue
		for swap in [false, true]:
			_measure(build, swap, count)
	quit()


func _measure(build: Dictionary, swap: bool, count: int) -> void:
	var won := [0, 0]
	var turns := [[], []]
	var bites := []
	for i in count:
		var boss := i % 4 == 3
		var sim := _fight(build, swap, boss, i, bites)
		won[int(boss)] += int(sim.winner == "player")
		turns[int(boss)].append(sim.turn)
	for list: Array in turns + [bites]:
		list.sort()
	print("%-10s %-6s normal %2d/%d in %s turns, boss %d/%d in %s, payoff %s (played %d)" % [build["id"], "strike" if swap else "own",
		won[0], turns[0].size(), _middle(turns[0]), won[1], turns[1].size(), _middle(turns[1]),
		"%d%%" % roundi(100.0 * float(_middle(bites))) if not bites.is_empty() else "-", bites.size()])


func _middle(list: Array) -> Variant:
	return list[list.size() / 2] if not list.is_empty() else 0


func _fight(build: Dictionary, swap: bool, boss: bool, index: int, bites: Array) -> BattleSim:
	var player: PlayerClassData = lib.classes[StringName(build["class"])]
	var level := act + 1 # The levels a run usually has halfway a world.
	var pool := lib.encounters.values().filter(func(e: EncounterData) -> bool:
		return (e.kind == EncounterData.Kind.BOSS) if boss else (e.kind == EncounterData.Kind.NORMAL and e.min_act <= act))
	pool.sort_custom(func(a: EncounterData, b: EncounterData) -> bool: return String(a.id) < String(b.id))
	var team := []
	for id: String in build.get("team", []):
		if team.size() < 2 + act:
			_place(team, CardInstance.new(lib.cards[StringName(id)], level))
	var no_relics: Array[RelicData] = []
	var hp := PlayerHp.to_points(player.max_hp)
	var sim := BattleSim.new(lib.rules, hp, hp, team, pool[index % pool.size() if not boss else (index / 4) % pool.size()], 10 if boss else 5,
		no_relics, 1000 + index, act, null, {}, null, player.enemy_hp_factor(act), player.enemy_attack_factor(act))
	sim.card_power = player.card_power(act)
	sim.damage_taken = player.damage_taken
	sim.hold_skills = true
	sim.use_player_skills(player.skills)
	var rng := RandomNumberGenerator.new()
	rng.seed = index
	var cards: Array[CardInstance] = []
	for id: String in build["cards"]:
		cards.append(CardInstance.new(lib.cards[StringName(build["strike"] if swap and id == build["payoff"] else id)], act))
	var deck := FightDeck.new(lib.rules, cards, 5, 3, rng)
	sim.start()
	var planned := 0
	while not sim.finished:
		if sim.planning:
			if sim.turn > planned:
				planned = sim.turn
				if planned > 1:
					deck.new_hand()
			_plan(sim, deck, build["payoff"], bites)
			deck.end_turn()
			sim.end_turn()
		_events(sim, sim.step(), deck)
	return sim


## The cards of one turn, like BattleBot.play_turn, but cards and energy won on the way count at once.
func _plan(sim: BattleSim, deck: FightDeck, payoff: String, bites: Array) -> void:
	Bot.play_skills(sim, deck)
	while not sim.finished:
		var card := Bot.pick_card(sim, deck.hand, deck.energy)
		if card == null or (Bot.worth(sim, card.data.combo_type, sim.outlook(card)) < -0.35 and deck.held() + deck.hand_size <= deck.hand_limit) \
				or not deck.pay(card):
			break
		var before := {}
		for foe in sim.living(BattleSim.Team.ENEMY):
			before[foe] = foe.hp
		sim.play_spell(card)
		if String(card.data.id) == payoff:
			var bite := 0.0
			for foe: BattleUnit in before:
				bite = maxf(bite, float(before[foe] - maxi(foe.hp, 0)) / foe.max_hp)
			bites.append(bite)
		deck.put_away(card)
		_events(sim, sim.take_events(), deck)
		Bot.play_skills(sim, deck)


func _events(_sim: BattleSim, events: Array, deck: FightDeck) -> void:
	for event: Dictionary in events:
		match event["type"]:
			"energy_request", "energy_regen":
				deck.add_energy(event["amount"])
			"return_card":
				deck.return_card(event)
			"draw_request":
				deck.draw(event["count"])
			_:
				deck.wisp_event(event)


func _place(team: Array, card: CardInstance) -> void:
	for x in [3, 2, 4, 1, 5, 0, 6]:
		var cell := Vector2i(x, ROWS[int(card.data.unit.preferred_zone)])
		if not team.any(func(t: Dictionary) -> bool: return t["cell"] == cell):
			team.append({"card": card, "cell": cell})
			return
