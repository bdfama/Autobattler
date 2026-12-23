class_name MenuHand
extends Control
## The main menu as a hand of cards fanned along the bottom. Exactly one card is selected:
## it rises and straightens, its neighbors step aside. Hover or focus selects. All motion
## runs on one clock (`advance`).

signal selection_changed(card_name: StringName, mood: CardData.Element)

## Distance between the middles of two cards.
const SPACING := 172.0
## Room kept free beside the hand for the corner texts; a narrow screen shrinks the hand.
const SIDE := 112.0
## How far the middle cards' top and the raised card's top lie above the bottom edge.
const REST_RISE := 205.0
const RAISED_RISE := 290.0
const ARC := 3.5
const TILT := 2.2 ## Degrees per step from the middle.
const ASIDE := 14.0
const FLOW := 12.0
## The opening: the first card starts after DEAL_START, one every DEAL_GAP seconds.
const DEAL_START := 0.3
const DEAL_GAP := 0.09
const DEAL_TIME := 0.45
const DEAL_DROP := 320.0

## The opening was shown in this game start.
static var _opened: bool = false

## Index of the selected card.
var selected: int = 0

var _cards: Array[MenuCard] = []
var _lift: PackedFloat32Array = []
var _shift: PackedFloat32Array = []
## Seconds of the opening so far; INF when there is none.
var _deal: float = INF


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_layout)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not _opened and DisplayServer.get_name() != "headless":
		_deal = 0.0
	_opened = true
	_layout()
	_snap()
	_focus_selected.call_deferred()


## Replaces the hand. Each item: "name", "text", "art" (Texture2D), "mood"
## (CardData.Element), "action" (Callable) and optionally "tip". The first of `items` with
## "main" is selected at the start, else the first. Order is left to right.
func set_items(items: Array[Dictionary]) -> void:
	for old: MenuCard in _cards:
		remove_child(old)
		old.queue_free()
	_cards.clear()
	selected = 0
	for item: Dictionary in items:
		var card := MenuCard.new().setup(item["text"], item["art"], item["mood"])
		card.name = item["name"]
		card.tooltip_text = item.get("tip", "")
		card.pressed.connect(item["action"] as Callable)
		card.mouse_entered.connect(card.grab_focus)
		card.focus_entered.connect(_select.bind(_cards.size()))
		if item.get("main", false):
			selected = _cards.size()
		add_child(card)
		_cards.append(card)
	# Left and right walk round the hand; up and down stay on the card.
	var count := _cards.size()
	for i in count:
		var card := _cards[i]
		var next := NodePath("../" + String(_cards[(i + 1) % count].name))
		var back := NodePath("../" + String(_cards[(i - 1 + count) % count].name))
		card.focus_neighbor_right = next
		card.focus_neighbor_left = back
		card.focus_neighbor_top = NodePath(".")
		card.focus_neighbor_bottom = NodePath(".")
		card.focus_previous = back
		if i < count - 1:
			card.focus_next = next
	_lift.resize(count)
	_shift.resize(count)
	_mark_front()
	_layout()
	_snap()
	if is_inside_tree():
		_focus_selected.call_deferred()


func main_button() -> MenuCard:
	for card: MenuCard in _cards:
		if card.name == &"Continue":
			return card
	return get_node_or_null(^"NewGame") as MenuCard


func selected_button() -> MenuCard:
	return _cards[selected]


func cards() -> Array[MenuCard]:
	return _cards


func advance(delta: float) -> void:
	_deal += delta
	var share := 1.0 - exp(-FLOW * delta)
	for i in _cards.size():
		_lift[i] = lerpf(_lift[i], 1.0 if i == selected and _dealt(i) >= 1.0 else 0.0, share)
		_shift[i] = lerpf(_shift[i], signf(i - selected) * ASIDE, share)
		_place(i)


func _process(delta: float) -> void:
	advance(delta)


## Everything at its goal, except cards that are still to be dealt.
func _snap() -> void:
	for i in _cards.size():
		_lift[i] = 1.0 if i == selected and _dealt(i) >= 1.0 else 0.0
		_shift[i] = signf(i - selected) * ASIDE
		_place(i)


func _dealt(index: int) -> float:
	return clampf((_deal - DEAL_START - DEAL_GAP * index) / DEAL_TIME, 0.0, 1.0)


func _place(index: int) -> void:
	var away := 1.0 - ease(_dealt(index), 0.35)
	_cards[index].place_face(_lift[index], Vector2(_shift[index], DEAL_DROP * away), 0.25 * away)


func _layout() -> void:
	var count := _cards.size()
	if count == 0:
		return
	var factor := minf(1.0, (size.x - SIDE * 2.0) / (MenuCard.CARD.x + SPACING * (count - 1)))
	for i in count:
		var card := _cards[i]
		var step := i - (count - 1) / 2.0
		var middle := size.x / 2.0 + step * SPACING * factor
		card.scale = Vector2.ONE * factor
		card.position = Vector2(middle - MenuCard.CARD.x * factor / 2.0,
			size.y - (REST_RISE - ARC * step * step) * factor)
		card.tilt = deg_to_rad(TILT * step)
		var raised_top := size.y - RAISED_RISE * factor
		card.raised_center = Vector2(MenuCard.CARD.x / 2.0,
			(raised_top - card.position.y) / factor + MenuCard.CARD.y * MenuCard.RAISED_SCALE / 2.0)
		_place(i)


func _select(index: int) -> void:
	if index == selected:
		return
	selected = index
	_mark_front()
	selection_changed.emit(_cards[index].name, _cards[index].mood)


func _mark_front() -> void:
	for i in _cards.size():
		_cards[i].selected = i == selected
		_cards[i].front = _cards[selected]
		_cards[i].z_index = 1 if i == selected else 0


func _focus_selected() -> void:
	if is_inside_tree() and not _cards.is_empty():
		selected_button().grab_focus()


## With nothing focused (after a click beside the hand) a key returns to the selected card.
func _unhandled_key_input(event: InputEvent) -> void:
	if get_viewport().gui_get_focus_owner() != null:
		return
	for action: StringName in [&"ui_left", &"ui_right", &"ui_up", &"ui_down", &"ui_accept", &"ui_focus_next"]:
		if event.is_action_pressed(action):
			selected_button().grab_focus()
			get_viewport().set_input_as_handled()
			return
