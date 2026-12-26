class_name PixelFrame
extends StyleBox
## The "Teal Grove" frame, drawn as a nine-patch from art/ui/frames (1 art pixel = 1 logical
## pixel): `panel` for big panels, `bar` for other boxes (`bar_gold` for a GOLD border),
## `button`, `button_on`, `primary`, `primary_down`, `slot` and `tag`. Another border color
## keeps its color as a line inside the brass, and another fill is drawn under the frame with
## its middle left out. Thin frames and boxes too small for the corners get a simple line frame.

const PIXEL := 2.0
const BANDS := 6
const OUTLINE := Color("060d0e")

## Per picture: the corners (x, y) and where the brass ends (for the colored line).
const ART := {
	"panel": [preload("res://art/ui/frames/panel.png"), 36, 36, 10],
	"bar": [preload("res://art/ui/frames/bar.png"), 20, 17, 7],
	"bar_gold": [preload("res://art/ui/frames/bar_gold.png"), 20, 17, 7],
	"button": [preload("res://art/ui/frames/button.png"), 15, 14, 7],
	"button_on": [preload("res://art/ui/frames/button_on.png"), 15, 14, 7],
	"primary": [preload("res://art/ui/frames/primary.png"), 20, 18, 7],
	"primary_down": [preload("res://art/ui/frames/primary_down.png"), 20, 18, 7],
	"slot": [preload("res://art/ui/frames/slot.png"), 14, 14, 7],
	"tag": [preload("res://art/ui/frames/tag.png"), 13, 9, 6],
}
## Pictures drawn with a thinner border than the art, so a low box keeps its own middle.
const THIN := {"tag": 0.55}
## Corners shrink down to this part of their size; a box smaller than that gets the line frame.
const MIN_SCALE := 0.9

static var _rings: Dictionary = {} ## name -> the picture with its teal middle made clear

var fill: Color
## Trim: light side, the body and the dark side.
var light: Color
var mid: Color
var dark: Color
## Trim thickness in frame pixels: 1 thin, 2 normal, 3 selected.
var weight: int = 2
var inner_line: bool = true
## A big panel: it takes the `panel` picture.
var diamonds: bool = false
## A picture of ART, "" to pick by size and border.
var art: String = ""
## Multiplied over the picture (a lit or a disabled button).
var tint: Color = Color.WHITE
## The border carries a meaning (rarity, element, status) and is drawn in its color.
var colored: bool = false
## The picture's own middle is replaced by `fill`.
var own_fill: bool = false


## `border` picks the trim: brass for UiKit.TRIM, bright brass for UiKit.GOLD, else the
## light and dark sides are derived from the color.
static func create(p_fill: Color, border: Color, p_weight: int = 2, p_diamonds: bool = false,
		p_inner_line: bool = true) -> PixelFrame:
	var frame := PixelFrame.new()
	frame.fill = p_fill
	frame.weight = clampi(p_weight, 1, 3)
	frame.diamonds = p_diamonds
	frame.inner_line = p_inner_line
	frame.own_fill = not (p_fill.is_equal_approx(UiKit.PANEL) or p_fill.is_equal_approx(UiKit.INSET))
	if border.is_equal_approx(UiKit.TRIM):
		frame.light = UiKit.TRIM_LIGHT
		frame.mid = UiKit.TRIM
		frame.dark = UiKit.TRIM_DARK
	elif border.is_equal_approx(UiKit.GOLD):
		frame.light = Color("fff0cc")
		frame.mid = UiKit.TRIM_LIGHT
		frame.dark = UiKit.TRIM
	else:
		frame.light = border.lightened(0.45)
		frame.mid = border
		frame.dark = border.darkened(0.45)
		frame.colored = true
	frame.set_content_margin_all(maxf(frame.thickness(), 8.0))
	return frame


## A fixed picture with its own middle, for buttons and tags. `p_tint` lights or greys it.
func picture(p_art: String, p_tint: Color = Color.WHITE) -> PixelFrame:
	art = p_art
	tint = p_tint
	own_fill = false
	colored = false
	return self


## Something pressed into a panel (an empty slot).
func sunken() -> PixelFrame:
	var top := light
	light = dark
	dark = top
	art = "slot"
	own_fill = false
	return self


## Keeps `gap` clear pixels between the border and what is inside.
func roomy(gap: float = 10.0) -> PixelFrame:
	set_content_margin_all(thickness() + gap)
	return self


## Width of the whole border in screen pixels.
func thickness() -> float:
	var outline := 1 if weight == 1 else 2
	return (outline + weight + (1 if inner_line else 0)) * PIXEL


func _draw(item: RID, rect: Rect2) -> void:
	var picked := art
	if picked == "" and weight > 1:
		if diamonds and _scale_of("panel", rect) >= MIN_SCALE:
			picked = "panel"
		else:
			picked = "bar_gold" if not colored and mid.is_equal_approx(UiKit.TRIM_LIGHT) else "bar"
	if picked == "" or _scale_of(picked, rect) < MIN_SCALE:
		_draw_lines(item, rect)
		return
	_draw_art(item, rect, picked)


static func _scale_of(picked: String, rect: Rect2) -> float:
	var entry: Array = ART[picked]
	return minf(1.0, minf(rect.size.x / (2.0 * entry[1]), rect.size.y / (2.0 * entry[2])))


