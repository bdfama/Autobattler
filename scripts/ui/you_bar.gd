class_name YouBar
extends Control
## The name box of your plate bottom left: your HP behind a red drop and your Block; your
## statuses stand above the plate, your charge (if you have one) under the portrait. Click it
## or the portrait (PlayerPortrait) for your stats and gear; gear can be dropped on it; it can
## be the target of a card.

signal clicked
signal highlight_changed(on: bool)

const AT := Vector2(21, 684)
const SIZE := Vector2(104, 22)
const HP_RED := Color("ff8a8a")
## Where the statuses and the charge stand, on the screen.
const CHIPS_AT := Vector2(118, 578)
const CHARGE_AT := Vector2(40, 655)
const CHIP_SPACE := 3.0
const MORE_WIDTH := 26.0
const CHIP_ROOM := 228.0
const SHAKE_SECONDS := 0.4
const BLINK_SECONDS := 0.9

## Returns true if dragged `data` may be dropped here: func(data) -> bool.
var can_drop_check: Callable
var on_drop: Callable
## Counts as the bar for pointing and dropping (the PlayerPortrait).
var twin: PlayerPortrait
var _row: Control
var _icon: TextureRect
var _hp_text: Label
var _chips: Control
var _badges: Array = [] ## [status (-1 = Block), stacks] per chip, as last shown.
var _hp: int = 0
var _max_hp: int = 1
var _mana: ChargeBlocks
var _shields: BlockShields
var _shake: float = 0.0
var _losing: int = 0 ## HP about to be lost this turn.
var _blink: float = 0.0


func setup() -> YouBar:
	name = "You"
	position = AT
	size = SIZE
	custom_minimum_size = SIZE
	tooltip_text = "%s: click for your stats%s." % [PlayerClassData.you_name(),
		" and gear" if RunState.you != null and RunState.you.item_slots() > 0 else ""]
	_row = Control.new()
	_row.name = "Drop"
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	_icon = UiKit.icon("drop", 20)
	_icon.position = Vector2(2, 1)
	_icon.size = Vector2(20, 20)
	_row.add_child(_icon)
	_hp_text = UiKit.heading("", 20, UiKit.INK)
	_hp_text.name = "Hp"
	_hp_text.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	_hp_text.add_theme_constant_override("outline_size", 4)
	_hp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_text.position = Vector2(25, -1)
	_hp_text.size = Vector2(40, 24)
	_hp_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(_hp_text)
	_shields = BlockShields.new(2)
	_shields.limit = 1 # One shield and "x3": the box is narrow.
	_shields.position = Vector2(64, 3)
	_shields.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_shields)
	_chips = Control.new()
	_chips.name = "Statuses"
	_chips.position = CHIPS_AT - AT
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chips)
	_mana = ChargeBlocks.new()
	_mana.name = "Charge"
	_mana.position = CHARGE_AT - AT
	_mana.z_index = 1 # Over the portrait.
	_mana.visible = false
	add_child(_mana)
	set_process(false)
	return self


## Your HP and most HP as shown.
func shown_hp() -> int:
	return _hp


func shown_max_hp() -> int:
	return _max_hp


func hp_text() -> String:
	return _hp_text.text


## Block on show, in skills or in HP.
func block_shown() -> int:
	return _shields.count


## The part of your HP that blinks; 0 stops it.
func show_danger(losing: int) -> void:
	if losing == _losing:
		return
	_losing = losing
	_blink = 0.0
	_paint()
	if losing > 0:
		set_process(true)


func losing() -> int:
	return _losing


## HP in the box; Block as shields, and `statuses` (UnitToken.badges_of) as icons with numbers
## above the plate, their names in the tooltips.
func show_hp(hp: int, max_hp: int, block: int, statuses: Dictionary = {}, shield: int = 0) -> void:
	if _hp_text.text != "" and hp < _hp:
		_shake = SHAKE_SECONDS
		set_process(true)
	_hp = hp
	_max_hp = max_hp
	_hp_text.text = UiKit.number(hp)
	tooltip_text = "%s: %s/%s HP" % [PlayerClassData.you_name(), UiKit.number(hp), UiKit.number(max_hp)]
	if twin != null:
		twin.set_low(hp < max_hp * DangerView.LOW_SHARE)
	_shields.set_count(block if BlockShields.block_is_hits else 0)
	var badges: Array = []
	if shield > 0:
		badges.append([ShieldLook.BADGE, shield])
	if block > 0 and not BlockShields.block_is_hits:
		badges.append([-1, block])
	for status: int in statuses:
		badges.append([status, statuses[status]])
	if badges != _badges:
		_badges = badges
		_show_badges(CHIP_ROOM)


