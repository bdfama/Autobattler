class_name BondHearts
extends Control
## Your hearts with a hero as pixel art: three hearts, filled in halves (CardInstance.bond).

const HEARTS := 3
## "." empty, "o" outline, "x" fill. 11x10 per heart.
const SHAPE: Array[String] = [
	".ooo...ooo.",
	"oxxxo.oxxxo",
	"oxxxxoxxxxo",
	"oxxxxxxxxxo",
	"oxxxxxxxxxo",
	".oxxxxxxxo.",
	"..oxxxxxo..",
	"...oxxxo...",
	"....oxo....",
	".....o.....",
]
const FULL := Color("ef4b5c")
const SHINE := Color("ffb3ba")
const EMPTY := Color("5b7377")
const OUTLINE := Color("12262c")
const TIP := "Trust: starts each fight with half a skill bar\nClose: once per fight catches a heavy hit on You\nLove or best friends: a card you share, once per fight"
const GAP := 1

var halves: int = 0:
	set(value):
		halves = value
		queue_redraw()
var _count: int = HEARTS
var _pixel: int = 2


## `halves` 0 to 6 (CardInstance.bond); `pixel` is the size of one art pixel.
static func create(p_halves: int, pixel: int = 2, count: int = HEARTS) -> BondHearts:
	var hearts := BondHearts.new()
	hearts.halves = p_halves
	hearts._pixel = pixel
	hearts._count = count
	hearts.custom_minimum_size = Vector2(count * SHAPE[0].length() + (count - 1) * GAP, SHAPE.size()) * pixel
	hearts.size = hearts.custom_minimum_size
	hearts.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hearts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hearts.mouse_filter = Control.MOUSE_FILTER_PASS
	hearts.tooltip_text = TIP
	return hearts


func _draw() -> void:
	for i in _count:
		draw_heart(self, Vector2(i * (SHAPE[0].length() + GAP) * _pixel, 0), _pixel, clampi(halves - i * 2, 0, 2))


## One heart with `fill` halves (0, 1 or 2) on any canvas item.
static func draw_heart(on: CanvasItem, at: Vector2, pixel: float, fill: int, alpha: float = 1.0) -> void:
	for y in SHAPE.size():
		for x in SHAPE[y].length():
			var mark := SHAPE[y][x]
			if mark == ".":
				continue
			var color := OUTLINE
			if mark == "x":
				color = FULL if fill >= 2 or (fill == 1 and x <= SHAPE[y].length() / 2) else EMPTY
				if color == FULL and y == 2 and x == 2:
					color = SHINE
			on.draw_rect(Rect2(at + Vector2(x, y) * pixel, Vector2(pixel, pixel)), Color(color, alpha))


## Small hearts that drift up from `at` (position in `parent`) and fade.
static func float_up(parent: Node, at: Vector2, amount: int = 7, behind: bool = false) -> void:
	for i in amount:
		var heart := create(2, 3 if i % 3 == 0 else 2, 1)
		heart.name = "FloatingHeart"
		heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
		heart.position = at + Vector2((i * 37) % 90 - 45, (i * 23) % 40 - 20)
		heart.z_index = 0 if behind else 110
		heart.show_behind_parent = behind # Under what the parent draws itself.
		heart.modulate.a = 0.0
		parent.add_child(heart)
		var tween := heart.create_tween()
		tween.tween_interval(i * 0.12)
		tween.tween_property(heart, "modulate:a", 1.0, 0.15)
		tween.tween_property(heart, "position:y", heart.position.y - 110.0, 1.3)
		tween.parallel().tween_property(heart, "modulate:a", 0.0, 0.5).set_delay(0.8)
		tween.tween_callback(heart.queue_free)
