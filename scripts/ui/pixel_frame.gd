class_name PixelFrame
extends StyleBox
## The "Teal Grove" frame: dark outline with cut corners, a trim that is light on the top
## and left and dark on the bottom and right, a dark inner line and a stepped vertical
## gradient over the whole height. Drawn on a 1x grid shown at 2x. Big panels get a
## diamond with a glow center on each corner, which sticks out of the panel a little.

const PIXEL := 2.0
const BANDS := 6
const OUTLINE := Color("060d0e")
const GLOW := Color("5fc4b0")
const DIAMOND := 6 ## Radius in frame pixels.

var fill: Color
## Trim: light side, the body and the dark side.
var light: Color
var mid: Color
var dark: Color
## Trim thickness in frame pixels: 1 thin, 2 normal, 3 selected.
var weight: int = 2
var inner_line: bool = true
var diamonds: bool = false


## `border` picks the trim: brass for UiKit.TRIM, bright brass for UiKit.GOLD, else the
## light and dark sides are derived from the color.
static func create(p_fill: Color, border: Color, p_weight: int = 2, p_diamonds: bool = false,
		p_inner_line: bool = true) -> PixelFrame:
	var frame := PixelFrame.new()
	frame.fill = p_fill
	frame.weight = clampi(p_weight, 1, 3)
	frame.diamonds = p_diamonds
	frame.inner_line = p_inner_line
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
	frame.set_content_margin_all(maxf(frame.thickness(), 8.0))
	return frame


## Swaps the light and dark sides, for something pressed into a panel (an empty slot).
func sunken() -> PixelFrame:
	var top := light
	light = dark
	dark = top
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
	if diamonds:
		for corner: Vector2 in [Vector2(4, 4), Vector2(-4, 4), Vector2(4, -4), Vector2(-4, -4)]:
			var at := rect.position + corner * u
			if corner.x < 0:
				at.x += w
			if corner.y < 0:
				at.y += h
			_diamond(item, at - Vector2(u, u) / 2.0)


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


func _diamond(item: RID, center: Vector2) -> void:
	for layer: Array in [[DIAMOND, OUTLINE], [DIAMOND - 1, mid], [DIAMOND - 3, GLOW], [0, light]]:
		var radius: int = layer[0]
		for row in range(-radius, radius + 1):
			var half := radius - absi(row)
			_rect(item, Rect2(center + Vector2(-half, row) * PIXEL, Vector2(half * 2 + 1, 1) * PIXEL), layer[1])


func _rect(item: RID, r: Rect2, color: Color) -> void:
	if r.size.x > 0.0 and r.size.y > 0.0:
		RenderingServer.canvas_item_add_rect(item, r, color)