## True while the number shakes from a hit.
func hurting() -> bool:
	return _shake > 0.0


func advance(delta: float) -> void:
	_shake = maxf(_shake - delta, 0.0)
	_row.position.x = roundf(sin(_shake * 70.0) * 4.0 * (_shake / SHAKE_SECONDS))
	_blink = fmod(_blink + delta, BLINK_SECONDS)
	_paint()
	set_process(_shake > 0.0 or _losing > 0)


func _process(delta: float) -> void:
	advance(delta)


## White on a hit, blinking while HP is about to go.
func _paint() -> void:
	var color := UiKit.INK
	if _shake > SHAKE_SECONDS * 0.6:
		color = HP_RED
	elif _losing > 0:
		color = Color("ffe08a") if _blink < BLINK_SECONDS / 2.0 else HP_RED
	_hp_text.add_theme_color_override("font_color", color)
	_icon.modulate = Color(2.0, 1.6, 0.8) if _losing > 0 and _blink < BLINK_SECONDS / 2.0 else Color.WHITE


static func badge_tip(status: int, stacks: int) -> String:
	if status == ShieldLook.BADGE:
		return ShieldLook.tip(stacks)
	return "Block %s" % UiKit.number(stacks) if status < 0 else UnitToken.status_label(status, stacks)


## As many chips as fit in `room`; the rest behind "+n", which names them.
func _show_badges(room: float) -> void:
	for child in _chips.get_children():
		_chips.remove_child(child)
		child.queue_free()
	var chips: Array[Control] = []
	var total := 0.0
	for badge: Array in _badges:
		var chip := UnitToken._status_chip(badge[0], badge[1])
		chip.tooltip_text = badge_tip(badge[0], badge[1])
		chip.mouse_filter = Control.MOUSE_FILTER_PASS
		chips.append(chip)
		total += chip.size.x + CHIP_SPACE
	var shown := chips.size()
	if total > room:
		total = MORE_WIDTH
		shown = 0
		while shown < chips.size() and total + chips[shown].size.x + CHIP_SPACE <= room:
			total += chips[shown].size.x + CHIP_SPACE
			shown += 1
	var left := 0.0
	for i in shown:
		chips[i].position = Vector2(left, 0)
		left += chips[i].size.x + CHIP_SPACE
		_chips.add_child(chips[i])
	if shown == chips.size():
		return
	var rest: PackedStringArray = []
	for i in range(shown, chips.size()):
		rest.append(badge_tip(_badges[i][0], _badges[i][1]))
		chips[i].free()
	var more := UiKit.label("+%d" % rest.size(), 15, UiKit.GOLD)
	more.name = "More"
	more.position = Vector2(left, -2)
	more.tooltip_text = "\n".join(rest)
	more.mouse_filter = Control.MOUSE_FILTER_PASS
	_chips.add_child(more)


func set_mana(mana: int, max_mana: int) -> void:
	_mana.visible = max_mana > 0
	if max_mana > 0:
		_mana.size = Vector2(66, ChargeBlocks.HEIGHT)
		_mana.set_charge(maxi(roundi(float(max_mana) / GameRules.CHARGE_PER_TURN), 1), float(mana) / max_mana)


## True on the name box or the portrait.
func covers(point: Vector2) -> bool:
	return get_global_rect().has_point(point) or (twin != null and twin.get_global_rect().has_point(point))


func set_highlight(on: bool) -> void:
	highlight_changed.emit(on)


## A click here (or on the portrait) would open David.
func set_hover(on: bool) -> void:
	if twin != null:
		twin.set_hover(on)


func is_hovered() -> bool:
	return twin != null and twin.is_hovered()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		clicked.emit()


## No tooltip while a held card can go on you.
func _get_tooltip(_at_position: Vector2) -> String:
	return "" if twin != null and twin.light() > 0.0 else tooltip_text


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and can_drop_check.is_valid() and can_drop_check.call(data)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	on_drop.call(data)
