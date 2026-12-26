class_name UnitToken
extends Control
## A unit standing on the board: sprite (or an element-colored standee with initials) on a
## soft shadow, with HP and mana bar, level, item dots and marks above its head.
## The control covers the visible body; its feet are at foot().

## Clicked without dragging.
signal clicked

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
const BIG_BAR_WIDTH := 96.0
## Height of the run header: the bars of a towering unit stay below it.
const TOP_BAR := 52.0
## How far down from the middle of its cell a towering unit may stand to stay below that bar.
const MAX_STAND_DROP := 52.0 * BoardView.CAMERA
## A hit of this share of max HP or more makes the unit flinch (hurt.png).
const HEAVY_HIT := 0.08
const BAR_WIDTH := 48.0
## How far HP bar and marks move up to make room for the charge blocks under them.
const BLOCKS_UP := 5.0
## Seconds a damage number stays at 1x.
const NUMBER_TIME := 1.2
## The number of a mega hit (pop_mega): font size, depth and how much longer it stays.
const MEGA_FONT := 60
const MEGA_Z := 45
const MEGA_EXTRA := 0.5
## Burn numbers start this low on the unit and lie under every hit number, so they never hide one.
const BURN_DROP := 0.7
const BURN_Z := 19
const MEGA_SHADER := "shader_type canvas_item;
uniform float height = 60.0;
uniform vec3 above : source_color = vec3(1.0, 0.91, 0.36);
uniform vec3 below : source_color = vec3(1.0, 0.45, 0.08);
varying float down;
void vertex() { down = VERTEX.y / height; }
void fragment() { COLOR.rgb = mix(above, below, smoothstep(0.3, 0.8, down)); }"

static var _mega_shader: Shader
## Body movement of units without an animation sheet, in pixels.
const LUNGE := 14.0 * BoardView.CAMERA
const HOP := 10.0 * BoardView.CAMERA
## Status chips: a small icon with the stacks in the status color, at most three rows of three.
const CHIP_ICON := 16
const CHIP_HEIGHT := 18.0
const CHIPS_PER_ROW := 3
const CHIP_ROWS := 3
## Bottom of the lowest chip row, above the bars and marks.
const CHIPS_BOTTOM := -30.0
const TOOLTIP_WIDTH := 280.0
## Icons of statuses and of elements without their dark disc, 16 px.
const STATUS_ICON := "res://art/ui/status/%s.png"
const STATUS_ICONS := {
	BattleUnit.Status.BURN: "fire", BattleUnit.Status.POISON: "poison",
	BattleUnit.Status.WEAK: "weak", BattleUnit.Status.THORNS: "thorns",
	BattleUnit.Status.STUN: "stun", BattleUnit.Status.SILENCE: "silence",
	BattleUnit.Status.SHOCK: "lightning",
	BattleUnit.Status.RAGE: "rage", BattleUnit.Status.SLOW: "slow", BattleUnit.Status.BLIND: "blind",
}
const STATUS_COLORS := {
	BattleUnit.Status.BURN: Color("d9581f"), BattleUnit.Status.POISON: Color("5f8f22"),
	BattleUnit.Status.REGEN: Color("1f9466"), BattleUnit.Status.STRENGTH: Color("b63a3a"),
	BattleUnit.Status.SILENCE: Color("4a6b9a"), BattleUnit.Status.WEAK: Color("776a8c"), BattleUnit.Status.THORNS: Color("8a6b3d"),
	BattleUnit.Status.STUN: Color("a87f0c"),
	BattleUnit.Status.SHOCK: Color("1f85b0"),
	BattleUnit.Status.RAGE: Color("a8432f"), BattleUnit.Status.SLOW: Color("4f7d6d"), BattleUnit.Status.BLIND: Color("8a8550"),
}

## Statuses that count time: their number is the turns left.
const TIMED: Array[int] = [BattleUnit.Status.WEAK, BattleUnit.Status.SHOCK, BattleUnit.Status.SILENCE, BattleUnit.Status.STUN,
	BattleUnit.Status.RAGE, BattleUnit.Status.SLOW, BattleUnit.Status.BLIND, BattleUnit.Status.POISON]

static var _used_rects: Dictionary = {} ## Texture2D -> Rect2

const TITLE_FONT := 14
const COUNTDOWN_FONT := 54
const CAPTURED_TINT := Color(0.6, 0.62, 0.78)

const HEART := [".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."]

var _heart: Control
var unit_id: String = ""
var display_name: String = ""
## Board cell the unit stands on.
var cell: Vector2i = Vector2i(-1, -1)
var board: BoardView
var draggable: bool = false
## Size of the body and its shadow compared to other units (UnitData.board_scale). Set before setup().
var body_scale: float = 1.0
## Direction the unit looks, one of UnitSprite.DIRECTIONS.
var facing: String = "north-east"
var _sprite: UnitSprite
## Towering art: wider bars, clicks only on its pixels.
var _big: bool = false
var _bar_width: float = BAR_WIDTH
var _hud_drop: float = 0.0
static var _images: Dictionary = {} ## Texture2D -> Image
var _level: int = 1
var _body_tween: Tween
var _body_home: Vector2
var _enemy: bool = false
## Bars and marks, drawn above every body.
var _hud: Control
var _queued_mark: Control
var _body: Control
var _hp_bar: ColorRect
var _shown_hp: int = 0 ## The HP last shown on the bar.
var _chips: Control
var _statuses: Dictionary = {}
var _block: int = 0
var _shield: int = 0
var _shield_bar: ColorRect
var _block_bar: ColorRect
## Block as shields above the bars, while it counts attacks (BlockShields).
var _shields: BlockShields
var _shields_at: float = 0.0
var _base_tooltip: String = ""
var _stem: ColorRect
## How far the bars have moved up to stay clear of a neighbour (set by the board).
var hud_lift: float = 0.0:
	set(value):
		if is_equal_approx(hud_lift, value):
			return
		hud_lift = value
		if _hud != null:
			_place_hud()
			_stem.visible = value > 6.0
			_stem.size.y = value
## How much taller a grown body is (set_grow): the bars move up by it.
var _raised: float = 0.0
var _grow: float = 1.0
var _aimed: bool = false
var _aim_color: Color = Color.WHITE
var _blocks: ChargeBlocks
var _outline: HoverOutline
var _anim: AnimatedSprite2D
var _mark: TextureRect
var _pressing: bool = false
var _fade: Tween
## The expected damage of the card or skill at hand, and the part of the HP bar it takes.
var _preview: VBoxContainer
var _preview_cut: ColorRect
var _intent: IntentTag
var _loss: LossCut
var _lost: int = 0
var _title: String = ""
var _locked: bool = false
var _captured: bool = false
var _countdown: int = 0
## Notes waiting or showing: the next one waits its turn, so they never overlap.
var _notes: int = 0


