class_name UnitToken
extends Control
## A unit standing on the board: sprite (or an element-colored standee with initials) on a
## soft shadow, with HP and mana bar, level, item dots and marks above its head.
## The control covers the visible body; its feet are at foot().

## Clicked without dragging.
signal clicked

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

const CAPTURED_TINT := Color(0.6, 0.62, 0.78)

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
			TokenHud.place(self)
			_stem.visible = value > 6.0
			_stem.size.y = value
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
		_big = TokenBody.is_big(_sprite.default_picture())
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
		var factor := TokenBody.sprite_scale(art) * body_scale
		tex.size = art.get_size() * factor
		tex.position = _place_body(TokenBody.used_rect(art), factor)
		_body = tex
	else:
		_body = TokenBody.standee(display_name, element, _enemy)
		_set_body_size(TokenBody.STANDEE_SIZE)
	add_child(_body)

	TokenHud.build(self, level, is_enemy, items)
	TokenHud.place(self)
	return self


## One placement for every direction and frame, from the default facing, so the feet
## stay put when the unit turns.
func _place_sprite() -> void:
	var texture := _sprite.default_picture()
	_sprite.factor = TokenBody.sprite_scale(texture) * body_scale
	var used := TokenBody.used_rect(texture)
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
	TokenMotion.lunge(self, speed)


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
	TokenMotion.hop(self, speed)


## What the body shows now and where, for a drawn copy: {"texture", "rect"}, {} without art.
func body_picture() -> Dictionary:
	return TokenMotion.body_picture(self)


func is_enemy() -> bool:
	return _enemy


## A tint over the body only, apart from the token's own fading.
func set_body_tint(color: Color) -> void:
	_body.modulate = color


func body_tint() -> Color:
	return _body.modulate


## The middle of the soles, in local coordinates.
func foot() -> Vector2:
	return Vector2(size.x / 2.0, size.y)


func _set_body_size(body: Vector2) -> void:
	custom_minimum_size = body.max(Vector2(TokenBody.MIN_BODY, TokenBody.MIN_BODY))
	size = custom_minimum_size


## Sizes the token to the visible pixels and returns where the sprite's top left goes.
func _place_body(used: Rect2, factor: float) -> Vector2:
	_set_body_size(used.size * factor)
	return foot() - Vector2(used.get_center().x, used.end.y) * factor


func _bar_rect(color: Color, rect: Rect2) -> ColorRect:
	var bar := ColorRect.new()
	bar.color = color
	bar.position = rect.position
	bar.size = rect.size
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(bar)
	return bar


func _has_point(point: Vector2) -> bool:
	return TokenBody.has_point(self, point)


## Whether a board-local point is on this unit.
func covers(point: Vector2) -> bool:
	return _has_point(point - position)


## Towering art near the far edge stands a bit lower in its cell, so its head stays on screen.
func stand_drop(feet_y: float) -> float:
	return clampf(TOP_BAR + 2.0 - (feet_y - size.y), 0.0, MAX_STAND_DROP) if _big else 0.0


## Board height of the highest point of the bar block; never above TOP_BAR on the board.
func bars_top() -> float:
	TokenHud.place(self)
	return position.y + _hud.position.y - TokenHud.reach(self)


func _process(_delta: float) -> void:
	if _hud != null:
		TokenHud.place(self)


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
	TokenBody.draw_feet(self)


## Ring at the feet and a "play later" badge beside the bars: its skill casts after End turn.
func set_queued(on: bool, color: Color = Color.WHITE) -> void:
	if _queued_mark == null:
		if not on:
			return
		_queued_mark = TokenMarks.queued_mark(_bar_width)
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
	var plate := TokenMarks.overlay(self, "Title", TokenMarks.draw_title.bind(self))
	plate.visible = text != ""
	plate.size = Vector2(UiKit.heading_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TokenMarks.TITLE_FONT).x + 30.0, 20.0)
	plate.position = Vector2(roundf((size.x - plate.size.x) / 2.0), size.y - 34.0)


