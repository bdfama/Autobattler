class_name AllyTile
extends UnitTile
## One of your heroes in the AllyList: a UnitTile with a green edge and bar, its element, how
## long until its SKILL, what this turn takes from it (blinking on the bar), and once it fell a
## grey tile with who did it.

## The pointer is on the tile (true) or left it.
signal hover_changed(on: bool)
## Right click: the SKILL large.
signal zoom_requested(event: InputEvent)

const HP := Color("3fae5a")
const HP_LIGHT := Color("8ff0a0")
const EDGE := Color("4fbf6a")
const IN_HAND := Color("ffd23c")
const GREY := Color("8b9394")
const DIMMED := Color(0.55, 0.55, 0.6)
## Block in `statuses`: no status, but drawn like one (UnitTile._status_icon).
const BLOCK := -1

## The SKILL readout while the pointer is on the tile, {} for a hero without one.
var info: Dictionary = {}
var in_hand: bool = false
## Played: it casts after End turn.
var queued: bool = false
## HP this turn takes; `falls` when that is all of it.
var loss: int = 0
var falls: bool = false
## "Falls", with the name of the one blow that does it (HeroLoss.fall_text).
var fall_words: String = "Falls"
## Who felled it, "" while it stands.
var fallen: String = ""
## No SKILL readout while something is aimed.
var quiet: bool = false
## While something is aimed: 1 = a target, -1 = not one, 0 = nothing aimed.
var aim_state: int = 0
var element: int = CardData.Element.NEUTRAL
var _turns: String = ""
var _blocked: bool = false
var _combo: Texture2D


func _init() -> void:
	super()
	set_process(false)
	gui_input.connect(_on_gui_input)
	mouse_entered.connect(func() -> void:
		if not quiet and not info.is_empty():
			SkillInfo.show_for(self, info)
		hover_changed.emit(true))
	mouse_exited.connect(func() -> void:
		CardReadout.hide_for(self)
		hover_changed.emit(false))


func _exit_tree() -> void:
	CardReadout.hide_for(self)


func setup(shown: BattleUnit, sprite: Texture2D, tall: float) -> AllyTile:
	name = "Ally_%s" % shown.id
	_place_face(shown, sprite, tall)
	element = shown.defense_element()
	return self


## What the column found out about it. `row` is its BattleSim.skill_cards() entry ({} without a
## SKILL), `blocked` why that can't be used now, `entry` its TurnForecast ({} for nothing).
func show_state(p_hp: int, p_max_hp: int, p_statuses: Dictionary, row: Dictionary, blocked: String,
		p_info: Dictionary, entry: Dictionary, p_selected: bool, p_aim: int, p_over: bool) -> void:
	info = p_info
	var now := [p_hp, p_max_hp, p_statuses, row.get("ready", false), row.get("queued", false), row.get("turns", 0),
		row.get("walking", false), row.get("combo_type", -1), blocked, entry.get("total", 0), entry.get("falls", false),
		HeroLoss.fall_text(entry.get("sources", [])), p_selected, p_aim, p_over, fallen, row.is_empty()]
	if now == _state:
		return
	_state = now.duplicate(true)
	hp = p_hp
	max_hp = p_max_hp
	statuses = p_statuses
	selected = p_selected
	aim_state = p_aim
	valid = p_aim > 0
	over = p_over
	modulate = DIMMED if p_aim < 0 else Color.WHITE
	loss = entry.get("total", 0)
	falls = entry.get("falls", false)
	fall_words = HeroLoss.fall_text(entry.get("sources", []))
	queued = row.get("queued", false)
	in_hand = row.get("ready", false)
	_blocked = blocked != ""
	_turns = _turns_text(row, blocked)
	_combo = null
	if not row.is_empty():
		var type: int = row["combo_type"]
		_combo = CardFace.smooth(load(CardFace.COMBO_ICON % CardData.combo_type_name(type as CardData.ComboType).to_lower()))
	set_process(loss > 0)
	queue_redraw()


## It fell: the words say who did it.
func show_fallen(words: String) -> void:
	if fallen == words:
		return
	fallen = words
	info = {}
	loss = 0
	in_hand = false
	queued = false
	_turns = ""
	_state.clear()
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	modulate = Color.WHITE
	_face.modulate = Color(0.4, 0.4, 0.45)
	set_process(false)
	queue_redraw()


## "2 turns", "In hand", "After End turn" or why it waits; "" without a SKILL.
func time_text() -> String:
	return _turns


static func _turns_text(row: Dictionary, blocked: String) -> String:
	if row.is_empty():
		return ""
	if row.get("queued", false):
		return "After End turn"
	if blocked != "":
		return blocked
	if row.get("walking", false):
		return "Walks"
	if row.get("ready", false):
		return "In hand"
	var turns: int = row.get("turns", 0)
	return "%d turn%s" % [turns, "" if turns == 1 else "s"] if turns > 0 else "Ready"


## `room` is what a named fall may take: too little and it is just "Falls".
func _loss_text(room: float) -> String:
	if falls:
		return fall_words if _width(fall_words, 16) + 8.0 <= room else "Falls"
	return "-%s" % UiKit.number(loss) if loss > 0 else ""


func _turns_color() -> Color:
	return UiKit.WORSE if _blocked else (IN_HAND if in_hand or queued else UiKit.MUTED)


func _process(_delta: float) -> void:
	queue_redraw()


