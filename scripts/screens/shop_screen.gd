extends Control
## Buy cards, remove a card or upgrade a card.

var _offers: Array[CardData] = []
var _sold: Dictionary = {}
var _removed_here: bool = false
var _root: Control


func _ready() -> void:
	_offers = RunState.random_cards(5)
	_build()


func _build() -> void:
	if _root != null:
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	UiKit.run_header(_root)
	var column := UiKit.centered_column(_root, 14)
	column.add_child(UiKit.title("Shop"))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	column.add_child(row)
	for i in _offers.size():
		var card := _offers[i]
		var slot := VBoxContainer.new()
		slot.add_child(CardView.new().setup(card, 0, false))
		var price := card.get_shop_price()
		var buy := UiKit.button("Sold" if _sold.has(i) else "Buy %dg" % price, _buy.bind(i), 192)
		buy.disabled = _sold.has(i) or RunState.gold < price
		slot.add_child(buy)
		row.add_child(slot)
	var services := HBoxContainer.new()
	services.alignment = BoxContainer.ALIGNMENT_CENTER
	services.add_theme_constant_override("separation", 14)
	column.add_child(services)
	var remove := UiKit.button("Remove a card (%dg)" % RunState.REMOVE_PRICE, _remove, 260)
	remove.disabled = _removed_here or RunState.gold < RunState.REMOVE_PRICE or RunState.deck.size() <= 1
	services.add_child(remove)
	var upgrade := UiKit.button("Upgrade a card (%dg)" % RunState.UPGRADE_PRICE, _upgrade, 260)
	upgrade.disabled = RunState.gold < RunState.UPGRADE_PRICE
	services.add_child(upgrade)
	services.add_child(UiKit.button("Leave", _leave))


func _buy(index: int) -> void:
	if RunState.spend_gold(_offers[index].get_shop_price()):
		RunState.add_card(_offers[index])
		_sold[index] = true
		_build()


func _remove() -> void:
	var picker := DeckPicker.new().setup(DeckPicker.Mode.REMOVE, "Remove which card?")
	picker.picked.connect(func(index: int) -> void:
		if RunState.spend_gold(RunState.REMOVE_PRICE):
			RunState.remove_card(index)
			_removed_here = true
		_build())
	add_child(picker)


func _upgrade() -> void:
	var picker := DeckPicker.new().setup(DeckPicker.Mode.UPGRADE, "Upgrade which card?")
	picker.picked.connect(func(index: int) -> void:
		if RunState.spend_gold(RunState.UPGRADE_PRICE):
			RunState.upgrade_card(index)
		_build())
	add_child(picker)


func _leave() -> void:
	RunState.advance_floor()
	EventBus.go_to("map")