func setup(display_name: String, element: CardData.Element, art: Texture2D, level: int, is_enemy: bool, items: int = 0) -> UnitToken:
	self.display_name = display_name
	_enemy = is_enemy
	_level = level
	facing = "south-west" if is_enemy else "north-east"
	if UnitSprite.has_directions(art):
		_sprite = UnitSprite.new().setup(art, facing)
		_sprite.set_look(level, "")
		_big = _is_big(_sprite.default_picture())
		if _big:
			_bar_width = BIG_BAR_WIDTH
		_body = _sprite
		_place_sprite()
	elif art != null:
		var tex := TextureRect.new()
		tex.texture = art
		tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var factor := _sprite_scale(art) * body_scale
		tex.size = art.get_size() * factor
		tex.position = _place_body(_used_rect(art), factor)
		_body = tex
	else:
		_body = _standee(display_name, element)
		_set_body_size(STANDEE_SIZE)
	add_child(_body)

	_hud = Control.new()
	_hud.z_index = 1
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud)
	# Ties lifted bars to their unit.
	_stem = _bar_rect(Color(1, 1, 1, 0.55), Rect2(-1, -3, 2, 0))
	_stem.visible = false
	_bar_rect(Color(0, 0, 0, 0.8), Rect2(-_bar_width / 2.0 - 1, -15, _bar_width + 2, 7))
	_hp_bar = _bar_rect(Color("ff6b6b") if is_enemy else Color("7fd69c"), Rect2(-_bar_width / 2.0, -14, _bar_width, 5))
	_block_bar = _bar_rect(BlockShields.STRIP, Rect2(-_bar_width / 2.0, -14, 0, 2))
	_shield_bar = _bar_rect(ShieldLook.COLOR, Rect2(-_bar_width / 2.0, -15, 0, 3))
	_shields = BlockShields.new()
	_shields_at = -40.0 if items > 0 else -33.0 # Over the item dots.
	_hud.add_child(_shields)
	_blocks = ChargeBlocks.new()
	_blocks.name = "Charge"
	_blocks.position = Vector2(-_bar_width / 2.0 - 1, -8)
	_blocks.size = Vector2(_bar_width + 2, ChargeBlocks.HEIGHT)
	_blocks.visible = false
	_hud.add_child(_blocks)
	if level > 1:
		var lv := _outlined("%d" % level, 13, UiKit.SAND)
		lv.position = Vector2(-_bar_width / 2.0 - 12, -21)
		_hud.add_child(lv)
	for i in items:
		var dot := _bar_rect(UiKit.GOLD, Rect2(-_bar_width / 2.0 + i * 8, -22, 5, 5))
		dot.tooltip_text = ""
	_chips = Control.new()
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_chips)
	_place_hud()
	return self


## One placement for every direction and frame, from the default facing, so the feet
## stay put when the unit turns.
func _place_sprite() -> void:
	var texture := _sprite.default_picture()
	_sprite.factor = _sprite_scale(texture) * body_scale
	var used := _used_rect(texture)
	_sprite.mirror_axis = used.get_center().x
	_sprite.position = _place_body(used, _sprite.factor)


## Turns toward a board cell; its own cell or (-1, -1) keeps the facing.
func look_at_cell(target: Vector2i) -> void:
	if target == cell or target == Vector2i(-1, -1):
		return
	facing = UnitSprite.direction_for(cell, target)
	if _sprite != null:
		_sprite.face(facing)


func has_attack_sheet() -> bool:
	return _sprite != null and _sprite.has_sheet(&"attack")


## Attack on the unit at target (may be (-1, -1)): the sheet, or a lunge of the body.
func play_attack(target: Vector2i, speed: float = 1.0) -> void:
	if _sprite == null or _sprite.animation != &"cast":
		look_at_cell(target)
	if has_attack_sheet():
		_sprite.play(&"attack", speed)
		return
	var index := UnitSprite.DIRECTIONS.find(facing)
	# Rows turn clockwise from south; squash to the iso view.
	var way := Vector2.DOWN.rotated(-index * PI / 4.0) * Vector2(1.0, 0.5)
	_move_body(way.normalized() * LUNGE, speed)


## A step toward a board cell: turn there and loop the walk sheet, if there is one.
func play_walk(target: Vector2i, speed: float = 1.0) -> void:
	look_at_cell(target)
	if _sprite != null:
		_sprite.start_walk(speed)


func stop_walk() -> void:
	if _sprite != null:
		_sprite.stop_walk()


func play_cast(target: Vector2i, speed: float = 1.0) -> void:
	look_at_cell(target)
	if _sprite != null and _sprite.has_sheet(&"cast"):
		_sprite.play(&"cast", speed)
		return
	_move_body(Vector2(0, -HOP), speed)


## Moves only the body and back; the token's position belongs to the move tween.
func _move_body(offset: Vector2, speed: float) -> void:
	var body: Variant = _anim if _anim != null else _body
	if _body_tween != null and _body_tween.is_valid():
		_body_tween.kill()
		body.position = _body_home
	if not is_inside_tree():
		return
	_body_home = body.position
	var time := 0.08 / maxf(speed, 0.01)
	_body_tween = create_tween()
	_body_tween.tween_property(body, "position", _body_home + offset, time)
	_body_tween.tween_property(body, "position", _body_home, time)


## What the body shows now and where, for a drawn copy: {"texture", "rect"}, {} without art.
func body_picture() -> Dictionary:
	if _sprite != null:
		var shown := _sprite.shown_texture()
		var at := _sprite.shown_rect()
		if _sprite.is_mirrored():
			shown = _sprite.mirrored_picture()
		return {"texture": shown, "rect": Rect2(_sprite.position + at.position, at.size)}
	var rect := _body as TextureRect
	return {} if rect == null else {"texture": rect.texture, "rect": Rect2(rect.position, rect.size)}


func is_enemy() -> bool:
	return _enemy


## A tint over the body only, apart from the token's own fading.
func set_body_tint(color: Color) -> void:
	_body.modulate = color


func body_tint() -> Color:
	return _body.modulate


## Draws the body and its shadow `factor` times as large, feet in place; the bars rise with
## the head. The clickable area stays that of the normal body, so it covers no other cell.
func set_grow(factor: float) -> void:
	_grow = factor
	_body.pivot_offset = foot() - _body.position
	_body.scale = Vector2.ONE * factor
	_raised = size.y * (factor - 1.0)
	_place_hud()
	queue_redraw()


func grown() -> float:
	return _grow


## The middle of the soles, in local coordinates.
func foot() -> Vector2:
	return Vector2(size.x / 2.0, size.y)


static func _sprite_scale(texture: Texture2D) -> float:
	var longest := maxf(texture.get_width(), texture.get_height())
	if _is_big(texture): # Times board_scale 1.5 this is exactly 2 screen pixels per art pixel.
		return BoardView.ART_SCALE / BIG_BOARD_SCALE
	return BoardView.ART_SCALE if longest <= SHARP_MAX else SPRITE_MAX * BoardView.ART_SCALE / longest


