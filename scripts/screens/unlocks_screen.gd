extends Control

const FIND_TEXT := "Find it in a run and survive that world"
const COLUMNS := 5
const LIST_HEIGHT := 420.0
## Every locked card with how to get it: cards with a gem price can be bought, deed cards show
## their goal, the others are found in a run.

var _root: Control
var _content: VBoxContainer


func _ready() -> void:
	ScreenBackdrop.add_to(self)
	_build()


func _build() -> void:
	if _content != null:
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_content = UiKit.screen_panel(_root, 14)
	_content.add_child(UiKit.title("Unlock cards"))
	var gems := UiKit.stat("gem", str(SaveManager.gems), 22, UiKit.GLOW, "Gems, earned in runs")
	gems.alignment = BoxContainer.ALIGNMENT_CENTER
	_content.add_child(gems)
	var found := UiKit.label("Every locked card can be found in a run; survive that world to keep it. Deed cards open by what you do.", 16, UiKit.MUTED)
	found.name = "FindHint"
	found.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content.add_child(found)
	var locked := CardDB.all_cards().filter(func(c: CardData) -> bool:
		return c.kind != CardData.Kind.CURSE and not SaveManager.is_card_unlocked(c))
	# What gems buy comes first.
	locked = locked.filter(func(c: CardData) -> bool: return SaveManager.can_buy(c)) \
			+ locked.filter(func(c: CardData) -> bool: return not SaveManager.can_buy(c))
	var row := GridContainer.new()
	row.name = "Locked"
	row.columns = clampi(locked.size(), 1, COLUMNS)
	row.add_theme_constant_override("h_separation", 14)
	row.add_theme_constant_override("v_separation", 10)
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = minf(ceilf(locked.size() / float(row.columns)) * 346.0, LIST_HEIGHT)
	scroll.add_child(row)
	_content.add_child(scroll)
	for card: CardData in locked:
		var slot := VBoxContainer.new()
		slot.name = "Card_%s" % card.id
		slot.add_child(CardView.new().setup(card, 1, false))
		if UnlockRules.is_deed(card, CardDB.unlock_goals):
			slot.add_child(DeedProgress.new().setup(card, CardView.FULL_SIZE.x))
		elif SaveManager.can_buy(card):
			var unlock := UiKit.icon_button("Unlock", "gem", str(card.unlock_cost_gems), UiKit.GLOW, _unlock.bind(card), 192, "",
				SaveManager.gems >= card.unlock_cost_gems)
			unlock.name = "Unlock"
			slot.add_child(unlock)
		else:
			var how := UiKit.label(FIND_TEXT, 15, UiKit.MUTED)
			how.name = "How"
			how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			how.custom_minimum_size.x = CardView.FULL_SIZE.x
			slot.add_child(how)
		row.add_child(slot)
	if locked.is_empty():
		scroll.hide()
		_content.add_child(UiKit.label("Everything is unlocked.", 18, UiKit.MUTED))
	var back := UiKit.button("Back", func() -> void: EventBus.go_to("main_menu"))
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 14)
	var trade := UiKit.button("Trade 3 cards", _open_trade)
	trade.name = "Trade"
	buttons.add_child(trade)
	buttons.add_child(back)
	_content.add_child(buttons)


func _open_trade() -> void:
	_root.hide()
	var view := TradeView.new()
	view.name = "TradeView"
	view.closed.connect(func() -> void:
		view.queue_free()
		_build()) # A trade unlocked a card.
	add_child(view)


func _unlock(card: CardData) -> void:
	if SaveManager.try_unlock(card):
		_build()
