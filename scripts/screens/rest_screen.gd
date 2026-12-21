extends Control
## Campfire: heal or remove a card for free.


func _ready() -> void:
	UiKit.run_header(self)
	var column := UiKit.centered_column(self, 16)
	column.add_child(UiKit.title("Campfire"))
	column.add_child(UiKit.button("Rest: heal %d%% HP" % RunState.rules.rest_heal_percent, _rest, 320))
	column.add_child(UiKit.button("Reflect: remove a card", _remove, 320))


func _rest() -> void:
	RunState.rest_heal()
	EventBus.go_to("map")


func _remove() -> void:
	var picker := DeckPicker.new().setup(DeckPicker.Mode.REMOVE, "Remove which card?")
	picker.picked.connect(func(card: CardInstance) -> void:
		RunState.remove_card(card)
		EventBus.go_to("map"))
	add_child(picker)
