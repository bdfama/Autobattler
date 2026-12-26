class_name StatusGlyphs
extends RefCounted
## Placeholder status icons (16 px) drawn in code until there is pixel art: an anger mark for
## Rage, an hourglass for Slow, a struck-out eye for Blind.

const SIDE := 16
const OUTLINE := Color("14101a")
## "#" is the main color, "+" the light one.
const GLYPHS := {
	"rage": [Color("ff3b30"), Color("ffb0a0"), [
		"................", "....##....##....", "....##....##....", "....##....##....",
		".####+....+####.", ".####......####.", "................", "................",
		"................", ".####......####.", ".####+....+####.", "....##....##....",
		"....##....##....", "....##....##....", "................", "................"]],
	"slow": [Color("e0b060"), Color("fff0c0"), [
		"................", "..############..", "..############..", "...#++++++++#...",
		"...#.++++++.#...", "....#.++++.#....", ".....#.++.#.....", "......#++#......",
		"......#..#......", ".....#.++.#.....", "....#..++..#....", "...#..++++..#...",
		"...#++++++++#...", "..############..", "..############..", "................"]],
	"blind": [Color("e8e6d0"), Color("6fa8ff"), [
		"................", "............##..", "...........##...", ".....#####.#....",
		"...##.....##....", "..#....++##.#...", ".#....+##+...#..", "#.....##++....#.",
		".#...##++....#..", "..#.##......#...", "...##.....##....", "...#.#####......",
		"..##............", ".##.............", "................", "................"]],
}

static var _cache: Dictionary = {} ## id -> Texture2D


static func has(id: String) -> bool:
	return GLYPHS.has(id)


static func texture(id: String) -> Texture2D:
	if not _cache.has(id):
		var glyph: Array = GLYPHS[id]
		var rows: Array = glyph[2]
		var image := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
		for y in SIDE:
			for x in SIDE:
				var mark: String = rows[y][x]
				if mark != ".":
					image.set_pixel(x, y, glyph[0] if mark == "#" else glyph[1])
				elif _beside(rows, x, y):
					image.set_pixel(x, y, OUTLINE)
		_cache[id] = ImageTexture.create_from_image(image)
	return _cache[id]


static func _beside(rows: Array, x: int, y: int) -> bool:
	for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var at := Vector2i(x, y) + step
		if at.x >= 0 and at.y >= 0 and at.x < SIDE and at.y < SIDE and rows[at.y][at.x] != ".":
			return true
	return false