func _draw_art(item: RID, rect: Rect2, picked: String) -> void:
	var entry: Array = ART[picked]
	var texture: Texture2D = entry[0]
	var k := _scale_of(picked, rect)
	if own_fill:
		_gradient(item, rect.grow(-roundf(entry[3] * k * 0.6)))
		texture = _ring_only(picked)
	var size := texture.get_size()
	var source_x: Array[float] = [0.0, float(entry[1]), size.x - entry[1], size.x]
	var source_y: Array[float] = [0.0, float(entry[2]), size.y - entry[2], size.y]
	var side := roundf(entry[1] * k * THIN.get(picked, 1.0))
	var top := roundf(entry[2] * k * THIN.get(picked, 1.0))
	var target_x: Array[float] = [rect.position.x, rect.position.x + side, rect.end.x - side, rect.end.x]
	var target_y: Array[float] = [rect.position.y, rect.position.y + top, rect.end.y - top, rect.end.y]
	for row in 3:
		for column in 3:
			var target := Rect2(target_x[column], target_y[row], target_x[column + 1] - target_x[column],
				target_y[row + 1] - target_y[row])
			if target.size.x <= 0.0 or target.size.y <= 0.0:
				continue
			RenderingServer.canvas_item_add_texture_rect_region(item, target, texture.get_rid(),
				Rect2(source_x[column], source_y[row], source_x[column + 1] - source_x[column],
					source_y[row + 1] - source_y[row]), tint)
	if colored:
		var line := rect.grow(-roundf(entry[3] * k))
		for i in weight - 1:
			_ring(item, line, mid.lightened(0.2), mid)
			line = line.grow(-PIXEL)


## The picture without the teal it encloses, so another fill can show through.
static func _ring_only(picked: String) -> Texture2D:
	if not _rings.has(picked):
		var image: Image = (ART[picked][0] as Texture2D).get_image()
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		var size := image.get_size()
		var open: Array[Vector2i] = [size / 2]
		while not open.is_empty():
			var at: Vector2i = open.pop_back()
			if at.x < 0 or at.y < 0 or at.x >= size.x or at.y >= size.y:
				continue
			var c := image.get_pixelv(at)
			if c.a == 0.0 or c.g - c.r < 0.04 or c.b - c.r < 0.04:
				continue
			image.set_pixelv(at, Color(0, 0, 0, 0))
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				open.append(at + step)
		_rings[picked] = ImageTexture.create_from_image(image)
	return _rings[picked]


func _draw_lines(item: RID, rect: Rect2) -> void:
	var u := PIXEL
	var outline := 1 if weight == 1 else 2
	# Outline with cut corners.
	var x := rect.position.x
	var y := rect.position.y
	var w := rect.size.x
	var h := rect.size.y
	var t := outline * u
	_rect(item, Rect2(x + 2 * u, y, w - 4 * u, t), OUTLINE)
	_rect(item, Rect2(x + 2 * u, y + h - t, w - 4 * u, t), OUTLINE)
	_rect(item, Rect2(x, y + 2 * u, t, h - 4 * u), OUTLINE)
	_rect(item, Rect2(x + w - t, y + 2 * u, t, h - 4 * u), OUTLINE)
	for corner: Vector2 in [Vector2(u, u), Vector2(w - 2 * u, u), Vector2(u, h - 2 * u), Vector2(w - 2 * u, h - 2 * u)]:
		_rect(item, Rect2(rect.position + corner, Vector2(u, u)), OUTLINE)
	var inner := rect.grow(-t)
	_ring(item, inner, light, dark)
	for i in weight - 1:
		inner = inner.grow(-u)
		_ring(item, inner, mid, mid)
	inner = inner.grow(-u)
	if inner_line:
		_ring(item, inner, OUTLINE, OUTLINE)
		inner = inner.grow(-u)
	_gradient(item, inner)


func _ring(item: RID, r: Rect2, top_left: Color, bottom_right: Color) -> void:
	var u := PIXEL
	_rect(item, Rect2(r.position, Vector2(r.size.x, u)), top_left)
	_rect(item, Rect2(r.position + Vector2(0, u), Vector2(u, r.size.y - u)), top_left)
	_rect(item, Rect2(r.position.x + u, r.end.y - u, r.size.x - u, u), bottom_right)
	_rect(item, Rect2(r.end.x - u, r.position.y + u, u, r.size.y - 2 * u), bottom_right)


func _gradient(item: RID, r: Rect2) -> void:
	var top := fill.lightened(0.07)
	var bottom := fill.darkened(0.12)
	for i in BANDS:
		var from := roundf(r.size.y * i / BANDS / PIXEL) * PIXEL
		var to := r.size.y if i == BANDS - 1 else roundf(r.size.y * (i + 1) / BANDS / PIXEL) * PIXEL
		_rect(item, Rect2(r.position.x, r.position.y + from, r.size.x, to - from), top.lerp(bottom, float(i) / (BANDS - 1)))


func _rect(item: RID, r: Rect2, color: Color) -> void:
	if r.size.x > 0.0 and r.size.y > 0.0:
		RenderingServer.canvas_item_add_rect(item, r, color)
