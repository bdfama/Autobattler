extends Control
## Campfire: rest or one of the other options this campfire offers (free, pick one).


func _ready() -> void:
	ScreenBackdrop.add_to(self)
	UiKit.run_header(self)
	var column := UiKit.screen_panel(self, 16, true)
	column.add_child(UiKit.title("Campfire"))
	for option in RunState.rest_options():
		column.add_child(_option_button(option))
	var hint := UiKit.label("Other campfires offer other things.", 15, UiKit.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hint)


func _option_button(option: StringName) -> Button:
	match option:
		&"remove":
			return UiKit.button("Reflect: remove a card", _remove, 420)
		&"study":
			return UiKit.button("Study: upgrade a spell", _study, 420)
		&"meditate":
			return UiKit.button("Meditate: refill all spells", _meditate, 420)
		&"purify":
			var purify := UiKit.button("Purify: remove all curses", _purify, 420)
			var names: PackedStringArray = []
			for affliction in RunState.afflictions:
				names.append(affliction.display_name)
			for card in RunState.curse_cards_in_deck():
				names.append(card.data.display_name)
			purify.tooltip_text = ", ".join(names)
			return purify
		&"free_gems":
			return UiKit.button("Loosen: free all gems to move them", _free_gems, 420)
	return UiKit.primary_button("Rest: heal %d%% HP, heroes to full" % RunState.rules.rest_heal_percent, _rest, 420)


func _free_gems() -> void:
	RunState.unlock_gear()
	EventBus.go_to("map")


func _rest() -> void:
	RunState.rest_heal()
	EventBus.go_to("map")


func _meditate() -> void:
	RunState.refill_spells()
	EventBus.go_to("map")


func _study() -> void:
	var picker := DeckPicker.new().setup(DeckPicker.Mode.UPGRADE, "Upgrade which spell?")
	picker.picked.connect(func(card: CardInstance) -> void:
		RunState.upgrade_spell(card.data)
		LevelUpPicker.open_if_pending(self, func() -> void: EventBus.go_to("map")))
	add_child(picker)


func _remove() -> void:
	var picker := DeckPicker.new().setup(DeckPicker.Mode.REMOVE, "Remove which card, hero or skill?")
	picker.picked.connect(func(card: CardInstance) -> void:
		RunState.remove_card(card)
		EventBus.go_to("map"))
	add_child(picker)


func _purify() -> void:
	RunState.purify()
	EventBus.go_to("map")