static func _is_big(texture: Texture2D) -> bool:
	return maxf(texture.get_width(), texture.get_height()) >= BIG_ART


static func _used_rect(texture: Texture2D) -> Rect2:
	if not _used_rects.has(texture):
		var image := texture.get_image()
		var used := Rect2(image.get_used_rect()) if image != null else Rect2()
		_used_rects[texture] = used if used.has_area() else Rect2(Vector2.ZERO, texture.get_size())
	return _used_rects[texture]


func _set_body_size(body: Vector2) -> void:
	custom_minimum_size = body.max(Vector2(MIN_BODY, MIN_BODY))
	size = custom_minimum_size


## Sizes the token to the visible pixels and returns where the sprite's top left goes.
func _place_body(used: Rect2, factor: float) -> Vector2:
	_set_body_size(used.size * factor)
	return foot() - Vector2(used.get_center().x, used.end.y) * factor


func _standee(display_name: String, element: CardData.Element) -> Control:
	var panel := Panel.new()
	panel.size = STANDEE_SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var color := UiKit.element_color(element)
	var style := UiKit.panel_style(color.darkened(0.3), Color("ff6b6b") if _enemy else UiKit.TRIM, 2)
	panel.add_theme_stylebox_override("panel", style)
	var initials := _outlined(_initials(display_name), 22, UiKit.INK)
	initials.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initials.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(initials)
	return panel


func _bar_rect(color: Color, rect: Rect2) -> ColorRect:
	var bar := ColorRect.new()
	bar.color = color
	bar.position = rect.position
	bar.size = rect.size
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(bar)
	return bar


static func _outlined(text: String, font_size: int, color: Color) -> Label:
	var label := UiKit.label(text, font_size, color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 3)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Towering art only takes the pointer on its own pixels, so units and cells around it stay
## clickable; other units on their whole rectangle.
func _has_point(point: Vector2) -> bool:
	if not Rect2(Vector2.ZERO, size).has_point(point):
		if not _big:
			return false
	if not _big:
		return true
	var still := _sprite.picture()
	if not _images.has(still):
		_images[still] = still.get_image()
	var image: Image = _images[still]
	var shown := _sprite.shown_rect()
	# The still picture, moved with a mirrored one; animation cells are centered on it.
	var corner := _sprite.position + shown.get_center() - still.get_size() * _sprite.factor / 2.0
	var pixel := Vector2i(((point - corner) / _sprite.factor).floor())
	if _sprite.is_mirrored():
		pixel.x = image.get_width() - 1 - pixel.x
	return Rect2i(Vector2i.ZERO, image.get_size()).has_point(pixel) and image.get_pixelv(pixel).a > 0.1


## Whether a board-local point is on this unit.
func covers(point: Vector2) -> bool:
	return _has_point(point - position)


## Towering art near the far edge stands a bit lower in its cell, so its head stays on screen.
func stand_drop(feet_y: float) -> float:
	return clampf(TOP_BAR + 2.0 - (feet_y - size.y), 0.0, MAX_STAND_DROP) if _big else 0.0


## The bars sit above the head, lifted clear of neighbours, never under the top bar.
func _place_hud() -> void:
	if _intent != null and _intent.visible:
		_place_intent()
	var reach := _reach() + _bars_up()
	_hud_drop = maxf(TOP_BAR + reach - position.y + hud_lift + _raised, 0.0) if board != null else 0.0
	_hud.position = Vector2(size.x / 2.0, _hud_drop - hud_lift - _raised - _bars_up())
	_stem.position.y = -3.0 + _bars_up()
	if is_charmed():
		_heart.position = Vector2(0, roundf(-_reach() - 14.0 + sin(Time.get_ticks_msec() / 220.0) * 3.0))


## How far the bar block (intent, chips, marks, bars) reaches above its anchor.
func _reach() -> float:
	var reach := 16.0 # Height of the bars above the token; status chips reach higher.
	if _chip_count() > 0:
		reach = -_chips_top()
	elif _shields != null and _shields.count > 0:
		reach = -_shields_at
	if _intent != null and _intent.visible:
		reach = -_intent.position.y
	if is_marked_queued():
		reach = maxf(reach, 43.0)
	var matchup := _hud.get_node_or_null("Matchup") as Control
	if matchup != null and matchup.visible:
		reach = maxf(reach, 48.0)
	return reach


## Board height of the highest point of the bar block; never above TOP_BAR on the board.
func bars_top() -> float:
	_place_hud()
	return position.y + _hud.position.y - _reach()


func _process(_delta: float) -> void:
	if _hud != null:
		_place_hud()


## Height at which numbers pop up: over the head, on the chest of a towering unit.
## Screen point over the head, where numbers start.
func head() -> Vector2:
	return get_global_transform() * Vector2(size.x / 2.0, _pop_top())


func _pop_top() -> float:
	return size.y * 0.35 if _big else 0.0


## HP lost in one blow; a heavy one makes the unit flinch.
func take_hit(amount: int, max_hp: int, speed: float = 1.0) -> void:
	if _sprite != null and amount >= max_hp * HEAVY_HIT:
		_sprite.hurt(speed)


func _draw() -> void:
	var spread := body_scale * (1.5 if _big else 1.0) * BoardView.CAMERA
	draw_set_transform(foot(), 0.0, Vector2(1.0, 0.42) * spread)
	draw_circle(Vector2.ZERO, 34.0, Color(0, 0, 0, 0.18))
	draw_circle(Vector2.ZERO, 27.0, Color(0, 0, 0, 0.28))
	if is_marked_queued():
		var ring: Color = _queued_mark.get_meta(&"color")
		draw_arc(Vector2.ZERO, 37.0, 0.0, TAU, 40, Color.BLACK, 8.0, true)
		for i in 8:
			draw_arc(Vector2.ZERO, 37.0, TAU * i / 8.0, TAU * (i + 0.65) / 8.0, 8, ring.lightened(0.3), 4.5, true)
	if _aimed:
		draw_circle(Vector2.ZERO, 31.0, Color(_aim_color.lightened(0.3), 0.55))
		draw_arc(Vector2.ZERO, 33.0, 0.0, TAU, 40, Color.BLACK, 8.0, true)
		draw_arc(Vector2.ZERO, 33.0, 0.0, TAU, 40, Color(1, 1, 0.9), 4.5, true)


