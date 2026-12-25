class_name HeroTile
extends PieceIcon
## A hero (or you) on the Heroes tab: the portrait in a frame with level and origin. Behaves
## like a PieceIcon (click, drag, drop); heroes have no rarity.

const SIDE := 120.0

var _frame: NinePatchRect


func setup_tile(p_piece: CardInstance) -> HeroTile:
	piece = p_piece
	custom_minimum_size = Vector2(SIDE, SIDE)
	size = custom_minimum_size
	_frame = TeamScreen.frame("frame_small_dim", size, 20, 2)
	add_child(_frame)
	var inner := SIDE - 18.0
	_picture = Panel.new()
	_picture.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_picture.position = Vector2.ONE * 9.0
	_picture.size = Vector2.ONE * inner
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_picture)
	var portrait := PortraitView.create_player(_picture.size) if piece.is_you \
		else PortraitView.create(piece.data.unit, _picture.size, piece.origin, UnitSprite.merged_look(piece))
	var player := TeamScreen.player_picture(Rect2(Vector2.ZERO, _picture.size), true) if piece.is_you and portrait == null else null
	if player != null:
		_picture.add_child(player)
	elif portrait != null:
		_picture.add_child(portrait)
	else:
		var disc := PieceIcon.make_you_picture(80) if piece.is_you \
			else PieceIcon.make_picture(piece.data, 80, UnitSprite.merged_look(piece), piece.level)
		disc.position = ((_picture.size - disc.size) / 2.0).round()
		_picture.add_child(disc)
	tooltip_text = PlayerClassData.you_name() if piece.is_you else "%s, level %d" % [piece.base_name(), piece.level]
	if not piece.is_you:
		var back := ColorRect.new()
		back.name = "LevelBadge"
		back.color = UiKit.BUTTON
		back.position = Vector2(SIDE - 28, 4)
		back.size = Vector2(24, 24)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(back)
		var level := UiKit.heading(str(piece.level), 17, UiKit.INK)
		level.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		level.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.add_child(level)
		if piece.origin != CardInstance.Origin.NONE:
			var badge := UiKit.origin_badge(piece.origin)
			badge.position = Vector2(SIDE - badge.size.x - 8, SIDE - 22)
			add_child(badge)
			tooltip_text += " · " + piece.origin_name()
		if piece.wound > 0.0:
			for bar: Array in [[Color(0, 0, 0, 0.75), 1.0], [UiKit.WORSE, 1.0 - piece.wound]]:
				var line := ColorRect.new()
				line.color = bar[0]
				line.position = Vector2(12, SIDE - 16)
				line.size = Vector2(64 * float(bar[1]), 6)
				line.mouse_filter = Control.MOUSE_FILTER_IGNORE
				add_child(line)
	mouse_entered.connect(_hover_on)
	mouse_exited.connect(_hover_off)
	return self


func set_selected(on: bool) -> void:
	_frame.texture = load(TeamScreen.DIR + ("frame_small_hot.png" if on else "frame_small_dim.png"))
