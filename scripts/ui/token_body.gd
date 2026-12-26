class_name TokenBody
extends RefCounted
## The look of a UnitToken's body: sizes and pixel bounds of its art, the standee of a unit
## without art, where clicks count, the drag copy and the shadow and rings at its feet.

## Body sizes follow the camera (BoardView.CAMERA); bars, chips and texts do not.
const STANDEE_SIZE := Vector2(64, 80) * BoardView.CAMERA
## Sprites up to this size are shown at exactly 2x.
const SPRITE_MAX := 64.0
## Art up to this size still gets exactly 2 screen pixels per art pixel (the merged Bloom Engine, 66).
const SHARP_MAX := 66.0
const MIN_BODY := 48.0 * BoardView.CAMERA
## Art at least this big (the final bosses, 192) is drawn at 2x at BIG_BOARD_SCALE.
const BIG_ART := 160.0
const BIG_BOARD_SCALE := 1.5
static var _used_rects: Dictionary = {} ## Texture2D -> Rect2
static var _images: Dictionary = {} ## Texture2D -> Image


static func sprite_scale(texture: Texture2D) -> float:
	var longest := maxf(texture.get_width(), texture.get_height())
	if is_big(texture): # Times board_scale 1.5 this is exactly 2 screen pixels per art pixel.
		return BoardView.ART_SCALE / BIG_BOARD_SCALE
	return BoardView.ART_SCALE if longest <= SHARP_MAX else SPRITE_MAX * BoardView.ART_SCALE / longest


static func is_big(texture: Texture2D) -> bool:
	return maxf(texture.get_width(), texture.get_height()) >= BIG_ART


static func used_rect(texture: Texture2D) -> Rect2:
	if not _used_rects.has(texture):
		var image := texture.get_image()
		var used := Rect2(image.get_used_rect()) if image != null else Rect2()
		_used_rects[texture] = used if used.has_area() else Rect2(Vector2.ZERO, texture.get_size())
	return _used_rects[texture]


static func standee(display_name: String, element: CardData.Element, is_enemy: bool) -> Control:
	var panel := Panel.new()
	panel.size = STANDEE_SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var color := UiKit.element_color(element)
	var style := UiKit.panel_style(color.darkened(0.3), Color("ff6b6b") if is_enemy else UiKit.TRIM, 2)
	panel.add_theme_stylebox_override("panel", style)
	var initials := TokenNumbers.outlined(_initials(display_name), 22, UiKit.INK)
	initials.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initials.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(initials)
	return panel


static func _initials(text: String) -> String:
	var parts := text.split(" ", false)
	if parts.size() >= 2:
		return (parts[0].left(1) + parts[1].left(1)).to_upper()
	return text.left(2)


## Towering art only takes the pointer on its own pixels, so units and cells around it stay
## clickable; other units on their whole rectangle.
static func has_point(token: UnitToken, point: Vector2) -> bool:
	if not Rect2(Vector2.ZERO, token.size).has_point(point):
		if not token._big:
			return false
	if not token._big:
		return true
	var still := token._sprite.picture()
	if not _images.has(still):
		_images[still] = still.get_image()
	var image: Image = _images[still]
	var shown := token._sprite.shown_rect()
	# The still picture, moved with a mirrored one; animation cells are centered on it.
	var corner := token._sprite.position + shown.get_center() - still.get_size() * token._sprite.factor / 2.0
	var pixel := Vector2i(((point - corner) / token._sprite.factor).floor())
	if token._sprite.is_mirrored():
		pixel.x = image.get_width() - 1 - pixel.x
	return Rect2i(Vector2i.ZERO, image.get_size()).has_point(pixel) and image.get_pixelv(pixel).a > 0.1


## A see-through copy of the body that follows the pointer.
static func drag_preview(token: UnitToken) -> Control:
	var preview := Control.new()
	var copy: Control
	if token._sprite != null and token._sprite.visible:
		copy = TextureRect.new()
		(copy as TextureRect).texture = token._sprite.picture()
		(copy as TextureRect).expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		copy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		copy.size = token._sprite.size
		(copy as TextureRect).flip_h = token._sprite.is_mirrored()
	elif token._body is TextureRect and token._body.visible:
		copy = (token._body as TextureRect).duplicate() as TextureRect
	else:
		var box := ColorRect.new()
		box.color = Color(1, 1, 1, 0.4)
		box.size = token.size
		copy = box
	copy.position = -copy.size / 2.0
	copy.modulate.a = 0.6
	preview.add_child(copy)
	return preview


## The soft shadow and the rings at the feet, drawn on the token itself.
static func draw_feet(token: UnitToken) -> void:
	var spread := token.body_scale * (1.5 if token._big else 1.0) * BoardView.CAMERA
	token.draw_set_transform(token.foot(), 0.0, Vector2(1.0, 0.42) * spread)
	token.draw_circle(Vector2.ZERO, 34.0, Color(0, 0, 0, 0.18))
	token.draw_circle(Vector2.ZERO, 27.0, Color(0, 0, 0, 0.28))
	if token.is_marked_queued():
		var ring: Color = token._queued_mark.get_meta(&"color")
		token.draw_arc(Vector2.ZERO, 37.0, 0.0, TAU, 40, Color.BLACK, 8.0, true)
		for i in 8:
			token.draw_arc(Vector2.ZERO, 37.0, TAU * i / 8.0, TAU * (i + 0.65) / 8.0, 8, ring.lightened(0.3), 4.5, true)
	if token._aimed:
		token.draw_circle(Vector2.ZERO, 31.0, Color(token._aim_color.lightened(0.3), 0.55))
		token.draw_arc(Vector2.ZERO, 33.0, 0.0, TAU, 40, Color.BLACK, 8.0, true)
		token.draw_arc(Vector2.ZERO, 33.0, 0.0, TAU, 40, Color(1, 1, 0.9), 4.5, true)
