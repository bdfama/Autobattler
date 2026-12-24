class_name PortraitView
extends Control
## The portrait of a hero filling a rectangle: cut off at the shoulders, before a forest
## (Nature), a machine hall (Mech) or half of each (hybrid). The caller draws the frame.

const DIR := "res://art/ui/portraits/"
const FILES := {
	CardInstance.Origin.NONE: "none", CardInstance.Origin.NATURE: "nature",
	CardInstance.Origin.MECH: "mech", CardInstance.Origin.HYBRID: "hybrid",
}
## Width of the drawn hero, and the height above which it runs off the bottom, in view sizes.
const HERO_WIDTH := 1.12
const HERO_TOP := 0.05
## Narrower than this, the tall background is used.
const TALL := 0.8

static var _used: Dictionary = {} ## Texture2D -> its drawn part (Rect2)


## Null when the hero has no portrait. `merged` = UnitSprite.merged_look(). `origin` NONE = the type the hero is printed with.
static func create(unit: UnitData, area: Vector2, origin: CardInstance.Origin = CardInstance.Origin.NONE,
		merged: String = "") -> PortraitView:
	var portrait := UnitSprite.portrait_of(unit.art, merged) if unit != null else null
	if portrait == null:
		return null
	return _compose(portrait, back_of(unit, origin, area.x < area.y * TALL), area)


## The Player's face, framed like a hero's; null when the class has no portrait.
static func create_player(area: Vector2) -> PortraitView:
	var portrait := PlayerClassData.you_portrait()
	if portrait == null:
		return null
	var tall := "_tall" if area.x < area.y * TALL else ""
	return _compose(portrait, load(DIR + FILES[CardInstance.Origin.NONE] + tall + ".png"), area)


static func _compose(portrait: Texture2D, behind: Texture2D, area: Vector2) -> PortraitView:
	var view := PortraitView.new()
	view.name = "PortraitView"
	view.size = area
	view.custom_minimum_size = area
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := view._picture(behind, Rect2(Vector2.ZERO, area))
	back.name = "Back"
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	# Only the part inside the view is drawn: clipping does not follow a tilted card.
	var whole := hero_rect(portrait, area)
	var shown := whole.intersection(Rect2(Vector2.ZERO, area))
	var factor := whole.size.x / portrait.get_width()
	var part := AtlasTexture.new()
	part.atlas = portrait
	part.region = Rect2((shown.position - whole.position) / factor, shown.size / factor)
	var hero := view._picture(part, shown)
	hero.name = "Hero"
	return view


static func back_of(unit: UnitData, origin: CardInstance.Origin, tall: bool) -> Texture2D:
	if origin == CardInstance.Origin.NONE:
		if unit.hero_type == UnitData.HeroType.NATURE:
			origin = CardInstance.Origin.NATURE
		elif unit.hero_type == UnitData.HeroType.MECH:
			origin = CardInstance.Origin.MECH
	return load(DIR + FILES[origin] + ("_tall" if tall else "") + ".png")


## Where the whole portrait picture goes, so that the drawn part is as wide as the view and
## never floats above its bottom edge.
static func hero_rect(portrait: Texture2D, area: Vector2) -> Rect2:
	if not _used.has(portrait):
		_used[portrait] = Rect2(portrait.get_image().get_used_rect())
	var used: Rect2 = _used[portrait]
	var factor := area.x * HERO_WIDTH / used.size.x
	var top := maxf(area.y * HERO_TOP, area.y - used.size.y * factor)
	var left := (area.x - used.size.x * factor) / 2.0
	return Rect2(Vector2(left, top) - used.position * factor, portrait.get_size() * factor)


func _picture(texture: Texture2D, rect: Rect2) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.position = rect.position
	picture.size = rect.size
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	return picture
