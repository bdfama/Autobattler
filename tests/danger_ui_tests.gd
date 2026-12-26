extends RefCounted
## David in danger on the screen (DangerView): line, badges, arrows, red edge.
## Part of tests/run_tests.gd. UI scripts need the autoloads, so they are not named by class here.

var t ## The test run: check(), card(), _battle_screen().


func _init(tests) -> void:
	t = tests


func run() -> void:
	_test_shown_in_hp()
	print("Danger UI")
	var screen: Control = await t._battle_screen(0, {Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	screen._start_fight()
	screen.set_process(false)
	var sim: BattleSim = screen.sim
	var you := sim.commander
	screen._look._show_intents()
	var danger: Control = screen.find_child("Danger", true, false)
	var bar: Control = screen.find_child("You", true, false)
	var named := PlayerClassData.you_name()
	var coming := EnemyPlans.on_you(EnemyPlans.all(sim), sim)
	t.check(not danger.marked().is_empty(), "somebody is marked")
	t.check(danger.arrows().size() == danger.marked().size(), "one arrow per marked enemy, without a mouse")
	t.check(danger.line().contains(named) and danger.line().begins_with(str(coming["attackers"])),
		"the line counts them: %s" % danger.line())
	t.check(bar.losing() > 0 and not danger.edge_on(), "the drop blinks, no edge at full HP")
	var id: String = danger.marked()[0]
	screen._look.show_enemy(id)
	t.check(screen.find_child("Marked", true, false) != null, "the enemy panel says it goes for %s" % named)
	screen._look.close_enemy()

	var before: int = bar.losing()
	you.shield = 100000
	screen._look._show_intents()
	t.check(bar.losing() < before, "Shield lowers the loss")
	you.shield = 0

	you.hp = 1
	screen._look._show_intents()
	t.check(danger.line() == "%s dies this turn!" % named, "deadly: %s" % danger.line())
	t.check(danger.edge_on(), "the edge pulses when low")

	for foe: BattleUnit in sim.living(BattleSim.Team.ENEMY):
		foe.stun_ticks = sim.turn_ticks()
	screen._look._show_intents()
	t.check(danger.marked().is_empty() and danger.arrows().is_empty() and danger.line() == "" and bar.losing() == 0,
		"stunned enemies lose badge, arrow and line")

	sim.planning = false
	screen._look._show_intents()
	t.check(danger.edge_on(), "the edge stays while the turn runs")
	sim.marks = null
	screen._look._show_intents()
	t.check(not danger.edge_on() and danger.line() == "", "nothing without marks")
	screen.queue_free()
	await t.process_frame


## The numbers over an enemy that goes for You are in your HP, like the line over your plate.
func _test_shown_in_hp() -> void:
	var you := BattleUnit.new()
	you.is_commander = true
	t.check(PlayerHp.shown_damage(you, 7) == 5 and PlayerHp.shown_damage(you, 1) == 1 and PlayerHp.shown_damage(you, 0) == 0, "damage on You is shown in HP")
	t.check(PlayerHp.shown_damage(BattleUnit.new(), 7) == 7, "damage on a hero stays as it is")
