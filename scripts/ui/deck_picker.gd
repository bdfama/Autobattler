class_name DeckPicker
extends Control
## Full-screen overlay that shows the run deck. Used to view, remove, upgrade or raise a card.

signal picked(card: CardInstance)
signal cancelled

## RAISE: the boss reward, spells and heroes.
enum Mode { VIEW, REMOVE, UPGRADE, RAISE }

var mode: Mode = Mode.VIEW
## CardInstance -> gold, set before setup(): the price goes under each card.
var price_of: Callable
## Set before setup(): the text of the close button ("" = by mode), and a line under the title.
var close_text: String = ""
var note: String = ""
## Off: only the button closes it.
var esc_closes: bool = true


func setup(p_mode: Mode, title_text: String) -> DeckPicker:
	mode = p_mode
	z_index = UiKit.POPUP_Z
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	# The boss reward sits over the rewards screen: that must not show through.
	dim.color = Color(0.02, 0.05, 0.06, 0.98) if mode == Mode.RAISE else Color(0, 0, 0, 0.85)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 24
	column.offset_right = -24
	column.offset_top = 16
	column.offset_bottom = -16
	column.add_theme_constant_override("separation", 12)
	add_child(column)
	column.add_child(UiKit.title(title_text))

	if note != "":
		var line := UiKit.label(note, 18, UiKit.MUTED)
		line.name = "Note"
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(line)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var sections := VBoxContainer.new()
	sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sections.add_theme_constant_override("separation", 10)
	scroll.add_child(sections)
	var gear := RunState.deck.filter(func(c: CardInstance) -> bool: return c.data.is_gear())
	if mode == Mode.UPGRADE:
		_add_section(sections, "Spells", RunState.upgradable_spells())
	elif mode == Mode.RAISE:
		var raisable := RunState.raisable()
		_add_section(sections, "Heroes", raisable.filter(func(c: CardInstance) -> bool: return c.data.kind == CardData.Kind.HERO))
		_add_section(sections, "Spells", raisable.filter(func(c: CardInstance) -> bool: return c.data.kind != CardData.Kind.HERO))
	else:
		_add_section(sections, "Cards", RunState.draw_pile())
		_add_section(sections, "Heroes", RunState.heroes())
		_add_section(sections, "Skills", gear)

	var by_mode := "Close" if mode == Mode.VIEW else "Cancel"
	var close := UiKit.button(close_text if close_text != "" else by_mode, close_picker)
	close.name = "CloseDeck"
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(close)
	return self


func close_picker() -> void:
	cancelled.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if esc_closes:
			close_picker()


func _add_section(parent: Control, title_text: String, cards: Array) -> void:
	if cards.is_empty():
		return
	parent.add_child(UiKit.label("%s: %d" % [title_text, cards.size()], 20, UiKit.GOLD))
	var grid := GridContainer.new()
	grid.columns = 6
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	parent.add_child(grid)
	for card: CardInstance in cards:
		var price: int = price_of.call(card) if price_of.is_valid() else 0
		var affordable := price <= RunState.gold
		var view := CardView.new().setup_instance(card, mode != Mode.VIEW and affordable)
		view.pressed.connect(func() -> void:
			picked.emit(card)
			queue_free())
		if not price_of.is_valid():
			grid.add_child(view)
			continue
		if not affordable:
			view.modulate = Color(0.55, 0.55, 0.55)
		var column := VBoxContainer.new()
		column.add_child(view)
		var tag := UiKit.stat("coin", str(price), 20, UiKit.GOLD if affordable else UiKit.WORSE)
		tag.name = "Price"
		tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(tag)
		grid.add_child(column)