## Ring at the feet and a "play later" badge beside the bars: its skill casts after End turn.
func set_queued(on: bool, color: Color = Color.WHITE) -> void:
	if _queued_mark == null:
		if not on:
			return
		_queued_mark = Control.new()
		_queued_mark.name = "QueuedMark"
		_queued_mark.position = Vector2(_bar_width / 2.0 + 14, -30)
		_queued_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_queued_mark.draw.connect(func() -> void:
			var tint: Color = _queued_mark.get_meta(&"color")
			_queued_mark.draw_circle(Vector2.ZERO, 12.0, UiKit.OUTLINE)
			_queued_mark.draw_arc(Vector2.ZERO, 10.0, 0.0, TAU, 28, tint.lightened(0.25), 3.0, true)
			for x: float in [-5.0, 1.0]:
				_queued_mark.draw_polyline(PackedVector2Array([Vector2(x, -5), Vector2(x + 5, 0), Vector2(x, 5)]), Color.WHITE, 2.5, true))
		_hud.add_child(_queued_mark)
	if _queued_mark.visible == on and _queued_mark.get_meta(&"color", Color.BLACK) == color:
		return
	_queued_mark.visible = on
	_queued_mark.set_meta(&"color", color)
	_queued_mark.queue_redraw()
	queue_redraw()


## The enemy that does the trick of an Epic: a crown and its title over the feet (lower, the bars of who stands in front cover it); "" takes it away.
func set_title(text: String) -> void:
	if text == _title:
		return
	_title = text
	var plate := _overlay("Title", _draw_title)
	plate.visible = text != ""
	plate.size = Vector2(UiKit.heading_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_FONT).x + 30.0, 20.0)
	plate.position = Vector2(roundf((size.x - plate.size.x) / 2.0), size.y - 34.0)


func title() -> String:
	return _title


func _draw_title(plate: Control) -> void:
	plate.draw_rect(Rect2(Vector2.ZERO, plate.size), Color(0.09, 0.05, 0.15, 0.92))
	plate.draw_rect(Rect2(Vector2.ZERO, plate.size).grow(-0.5), ThreatPanel.TRICK_TRIM, false, 1.0)
	var crown := PackedVector2Array()
	for point: Vector2 in [Vector2(0, 11), Vector2(0, 2), Vector2(4, 6), Vector2(7, 0), Vector2(10, 6), Vector2(14, 2), Vector2(14, 11)]:
		crown.append(point + Vector2(5, 4))
	plate.draw_colored_polygon(crown, UiKit.GOLD)
	plate.draw_string(UiKit.heading_font(), Vector2(24, 15), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_FONT, ThreatPanel.TRICK_INK)


## Its skill is locked by a Jailer: a padlock on the body.
func set_locked(on: bool) -> void:
	if on == _locked:
		return
	_locked = on
	_overlay("Lock", _draw_lock).visible = on


func is_locked() -> bool:
	return _locked


func _draw_lock(at: Control) -> void:
	var middle := at.size / 2.0 + Vector2(0, 4)
	for pass_color: Array in [[UiKit.OUTLINE, 3.0], [Color("d8dee2"), 0.0]]:
		var wide: float = pass_color[1]
		at.draw_arc(middle + Vector2(0, -6), 8.0, PI, TAU, 16, pass_color[0], 4.0 + wide * 2.0)
		at.draw_rect(Rect2(middle + Vector2(-10, -7), Vector2(20, 4)).grow(wide), pass_color[0])
		at.draw_rect(Rect2(middle + Vector2(-13, -4), Vector2(26, 20)).grow(wide), pass_color[0] if wide > 0.0 else UiKit.GOLD)
	at.draw_circle(middle + Vector2(0, 4), 3.5, UiKit.OUTLINE)
	at.draw_rect(Rect2(middle + Vector2(-1.5, 5), Vector2(3, 7)), UiKit.OUTLINE)


## Held hostage: dark behind bars until it is let go.
func set_captured(on: bool) -> void:
	if on == _captured:
		return
	_captured = on
	set_body_tint(CAPTURED_TINT if on else Color.WHITE)
	_overlay("Cage", _draw_cage).visible = on


func is_captured() -> bool:
	return _captured


func _draw_cage(at: Control) -> void:
	var area := Rect2(Vector2(-7, -4), at.size + Vector2(14, 12))
	var bars := maxi(roundi(area.size.x / 22.0), 3)
	for wide: float in [1.0, 0.0]:
		var color := UiKit.OUTLINE if wide > 0.0 else Color("aeb9c0")
		for i in bars + 1:
			var x := roundf(area.position.x + (area.size.x - 4.0) * i / bars)
			at.draw_rect(Rect2(x, area.position.y, 4, area.size.y).grow(wide), color)
		for y: float in [area.position.y, area.end.y - 6.0]:
			at.draw_rect(Rect2(area.position.x - 3.0, y, area.size.x + 6.0, 6).grow(wide), color)


## Turns until a bomb goes off, large on its body; 0 hides it.
func set_countdown(turns: int) -> void:
	if turns == _countdown:
		return
	_countdown = turns
	_overlay("Countdown", _draw_countdown).visible = turns > 0


func countdown() -> int:
	return _countdown


func _draw_countdown(at: Control) -> void:
	var font := UiKit.title_font()
	var words := str(_countdown)
	var width := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, COUNTDOWN_FONT).x
	var from := Vector2((at.size.x - width) / 2.0, at.size.y / 2.0 + COUNTDOWN_FONT * 0.32).round()
	at.draw_string_outline(font, from, words, HORIZONTAL_ALIGNMENT_LEFT, -1, COUNTDOWN_FONT, 14, UiKit.OUTLINE)
	at.draw_string(font, from, words, HORIZONTAL_ALIGNMENT_LEFT, -1, COUNTDOWN_FONT, Color("ff5340") if _countdown == 1 else Color("ffe38a"))


## A drawing over the body, made at its first use.
func _overlay(id: String, painter: Callable) -> Control:
	var layer := get_node_or_null(id) as Control
	if layer == null:
		layer = Control.new()
		layer.name = id
		layer.z_index = 1
		layer.size = size
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.draw.connect(func() -> void: painter.call(layer))
		add_child(layer)
	layer.queue_redraw()
	return layer


func is_marked_queued() -> bool:
	return _queued_mark != null and _queued_mark.visible


## Nature / Mech badge of a hero (`badge` off keeps only the hybrid look).
## `merged`: which hybrid look (UnitSprite.merged_look()).
func set_origin(origin: CardInstance.Origin, badge: bool = true, merged: String = UnitSprite.HYBRID_DIR) -> void:
	if origin == CardInstance.Origin.NONE:
		return
	if origin == CardInstance.Origin.HYBRID and _sprite != null:
		_sprite.set_look(_level, merged)
		_place_sprite()
		_place_hud()
	if not badge:
		return
	var mark := UiKit.origin_badge(origin)
	mark.name = "Origin"
	mark.position = Vector2(_bar_width / 2.0 + 3, -18)
	_hud.add_child(mark)


