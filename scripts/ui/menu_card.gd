class_name MenuCard
extends Button
## One main menu item as a card in the hand. The button itself stays on the card's resting
## place; only its face moves (`place_face`), so the hover area never runs away from the
## pointer. The hit area is the tilted resting card, plus the raised card while selected.

const CARD := Vector2(192, 272)
## Clear pixels around the composed picture, so a tilted edge is filtered smooth.
const PAD := 2
const RAISED_SCALE := 1.08
## Middle of the name plate, from the card's top.
const NAME_Y := 30.0
const NAME_SIZE := 26
const IDLE_TINT := Color(0.8, 0.78, 0.84)

static var _doubled: Dictionary = {}

## The name on the plate.
var title: String = ""
var mood: CardData.Element = CardData.Element.NEUTRAL
## Tilt at rest, in radians.
var tilt: float = 0.0
## Center of the raised card, in the button's own coordinates.
var raised_center := CARD / 2.0
var selected: bool = false
## The card that is selected now; it lies in front, so the others leave its area alone.
var front: MenuCard

var _face := Control.new()
var _name := Label.new()
var _picture: Texture2D
var _lift := 0.0
var _shadow := StyleBoxFlat.new()
var _glow := StyleBoxFlat.new()
var _rim := StyleBoxFlat.new()


## A pixel picture at twice its size, to be drawn with a linear filter: it can then move by
## parts of a pixel without shimmering.
static func doubled(texture: Texture2D, factor: int = 2) -> Texture2D:
	var key := "%s@%d" % [texture.resource_path, factor]
	if not _doubled.has(key):
		var image := _pixels(texture, factor)
		_doubled[key] = ImageTexture.create_from_image(image)
	return _doubled[key]


func setup(p_title: String, art: Texture2D, p_mood: CardData.Element) -> MenuCard:
	title = p_title
	mood = p_mood
	custom_minimum_size = CARD
	size = CARD
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_picture = _compose(art, load("res://art/cards/icon_%s.png" % CardData.Element.find_key(mood).to_lower()))

	_shadow.bg_color = UiKit.OUTLINE
	_shadow.set_corner_radius_all(4)
	_shadow.shadow_color = Color(0.03, 0.01, 0.08, 0.45)
	_shadow.shadow_size = 16
	_shadow.shadow_offset = Vector2(0, 6)
	_glow.set_corner_radius_all(6)
	_glow.shadow_size = 26
	_rim.draw_center = false
	_rim.set_border_width_all(3)
	_rim.set_corner_radius_all(5)

	_face.name = "Face"
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_face.size = CARD
	_face.pivot_offset = CARD / 2.0
	_face.draw.connect(_draw_face)
	add_child(_face)
	_name.text = title
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name.add_theme_font_override("font", UiKit.title_font())
	_name.add_theme_font_size_override("font_size", NAME_SIZE)
	_name.add_theme_color_override("font_color", UiKit.INK)
	_name.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	_name.add_theme_constant_override("outline_size", 4)
	_name.position = Vector2(0, NAME_Y - 18.0)
	_name.size = Vector2(CARD.x, 34)
	_face.add_child(_name)
	return self


## Puts the face between rest (`lift` 0) and raised (1), moved by `offset` and turned by
## `spin` extra (neighbors stepping aside, the deal).
func place_face(lift: float, offset: Vector2, spin: float) -> void:
	_lift = lift
	var middle := (CARD / 2.0).lerp(raised_center, lift) + offset
	_face.position = middle - CARD / 2.0
	_face.rotation = lerpf(tilt, 0.0, lift) + spin
	_face.scale = Vector2.ONE * lerpf(1.0, RAISED_SCALE, lift)
	_face.modulate = IDLE_TINT.lerp(Color.WHITE, lift)
	_face.queue_redraw()


## Corners of the resting card, in the button's own coordinates.
func rest_polygon() -> PackedVector2Array:
	return _polygon(CARD / 2.0, tilt, Rect2(-CARD / 2.0, CARD))


func raised_polygon() -> PackedVector2Array:
	return _polygon(raised_center, 0.0, Rect2(-CARD / 2.0 * RAISED_SCALE, CARD * RAISED_SCALE))


## Where the name's letters are on the resting card, in the button's own coordinates.
func name_polygon() -> PackedVector2Array:
	var text := UiKit.title_font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE)
	var at := Vector2(-text.x / 2.0, NAME_Y - CARD.y / 2.0 - 10.0)
	return _polygon(CARD / 2.0, tilt, Rect2(at, Vector2(text.x, 20.0)))


