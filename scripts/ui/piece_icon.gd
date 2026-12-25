class_name PieceIcon
extends Control
## A hero, item or skill without a card frame: its picture with the name below it.
## Used on the bench, in the bag and in a hero's gear slots. Without a piece it is an
## empty (or locked) slot.

signal clicked(icon: PieceIcon)
signal right_clicked(icon: PieceIcon)
## Something was dragged onto this icon: {"card": CardInstance} or {"hero_cell": Vector2i}.
signal dropped(icon: PieceIcon, data: Dictionary)

const SIZE := Vector2(70, 72)
const PICTURE := 48.0
const HOVER_DELAY := 0.25
const CARRIED := Vector2(92, 110)

var piece: CardInstance
## Gear slot number on the shown hero, or -1 when this is not a slot.
var slot: int = -1
var locked: bool = false
var draggable: bool = false
## Returns true if `data` may be dropped here: func(icon, data) -> bool.
var can_drop_check: Callable
var _picture: Panel
var _pressing: bool = false
var _hovered: bool = false


func setup(p_piece: CardInstance, caption: String = "", cost: int = 0) -> PieceIcon:
	piece = p_piece
	custom_minimum_size = SIZE
	size = SIZE
	var you := piece != null and piece.is_you
	_picture = make_you_picture(PICTURE) if you else make_picture(piece.data if piece != null else null, PICTURE, UnitSprite.merged_look(piece),
		piece.level if piece != null else 1)
	_picture.position = Vector2((SIZE.x - PICTURE) / 2.0, 2)
	add_child(_picture)
	if piece != null and not you:
		_add_marks()
		if piece.level > 1:
			_corner_label("Lv%d" % piece.level, Vector2(4, -2), UiKit.SAND)
		if cost > 0:
			_corner_label(str(cost), Vector2(SIZE.x - 14, -2), Color("ffe08a"))
		if piece.wound > 0.0:
			_add_hp_bar()
	var text := caption
	if you:
		text = PlayerClassData.you_name()
	elif piece != null:
		text = piece.base_name()
	var name_label := UiKit.small_label(text, 13, UiKit.MUTED if piece == null else UiKit.INK)
	UiKit.fit_label(name_label, SIZE.x - 2, 11)
	name_label.clip_text = true # Before the size, or the full text sets the minimum width.
	name_label.position = Vector2(1, PICTURE + 1)
	name_label.size = Vector2(SIZE.x - 2, 23)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(name_label)
	mouse_entered.connect(_hover_on)
	mouse_exited.connect(_hover_off)
	return self


## The picture of a hero (on a disc in its element color), item or skill (with a rim in its
## rarity color). null = an empty slot.
static func make_picture(data: CardData, side: float, merged: String = "", level: int = 1) -> Panel:
	var panel := Panel.new()
	panel.size = Vector2(side, side)
	panel.custom_minimum_size = panel.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art: Texture2D = null
	var style: StyleBox
	if data == null:
		style = PixelFrame.create(UiKit.INSET, UiKit.TRIM, 1).sunken()
	else:
		art = picture_texture(data)
		if data.kind == CardData.Kind.HERO:
			art = UnitSprite.look_art(art, level, merged)
		var color := UiKit.element_color(data.element)
		if data.kind == CardData.Kind.HERO:
			var disc := StyleBoxFlat.new()
			disc.set_corner_radius_all(int(side / 2.0))
			disc.bg_color = Color(color, 0.25) if art != null else color.darkened(0.25)
			style = disc
		else:
			style = PixelFrame.create(color.darkened(0.5), UiKit.rarity_color(data.rarity) if UiKit.has_rarity(data) else UiKit.kind_color(data.kind), 1 if side < 64 else 2)
	panel.add_theme_stylebox_override("panel", style)
	if art != null:
		var tex := TextureRect.new()
		tex.texture = art
		tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(tex)
	elif data != null:
		var initials := UiKit.label(CardView._initials(data.display_name), int(side * 0.36), UiKit.INK)
		initials.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		initials.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		initials.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(initials)
	return panel


## The portrait of a hero in a rounded square with the element color; without portrait.png the
## usual picture of side `plain`. `corner` > 0 puts the sprite of the look over a corner.
static func make_hero_picture(data: CardData, side: float, plain: float, merged: String, level: int,
		corner: float = 0.0) -> Panel:
	var portrait: PortraitView = null
	if data.kind == CardData.Kind.HERO:
		portrait = PortraitView.create(data.unit, Vector2(side, side),
			CardInstance.Origin.HYBRID if merged != "" else CardInstance.Origin.NONE, merged)
	if portrait == null:
		return make_picture(data, plain, merged, level)
	var panel := _framed(portrait, side, UiKit.element_color(data.element))
	if corner > 0.0:
		var sprite := make_picture(data, corner, merged, level)
		sprite.position = Vector2(side - corner, side - corner)
		panel.add_child(sprite)
	return panel


## A portrait in a rounded frame of `color`.
static func _framed(portrait: PortraitView, side: float, color: Color) -> Panel:
	var panel := Panel.new()
	panel.name = "Portrait"
	panel.size = Vector2(side, side)
	panel.custom_minimum_size = panel.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := StyleBoxFlat.new()
	back.set_corner_radius_all(int(side / 8.0))
	back.bg_color = color.darkened(0.65)
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var face := Panel.new() # Cuts the portrait to the rounded corners.
	face.add_theme_stylebox_override("panel", back)
	face.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(face)
	face.add_child(portrait)
	var border := Panel.new() # Its own node, so it lies over the portrait.
	var line := back.duplicate() as StyleBoxFlat
	line.draw_center = false
	line.border_color = color
	line.set_border_width_all(maxi(int(side / 32.0), 2))
	border.add_theme_stylebox_override("panel", line)
	border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(border)
	return panel