## Before a fight: a small tag with what this enemy is weak to.
func set_weak_to(elements: Array[int]) -> void:
	var tag := PanelContainer.new()
	tag.name = "WeakTag"
	tag.visible = not elements.is_empty()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UiKit.panel_style(Color(0, 0, 0, 0.85), UiKit.TRIM_DARK, 1)
	style.set_content_margin_all(2)
	tag.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(row)
	for element in elements:
		var icon := _status_icon(load(STATUS_ICON % CardData.element_name(element as CardData.Element).to_lower()))
		icon.name = CardData.element_name(element as CardData.Element)
		icon.custom_minimum_size = icon.size
		row.add_child(icon)
	tag.position = Vector2(_bar_width / 2.0 + 3, -22)
	_hud.add_child(tag)


## Your hero against this enemy: a green arrow up (1, strong), a red one down (-1, weak), 0 none.
func set_matchup(how: int) -> void:
	var mark: Control = _hud.get_node_or_null("Matchup")
	if mark == null:
		if how == 0:
			return
		mark = Control.new()
		mark.name = "Matchup"
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.position = Vector2(_bar_width / 2.0 + 14, -36)
		var drawn := mark
		mark.draw.connect(func() -> void:
			var way := -float(drawn.get_meta(&"how"))
			var shape := PackedVector2Array([Vector2(0, 11 * way), Vector2(10, -1 * way), Vector2(4, -1 * way),
				Vector2(4, -10 * way), Vector2(-4, -10 * way), Vector2(-4, -1 * way), Vector2(-10, -1 * way)])
			drawn.draw_colored_polygon(shape, UiKit.BETTER if way < 0 else UiKit.WORSE)
			shape.append(shape[0])
			drawn.draw_polyline(shape, UiKit.OUTLINE, 2.0))
		_hud.add_child(mark)
	mark.visible = how != 0
	mark.set_meta(&"how", how)
	mark.queue_redraw()


## Element mark left by your damage: the element's icon left of the bars; NEUTRAL hides it.
func set_mark(element: CardData.Element) -> void:
	if element == CardData.Element.NEUTRAL:
		if _mark != null:
			_mark.visible = false
		return
	if _mark == null:
		_mark = _status_icon()
		_mark.name = "ElementMark"
		_mark.position = Vector2(-_bar_width / 2.0 - (31 if _level > 1 else 19), -20)
		_hud.add_child(_mark)
	_mark.texture = load(STATUS_ICON % CardData.element_name(element).to_lower())
	_mark.visible = true


static func _status_icon(texture: Texture2D = null) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.size = Vector2(CHIP_ICON, CHIP_ICON)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


## Animated unit sprite (UnitData.sprite_frames): loops "idle", plays "hit" when damaged.
## Call before the token is put on the board, it changes the body size.
func set_animation(frames: SpriteFrames) -> void:
	if frames == null or not frames.has_animation(&"idle"):
		return
	_body.visible = false
	var first := frames.get_frame_texture(&"idle", 0)
	var factor := _sprite_scale(first) * body_scale
	_anim = AnimatedSprite2D.new()
	_anim.sprite_frames = frames
	_anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_anim.centered = false
	_anim.scale = Vector2.ONE * factor
	_anim.position = _place_body(_used_rect(first), factor)
	_place_hud()
	add_child(_anim)
	move_child(_anim, 0)
	_anim.play(&"idle")
	_anim.animation_finished.connect(func() -> void: _anim.play(&"idle"))


func play_hit() -> void:
	if _anim != null and _anim.sprite_frames.has_animation(&"hit"):
		_anim.play(&"hit")


func shown_hp() -> int:
	return _shown_hp


func set_hp(hp: int, max_hp: int) -> void:
	_shown_hp = hp
	_hp_bar.size.x = _bar_width * clampf(float(hp) / maxf(max_hp, 1), 0.0, 1.0)
	_place_loss(max_hp)


## The HP this turn takes (TurnForecast): the end of the bar blinks. 0 stops it.
func set_loss(lost: int, max_hp: int) -> void:
	if lost <= 0 and _loss == null:
		return
	if _loss == null:
		_loss = LossCut.new()
		_hp_bar.get_parent().add_child(_loss)
		_hp_bar.get_parent().move_child(_loss, _hp_bar.get_index() + 1)
	_lost = lost
	_place_loss(max_hp)


func loss() -> int:
	return _lost


func _place_loss(max_hp: int) -> void:
	if _loss == null:
		return
	var left := clampf(float(_shown_hp - _lost) / maxf(max_hp, 1), 0.0, 1.0) * _bar_width
	_loss.position = _hp_bar.position + Vector2(left, 0)
	_loss.size = Vector2(maxf(_hp_bar.size.x - left, 0.0), _hp_bar.size.y)
	_loss.visible = _lost > 0 and _loss.size.x > 0.0


## An enemy that fights for you for a while wears your health bar color; off puts it back.
func set_owned(yours: bool) -> void:
	_hp_bar.color = Color("7fd69c") if yours or not _enemy else Color("ff6b6b")


## Charmed by Sexy HaloWisp: a small pixel heart bobs over its head.
func set_charmed(on: bool) -> void:
	if _heart == null:
		if not on:
			return
		_heart = Control.new()
		_heart.name = "CharmHeart"
		_heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_heart.draw.connect(_draw_heart)
		_hud.add_child(_heart)
	_heart.visible = on
	_place_hud()


func is_charmed() -> bool:
	return _heart != null and _heart.visible


func _draw_heart() -> void:
	for edge in [true, false]:
		for y in HEART.size():
			for x in HEART[y].length():
				if HEART[y][x] == ".":
					continue
				var rect := Rect2(Vector2(x - 3.5, y - 3.0) * 3.0, Vector2(3, 3))
				if edge:
					_heart.draw_rect(rect.grow(2.0), UiKit.OUTLINE)
				else:
					_heart.draw_rect(rect, Color("ff5fa2"))


## The charge blocks under the HP bar (hidden when max_mana is 0), one per turn.
func set_mana(mana: int, max_mana: int) -> void:
	_blocks.visible = max_mana > 0
	if max_mana > 0:
		_blocks.set_charge(maxi(roundi(float(max_mana) / GameRules.CHARGE_PER_TURN), 1),
			float(mana) / max_mana, ChargeBlocks.FILL)
	_place_hud()


func blocks() -> int:
	return _blocks.count if _blocks.visible else 0


func _bars_up() -> float:
	return BLOCKS_UP if _blocks != null and _blocks.visible else 0.0


## The outline of the sprite while a click would go to this unit.
func set_hover(on: bool) -> void:
	if _outline == null:
		if not on:
			return
		_outline = HoverOutline.new()
		_outline.source = outline_picture
		add_child(_outline)
	if on:
		move_child(_outline, 0) # Behind the body.
		_outline.pivot_offset = foot()
		_outline.scale = Vector2.ONE * _grow
	_outline.set_on(on)


func is_hovered() -> bool:
	return _outline != null and _outline.visible


