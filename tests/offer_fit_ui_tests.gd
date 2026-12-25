extends RefCounted
## rewards-and-shop A4: the info card of the close-up holds all its text, for everything it can show.
## A5: a hero with 2 own SKILLs and one per item slot shows them all, on screen.
## Part of tests/run_tests.gd.

var t ## The test run: check() and lib.
var state: Node
var db: Node
var popup_script: GDScript


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")
	db = t.root.get_node("CardDB")
	popup_script = load("res://scripts/ui/offer_popup.gd")


func run() -> void:
	state.start_run(db.library.classes[&"warrior"], 31)
	var infos: Array[Dictionary] = []
	for card: CardData in db.library.active_cards():
		var top: int = state.max_level_of(card)
		for level in range(1, (top if card.kind == CardData.Kind.HERO else 1) + 1):
			infos.append(popup_script.card_info(card, level))
		if card.kind == CardData.Kind.HERO:
			var made := CardInstance.new(card, top)
			made.origin = CardInstance.Origin.NATURE
			infos.append(popup_script.instance_info(made))
			infos.append(popup_script.fallen_info(made))
			var found: Dictionary = popup_script.card_info(card, top, CardInstance.Origin.MECH)
			popup_script.add_find_note(found, false)
			infos.append(found)
	for relic: RelicData in db.library.relics.values():
		infos.append(popup_script.relic_info(relic))
	for charm: CharmData in db.library.charms.values():
		infos.append(popup_script.charm_info(charm))
	var bad: PackedStringArray = []
	var voltstrider := 0
	for info in infos:
		var popup: Control = popup_script.new().setup(info)
		t.root.add_child(popup)
		await t.process_frame
		await t.process_frame
		var problem := _problem(popup)
		if problem != "":
			bad.append("%s (%s): %s" % [info["title"], info["kind"], problem])
		if info["title"] == "Voltstrider":
			voltstrider += 1
		popup.free()
	t.check(voltstrider > 0, "the Voltstrider is checked")
	t.check(bad.is_empty(), "%d of %d close-ups stick out: %s" % [bad.size(), infos.size(), "; ".join(bad.slice(0, 12))])
	await _test_five_skills()
	state.end_run(false)


func _test_five_skills() -> void:
	state.start_run(db.library.classes[&"warrior"], 5)
	state.pending_picks.clear()
	state.pending_level_ups.clear()
	var hero: CardInstance = state.deck.filter(func(c: CardInstance) -> bool: return c.data.kind == CardData.Kind.HERO)[0]
	hero.level = 3
	hero.perks.clear()
	for move: HeroMoveData in HeroMoveData.skills_of(hero.data.unit.unit_class).slice(0, 2):
		hero.perks.append(db.library.perks[StringName("skill_%s" % move.id)])
	hero.items.clear()
	for id: StringName in [&"holy_ray", &"shadow_bolt", &"frost_shard"]:
		hero.items.append(CardInstance.new(db.library.cards[id], 1))
	var names: Array = (hero.move_skills() + hero.item_moves()).map(func(m: HeroMoveData) -> String: return m.display_name)
	t.check(names.size() == 5, "2 own SKILLs and 3 from items")

	var screen := Control.new()
	screen.size = Vector2(1280, 720)
	t.root.add_child(screen)
	var picker: Control = load("res://scripts/ui/skill_picker.gd").open(screen, hero, true)
	await _check_shown(screen, picker, names, "All it does")
	picker.free()
	var front: Control = load("res://scripts/ui/card_view.gd").new().setup_instance(hero, false)
	screen.add_child(front)
	var words := ""
	for label: RichTextLabel in front.find_children("*", "RichTextLabel", true, false):
		words += label.get_parsed_text()
	t.check(names.all(func(n: String) -> bool: return words.contains(n)), "the card front names every SKILL")
	front.free()
	var next: PerkData = db.library.perks[StringName("skill_%s" % HeroMoveData.skills_of(hero.data.unit.unit_class)[2].id)]
	var own: Array[PerkData] = [hero.perks[0], hero.perks[1]]
	state.pending_level_ups.append({"card": hero, "options": own, "replace_with": next})
	var level_up: Control = load("res://scripts/ui/level_up_picker.gd").open_if_pending(screen)
	await _check_shown(screen, level_up, names, "level-up")
	level_up.free()
	state.pending_level_ups.clear()
	screen.free()


## Every name is written in `popup`, and nothing outside a scroll area leaves the screen.
func _check_shown(screen: Control, popup: Control, names: Array, what: String) -> void:
	await t.process_frame
	await t.process_frame
	var labels := popup.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	t.check(names.all(func(n: String) -> bool: return labels.has(n)), "%s lists every SKILL" % what)
	var out: PackedStringArray = []
	var area := screen.get_global_rect().grow(0.5)
	for button: Control in popup.find_children("*", "Button", true, false) + popup.find_children("SkillChip", "", true, false):
		if button.is_visible_in_tree() and not area.encloses(button.get_global_rect()):
			out.append(str(button.get_global_rect()))
	t.check(out.is_empty(), "%s stays on screen: %s" % [what, ", ".join(out)])


## What sticks out of the info card, "" when nothing does.
func _problem(popup: Control) -> String:
	var card := popup.get_node("InfoCard") as Control
	var wide: float = popup_script.TEXT_WIDTH
	var title := card.get_node("Title") as Control
	if title.size.x > popup_script.TITLE_WIDTH + 0.5:
		return "title %d wide" % title.size.x
	var kind := card.get_node("Kind") as Control
	if kind.get_combined_minimum_size().x > wide:
		return "kind line %d wide" % kind.get_combined_minimum_size().x
	var strip := card.get_node("Strip") as Control
	var row := strip.get_child(0) as Control
	if row.get_combined_minimum_size().x > strip.size.x or row.get_combined_minimum_size().y > strip.size.y:
		return "strip %s in %s" % [row.get_combined_minimum_size(), strip.size]
	var scroll := card.get_node("Text") as ScrollContainer
	var blocks := scroll.get_child(0) as Control
	var room := scroll.size.x
	if scroll.get_v_scroll_bar().visible:
		room -= scroll.get_v_scroll_bar().size.x
	if blocks.get_combined_minimum_size().x > room + 0.5:
		return "blocks %d wide in %d" % [blocks.get_combined_minimum_size().x, room]
	if blocks.get_combined_minimum_size().y > scroll.size.y + 0.5 and not scroll.get_v_scroll_bar().visible:
		return "text %d high without scrolling" % blocks.get_combined_minimum_size().y
	var frame := card.get_global_rect()
	for node: Control in card.find_children("*", "Control", true, false):
		if node is ScrollBar or not node.is_visible_in_tree():
			continue
		var rect := node.get_global_rect()
		# The slide-in moves the card and its children together.
		if rect.position.x < frame.position.x - 0.5 or rect.end.x > frame.end.x + 0.5:
			return "%s from %d to %d" % [node.name, rect.position.x - frame.position.x, rect.end.x - frame.position.x]
	return ""
