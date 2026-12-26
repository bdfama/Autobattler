extends RefCounted
## Card, player skill, hero move, fusion skill and relic texts name the figure ("DAVID", or "GWYN"
## for Gwyn), never "You" or "{you}". Part of tests/run_tests.gd.

## Wording of the figure that must not be in a text (regular expressions): You or you as the subject of
## what happens to the figure. Texts to the reader keep it ("your next card", "You draw", "You field").
const BANNED := ["\\bYou (lose|gain|take|get|are|die|drop|stand|can't die|loses|gains|takes|gets|dies)\\b", "\\b(to|or|and|spare) you\\b", "\\byou (lose|gain|take|lost|get)\\b", "{you}"]

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_names()
	_test_every_text()


func _test_names() -> void:
	var run_state: Node = (Engine.get_main_loop() as SceneTree).root.get_node("RunState")
	var before: PlayerClassData = run_state.player_class
	var shown_before := PlayerClassData.viewed
	run_state.player_class = null
	PlayerClassData.viewed = t.lib.classes[&"mage"]
	t.check(PlayerClassData.card_name() == "GWYN", "outside a run the deck builder tab names the figure: GWYN")
	PlayerClassData.viewed = t.lib.classes[&"warrior"]
	t.check(PlayerClassData.card_name() == "DAVID", "outside a run the Warrior tab names DAVID")
	PlayerClassData.viewed = null
	t.check(PlayerClassData.card_name() == "DAVID", "without any tab the class last chosen or the Warrior: DAVID")
	t.check(PlayerClassData.fill_you("{you} gains 1 Block") == "DAVID gains 1 Block", "fill_you puts the name in")
	run_state.player_class = t.lib.classes[&"mage"]
	t.check(PlayerClassData.card_name() == "GWYN", "a run of Gwyn names GWYN")
	t.check(t.card("open_vein").build_description(1).begins_with("GWYN loses"), "Gwyn's Open Vein: " + t.card("open_vein").build_description(1))
	run_state.player_class = before
	PlayerClassData.viewed = shown_before


func _test_every_text() -> void:
	var run_state: Node = (Engine.get_main_loop() as SceneTree).root.get_node("RunState")
	var before: PlayerClassData = run_state.player_class
	var shown_before := PlayerClassData.viewed
	for id: StringName in [&"warrior", &"mage"]:
		var player: PlayerClassData = t.lib.classes[id]
		var name := player.player_name.to_upper()
		var other := "GWYN" if name == "DAVID" else "DAVID"
		run_state.player_class = player
		PlayerClassData.viewed = player
		var bad: PackedStringArray = []
		for text: String in _texts():
			var clash := BANNED.filter(func(pattern: String) -> bool: return RegEx.create_from_string(pattern).search(text) != null)
			if not clash.is_empty() or text.contains(other):
				bad.append("%s [%s]" % [text, ", ".join(clash)])
		t.check(bad.is_empty(), "%s: texts name the figure as %s: %s" % [id, name, "; ".join(bad.slice(0, 5))])
	run_state.player_class = before
	PlayerClassData.viewed = shown_before


## Every text of the content that the figure can read, built as the game builds it.
func _texts() -> Array[String]:
	var texts: Array[String] = []
	var level: int = t.lib.rules.max_level
	for card: CardData in t.lib.cards.values():
		texts.append(card.build_description(1))
		texts.append(card.build_description(level))
	for card: CardData in t.lib.player_skills.values():
		texts.append(card.build_description(1))
		texts.append(card.build_description(level))
	for relic: RelicData in t.lib.relics.values():
		texts.append(relic.build_description())
	for relic: RelicData in t.lib.afflictions.values():
		texts.append(relic.build_description())
	for relic: RelicData in t.lib.blessings.values():
		texts.append(relic.build_description())
	for move: HeroMoveData in HeroMoveData.all():
		texts.append(move.describe_with({}))
	for unit: UnitData in t.lib.units.values():
		var fusion := FusionSkillData.of(unit)
		if fusion != null:
			texts.append(fusion.describe(unit, level, 1.0))
	return texts