func _get_tooltip(_at_position: Vector2) -> String:
	if fallen != "":
		return "%s\n%s" % [unit.display_name, fallen]
	if valid or not info.is_empty():
		return ""
	var lines: PackedStringArray = ["%s: %s/%s HP" % [unit.display_name, UiKit.number(hp), UiKit.number(max_hp)]]
	for status: int in statuses:
		lines.append("Block %d" % statuses[status] if status == BLOCK else UnitToken.status_label(status, statuses[status]))
	return "\n".join(lines)


func _gui_input(event: InputEvent) -> void:
	if fallen == "":
		super(event)


func _on_gui_input(event: InputEvent) -> void:
	if fallen == "" and CardZoom.wants(event):
		accept_event()
		zoom_requested.emit(event)


func _draw() -> void:
	if fallen != "":
		_draw_fallen()
		return
	_draw_box(selected or _hover or over, EDGE)
	var left := text_left()
	var right := size.x - (10.0 if is_full() else 6.0)
	var tall := size.y
	var blink := 0.45 + 0.55 * absf(sin(Time.get_ticks_msec() / 260.0))
	if is_full():
		var name_at := roundf(tall * 0.23)
		var turns_left := _draw_turns(right, name_at, _turns)
		var used := _draw_name(unit.display_name, left, name_at, turns_left - left - 24.0, 17)
		_draw_element(left + used + 5.0, name_at)
		_draw_bar(Rect2(left, roundf(tall * 0.40), right - left, clampf(roundf(tall * 0.15), 5.0, 10.0)), HP, HP_LIGHT, loss, blink)
		var row := roundf(tall * 0.75)
		var after := _draw_hp(left, row)
		_draw_statuses(after, _draw_loss(right, row, after), row)
	elif not is_slim():
		var name_at := roundf(tall * 0.30)
		var turns_left := _draw_turns(right, name_at, _turns)
		var used := _draw_name(unit.display_name, left, name_at, minf(100.0, turns_left - left - 24.0), 15)
		_draw_element(left + used + 4.0, name_at)
		_draw_statuses(left + used + 23.0, turns_left - 4.0, name_at)
		var row := roundf(tall * 0.70)
		var after := maxf(_draw_hp(left, row), left + 62.0)
		var end := _draw_loss(size.x - 8.0, row, after)
		var bar := end - after - (4.0 if loss > 0 else 0.0)
		if bar >= 12.0: # A named blow can take its place.
			_draw_bar(Rect2(after, row - 3.0, bar, 6.0), HP, HP_LIGHT, loss, blink)
	else:
		var at := slim_at()
		var turns_left := _draw_turns(right, at, "Queued" if queued else _turns)
		var used := _draw_name(unit.display_name, left, at, 70.0, _slim_font())
		var after := _draw_hp(left + minf(maxf(used, 58.0), 70.0) + 5.0, at)
		_draw_statuses(after, _draw_loss(turns_left - 3.0, at, after), at)
		_draw_bar(_slim_bar(), HP, HP_LIGHT, loss, blink)


func _draw_fallen() -> void:
	var box := Rect2(Vector2.ZERO, size)
	draw_rect(box, Color(0.1, 0.11, 0.12, 0.95))
	draw_rect(box.grow(-1), GREY.darkened(0.3), false, 2.0)
	var left := text_left()
	var right := size.x - 8.0
	if is_slim():
		var at := roundf(size.y / 2.0)
		_icon("boss", left, at)
		var used := _draw_name(unit.display_name, left + ICON + 3.0, at, 62.0, 15, GREY)
		var x := left + ICON + 3.0 + used + 7.0
		_draw_name(fallen, x, at, right - x, 14)
		return
	var top := roundf(size.y * 0.30)
	_icon("boss", left, top)
	_draw_name(unit.display_name, left + ICON + 3.0, top, right - left - ICON - 3.0, 15, GREY)
	_draw_name(fallen, left, roundf(size.y * 0.70), right - left, 15)


func _draw_element(x: float, at: float) -> void:
	if element != CardData.Element.NEUTRAL:
		draw_circle(Vector2(x + 6.0, at), 6.0, UiKit.OUTLINE)
		draw_circle(Vector2(x + 6.0, at), 4.5, UiKit.element_color(element as CardData.Element))


## The turns text and the combo type of the SKILL, ending at `right`; returns where they start.
func _draw_turns(right: float, at: float, words: String) -> float:
	if words == "":
		return right
	var x := right - _width(words, 15)
	_text(Vector2(x, at + 5.0), words, _turns_color(), 15)
	if _combo != null and not is_slim():
		x -= ICON + 3.0
		draw_texture_rect(_combo, Rect2(x, at - ICON / 2.0, ICON, ICON), false)
	return x - 2.0


## "-24" or a red "Falls", ending at `right`; returns where it starts.
func _draw_loss(right: float, at: float, from: float) -> float:
	var words := _loss_text(right - from)
	if words == "":
		return right
	var wide := _width(words, 16)
	var x := right - wide
	if falls:
		draw_rect(Rect2(x - 4.0, at - 8.0, wide + 8.0, 16.0), Color("a81f1f"))
		x -= 4.0
		_text(Vector2(x + 4.0, at + 5.0), words, Color.WHITE, 16)
	else:
		_text(Vector2(x, at + 5.0), words, IntentTag.DANGER, 16)
	return x - 3.0
