class_name DeckParts
extends RefCounted
## Small parts shared by the deck screens (DeckEditorView, DeckHelperView, the Player setup):
## the picture of a card, the padlock, the gold rim of a picked card and a row of a picked card.

const PADLOCK := "res://art/ui/player_setup/lock.png"


## A hero as portrait, anything else as its icon.
static func card_picture(card: CardData, side: float) -> Control:
	var picture: Control = null
	if ContentLibrary.is_hero(card):
		picture = PortraitView.create(card.unit, Vector2(side, side), RunState.offered_origin(card))
	if picture == null:
		picture = PieceIcon.make_picture(card, side)
	picture.custom_minimum_size = Vector2(side, side)
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture


static func padlock(factor: int) -> TextureRect:
	var lock := TextureRect.new()
	lock.name = "Padlock"
	lock.texture = load(PADLOCK)
	lock.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lock.custom_minimum_size = Vector2(14, 16) * factor
	lock.size = lock.custom_minimum_size
	lock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lock


static func gold_rim(area: Vector2) -> Panel:
	var rim := Panel.new()
	rim.size = area
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = Color("ffd76a")
	style.set_border_width_all(3)
	style.set_corner_radius_all(8)
	rim.add_theme_stylebox_override("panel", style)
	return rim


## Count, (picture,) name, cost and element of one card. The caller names it and takes the click.
static func row(card: CardData, count: int, area: Vector2, picture_side: float = 0.0, mark: String = "") -> Button:
	var b := Button.new()
	b.custom_minimum_size = area
	b.focus_mode = Control.FOCUS_NONE
	var style := UiKit.panel_style(UiKit.INSET, UiKit.TRIM, 1)
	for state: String in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, style)
	b.mouse_entered.connect(func() -> void: b.modulate = Color(1.25, 1.25, 1.25))
	b.mouse_exited.connect(func() -> void: b.modulate = Color.WHITE)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 5)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 7
	line.offset_right = -7
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(line)
	line.add_child(UiKit.label("%dx" % count, 17, UiKit.GOLD))
	var room := area.x - 76.0
	if picture_side > 0.0:
		line.add_child(card_picture(card, picture_side))
		room -= picture_side + 5.0
	var tag: Label = null
	if mark != "":
		tag = UiKit.label(mark, 15, Color("ffd76a"))
		tag.name = "Mark"
		room -= 34.0
	var title := UiKit.label(card.display_name, 17, UiKit.INK)
	UiKit.fit_label(title, room, 12)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	if tag != null:
		line.add_child(tag)
	# Gear and heroes cost no energy.
	var free := card.is_gear() or (card.kind == CardData.Kind.HERO and not card.is_totem())
	var cost := UiKit.label("" if free else str(card.cost), 17, CardFace.COST_COLOR)
	cost.custom_minimum_size.x = 10
	line.add_child(cost)
	line.add_child(MultView.element_icon(card.element, 18))
	return b
