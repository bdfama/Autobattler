extends Control
## Campfire: heal, remove a card, upgrade or refill spells, or purify all curses (free, pick one).


func _ready() -> void:
	UiKit.run_header(self)
	var column := UiKit.centered_column(self, 16)
	column.add_child(UiKit.title("Campfire"))
	column.add_child(UiKit.button("Rest: heal %d%% HP, heroes to full" % RunState.rules.rest_heal_percent, _rest, 320))
	column.add_child(UiKit.button("Reflect: remove a card", _remove, 320))
	if not RunState.upgradable_spells().is_empty():
		column.add_child(UiKit.button("Study: upgrade a spell", _study, 320))
	if RunState.can_refill_spells():
		column.add_child(UiKit.button("Meditate: refill all spells", _meditate, 320))
	if RunState.has_curses():
		var purify := UiKit.button("Purify: remove all curses", _purify, 320)
		var names: PackedStringArray = []
		for affliction in RunState.afflictions:
			names.append(affliction.display_name)
		for card in RunState.curse_cards_in_deck():
			names.append(card.data.display_name)
		purify.tooltip_text = ", ".join(names)
		column.add_child(purify)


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