## body_picture(), also for an animated unit and for one without art (its whole box).
func outline_picture() -> Dictionary:
	if _anim != null:
		var frame := _anim.sprite_frames.get_frame_texture(_anim.animation, _anim.frame)
		return {"texture": frame, "rect": Rect2(_anim.position, frame.get_size() * _anim.scale)}
	var picture := body_picture()
	return picture if not picture.is_empty() else {"texture": null, "rect": Rect2(_body.position, _body.size)}


## Damage that block took: a number with a shield, above the damage number.
func pop_blocked(text: String) -> void:
	var note := UiKit.blocked_note(text)
	note.position = Vector2(randf_range(-58.0, -30.0), -58)
	_hud.add_child(note)
	UiKit.float_away(note)


## The statuses of a live unit, with all its Strength (status and buffs) as one number.
static func badges_of(unit: BattleUnit) -> Dictionary:
	var shown := unit.statuses.duplicate()
	var strength := unit.strength_total()
	if strength == 0:
		shown.erase(BattleUnit.Status.STRENGTH)
	else:
		shown[BattleUnit.Status.STRENGTH] = strength
	return shown


## Block a unit of a fight that has not started will have.
static func start_block(unit: BattleUnit) -> int:
	return maxi(unit.block, int(unit.start_block + 0.001))


## The number on a status: turns left for the timed ones, else the points.
static func status_amount(status: int, stacks: int) -> int:
	return maxi(stacks, 1) if TIMED.has(status) else stacks


## "Weak 1 turn", "Burn 3".
static func status_label(status: int, stacks: int) -> String:
	var amount := status_amount(status, stacks)
	var unit := (" turn" if amount == 1 else " turns") if TIMED.has(status) else ""
	return "%s %d%s" % [BattleUnit.STATUS_NAMES[status], amount, unit]


func show_unit(unit: BattleUnit) -> void:
	set_statuses(badges_of(unit))
	set_block(unit.block, unit.max_hp)
	set_shield(unit.shield, unit.max_hp)


func set_shield(shield: int, max_hp: int) -> void:
	_shield_bar.size.x = _bar_width * clampf(float(shield) / maxf(max_hp, 1), 0.0, 1.0)
	if shield == _shield:
		return
	_remember_tooltip()
	_shield = shield
	_rebuild_chips()


func shield_shown() -> int:
	return _shield


## Block as a strip over the HP bar and the first chip.
func set_block(block: int, max_hp: int) -> void:
	_block_bar.size.x = BlockShields.strip_width(block, max_hp, _bar_width)
	_shields.set_count(block if BlockShields.block_is_hits else 0)
	_shields.position = Vector2(-roundf(_shields.row_size().x / 2.0), _shields_at)
	if block == _block:
		return
	_remember_tooltip()
	_block = block
	_rebuild_chips()


func block_shown() -> int:
	return _block


## BattleUnit.statuses as icons with their numbers; their names go in the tooltip.
func set_statuses(statuses: Dictionary) -> void:
	if statuses == _statuses:
		return
	_remember_tooltip()
	_statuses = statuses.duplicate()
	_rebuild_chips()


func _remember_tooltip() -> void:
	if _statuses.is_empty() and _block == 0 and _shield == 0:
		_base_tooltip = tooltip_text


func _chip_count() -> int:
	return _statuses.size() + (1 if _shield > 0 else 0) + (1 if _block > 0 and not BlockShields.block_is_hits else 0)


## Where the lowest chip row ends: above the shields, if any.
func _chips_bottom() -> float:
	return _shields_at if _shields != null and _shields.count > 0 else CHIPS_BOTTOM


func _rebuild_chips() -> void:
	for child in _chips.get_children():
		_chips.remove_child(child)
		child.queue_free()
	var names: PackedStringArray = []
	var entries: Array = []
	if _shield > 0:
		names.append(ShieldLook.tip(_shield))
		entries.append([ShieldLook.BADGE, _shield])
	if _block > 0:
		names.append(BlockShields.tip(_block))
		if not BlockShields.block_is_hits:
			entries.append([-1, _block])
	for status in _statuses:
		names.append(status_label(status, _statuses[status]))
		entries.append([status, _statuses[status]])
	tooltip_text = _base_tooltip if names.is_empty() else _base_tooltip + "\n" + ", ".join(names)
	_place_hud()
	var shown := mini(entries.size(), CHIPS_PER_ROW * CHIP_ROWS)
	for row in ceili(shown / float(CHIPS_PER_ROW)):
		var chips: Array[Control] = []
		var width := 0.0
		for i in range(row * CHIPS_PER_ROW, mini((row + 1) * CHIPS_PER_ROW, shown)):
			# More than fit: the last chip says so.
			var more := i == shown - 1 and entries.size() > shown
			var chip := _more_chip() if more else _status_chip(entries[i][0], entries[i][1])
			if not more:
				chip.set_meta(&"status", entries[i][0])
			chips.append(chip)
			width += chip.size.x
		var left := -width / 2.0
		for chip in chips:
			chip.position = Vector2(left, _chips_bottom() - (row + 1) * CHIP_HEIGHT).floor()
			left += chip.size.x
			_chips.add_child(chip)


## Tints the chip of `status` (-1 = Block), white = as usual (ElementGlow).
func light_status(status: int, tint: Color) -> void:
	for chip: Control in _chips.get_children():
		if chip.get_meta(&"status", -9) == status:
			chip.modulate = tint


## The same for your Block, as shields or as a chip.
func light_block(tint: Color) -> void:
	light_status(-1, tint)
	if _shields != null:
		_shields.modulate = tint


## The hover text wraps, so it never covers half the field.
func _make_custom_tooltip(for_text: String) -> Object:
	var label := UiKit.label(for_text, 15, UiKit.INK)
	var font := UiKit.text_font()
	var widest := 0.0
	for line in for_text.split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = minf(ceilf(widest) + 2.0, TOOLTIP_WIDTH)
	return label


## `status` -1 is Block, ShieldLook.BADGE is Shield.
static func _status_chip(status: int, stacks: int) -> Control:
	if status == ShieldLook.BADGE:
		var shield_chip := _number_chip(str(stacks), ShieldLook.COLOR, CHIP_ICON - 2.0)
		var badge := ShieldLook.icon(CHIP_ICON - 2.0)
		badge.position = Vector2(0, 1)
		shield_chip.add_child(badge)
		shield_chip.move_child(badge, 0)
		return shield_chip
	var texture: Texture2D
	var base := RulesText.BLOCK
	if status < 0:
		texture = BlockShields.amount_icon(CHIP_ICON)
	else:
		base = STATUS_COLORS[status]
		match status:
			BattleUnit.Status.REGEN:
				texture = UiKit.icon_texture("heal", CHIP_ICON)
			BattleUnit.Status.STRENGTH:
				texture = UiKit.icon_texture("up", CHIP_ICON)
			_:
				texture = UiKit.icon_texture("status/" + STATUS_ICONS[status])
	var bright := Color.from_hsv(base.h, minf(base.s, 0.7), 1.0)
	var chip := _number_chip(str(stacks if status < 0 else status_amount(status, stacks)), bright, CHIP_ICON - 2.0)
	chip.add_child(_status_icon(texture))
	chip.move_child(chip.get_child(-1), 0) # The number lies over the edge of the icon.
	return chip


