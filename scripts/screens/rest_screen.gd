extends Control
## Campfire: heal or upgrade a card for free.


func _ready() -> void:
	UiKit.run_header(self)
	var column := UiKit.centered_column(self, 16)
	column.add_child(UiKit.title("Campfire"))
	column.add_child(UiKit.button("Rest: heal %d%% HP" % RunState.REST_HEAL_PERCENT, _rest, 320))
	column.add_child(UiKit.button("Train: upgrade a card", _train, 320))


func _rest() -> void:
	RunState.rest_heal()
	_done()


func _train() -> void:
	var picker := DeckPicker.new().setup(DeckPicker.Mode.UPGRADE, "Upgrade which card?")
	picker.picked.connect(func(index: int) -> void:
		RunState.upgrade_card(index)
		_done())
	add_child(picker)


func _done() -> void:
	RunState.advance_floor()
	EventBus.go_to("map")
