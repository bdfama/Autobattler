extends RefCounted
## Davy's notes of 25 Dec, the UI half: no item slot for the Warrior, even choices in the
## level-up picker, formula and stat colors. Part of tests/run_tests.gd.

var t ## The test run: check() and lib.
var state: Node


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")


func run() -> void:
	_test_no_item_slot()
	await _test_even_choices()
	_test_rules_colors()
	await _test_card_raise()
	await _test_legendary()


func _test_no_item_slot() -> void:
	state.start_run(t.lib.classes[&"warrior"], 1)
	var screen: GDScript = load("res://scripts/ui/equip_screen.gd")
	var had: int = state.you.slots
	state.you.slots = 0
	t.check(not screen.shown_heroes().has(state.you), "no item panel without slots")
	state.you.slots = 1
	t.check(screen.shown_heroes().has(state.you), "a panel with a slot")
	state.you.slots = had


func _test_even_choices() -> void:
	var card: CardInstance = state.heroes()[0] if not state.heroes().is_empty() else CardInstance.new(t.lib.cards[&"bloomtender"])
	var options: Array[PerkData] = []
	for text: String in ["Short.", "A much longer text that takes several lines in the box, and then some more words to fill it up.", "Mid text on two lines or so."]:
		var perk := PerkData.new()
		perk.display_name = "Choice"
		perk.description = text
		options.append(perk)
	state.pending_level_ups.assign([{"card": card, "options": options}])
	var picker: Control = load("res://scripts/ui/level_up_picker.gd").new()
	t.root.add_child(picker)
	for i in 3:
		await t.process_frame
	var sizes := {}
	for i in 3:
		sizes[(picker.find_child("Option_%d" % i, true, false) as Control).size] = true
	t.check(sizes.size() == 1, "every choice has the same size: %s" % [sizes.keys()])
	picker.free()
	state.pending_level_ups.clear()


func _test_rules_colors() -> void:
	var made := RulesText.bbcode("Heals 23 (1.5 x MAGIC). Gain Strength and Crit, ATTACK.")
	t.check(made.contains("[font_size=13]("), "a formula is smaller")
	for part: Array in [["MAGIC", RulesText.MAGIC_TEXT], ["ATTACK", RulesText.ATTACK_TEXT],
			["Strength", RulesText.ATTACK_TEXT], ["Crit", RulesText.CRIT_TEXT]]:
		t.check(made.contains("[color=#%s]%s[/color]" % [(part[1] as Color).to_html(false), part[0]]), "color of " + part[0])
		t.check(RulesText.contrast(part[1], UiKit.DEEP_TEAL) >= 4.5, part[0] + " reads")


## The boss's free level: offered on the rewards screen, stays until used or skipped.
func _test_card_raise() -> void:
	state.start_run(t.lib.classes[&"warrior"], 1)
	state.card_raise = true
	for skip: bool in [false, true]:
		state.card_raise = true
		var shop: Control = load("res://scenes/screens/rewards.tscn").instantiate()
		t.root.add_child(shop)
		await t.process_frame
		var picker := shop.get_node_or_null("CardRaise")
		t.check(picker != null, "the rewards offer the raise")
		var card: CardInstance = state.upgradable_spells()[0]
		var level := card.level
		var gold: int = state.gold
		var close := picker.find_child("CloseDeck", true, false) as Button
		t.check(close.text.contains(str(state.rules.card_raise_skip_gold)), "Skip names the gold")
		if skip:
			close.pressed.emit()
			t.check(state.gold == gold + state.rules.card_raise_skip_gold, "skipping pays the gold")
		else:
			picker.picked.emit(card)
			t.check(card.level == level + 1, "the picked card gains a level")
		t.check(not state.has_card_raise(), "and the raise is gone")
		shop.free()
	# A hero is in the list too, and its level-up choices open at once.
	state.pending_level_ups.clear()
	var heroes: Array = state.raisable().filter(func(c: CardInstance) -> bool: return c.data.kind == CardData.Kind.HERO)
	t.check(not heroes.is_empty(), "a hero can be raised")
	if not heroes.is_empty():
		state.card_raise = true
		var shop: Control = load("res://scenes/screens/rewards.tscn").instantiate()
		t.root.add_child(shop)
		await t.process_frame
		(shop.get_node("CardRaise") as DeckPicker).picked.emit(heroes[0])
		t.check(shop.get_children().any(func(c: Node) -> bool: return c is LevelUpPicker), "the hero's level-up opens")
		shop.free()
	state.pending_level_ups.clear()


func _test_legendary() -> void:
	var hero: CardInstance
	for card: CardData in t.lib.cards.values():
		if card.unit != null and card.unit.id == &"bloom_engine" and card.kind == CardData.Kind.HERO:
			hero = CardInstance.new(card, 3)
	var perk := PerkData.new()
	perk.display_name = "Choice"
	state.pending_level_ups.assign([{"card": hero, "level": 3, "ultimate": true, "options": [perk] as Array[PerkData]}])
	var picker: Control = load("res://scripts/ui/level_up_picker.gd").new()
	t.root.add_child(picker)
	await t.process_frame
	var block := picker.find_child("Legendary", true, false)
	t.check(block != null and block.find_child("Title", true, false) != null, "level 3 shows the ULTIMATE as a gold block")
	picker.free()
	state.pending_level_ups.clear()
