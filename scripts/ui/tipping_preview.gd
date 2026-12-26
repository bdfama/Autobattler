class_name TippingPreview
extends Control
## Tipping Point on screen: while the card is hovered or held in the fight, the unit whose number will
## double (TippingPoint.find) is lit and says what it becomes. play() is its effect, a dummy.

const HELPS := Color("7fd69c")
const HURTS := Color("ff6b5a")
const HEIGHT := 22.0
const FONT_SIZE := 16
const ABOVE_YOU := 112.0 ## Over your figure's head and the skills coming for you.

var _screen: BattleScreen
var _text: String = ""
var _color := Color.WHITE
var _at := Vector2.ZERO ## Middle of the label's lower edge.
var _lit: String = "" ## Id of the unit this lit, "" for none.


func setup(screen: BattleScreen) -> TippingPreview:
	name = "TippingPreview"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	z_index = 4
	_screen = screen
	return self


## The label as shown now; "" while nothing is previewed.
func text() -> String:
	return _text


func color() -> Color:
	return _color


## Id of the unit that is lit.
func lit() -> String:
	return _lit


## What the card would say about `found` (TippingPoint.find()): {"text", "color"}.
static func note_of(found: Dictionary) -> Dictionary:
	var unit: BattleUnit = found["unit"]
	if found["after"] <= found["amount"]:
		return {"text": "%s %d: at the cap" % [found["name"], found["amount"]], "color": UiKit.INK}
	var arrow := "→" if UiKit.heading_font().has_char("→".unicode_at(0)) else "to"
	var helps: bool = (unit.team == BattleSim.Team.ENEMY) == (found["kind"] == &"burn")
	return {"text": "%s %d %s %d" % [found["name"], found["amount"], arrow, found["after"]], "color": HELPS if helps else HURTS}


## A "tipping_point" event.
static func play(screen: BattleScreen, event: Dictionary) -> void:
	screen._stage._float_note(event["target"], "Doubled! %d" % event["after"], UiKit.GOLD)
	screen._fx.rise(screen._stage._token_center(event["target"]), UiKit.GOLD)
	screen._fx.shake(4.0, 0.15)


func _process(_delta: float) -> void:
	refresh()


func refresh() -> void:
	var found := TippingPoint.find(_screen.sim) if _previewing() else {}
	if found.is_empty():
		_clear()
		return
	var unit: BattleUnit = found["unit"]
	var note := note_of(found)
	if _lit != unit.id:
		_clear()
		_lit = unit.id
	_text = note["text"]
	_color = note["color"]
	# Every frame: letting go of the card clears all light.
	if unit.is_commander:
		_screen._you_bar.set_highlight(true)
		_at = _screen._you_figure.chest() - Vector2(0, ABOVE_YOU)
	else:
		var token: UnitToken = _screen._tokens.get(unit.id)
		if token == null:
			_clear()
			return
		token.set_aimed(true, _color)
		var tag := token.find_child("Intent", true, false) as Control
		_at = tag.global_position + Vector2(tag.size.x / 2.0, -2.0) if tag != null and tag.visible else token.over_bars()
	queue_redraw()


func _previewing() -> bool:
	if _screen.sim == null or _screen.phase != BattleScreen.Phase.FIGHT or not _screen.sim.planning or _screen._busy():
		return false
	var card: CardInstance = _screen._aim.card if _screen._aim.active() else null
	if card == null and not _screen._aim.active() and _screen._hand_view.is_visible_in_tree():
		var view := _screen._hand_view.hovered_card()
		card = view.instance if view != null else null
	return card != null and TippingPoint.is_card(card.data)


func _clear() -> void:
	if _lit == "":
		return
	# While something else is aimed, its marks are its own.
	if not _screen._aim.active():
		if _lit == _screen.sim.commander.id:
			_screen._you_bar.set_highlight(false)
		elif _screen._tokens.has(_lit):
			_screen._tokens[_lit].set_aimed(false)
	_lit = ""
	_text = ""
	queue_redraw()


func _draw() -> void:
	if _text == "":
		return
	var font := UiKit.heading_font()
	var width := ceilf(font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x) + 14.0
	var box := Rect2(Vector2(roundf(clampf(_at.x - width / 2.0, 4.0, size.x - width - 4.0)),
		roundf(maxf(_at.y - HEIGHT, UiKit.HEADER_HEIGHT + 2.0))), Vector2(width, HEIGHT))
	draw_rect(box, Color(0.02, 0.05, 0.06, 0.94))
	draw_rect(box.grow(-1.0), _color, false, 2.0)
	draw_string(font, box.position + Vector2(7, 16), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, _color)
