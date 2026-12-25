class_name EquipSlot
extends PieceIcon
## A large skill slot of the equip screen (filled, empty or locked), and a tile of its tray
## (no `holder`). The name stands below the picture.

const NAME_HEIGHT := 34.0

## Whose slot this is; null for a tile of the tray.
var holder: CardInstance
var side: float = 64.0
var badge: MergeBadge
var _glow: Panel


## `width` is the room for the name; `caption` is what an empty or locked slot says.
func setup_slot(p_holder: CardInstance, p_piece: CardInstance, index: int, p_side: float, width: float,
		caption: String = "") -> EquipSlot:
	holder = p_holder
	piece = p_piece
	slot = index
	side = p_side
	locked = holder != null and index >= holder.item_slots()
	custom_minimum_size = Vector2(width, side + NAME_HEIGHT)
	size = custom_minimum_size
	var left := roundf((width - side) / 2.0)
	_picture = make_picture(piece.data if piece != null else null, side, "", piece.level if piece != null else 1)
	_picture.position = Vector2(left, 0)
	add_child(_picture)
	if piece == null:
		_add_empty(left, caption)
		if holder != null: # An empty or locked slot is part of the panel: drags and drops pass on.
			mouse_filter = Control.MOUSE_FILTER_PASS
	else:
		_add_filled(left)
	_glow = Panel.new()
	_glow.name = "Glow"
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.border_color = UiKit.GOLD
	line.set_border_width_all(3)
	line.set_corner_radius_all(4)
	line.shadow_color = Color(UiKit.GOLD, 0.35)
	line.shadow_size = 5
	_glow.add_theme_stylebox_override("panel", line)
	_glow.position = Vector2(left - 2, -2)
	_glow.size = Vector2(side + 4, side + 4)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.visible = false
	add_child(_glow)
	if holder == null:
		_add_badge(left)
	mouse_entered.connect(_hover_on)
	mouse_exited.connect(_hover_off)
	return self


## 1 = what is carried can go here (gold glow), -1 = it can't (dimmed), 0 = nothing is carried.
func set_carry(state: int) -> void:
	_glow.visible = state > 0
	modulate = Color(1, 1, 1, 0.35) if state < 0 else Color.WHITE


func carry_state() -> int:
	return 1 if _glow.visible else (-1 if modulate.a < 1.0 else 0)


## "Fuse" over the top right of a loose skill.
func _add_badge(left: float) -> void:
	badge = MergeBadge.for_skill(piece)
	if badge != null:
		badge.position = Vector2(left + side - badge.size.x * 0.5, -8)
		add_child(badge)


func _add_empty(left: float, caption: String) -> void:
	var text := UiKit.label(caption, 15, UiKit.MUTED)
	UiKit.fit_label(text, side - 6, 11)
	text.position = Vector2(left, side * 0.5 if locked else 0.0)
	text.size = Vector2(side, side * 0.45 if locked else side)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(text)
	if locked:
		var lock := UiKit.lock_mark()
		lock.position = Vector2(left + (side - lock.size.x) / 2.0, side * 0.2)
		add_child(lock)
		_picture.modulate = Color(1, 1, 1, 0.6)


func _add_filled(left: float) -> void:
	if UiKit.has_rarity(piece.data):
		var gem := UiKit.rarity_gem(piece.data.rarity, 16)
		gem.position = Vector2(left - 3, -3)
		add_child(gem)
	if piece.level > 1:
		_corner_label("Lv%d" % piece.level, Vector2(left + side - 24, 0), UiKit.SAND)
	if piece.part != null and piece.data.kind == CardData.Kind.SKILL:
		var second := make_picture(piece.part, side * 0.45)
		second.position = Vector2(left + side - second.size.x, side - second.size.y)
		add_child(second)
	if piece.locked:
		var lock := UiKit.lock_mark()
		lock.position = Vector2(left + 3, side - 19)
		add_child(lock)
		tooltip_text = UiKit.LOCK_REASON
	var title := UiKit.label(piece.base_name(), 15, UiKit.INK)
	title.name = "SkillName"
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_constant_override("line_spacing", -3)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size = Vector2(size.x, 0)
	title.position = Vector2(0, side + 1)
	title.size = Vector2(size.x, NAME_HEIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)
