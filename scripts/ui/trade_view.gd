class_name TradeView
extends Control
## Outside a run: three spare copies (CardFinds) for a new card. Lives on the Unlocks screen.

signal closed

const SPARE_HINT := "Cards you take again in a run become spares once you survive the world."
const COLUMNS := 6
const LIST_HEIGHT := 330.0

## The cards put in the trade; the same card may be in it more than once.
var picks: Array[CardData] = []

var _root: Control
var _reveal: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


## Puts one spare of `card` in the trade, if there is room and one left.
func pick(card: CardData) -> void:
	if picks.size() < CardFinds.TRADE_SIZE and picks.count(card) < SaveManager.spare_count(card):
		picks.append(card)
		_build()


func unpick(index: int) -> void:
	picks.remove_at(index)
	_build()


## Trades the picks and shows the new card. Null if refused.
func trade() -> CardData:
	var card := CardFinds.trade(picks)
	if card == null:
		return null
	picks.clear()
	_build()
	_show_reveal(card)
	return card


func _build() -> void:
	var at := 0
	if _root != null:
		var old: ScrollContainer = _root.find_child("Spares", true, false)
		if old != null:
			at = old.scroll_vertical
		remove_child(_root)
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var content := UiKit.screen_panel(_root, 12)
	content.add_child(UiKit.title("Trade 3 cards"))
	content.add_child(_line("Hint", SPARE_HINT, UiKit.MUTED))
	var spares := CardFinds.spare_cards()
	if spares.is_empty():
		content.add_child(_line("Empty", "You have no spares yet.", UiKit.INK))
	else:
		content.add_child(_spare_list(spares, at))
		content.add_child(_pick_row())
	var pool := CardFinds.trade_pool(picks)
	content.add_child(_result_line(pool))
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 14)
	var confirm := UiKit.primary_button("Trade", trade)
	confirm.name = "Confirm"
	confirm.disabled = pool.is_empty()
	buttons.add_child(confirm)
	var back := UiKit.button("Back", func() -> void: closed.emit())
	back.name = "Back"
	buttons.add_child(back)
	content.add_child(buttons)


func _spare_list(spares: Array[CardData], at: int) -> ScrollContainer:
	var grid := GridContainer.new()
	grid.columns = mini(spares.size(), COLUMNS)
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	for card: CardData in spares:
		var slot := VBoxContainer.new()
		slot.name = "Spare_%s" % card.id
		var view := CardView.new().setup(card, 1, true, true)
		view.dimmed = picks.count(card) >= SaveManager.spare_count(card)
		view.pressed.connect(pick.bind(card))
		slot.add_child(view)
		var count := _line("Count", "Spares: %d" % SaveManager.spare_count(card), UiKit.INK)
		slot.add_child(count)
		grid.add_child(slot)
	var scroll := ScrollContainer.new()
	scroll.name = "Spares"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var rows := ceili(spares.size() / float(COLUMNS))
	scroll.custom_minimum_size.y = minf(rows * (CardView.COMPACT_SIZE.y + 36.0), LIST_HEIGHT)
	scroll.add_child(grid)
	scroll.set_deferred("scroll_vertical", at)
	return scroll


## The three places of the trade; click a filled one to take its card out.
func _pick_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	for i in CardFinds.TRADE_SIZE:
		var filled := i < picks.size()
		var place := UiKit.button(picks[i].display_name if filled else "Empty", unpick.bind(i), 230)
		place.name = "Pick%d" % i
		place.disabled = not filled
		row.add_child(place)
	return row


func _result_line(pool: Array[CardData]) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.name = "Result"
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 8)
	line.custom_minimum_size.y = 26
	if not pool.is_empty():
		line.add_child(UiKit.label("You get a new card:", 16))
		line.add_child(UiKit.rarity_tag(pool[0].rarity, 18, 16))
	else:
		var reason := "Pick 3 spares." if picks.size() < CardFinds.TRADE_SIZE else "No new card left at this rarity or below."
		line.add_child(_line("Reason", reason, UiKit.MUTED))
	return line


func _line(node_name: String, text: String, color: Color) -> Label:
	var label := UiKit.label(text, 16, color)
	label.name = node_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _show_reveal(card: CardData) -> void:
	_reveal = Control.new()
	_reveal.name = "Reveal"
	add_child(_reveal)
	var column := UiKit.popup_column(_reveal, 14)
	column.add_child(_line("Title", "New card: %s" % card.display_name, UiKit.GLOW))
	var view := CardView.new().setup(card, 1, false)
	view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(view)
	var done := UiKit.button("Continue", _reveal.queue_free)
	done.name = "Done"
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(done)