static func _more_chip() -> Control:
	return _number_chip("+", UiKit.INK, 2.0)


static func _number_chip(text: String, color: Color, left: float) -> Control:
	var chip := Control.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var number := _outlined(text, 14, color)
	number.add_theme_constant_override("outline_size", 5)
	number.size = number.get_minimum_size()
	number.position = Vector2(left, roundf((CHIP_HEIGHT - number.size.y) / 2.0))
	chip.add_child(number)
	chip.size = Vector2(left + number.size.x + 2.0, CHIP_HEIGHT)
	return chip


## Top of the highest chip row, relative to the bars.
func _chips_top() -> float:
	return _chips_bottom() - mini(ceili(_chip_count() / float(CHIPS_PER_ROW)), CHIP_ROWS) * CHIP_HEIGHT


## Where something above the head (an arrow) can point without covering the status icons.
func clear_top() -> float:
	var top := global_position.y
	return top if _chip_count() == 0 else minf(top, _hud.global_position.y + _chips_top() + 22.0)


## The area of the bars, marks and chips in board coordinates, before any lift.
func hud_rect() -> Rect2:
	var left := -_bar_width / 2.0 - 1
	var right := _bar_width / 2.0 + 1
	var top := -15.0
	for child: Control in _hud.get_children():
		if child == _stem or child == _chips or child == _preview or not child.visible:
			continue
		left = minf(left, child.position.x)
		right = maxf(right, child.position.x + child.size.x)
		top = minf(top, child.position.y if child == _shields or child == _intent else maxf(child.position.y, -29.0))
	if _chip_count() > 0:
		top = minf(top, _chips_top() + 1)
		for chip: Control in _chips.get_children():
			left = minf(left, chip.position.x)
			right = maxf(right, chip.position.x + chip.size.x)
	var bottom := ChargeBlocks.HEIGHT - 8.0 if _bars_up() > 0.0 else -3.0
	return Rect2(position + Vector2(size.x / 2.0 + left, top + _hud_drop - _bars_up()), Vector2(right - left, bottom - top))


## Bright ring at the feet while a spell is aimed at this unit.
func set_aimed(on: bool, color: Color = Color.WHITE) -> void:
	if on == _aimed and color == _aim_color:
		return
	_aimed = on
	_aim_color = color
	queue_redraw()


## `shift` keeps numbers that come in quick succession apart; `burn` puts it low, under the hits.
func pop_number(text: String, color: Color, font_size: int = 18, seconds: float = NUMBER_TIME, shift: Vector2 = Vector2.ZERO,
		burn: bool = false) -> void:
	var number := _outlined(text, font_size, color)
	number.add_theme_constant_override("outline_size", 5)
	number.z_index = BURN_Z if burn else 20
	if burn:
		number.name = "Burn"
	# Not faded or moved with the token: the number of the last hit stays readable.
	number.top_level = true
	add_child(number)
	var from := get_global_transform() * Vector2(size.x / 2.0 - 16 + randf_range(-8.0, 8.0), size.y * BURN_DROP if burn else _pop_top() + 4.0) + shift
	number.position = from
	var tween := number.create_tween()
	tween.tween_property(number, "position:y", from.y - (8.0 if burn else 36.0), seconds * 0.35).set_ease(Tween.EASE_OUT)
	tween.tween_interval(seconds * 0.4)
	tween.tween_property(number, "modulate:a", 0.0, seconds * 0.25)
	tween.tween_callback(number.queue_free)


## A mega hit: large pixel digits from gold to orange that punch in, above every other
## number, kept under the header and inside the screen. A mega Burn (`burn`) is a fire ramp,
## low on the unit and under the hit numbers.
func pop_mega(text: String, seconds: float, burn: bool = false) -> void:
	var number := Control.new()
	number.name = "BurnMega" if burn else "Mega"
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	number.top_level = true
	number.z_as_relative = burn
	number.z_index = BURN_Z if burn else MEGA_Z
	var font := UiKit.title_font()
	var area := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, MEGA_FONT)
	number.size = area
	number.pivot_offset = area / 2.0
	# The dark outline below, the colored digits (no outline, so the shader keeps it dark) on top.
	for top: bool in [false, true]:
		var label := Label.new()
		label.name = "Digits" if top else "Outline"
		label.text = text
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_override("font", font)
		label.add_theme_font_size_override("font_size", MEGA_FONT)
		label.add_theme_color_override("font_color", Color.WHITE if top else UiKit.OUTLINE)
		label.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
		label.add_theme_constant_override("outline_size", 0 if top else 14)
		if top:
			if _mega_shader == null:
				_mega_shader = Shader.new()
				_mega_shader.code = MEGA_SHADER
			var shaded := ShaderMaterial.new()
			shaded.shader = _mega_shader
			shaded.set_shader_parameter("height", area.y)
			if burn:
				var fire := UiKit.element_color(CardData.Element.FIRE)
				shaded.set_shader_parameter("above", fire.lightened(0.45))
				shaded.set_shader_parameter("below", fire.darkened(0.1))
			label.material = shaded
		number.add_child(label)
	add_child(number)
	var from := get_global_transform() * Vector2(size.x / 2.0, size.y * BURN_DROP if burn else _pop_top())
	from = mega_place(from - Vector2(area.x / 2.0, 0.0 if burn else area.y * 0.6), area)
	number.position = from
	number.scale = Vector2.ONE * 2.0
	var tween := number.create_tween()
	tween.tween_property(number, "scale", Vector2.ONE * 0.9, 0.12).set_ease(Tween.EASE_IN)
	tween.tween_property(number, "scale", Vector2.ONE, 0.1)
	tween.tween_property(number, "position:y", mega_place(from - Vector2(0, 8 if burn else 24), area).y, seconds * 0.35).set_ease(Tween.EASE_OUT)
	tween.tween_interval(seconds * 0.4)
	tween.tween_property(number, "modulate:a", 0.0, seconds * 0.25)
	tween.tween_callback(number.queue_free)


## `at` moved so a mega number of this size, also while it punches in, stays on the screen
## and clear of the header.
static func mega_place(at: Vector2, area: Vector2) -> Vector2:
	var margin := Vector2(area.x * 0.2 + 8.0, area.y * 0.2 + 4.0)
	return at.clamp(Vector2(margin.x, UiKit.HEADER_HEIGHT + margin.y), Vector2(1280, 720) - area - margin)


