extends Control
## Campfire: rest or one of the other options this campfire offers (free, pick one).


func _ready() -> void:
	ScreenBackdrop.add_to(self)
	UiKit.run_header(self)
	var column := UiKit.screen_panel(self, 16, true)
	column.add_child(UiKit.title("Campfire"))
	for option in RunState.rest_options():
		column.add_child(_option_button(option))


func _option_button(option: StringName) -> Button:
	match option:
		&"remove":
			return UiKit.button("Remove a card", _remove, 340)
		&"study":
			return UiKit.button("Upgrade a spell", _study, 340)
		&"meditate":
			return UiKit.button("Refill all spells", _meditate, 340)
		&"purify":
			var purify := UiKit.button("Remove all curses", _purify, 340)
			var names: PackedStringArray = []
			for affliction in RunState.afflictions:
				names.append(affliction.display_name)
			for card in RunState.curse_cards_in_deck():
				names.append(card.data.display_name)
			purify.tooltip_text = ", ".join(names)
			return purify
		&"free_gems":
			var free := UiKit.button("Free stuck skills", _free_gems, 340)
			free.tooltip_text = "Skills that got stuck in a fight can be moved again."
			return free
	var rest := UiKit.icon_button("Rest", "heart", "+%d%%" % RunState.rules.rest_heal_percent, UiKit.INK, _rest, 340, "", true, true)
	rest.tooltip_text = "You heal %d%% of your HP, your heroes heal to full." % RunState.rules.rest_heal_percent
	return rest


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