func title() -> String:
	return _title


## Its skill is locked by a Jailer: a padlock on the body.
func set_locked(on: bool) -> void:
	if on == _locked:
		return
	_locked = on
	TokenMarks.overlay(self, "Lock", TokenMarks.draw_lock).visible = on


func is_locked() -> bool:
	return _locked


## Held hostage: dark behind bars until it is let go.
func set_captured(on: bool) -> void:
	if on == _captured:
		return
	_captured = on
	set_body_tint(CAPTURED_TINT if on else Color.WHITE)
	TokenMarks.overlay(self, "Cage", TokenMarks.draw_cage).visible = on


func is_captured() -> bool:
	return _captured


## Turns until a bomb goes off, large on its body; 0 hides it.
func set_countdown(turns: int) -> void:
	if turns == _countdown:
		return
	_countdown = turns
	TokenMarks.overlay(self, "Countdown", TokenMarks.draw_countdown.bind(self)).visible = turns > 0


func countdown() -> int:
	return _countdown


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
		TokenHud.place(self)
	if not badge:
		return
	var mark := UiKit.origin_badge(origin)
	mark.name = "Origin"
	mark.position = Vector2(_bar_width / 2.0 + 3, -18)
	_hud.add_child(mark)


## Before a fight: a small tag with what this enemy is weak to.
func set_weak_to(elements: Array[int]) -> void:
	TokenMarks.add_weak_tag(self, elements)


## Your hero against this enemy: a green arrow up (1, strong), a red one down (-1, weak), 0 none.
func set_matchup(how: int) -> void:
	TokenMarks.show_matchup(self, how)


## Element mark left by your damage: the element's icon left of the bars; NEUTRAL hides it.
func set_mark(element: CardData.Element) -> void:
	if element == CardData.Element.NEUTRAL:
		if _mark != null:
			_mark.visible = false
		return
	if _mark == null:
		_mark = TokenChips.status_icon()
		_mark.name = "ElementMark"
		_mark.position = Vector2(-_bar_width / 2.0 - (31 if _level > 1 else 19), -20)
		_hud.add_child(_mark)
	_mark.texture = load(STATUS_ICON % CardData.element_name(element).to_lower())
	_mark.visible = true


## Animated unit sprite (UnitData.sprite_frames): loops "idle", plays "hit" when damaged.
## Call before the token is put on the board, it changes the body size.
func set_animation(frames: SpriteFrames) -> void:
	TokenMotion.add_animation(self, frames)


func play_hit() -> void:
	if _anim != null and _anim.sprite_frames.has_animation(&"hit"):
		_anim.play(&"hit")


func shown_hp() -> int:
	return _shown_hp


func set_hp(hp: int, max_hp: int) -> void:
	_shown_hp = hp
	_hp_bar.size.x = _bar_width * clampf(float(hp) / maxf(max_hp, 1), 0.0, 1.0)
	TokenHud.place_loss(self, max_hp)


## The HP this turn takes (TurnForecast): the end of the bar blinks. 0 stops it.
func set_loss(lost: int, max_hp: int) -> void:
	if lost <= 0 and _loss == null:
		return
	if _loss == null:
		_loss = LossCut.new()
		_hp_bar.get_parent().add_child(_loss)
		_hp_bar.get_parent().move_child(_loss, _hp_bar.get_index() + 1)
	_lost = lost
	TokenHud.place_loss(self, max_hp)


func loss() -> int:
	return _lost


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
		_heart.draw.connect(TokenMarks.draw_heart.bind(_heart))
		_hud.add_child(_heart)
	_heart.visible = on
	TokenHud.place(self)


func is_charmed() -> bool:
	return _heart != null and _heart.visible