## The Player's picture: the portrait of the class, else a disc with the name.
static func make_you_picture(side: float) -> Panel:
	var portrait := PortraitView.create_player(Vector2(side, side))
	if portrait != null:
		return _framed(portrait, side, UiKit.SAND)
	var panel := Panel.new()
	panel.size = Vector2(side, side)
	panel.custom_minimum_size = panel.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(int(side / 2.0))
	style.bg_color = UiKit.SAND.darkened(0.5)
	style.border_color = UiKit.SAND
	style.set_border_width_all(maxi(int(side / 24.0), 1))
	panel.add_theme_stylebox_override("panel", style)
	var text := UiKit.label(PlayerClassData.you_name().to_upper(), int(side * 0.24), UiKit.INK)
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(text)
	return panel


## Origin badge (heroes), the second half of a fused skill and the lock of stuck gear.
func _add_marks() -> void:
	var left := (SIZE.x - PICTURE) / 2.0
	if UiKit.has_rarity(piece.data):
		var gem := UiKit.rarity_gem(piece.data.rarity, 16)
		gem.position = Vector2(left - 9, 17)
		add_child(gem)
	if piece.data.kind == CardData.Kind.HERO and piece.origin != CardInstance.Origin.NONE:
		var badge := UiKit.origin_badge(piece.origin)
		badge.position = Vector2(SIZE.x - badge.size.x - 2, PICTURE - 11)
		add_child(badge)
		tooltip_text = piece.origin_name()
	if piece.part != null and piece.data.kind == CardData.Kind.SKILL:
		var second := make_picture(piece.part, PICTURE * 0.55)
		second.position = Vector2(left + PICTURE - second.size.x + 8, PICTURE - second.size.y + 4)
		add_child(second)
	if piece.locked:
		var lock := UiKit.lock_mark()
		lock.position = Vector2(left - 6, PICTURE - 14)
		add_child(lock)
		tooltip_text = UiKit.LOCK_REASON


static func picture_texture(data: CardData) -> Texture2D:
	if data.art != null:
		return data.art
	if data.kind == CardData.Kind.HERO:
		return data.unit.art if data.unit != null else null
	if data.kind == CardData.Kind.SKILL:
		var path := CardView.ART_DIR + "skill_icon_%s.png" % CardView._element_file(data.element)
		if ResourceLoader.exists(path):
			return load(path)
	return null


func _corner_label(text: String, at: Vector2, color: Color) -> void:
	var label := UiKit.small_label(text, 12, color)
	label.position = at
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 3)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)


func _add_hp_bar() -> void:
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.7)
	back.position = Vector2((SIZE.x - PICTURE) / 2.0, PICTURE - 3)
	back.size = Vector2(PICTURE, 5)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	var bar := ColorRect.new()
	bar.color = Color("7fd69c")
	bar.position = back.position
	bar.size = Vector2(PICTURE * (1.0 - piece.wound), 5)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)


func _hover_on() -> void:
	_hovered = true
	_picture.modulate = Color(1.25, 1.25, 1.25)
	if piece == null or piece.is_you or piece.data.kind == CardData.Kind.HERO:
		return # Clicking a hero fills the HeroPanel, a big text would only cover it.
	await get_tree().create_timer(HOVER_DELAY).timeout
	if is_instance_valid(self) and _hovered and is_inside_tree():
		CardView.show_piece_readout(self, piece)


func _hover_off() -> void:
	_hovered = false
	_picture.modulate = Color.WHITE
	CardReadout.hide_for(self)


func _exit_tree() -> void:
	CardReadout.hide_for(self)


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		accept_event()
		right_clicked.emit(self)
	elif event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			_hovered = false
			CardReadout.hide_for(self)
			_pressing = true
		elif _pressing:
			_pressing = false
			clicked.emit(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		_pressing = false
		CardReadout.hide_for(self)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not draggable or piece == null or piece.is_you:
		return null
	set_drag_preview(make_carried(piece))
	return {"card": piece}


## What follows the pointer while `carried` is dragged or held, around the node's origin: a
## hero as a small portrait card with its name, gear as its picture.
static func make_carried(carried: CardInstance) -> Control:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.z_index = 100 # Over the equip screen, which lies above the field.
	var merged := UnitSprite.merged_look(carried)
	if carried.data.kind != CardData.Kind.HERO:
		var picture := make_picture(carried.data, PICTURE, merged, carried.level)
		picture.position = -picture.size / 2.0
		picture.modulate = Color(1, 1, 1, 0.9)
		holder.add_child(picture)
		return holder
	var card := Panel.new()
	card.name = "CarriedCard"
	card.size = CARRIED
	card.position = -CARRIED / 2.0
	card.rotation = -0.05
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UiKit.panel_style(UiKit.PANEL, UiKit.GOLD, 2)
	card.add_theme_stylebox_override("panel", style)
	var side := CARRIED.x - 14.0
	var portrait := make_hero_picture(carried.data, side, side * 0.85, merged, carried.level)
	portrait.position = Vector2((CARRIED.x - portrait.size.x) / 2.0, 7)
	card.add_child(portrait)
	var title := UiKit.label(carried.base_name(), 15, UiKit.INK)
	UiKit.fit_label(title, CARRIED.x - 8, 10)
	title.position = Vector2(2, side + 8)
	title.size = Vector2(CARRIED.x - 4, 20)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(title)
	holder.add_child(card)
	return holder


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and can_drop_check.is_valid() and can_drop_check.call(self, data)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	dropped.emit(self, data)
