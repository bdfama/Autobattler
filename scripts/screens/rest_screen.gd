extends Control
## Campfire: rest or one of the other options this campfire offers (free, pick one).

## The painted place behind the screen.
const PLACE := "campfire"
## Where your heroes sit: on the logs first.
const SPOTS := [[490.0, "south-east"], [796.0, "south-west"], [930.0, "west"], [350.0, "east"]]


func _ready() -> void:
	PlaceChoice.add_place(self, PLACE)
	var seated := PlaceChoice.add_heroes(self, SPOTS, 602.0, CampTalk.ordered(RunState.heroes()))
	PlaceChoice.add_flicker(self, Vector2(640, 560), Color(1.0, 0.5, 0.15, 0.3))
	PlaceChoice.add_health_row(self)
	UiKit.run_header(self)
	var row := PlaceChoice.tile_row(self)
	var options := RunState.rest_options()
	for i in options.size():
		var tile := _option_tile(options[i], i == 0)
		tile.name = "Option_%s" % options[i]
		row.add_child(tile)
	if RunState.rules.hearts_enabled:
		add_child(CampTalk.new().setup(seated, row))
	(row.get_child(0) as Control).grab_focus.call_deferred()


func _option_tile(option: StringName, first: bool) -> PlaceChoice:
	var tile := PlaceChoice.new()
	match option:
		&"remove":
			tile.setup("remove", "Reflect", first).add_line("Remove a card").pressed.connect(_remove)
		&"recruit":
			tile.setup("team", "Recruit", first).add_line("Recruit a hero").pressed.connect(_recruit)
		&"study":
			tile.setup("study", "Study", first).add_line("Upgrade a spell").pressed.connect(_study)
		&"meditate":
			tile.setup("refill", "Meditate", first).add_line("Refill all spells").pressed.connect(_meditate)
		&"purify":
			tile.setup("purify", "Purify", first).add_line("Remove all curses").pressed.connect(_purify)
			var names: PackedStringArray = []
			for affliction in RunState.afflictions:
				names.append(affliction.display_name)
			for card in RunState.curse_cards_in_deck():
				names.append(card.data.display_name)
			tile.tooltip_text = ", ".join(names)
		&"free_gems":
			tile.setup("unlock", "Loosen", first).add_line("Free all gems").pressed.connect(_free_gems)
			tile.tooltip_text = "Free all gems so you can move them."
		_:
			var wounded := RunState.wounded_heroes() > 0
			tile.setup("rest", "Rest", first, 48 if wounded else 96).add_line("+%d%%" % RunState.rules.rest_heal_percent, "heart")
			if wounded:
				tile.add_heal_lines(1.0)
			tile.pressed.connect(_rest)
			tile.tooltip_text = "Heal %d%% HP and your heroes to full." % RunState.rules.rest_heal_percent
	return tile


func _free_gems() -> void:
	RunState.unlock_gear()
	EventBus.go_to("map")


## The pick itself is on the map.
func _recruit() -> void:
	if RunState.rest_recruit():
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
