extends RefCounted
## The run's side of the bench: how many heroes you can own, and no "On DAVID" text for a class
## that wears no items. Part of tests/run_tests.gd.

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	var run_state: Node = t.root.get_node("RunState")
	var db: Node = t.root.get_node("CardDB")
	var rules: GameRules = db.rules
	var warrior: PlayerClassData = db.library.classes[&"warrior"]
	var mage: PlayerClassData = db.library.classes[&"mage"]

	run_state.start_run(warrior, 5)
	t.check(rules.bench_places == 2 and run_state.board_limit() == 1 and run_state.roster_limit() == 3, "one slot, two on the bench")
	for id: String in ["wildspark", "cryo_frame", "bloom_engine", "nullwing", "briarwyn"]:
		if run_state.heroes().size() < run_state.roster_limit():
			run_state.acquire(db.library.cards[StringName(id)])
	var extra: CardData = db.library.cards[&"briarwyn"]
	t.check(run_state.heroes().size() == 3 and not run_state.can_acquire(extra), "a full bench takes no new hero")
	run_state.acquire(extra)
	t.check(run_state.heroes().size() == 3, "nor does acquire")
	var own: CardInstance = run_state.heroes()[1] # Not the starter: its shop level is taken.
	t.check(run_state.can_acquire(own.data), "one of yours can still level up")
	run_state.pending_next_act = true
	t.check(run_state.board_limit() == 3 and run_state.roster_limit() == 5 and run_state.can_acquire(extra), "a beaten boss makes room")
	run_state.pending_next_act = false
	run_state.deck.append(CardInstance.new(extra))
	t.check(run_state.heroes().size() == 4 and run_state.roster_limit() == 3, "an old save keeps what it has")
	run_state.act = 20
	t.check(run_state.roster_limit() == 5, "Eternal gives no more room")

	var items: Array = ["flame_edge", "concussion"]
	for id: String in items:
		t.check(not "On DAVID" in t.card(id).build_description(2), "%s without figure text for David" % id)
	run_state.start_run(mage, 5)
	t.check(run_state.roster_limit() == rules.roster_size, "no bench limit without a board")
	for id: String in items:
		t.check("On GWYN: +" in t.card(id).build_description(2), "%s keeps the figure text for Gwyn" % id)
	run_state.start_run(warrior, 1)
