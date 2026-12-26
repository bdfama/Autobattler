class_name SpiritArt
extends RefCounted
## The spirit of Spirit Kin, pixel art in code (there is no art file): a see-through turquoise
## wisp behind a white fox mask with red marks. Shown at 2x, about 60% of a hero.

## Spirit turquoise, whatever the element of the hero is.
const GLOW := Color(0.25, 0.95, 0.88)
const PALETTE := {
	"o": Color(0.04, 0.3, 0.34, 0.85), "t": Color(0.2, 0.85, 0.8, 0.7), "l": Color(0.65, 1.0, 0.95, 0.8),
	"k": Color(0.16, 0.08, 0.12), "w": Color(0.97, 0.96, 0.93), "s": Color(0.78, 0.77, 0.82), "r": Color(0.87, 0.13, 0.16),
}
const ROWS: Array[String] = [
	"...kk............kk...",
	"...kwk..........kwk...",
	"...kwrk........krwk...",
	"...kwrrk..oo..krrwk...",
	"...kwrrwkkkkkkwrrwk...",
	"...kwwwwwwrrwwwwwwk...",
	"..okwwwwwwrrwwwwwwko..",
	"..okwrrwwwwwwwwrrwko..",
	".otkwkkrwwwwwwrkkwkto.",
	".otkswwkkwwwwkkwwskto.",
	".otkrrwwwwwwwwwwrrkto.",
	".ottkswrrwwwwrrwsktto.",
	".ottlkswwwkkwwwskltto.",
	"..ottlkswwkkwwskltto..",
	"..otttlkkswwskkltttto.",
	".otlttttlkkkklttttltto",
	".olltttllllllllttttllo",
	"..oootttllwwlltttooo..",
	"....ottttlwwlttto.....",
	"....otttttllttttto....",
	".....ottttttttttto....",
	"......otttltttttto....",
	".......otttltttto.....",
	"........otttltto......",
	".........otttto.......",
	"..........ottlo.......",
	"...........ottlo......",
	"............olllo.....",
	".............ooo......",
]

static var _texture: ImageTexture
static var _elder: ImageTexture


static func texture() -> ImageTexture:
	if _texture == null:
		var image := Image.create_empty(ROWS[0].length(), ROWS.size(), false, Image.FORMAT_RGBA8)
		for y in ROWS.size():
			for x in ROWS[y].length():
				if PALETTE.has(ROWS[y][x]):
					image.set_pixel(x, y, PALETTE[ROWS[y][x]])
		_texture = ImageTexture.create_from_image(image)
	return _texture


## Elder Spirit: the same picture at twice the size, as big as a hero.
static func _elder_texture() -> ImageTexture:
	if _elder == null:
		var image := texture().get_image()
		image.resize(image.get_width() * 2, image.get_height() * 2, Image.INTERPOLATE_NEAREST)
		_elder = ImageTexture.create_from_image(image)
	return _elder


## The token of a summoned spirit, its feet hovering on the cell like any unit.
static func token(unit: BattleUnit) -> UnitToken:
	var elder := unit.flags.has(HeroMoves.DRAWS_ALL)
	var made := UnitToken.new().setup(unit.display_name, unit.element, _elder_texture() if elder else texture(), 1, false)
	made.body_scale = 1.0 if elder else 0.6 # Only the shadow: the picture already has its size.
	made.unit_id = unit.id
	made.tooltip_text = "%s\nHP %d, damage %d. Fights for you.%s" % [unit.display_name, unit.max_hp, unit.attack,
		"\nAll enemies attack it." if elder else ""]
	made.mouse_filter = Control.MOUSE_FILTER_PASS
	return made