func _has_point(point: Vector2) -> bool:
	if selected:
		return Geometry2D.is_point_in_polygon(point, raised_polygon()) \
			or Geometry2D.is_point_in_polygon(point, rest_polygon())
	if front != null and front != self and is_inside_tree():
		var there := front.get_global_transform().affine_inverse() * (get_global_transform() * point)
		if Geometry2D.is_point_in_polygon(there, front.raised_polygon()):
			return false
	return Geometry2D.is_point_in_polygon(point, rest_polygon())


func _polygon(middle: Vector2, angle: float, area: Rect2) -> PackedVector2Array:
	var move := Transform2D(angle, middle)
	return PackedVector2Array([move * area.position, move * Vector2(area.end.x, area.position.y),
		move * area.end, move * Vector2(area.position.x, area.end.y)])


func _draw_face() -> void:
	var card := Rect2(Vector2.ZERO, CARD)
	_face.draw_style_box(_shadow, card)
	if _lift > 0.01:
		_glow.bg_color = Color(UiKit.TRIM_LIGHT, _lift)
		_glow.shadow_color = Color(1.0, 0.86, 0.55, 0.75 * _lift)
		_face.draw_style_box(_glow, card)
	_face.draw_texture(_picture, -Vector2(PAD, PAD))
	if _lift > 0.01:
		_rim.border_color = Color(1.0, 0.95, 0.8, _lift)
		_face.draw_style_box(_rim, card.grow(1.0))


static func _pixels(texture: Texture2D, factor: int) -> Image:
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	image.resize(image.get_width() * factor, image.get_height() * factor, Image.INTERPOLATE_NEAREST)
	return image


## Frame, art, corner accents, name plate and element icon in one picture, on a 2 px grid.
func _compose(art: Texture2D, icon: Texture2D) -> Texture2D:
	var image := Image.create_empty(int(CARD.x) + PAD * 2, int(CARD.y) + PAD * 2, false, Image.FORMAT_RGBA8)
	var card := Rect2i(PAD, PAD, int(CARD.x), int(CARD.y))
	_frame(image, card, UiKit.OUTLINE)
	var picture := _pixels(art, 2)
	image.blit_rect(picture, Rect2i(Vector2i.ZERO, picture.get_size()), card.position + Vector2i(8, 8))
	# Small brass corners over the art.
	var inside := card.grow(-8)
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var way := Vector2i(1, 1) - corner * 2
		var at := inside.position + corner * inside.size
		for step: Array in [[16, 4, UiKit.TRIM_LIGHT], [4, 16, UiKit.TRIM_LIGHT], [8, 8, UiKit.TRIM]]:
			var reach := Vector2i(step[0], step[1])
			image.fill_rect(Rect2i(at, way * (reach + Vector2i(2, 2))).abs(), UiKit.OUTLINE)
			image.fill_rect(Rect2i(at, way * reach).abs(), step[2])
	_frame(image, Rect2i(card.position + Vector2i(14, 12), Vector2i(int(CARD.x) - 28, 36)), UiKit.INSET)
	var mark := _pixels(icon, 2)
	image.blend_rect(mark, Rect2i(Vector2i.ZERO, mark.get_size()),
		card.position + Vector2i((int(CARD.x) - mark.get_width()) / 2, 44))
	return ImageTexture.create_from_image(image)


## Dark outline with cut corners, brass trim lit from the top left, a dark inner line; the
## middle gets `fill` (nothing for the card itself, where the art goes).
func _frame(image: Image, area: Rect2i, fill: Color) -> void:
	image.fill_rect(Rect2i(area.position + Vector2i(2, 0), area.size - Vector2i(4, 0)), UiKit.OUTLINE)
	image.fill_rect(Rect2i(area.position + Vector2i(0, 2), area.size - Vector2i(0, 4)), UiKit.OUTLINE)
	var trim := area.grow(-2)
	image.fill_rect(trim, UiKit.TRIM)
	image.fill_rect(Rect2i(trim.position, Vector2i(trim.size.x, 2)), UiKit.TRIM_LIGHT)
	image.fill_rect(Rect2i(trim.position, Vector2i(2, trim.size.y)), UiKit.TRIM_LIGHT)
	image.fill_rect(Rect2i(trim.position.x + 2, trim.end.y - 2, trim.size.x - 2, 2), UiKit.TRIM_DARK)
	image.fill_rect(Rect2i(trim.end.x - 2, trim.position.y + 2, 2, trim.size.y - 2), UiKit.TRIM_DARK)
	image.fill_rect(area.grow(-6), UiKit.OUTLINE)
	image.fill_rect(area.grow(-8), fill)