## The charge blocks under the HP bar (hidden when max_mana is 0), one per turn.
func set_mana(mana: int, max_mana: int) -> void:
	_blocks.visible = max_mana > 0
	if max_mana > 0:
		_blocks.set_charge(maxi(roundi(float(max_mana) / GameRules.CHARGE_PER_TURN), 1),
			float(mana) / max_mana, ChargeBlocks.FILL)
	TokenHud.place(self)


func blocks() -> int:
	return _blocks.count if _blocks.visible else 0


## The outline of the sprite while a click would go to this unit.
func set_hover(on: bool) -> void:
	if _outline == null:
		if not on:
			return
		_outline = HoverOutline.new()
		_outline.source = TokenMotion.outline_picture.bind(self)
		add_child(_outline)
	if on:
		move_child(_outline, 0) # Behind the body.
	_outline.set_on(on)


func is_hovered() -> bool:
	return _outline != null and _outline.visible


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
	TokenChips.rebuild(self)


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
	TokenChips.rebuild(self)


func block_shown() -> int:
	return _block


## BattleUnit.statuses as icons with their numbers; their names go in the tooltip.
func set_statuses(statuses: Dictionary) -> void:
	if statuses == _statuses:
		return
	_remember_tooltip()
	_statuses = statuses.duplicate()
	TokenChips.rebuild(self)


func _remember_tooltip() -> void:
	if _statuses.is_empty() and _block == 0 and _shield == 0:
		_base_tooltip = tooltip_text


func _chip_count() -> int:
	return _statuses.size() + (1 if _shield > 0 else 0) + (1 if _block > 0 and not BlockShields.block_is_hits else 0)


## The hover text wraps, so it never covers half the field.
func _make_custom_tooltip(for_text: String) -> Object:
	return TokenChips.tooltip(for_text)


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


## Where something above the head (an arrow) can point without covering the status icons.
func clear_top() -> float:
	var top := global_position.y
	return top if _chip_count() == 0 else minf(top, _hud.global_position.y + TokenHud.chips_top(self) + 22.0)


## The area of the bars, marks and chips in board coordinates, before any lift.
func hud_rect() -> Rect2:
	return TokenHud.rect(self)


## Bright ring at the feet while a spell is aimed at this unit.
func set_aimed(on: bool, color: Color = Color.WHITE) -> void:
	if on == _aimed and color == _aim_color:
		return
	_aimed = on
	_aim_color = color
	queue_redraw()


## Shows what a card or skill would do (a DamagePreview entry); {} takes it away.
func set_preview(entry: Dictionary, hp: int = 0, max_hp: int = 1) -> void:
	TokenPreview.show(self, entry, hp, max_hp)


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
	TokenHud.place(self)


func intent_parts() -> Array[Dictionary]:
	return _intent.parts if _intent != null else ([] as Array[Dictionary])


## The screen point just over the bars, shields and chips, where what hangs over a unit starts.
func over_bars() -> Vector2:
	return _hud.get_global_transform() * Vector2(0, TokenHud.intent_bottom(self))


## `shift` keeps numbers that come in quick succession apart; `burn` puts it low, under the hits.
func pop_number(text: String, color: Color, font_size: int = 18, seconds: float = TokenNumbers.NUMBER_TIME, shift: Vector2 = Vector2.ZERO,
		burn: bool = false) -> void:
	TokenNumbers.pop_number(self, text, color, font_size, seconds, shift, burn)


## Damage that block took: a number with a shield, above the damage number.
func pop_blocked(text: String) -> void:
	TokenNumbers.pop_blocked(self, text)


## A buff or other word over the head, one after the other.
func pop_note(text: String, color: Color) -> void:
	TokenNumbers.pop_note(self, text, color)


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


func flash() -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate", Color(2, 2, 2), 0.05)
	tween.tween_property(self, "modulate", Color.WHITE, 0.1)


## A see-through copy of the body that follows the pointer.
func drag_preview() -> Control:
	return TokenBody.drag_preview(self)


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
