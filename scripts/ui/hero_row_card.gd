class_name HeroRowCard
extends PieceIcon
## A hero as a card in the row below the field. One that is on the field already is dimmed,
## marked and drags as one from the field. A MergeBadge marks one that has a match.

const HEIGHT := 128.0
const WIDTH := 116.0

var placed: bool = false
var badge: MergeBadge
var _glow: PartnerFrame


## `cost` > 0 shows the energy it takes to place; `affordable` false marks it red.
func setup_card(hero: CardInstance, width: float, cost: int, affordable: bool) -> HeroRowCard:
	piece = hero
	placed = RunState.is_on_board(hero)
	custom_minimum_size = Vector2(width, HEIGHT)
	size = custom_minimum_size
	var back := Panel.new()
	back.add_theme_stylebox_override("panel", UiKit.panel_style(Color(UiKit.PANEL, 0.97),
		UiKit.TRIM_DARK if placed else UiKit.TRIM, 2))
	back.size = size
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	var side := minf(70.0, width - 12.0)
	_picture = make_hero_picture(piece.data, side, side * 0.85, UnitSprite.merged_look(piece), piece.level)
	var holder := Control.new() # Dimming it leaves the hover light of the picture alone.
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.position = Vector2(roundf((width - _picture.size.x) / 2.0), 6 + (70.0 - _picture.size.y) / 2.0)
	add_child(holder)
	holder.add_child(_picture)
	if piece.defense_element() != CardData.Element.NEUTRAL:
		var element := HeroPanel.element_icon(piece.data.element, 16)
		element.name = "Element"
		element.position = Vector2(4, 4)
		element.size = Vector2(16, 16)
		add_child(element)
	_line(piece.base_name(), Rect2(3, 77, width - 6, 20), UiKit.INK).name = "Name"
	_add_hp(Rect2(8, 98, width - 16, 6))
	_line("Lv %d" % piece.level, Rect2(8, 104, width * 0.5, 18), UiKit.SAND, HORIZONTAL_ALIGNMENT_LEFT)
	if cost > 0:
		_line("%d energy" % cost if width >= 100 else str(cost), Rect2(width * 0.4, 104, width * 0.6 - 8, 18),
			UiKit.GOLD if affordable else UiKit.WORSE, HORIZONTAL_ALIGNMENT_RIGHT).name = "Cost"
	if placed:
		holder.modulate = Color(1, 1, 1, 0.45)
		_line("On field", Rect2(3, 55, width - 6, 20), UiKit.BETTER).name = "Placed"
		tooltip_text = "On the field already. Drag to move it."
	elif not affordable:
		holder.modulate = Color(1, 1, 1, 0.55)
	badge = MergeBadge.for_hero(piece)
	if badge != null:
		badge.position = Vector2(width - badge.size.x + 6, -12)
	_glow = PartnerFrame.new(size, Rect2(3, 14, width - 6, 38))
	add_child(_glow)
	if badge != null:
		add_child(badge)
	draggable = true
	mouse_entered.connect(_hover_on)
	mouse_exited.connect(_hover_off)
	return self


## As EquipCard.set_carry().
func set_carry(state: int, partner: String = "", source: bool = false) -> void:
	_glow.show_partner(state > 0, partner)
	modulate = Color(1, 1, 1, 0.4 if source else (0.45 if state < 0 else 1.0))


func _get_drag_data(at_position: Vector2) -> Variant:
	var data: Variant = super(at_position)
	if data == null or not placed:
		return data
	return {"hero_cell": RunState.hero_cell(piece)}


func _add_hp(area: Rect2) -> void:
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.75)
	back.position = area.position
	back.size = area.size
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	var bar := ColorRect.new()
	bar.name = "HpFill"
	bar.color = EquipCard.HP_RED if piece.wound > 0.0 else EquipCard.HP_GREEN.lightened(0.2)
	bar.position = area.position + Vector2(1, 1)
	bar.size = Vector2((area.size.x - 2) * (1.0 - piece.wound), area.size.y - 2)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)


func _line(text: String, area: Rect2, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var label := UiKit.label(text, 15, color)
	UiKit.fit_label(label, area.size.x - 6, 11)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 3)
	label.position = area.position
	label.size = area.size
	label.horizontal_alignment = align
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label
