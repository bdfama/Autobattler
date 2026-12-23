extends Control
## Pick who you play as before a run: each class has its own HP, passive and deck.


func _ready() -> void:
	ScreenBackdrop.add_to(self)
	var column := UiKit.centered_column(self, 14)
	var heading := UiKit.title("Choose your hero")
	column.add_child(heading)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 32)
	column.add_child(row)
	for player_class in CardDB.all_classes():
		row.add_child(_class_panel(player_class))
	var back := UiKit.button("Back", func() -> void: EventBus.go_to("main_menu"), 200)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(back)


func _class_panel(player_class: PlayerClassData) -> PanelContainer:
	var color := UiKit.element_color(player_class.element)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(400, 0)
	var selected := String(player_class.id) == SaveManager.last_class
	panel.add_theme_stylebox_override("panel", UiKit.big_panel_style(UiKit.BLUE, UiKit.GOLD) if selected
		else UiKit.panel_style(UiKit.BLUE_DARK, color).roomy())
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)

	var portrait := TextureRect.new() if player_class.art != null else null
	if portrait != null:
		portrait.texture = player_class.art
		portrait.custom_minimum_size = Vector2(0, 120)
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		box.add_child(portrait)
	else:
		var placeholder := Panel.new()
		placeholder.custom_minimum_size = Vector2(0, 120)
		placeholder.add_theme_stylebox_override("panel", UiKit.panel_style(color.darkened(0.3), color, 2))
		var initial := UiKit.label(player_class.display_name.left(1), 64, UiKit.INK)
		initial.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		placeholder.add_child(initial)
		box.add_child(placeholder)

	var name_label := UiKit.label(player_class.display_name, 30, UiKit.SAND)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(name_label)
	var description := RulesText.create(player_class.description, CardData.Element.NEUTRAL, 360, 16)
	box.add_child(description)
	var numbers := HBoxContainer.new()
	numbers.alignment = BoxContainer.ALIGNMENT_CENTER
	numbers.add_theme_constant_override("separation", 28)
	numbers.add_child(UiKit.stat("heart", str(player_class.max_hp), 20, UiKit.HP_COLOR, "Your HP"))
	numbers.add_child(UiKit.stat("coin", str(player_class.starting_gold), 20, UiKit.COIN_COLOR, "Starting gold"))
	box.add_child(numbers)
	if player_class.passive != null:
		var passive := UiKit.label("%s: %s" % [player_class.passive.display_name, player_class.passive_text()], 16, UiKit.ORANGE)
		passive.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		passive.custom_minimum_size = Vector2(360, 0)
		box.add_child(passive)
	var deck := UiKit.label("Deck: " + _deck_summary(SaveManager.get_deck(player_class)), 16, UiKit.MUTED)
	deck.mouse_filter = Control.MOUSE_FILTER_PASS
	deck.tooltip_text = _start_text(SaveManager.get_deck(player_class))
	box.add_child(deck)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	box.add_child(UiKit.primary_button("Play as %s" % player_class.display_name, _play.bind(player_class), 360))
	box.add_child(UiKit.button("Edit deck", _edit_deck.bind(player_class), 360))
	return panel


## Which heroes and gear of the deck a run starts with.
static func _start_text(deck: Array[CardData]) -> String:
	var heroes := deck.filter(func(c: CardData) -> bool: return c.kind == CardData.Kind.HERO).size()
	var gear := deck.filter(func(c: CardData) -> bool: return c.is_gear()).size()
	var parts: PackedStringArray = []
	for entry: Array in [[mini(heroes, CardDB.rules.starting_heroes), "hero", "heroes"], [mini(gear, CardDB.rules.starting_gear), "skill", "skills"]]:
		if entry[0] > 0:
			parts.append("%d random %s" % [entry[0], entry[1] if entry[0] == 1 else entry[2]])
	if parts.is_empty():
		return "You start with only your cards."
	return "You start with %s from it. Win fights to get the rest." % " and ".join(parts)


static func _deck_summary(deck: Array[CardData]) -> String:
	var counts := {}
	for card in deck:
		counts[card.kind] = counts.get(card.kind, 0) + 1
	var parts: PackedStringArray = []
	for kind: CardData.Kind in [CardData.Kind.HERO, CardData.Kind.ITEM, CardData.Kind.SPELL, CardData.Kind.PLAYER]:
		if counts.has(kind):
			var word := CardData.kind_name(kind).to_lower()
			if counts[kind] > 1:
				word += "es" if word == "hero" else "s"
			parts.append("%d %s" % [counts[kind], word])
	return ", ".join(parts)


func _play(player_class: PlayerClassData) -> void:
	SaveManager.last_played = String(player_class.id)
	SaveManager.set_last_class(player_class)
	RunState.start_run(player_class)
	EventBus.go_to("map")


func _edit_deck(player_class: PlayerClassData) -> void:
	SaveManager.set_last_class(player_class)
	EventBus.go_to("deck_builder")