## Shows what a card or skill would do (a DamagePreview entry); {} takes it away.
func set_preview(entry: Dictionary, hp: int = 0, max_hp: int = 1) -> void:
	if _preview != null:
		_hud.remove_child(_preview)
		_preview.queue_free()
		_preview = null
		_preview_cut.visible = false
	if _intent != null:
		_intent.visible = entry.is_empty() and not _intent.parts.is_empty()
	if entry.is_empty():
		return
	var effect: int = entry["effect"]
	var color := UiKit.BETTER if effect > 0 else (Color("a9b2b5") if effect < 0 else UiKit.INK)
	_preview = VBoxContainer.new()
	_preview.name = "Preview"
	_preview.add_theme_constant_override("separation", -5)
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.z_index = 15
	if entry["kills"]:
		var kills := _outlined("Kills", 17, Color("ff8a5c"))
		kills.name = "Kills"
		kills.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_preview.add_child(kills)
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var number := _outlined(UiKit.number(entry["damage"]), 22, color)
	number.name = "Damage"
	number.add_theme_constant_override("outline_size", 6)
	line.add_child(number)
	if effect != 0:
		var word := _outlined("Strong" if effect > 0 else "Weak", 15, color)
		word.name = "Word"
		word.add_theme_constant_override("outline_size", 5)
		line.add_child(word)
	_preview.add_child(line)
	_hud.add_child(_preview)
	_preview.reset_size()
	var top := -18.0
	if _chip_count() > 0:
		top = _chips_top()
	_preview.position = Vector2(-_preview.size.x / 2.0, top - _preview.size.y).round()
	if _preview_cut == null:
		_preview_cut = _bar_rect(Color("ffe38a"), Rect2())
		_preview_cut.name = "PreviewCut"
	var left := _bar_width * clampf(float(hp - entry["lost"]) / maxf(max_hp, 1), 0.0, 1.0)
	_preview_cut.position = Vector2(-_bar_width / 2.0 + left, -14)
	_preview_cut.size = Vector2(_bar_width * clampf(float(hp) / maxf(max_hp, 1), 0.0, 1.0) - left, 5)
	_preview_cut.visible = true


## A plate above the bars with what this enemy does this turn, or the skills that come for this unit of yours
## (IntentTag.of_plan / of_incoming). An empty list hides it.
func set_intent(parts: Array[Dictionary]) -> void:
	if parts.is_empty() and _intent == null:
		return
	if _intent == null:
		_intent = IntentTag.new()
		_intent.name = "Intent"
		_hud.add_child(_intent)
	_intent.ally = not is_enemy()
	_intent.show_parts(parts)
	_intent.visible = _preview == null and not parts.is_empty() # The damage number stands there.
	_place_hud()


func intent_parts() -> Array[Dictionary]:
	return _intent.parts if _intent != null else ([] as Array[Dictionary])


## The screen point just over the bars, shields and chips, where what hangs over a unit starts.
func over_bars() -> Vector2:
	return _hud.get_global_transform() * Vector2(0, _intent_bottom())


func _intent_bottom() -> float:
	if _chip_count() > 0:
		return _chips_top() - 1.0
	if _shields != null and _shields.count > 0:
		return _shields_at - 1.0
	return -23.0 if _level > 1 else -17.0


## Over the bars, the shields and the status chips.
func _place_intent() -> void:
	var under := _intent_bottom()
	_intent.position = Vector2(-roundf(_intent.size.x / 2.0), under - IntentTag.HEIGHT)


## The body fades away (the token stays, a revive brings it back).
func fade_out() -> void:
	_fade_to(0.0)


func fade_in() -> void:
	modulate.a = 0.0
	_fade_to(1.0)


func _fade_to(alpha: float) -> void:
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", alpha, 0.3)


## A buff or other word over the head, one after the other.
func pop_note(text: String, color: Color) -> void:
	var note := _outlined(text, 13, color)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.z_index = 21
	note.modulate.a = 0.0
	add_child(note)
	note.size = note.get_minimum_size()
	note.position = Vector2(size.x / 2.0 - note.size.x / 2.0, _pop_top() - 28.0 - note.size.y)
	var wait := _notes * 0.8
	_notes += 1
	var tween := create_tween()
	tween.tween_interval(wait)
	tween.tween_property(note, "modulate:a", 1.0, 0.08)
	tween.tween_property(note, "position:y", note.position.y - 20.0, 0.9)
	tween.parallel().tween_property(note, "modulate:a", 0.0, 0.3).set_delay(0.6)
	tween.tween_callback(func() -> void:
		_notes -= 1
		note.queue_free())


## The "buff" event's text, short enough to float over a unit: at most two lines.
static func short_note(text: String) -> String:
	for pair: Array in [["immune to Stun", "unstoppable"],
			["can't drop below 1 HP", "undying"], ["Burn that does not wear off", "endless Burn"],
			["Burn on whoever hits", "Burn thorns"], ["heals ", "+"], [" at the end of each turn", "/turn"],
			[" with every hit", "/hit"], [" damage on every hit", "/hit"], [" damage from every hit", " taken"], [" from every heal", "/heal"], ["takes ", ""], ["miss chance", "miss"],
			["damage taken", "taken"], ["reaction damage", "reaction"],
			[" per turn", "/turn"]]:
		text = text.replace(pair[0], pair[1])
	var parts := text.split(", ", false)
	if parts.size() <= 2:
		return "\n".join(parts)
	return "%s\n%s +%d" % [parts[0], parts[1], parts.size() - 2]


func flash() -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate", Color(2, 2, 2), 0.05)
	tween.tween_property(self, "modulate", Color.WHITE, 0.1)


static func _initials(text: String) -> String:
	var parts := text.split(" ", false)
	if parts.size() >= 2:
		return (parts[0].left(1) + parts[1].left(1)).to_upper()
	return text.left(2)


## A see-through copy of the body that follows the pointer.
func drag_preview() -> Control:
	var preview := Control.new()
	var copy: Control
	if _sprite != null and _sprite.visible:
		copy = TextureRect.new()
		(copy as TextureRect).texture = _sprite.picture()
		(copy as TextureRect).expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		copy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		copy.size = _sprite.size
		(copy as TextureRect).flip_h = _sprite.is_mirrored()
	elif _body is TextureRect and _body.visible:
		copy = (_body as TextureRect).duplicate() as TextureRect
	else:
		var box := ColorRect.new()
		box.color = Color(1, 1, 1, 0.4)
		box.size = size
		copy = box
	copy.position = -copy.size / 2.0
	copy.modulate.a = 0.6
	preview.add_child(copy)
	return preview


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressing = true
		elif _pressing:
			_pressing = false
			clicked.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		_pressing = false


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not draggable:
		return null
	set_drag_preview(drag_preview())
	return {"hero_cell": cell}


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if board == null or cell == Vector2i(-1, -1):
		return false
	return board.can_drop(board.drop_target(cell, get_global_transform_with_canvas() * at_position, data), data)


func _drop_data(at_position: Vector2, data: Variant) -> void:
	board.drop(board.drop_target(cell, get_global_transform_with_canvas() * at_position, data), data)
