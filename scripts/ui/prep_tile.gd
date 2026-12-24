class_name PrepTile
extends PieceIcon
## A large bench hero or loose skill in the preparation chooser. Behaves like a PieceIcon
## (click, drag, drop, readout). A hero that is on the field already is marked and drags as one
## from the field.

const HERO_SIZE := Vector2(108, 138)
const GEAR_SIZE := Vector2(108, 108)

var placed: bool = false


## `cost` > 0 shows the energy it takes to place; `affordable` false dims it.
func setup_large(p_piece: CardInstance, cost: int = 0, affordable: bool = true) -> PrepTile:
	piece = p_piece
	var hero := piece.data.kind == CardData.Kind.HERO
	custom_minimum_size = HERO_SIZE if hero else GEAR_SIZE
	size = custom_minimum_size
	var side := 92.0 if hero else 72.0
	_picture = make_hero_picture(piece.data, side, 80.0, UnitSprite.merged_look(piece), piece.level) if hero \
		else make_picture(piece.data, side, "", piece.level)
	_picture.position = Vector2((size.x - _picture.size.x) / 2.0, 2 + (side - _picture.size.y) / 2.0)
	add_child(_picture)
	var left := (size.x - side) / 2.0
	if UiKit.has_rarity(piece.data):
		var gem := UiKit.rarity_gem(piece.data.rarity, 16)
		gem.position = Vector2(left - 6, 2)
		add_child(gem)
	if hero and piece.origin != CardInstance.Origin.NONE:
		var badge := UiKit.origin_badge(piece.origin)
		badge.position = Vector2(left + side - badge.size.x + 2, side - 12)
		add_child(badge)
		tooltip_text = piece.origin_name()
	if piece.part != null and piece.data.kind == CardData.Kind.SKILL:
		var second := make_picture(piece.part, side * 0.5)
		second.position = Vector2(left + side - second.size.x + 8, side - second.size.y + 4)
		add_child(second)
	if piece.locked:
		var lock := UiKit.lock_mark()
		lock.position = Vector2(left - 6, side - 14)
		add_child(lock)
		tooltip_text = UiKit.LOCK_REASON
	if piece.level > 1:
		_corner_label("Lv%d" % piece.level, Vector2(left + side - 22, 0), UiKit.SAND)
	if piece.wound > 0.0:
		var back := ColorRect.new()
		back.color = Color(0, 0, 0, 0.75)
		back.position = Vector2(left, side - 3)
		back.size = Vector2(side, 7)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(back)
		var bar := ColorRect.new()
		bar.color = UiKit.WORSE
		bar.position = back.position + Vector2(1, 1)
		bar.size = Vector2((side - 2) * (1.0 - piece.wound), 5)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bar)
	_line(piece.base_name(), side + 3, 15, UiKit.INK)
	if cost > 0:
		var price := _line("%d energy" % cost, side + 23, 15, UiKit.GOLD if affordable else UiKit.WORSE)
		price.name = "Cost"
	if not affordable:
		_picture.self_modulate = Color(1, 1, 1, 0.5)
		for child in _picture.get_children():
			(child as CanvasItem).modulate = Color(1, 1, 1, 0.5)
	mouse_entered.connect(_hover_on)
	mouse_exited.connect(_hover_off)
	return self


## Marks a hero that is on the field: darker picture and "On field" below the name.
func mark_placed() -> void:
	placed = true
	_picture.self_modulate = Color(1, 1, 1, 0.55)
	for child in _picture.get_children():
		(child as CanvasItem).modulate = Color(1, 1, 1, 0.55)
	_line("On field", HERO_SIZE.y - 23, 15, UiKit.BETTER).name = "Placed"
	tooltip_text = "On the field already. Drag to move it."


func _get_drag_data(at_position: Vector2) -> Variant:
	var data: Variant = super(at_position)
	if data == null or not placed:
		return data
	return {"hero_cell": RunState.hero_cell(piece)}


func _line(text: String, y: float, font_size: int, color: Color) -> Label:
	var label := UiKit.label(text, font_size, color)
	UiKit.fit_label(label, size.x - 4, 11)
	label.position = Vector2(2, y)
	label.size = Vector2(size.x - 4, 20)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label
