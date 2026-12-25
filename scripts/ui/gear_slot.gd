class_name GearSlot
extends PieceIcon
## A large gear slot of the shown hero on the Heroes tab (also empty and locked ones).


func setup_slot(p_piece: CardInstance, caption: String, side: float) -> GearSlot:
	piece = p_piece
	custom_minimum_size = Vector2(side, side)
	size = custom_minimum_size
	add_child(TeamScreen.frame("frame_small_dim" if locked else "frame_small_brass", size, 20, 2 if side >= 90 else 1))
	var inner := side - (28.0 if side >= 90 else 16.0)
	if piece == null:
		_picture = Panel.new()
		_picture.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		_picture.size = size
		_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_picture)
		var text := UiKit.label(caption, 15, UiKit.MUTED)
		UiKit.fit_label(text, side - 10, 11)
		text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(text)
	else:
		_picture = make_picture(piece.data, inner, "", piece.level)
		_picture.position = (size - _picture.size) / 2.0
		add_child(_picture)
		if UiKit.has_rarity(piece.data):
			var gem := UiKit.rarity_gem(piece.data.rarity, 16)
			gem.position = Vector2(4, 4)
			add_child(gem)
		if piece.level > 1:
			_corner_label("Lv%d" % piece.level, Vector2(side - 30, 3), UiKit.SAND)
		if piece.part != null and piece.data.kind == CardData.Kind.SKILL:
			var second := make_picture(piece.part, inner * 0.45)
			second.position = size - second.size - Vector2(6, 6)
			add_child(second)
		if piece.locked:
			var lock := UiKit.lock_mark()
			lock.position = Vector2(8, side - 22)
			add_child(lock)
			tooltip_text = UiKit.LOCK_REASON
	if locked:
		modulate = Color(1, 1, 1, 0.55)
	mouse_entered.connect(_hover_on)
	mouse_exited.connect(_hover_off)
	return self
