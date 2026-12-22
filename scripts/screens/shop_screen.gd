extends Control
## Buy cards (duplicates of heroes and items level them up), buy a relic or remove a card.

var _offers: Array[CardData] = []
## Origin of each offered hero; stays shown after it is sold.
var _origins: Array[CardInstance.Origin] = []
var _relic: RelicData
var _sold: Dictionary = {}
var _relic_sold: bool = false
var _removed_here: bool = false
var _upgraded_here: bool = false
var _message: String = ""
var _root: Control


func _ready() -> void:
	ScreenBackdrop.add_to(self)
	_offers = RunState.random_cards(5)
	for card in _offers:
		_origins.append(RunState.offered_origin(card))
	var relics := RunState.random_relics(1)
	_relic = relics[0] if not relics.is_empty() else null
	_build()


func _build() -> void:
	if _root != null:
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	UiKit.run_header(_root)
	var column := UiKit.centered_column(_root, 8)
	UiKit.below_header(column)
	column.add_child(UiKit.title("Shop"))
	if _message != "":
		var msg := UiKit.label(_message, 16, Color("7fd69c"))
		msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(msg)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	UiKit.group(column).add_child(row)
	for i in _offers.size():
		var card := _offers[i]
		var slot := VBoxContainer.new()
		var level := RunState.level_after_acquire(card)
		var price := card.get_shop_price()
		var can_buy := not _sold.has(i) and RunState.gold >= price and RunState.can_acquire(card)
		var view := CardView.new().setup(card, mini(level, RunState.rules.max_level), true)
		view.dimmed = not can_buy
		view.pressed.connect(_buy.bind(i))
		slot.add_child(view)
		if card.kind == CardData.Kind.HERO:
			var origin: CardInstance.Origin = _origins[i]
			var tag := UiKit.label(String(CardInstance.Origin.keys()[origin]).capitalize(), 14, UiKit.origin_color(origin).lightened(0.35))
			tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			slot.add_child(tag)
		var gone := "Sold" if _sold.has(i) else ("Max level" if not RunState.can_acquire(card) else "")
		var buy := UiKit.button(gone, _buy.bind(i), 192) if gone != "" \
			else UiKit.price_button("", price, _buy.bind(i), 192, "" if level == 1 else "→ Lv%d" % level, can_buy)
		buy.disabled = not can_buy
		buy.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END # In one row.
		slot.add_child(buy)
		row.add_child(slot)
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 24)
	column.add_child(bottom)
	if _relic != null:
		var relic_button := UiKit.relic_card(_relic, _buy_relic, "Sold" if _relic_sold else "", 400, 0 if _relic_sold else RunState.rules.relic_price)
		relic_button.disabled = _relic_sold or RunState.gold < RunState.rules.relic_price
		UiKit.group(bottom).add_child(relic_button)
	var services := GridContainer.new()
	services.columns = 2
	services.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	services.add_theme_constant_override("h_separation", 12)
	services.add_theme_constant_override("v_separation", 8)
	bottom.add_child(services)
	var can_remove := not _removed_here and RunState.gold >= RunState.rules.remove_price and RunState.deck.size() > 1
	var remove := UiKit.price_button("Remove", RunState.rules.remove_price, _remove, 220, "", can_remove)
	remove.tooltip_text = "Remove a card, hero or skill (once per shop)"
	services.add_child(remove)
	var can_upgrade := not _upgraded_here and RunState.gold >= RunState.rules.upgrade_spell_price and not RunState.upgradable_spells().is_empty()
	var upgrade := UiKit.price_button("Upgrade spell", RunState.rules.upgrade_spell_price, _upgrade, 220, "", can_upgrade)
	upgrade.tooltip_text = "Upgrade all copies of a spell (once per shop)"
	services.add_child(upgrade)
	for affliction in RunState.afflictions:
		var cleanse := UiKit.price_button("Cleanse %s" % affliction.display_name, RunState.rules.cleanse_price,
			_cleanse.bind(affliction), 220, "", RunState.gold >= RunState.rules.cleanse_price)
		cleanse.tooltip_text = affliction.build_description()
		services.add_child(cleanse)
	services.add_child(UiKit.primary_button("Leave", func() -> void: EventBus.go_to("map"), 220))


func _buy(index: int) -> void:
	if _sold.has(index) or not RunState.can_acquire(_offers[index]):
		return
	if RunState.spend_gold(_offers[index].get_shop_price()):
		_message = RunState.acquire(_offers[index])
		_sold[index] = true
		_build()
		LevelUpPicker.open_if_pending(self, _build)


func _buy_relic() -> void:
	if RunState.spend_gold(RunState.rules.relic_price):
		_message = "+ %s" % _relic.display_name
		RunState.add_relic(_relic)
		_relic_sold = true
		_build()


func _upgrade() -> void:
	var picker := DeckPicker.new().setup(DeckPicker.Mode.UPGRADE, "Upgrade which spell?")
	picker.picked.connect(func(card: CardInstance) -> void:
		if RunState.spend_gold(RunState.rules.upgrade_spell_price):
			_message = RunState.upgrade_spell(card.data)
			_upgraded_here = true
		_build()
		LevelUpPicker.open_if_pending(self, _build))
	add_child(picker)


func _remove() -> void:
	var picker := DeckPicker.new().setup(DeckPicker.Mode.REMOVE, "Remove which card, hero or skill?")
	picker.picked.connect(func(card: CardInstance) -> void:
		if RunState.spend_gold(RunState.rules.remove_price):
			RunState.remove_card(card)
			_removed_here = true
			_message = "%s removed." % card.data.display_name
		_build())
	add_child(picker)


func _cleanse(affliction: RelicData) -> void:
	if RunState.spend_gold(RunState.rules.cleanse_price):
		RunState.cleanse_affliction(affliction)
		_message = "%s cleansed." % affliction.display_name
		_build()
