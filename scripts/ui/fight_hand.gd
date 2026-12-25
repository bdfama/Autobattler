class_name FightHand
extends Control
## The hand of the fight screen: deck cards and the ready hero skills as the same cards. Equal
## ones stack, the player sorts and filters them; many overlap, none leaves the screen.
## The battle screen gives the items with `set_items`, one per card:
## {"key", "card" or "unit", "element", "type", "info" (CardFace), "dimmed",
## "urgency" (lower is played first), "fit" (lower fits better), "outcome" ("gain", "keep",
## "break", "detonate"), "strip" [top, bottom, color], "refusal" (why a ban or trick stops it),
## "frozen", "taxed" (costs more than normal), "toll" (gold it takes)}

## A card of the deck was clicked.
signal card_clicked(card: CardInstance)
## The button went down on a hero skill.
signal skill_pressed(unit: BattleUnit, at: Vector2)
## Drag detection for deck cards.
signal card_input(event: InputEvent, view: HandCard)
## The hovered card changed (null = none).
signal hover_changed(view: HandCard)
## The card size changed and every card was made again.
signal cards_resized

const LEFT := 340.0
const WIDTH := 780.0 # End turn stands right of it.
const TOP := 590.0
const HOVER_TOP := 442.0
const SELECTED_TOP := 552.0
const FILTERED_TOP := 644.0
## How far the other cards sink while one is aimed.
const SUNK := 46.0
const HOVER_SCALE := 1.05
const SPACING := 127.0
## The part of a card that must show for the strip on its art to be readable.
const STRIP_ROOM := 84.0
const GROUP_GAP := 12.0
const FLY_SECONDS := 0.45
## Where new cards start below their place, and the pause between two.
const DEAL_DROP := 140.0
const DEAL_GAP := 0.08

const SORTS: Array[String] = ["element", "type", "fit"]
const ELEMENT_ORDER: Array[int] = [CardData.Element.FIRE, CardData.Element.WATER, CardData.Element.EARTH,
	CardData.Element.LIGHTNING, CardData.Element.LIGHT, CardData.Element.DARK, CardData.Element.NEUTRAL]

var sort_by: String = "element"
var filter_element: int = -1
var filter_type: int = -1
var sunk: bool = false
var selected_key: String = ""
## Where a skill card flies in from: func(unit) -> Vector2.
var fly_from: Callable
var _cards: Dictionary = {} ## key -> HandCard
var _order: Array[HandCard] = []
var _items: Array[Dictionary] = []
var _hovered: String = ""
var _seen_skills: Dictionary = {}


func _init() -> void:
	name = "Hand_cards"
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group(DisplaySettings.GROUP)


func on_display_changed() -> void:
	if _order.is_empty() or is_equal_approx(_order[0].card_size.x, HandCard.SIZE.x * DisplaySettings.card_factor()):
		return
	for view: HandCard in _cards.values():
		CardReadout.hide_for(view)
		remove_child(view)
		view.queue_free()
	_cards.clear()
	_order.clear()
	_hovered = ""
	set_items(_items)
	cards_resized.emit()



## Left to right as shown.
func cards() -> Array[HandCard]:
	return _order


func items() -> Array[Dictionary]:
	return _items


func card_of(card: CardInstance) -> HandCard:
	for view in _order:
		if view.instance == card:
			return view
	for item in _items: # Lower in a stack.
		if item.get("card") == card:
			return _cards.get(item["key"])
	return null


func card_for_unit(unit: BattleUnit) -> HandCard:
	for item in _items:
		if item.get("unit") == unit:
			return _cards.get(item["key"])
	return null


func by_key(key: String) -> HandCard:
	return _cards.get(key)


## True on a visible card.
func covers(point: Vector2) -> bool:
	if not is_visible_in_tree():
		return false
	return _order.any(func(c: HandCard) -> bool: return c.get_global_rect().has_point(point))


func select(key: String) -> void:
	selected_key = key
	_drop_readout()
	_layout()


func set_sunk(on: bool) -> void:
	sunk = on
	_drop_readout()
	_layout()


func set_sorting(p_sort: String, element: int, type: int) -> void:
	sort_by = p_sort if SORTS.has(p_sort) else "element"
	filter_element = element
	filter_type = type
	set_items(_items)


func set_items(p_items: Array[Dictionary]) -> void:
	_items = p_items
	var stacks: Dictionary = {} ## key -> Array of items
	for item in _items:
		if not stacks.has(item["key"]):
			stacks[item["key"]] = []
		stacks[item["key"]].append(item)
	for key: String in _cards.keys():
		if not stacks.has(key):
			var old: HandCard = _cards[key]
			_cards.erase(key)
			remove_child(old)
			old.queue_free()
			if _hovered == key:
				_hovered = ""
	var new_skills: Dictionary = {}
	var fresh: Array[HandCard] = []
	for key: String in stacks:
		var stack: Array = stacks[key]
		stack.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.get("urgency", 0.0) < b.get("urgency", 0.0))
		var top: Dictionary = stack[0]
		var view: HandCard = _cards.get(key)
		if view == null:
			view = _make(key)
		view.instance = top.get("card")
		view.unit = top.get("unit")
		view.element = top["element"]
		view.type = top["type"]
		view.set_face(top["info"])
		view.set_count(stack.size())
		view.set_dimmed(top.get("dimmed", false))
		view.set_refusal(top.get("refusal", ""), top.get("frozen", false))
		view.set_toll(top.get("toll", 0))
		view.set_taxed(top.get("taxed", false))
		view.set_short(top.get("short", ""))
		view.set_outcome(top.get("outcome", ""))
		var strip: Array = top.get("strip", ["", "", Color.WHITE])
		view.set_strip(strip[0], strip[1], strip[2])
		for item: Dictionary in stack:
			var unit: BattleUnit = item.get("unit")
			if unit != null:
				new_skills[unit] = true
				if not _seen_skills.has(unit) and stack.size() == 1:
					fresh.append(view)
	_seen_skills = new_skills
	var keys: Array = stacks.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return _before(stacks[a][0], stacks[b][0]))
	_order.clear()
	for key: String in keys:
		_order.append(_cards[key])
	_layout()
	for view in fresh:
		_fly_in(view)


## New deck cards slide up into the hand, one after the other.
func deal(cards: Array) -> void:
	var views: Array[HandCard] = []
	for card: CardInstance in cards:
		var view := card_of(card)
		if view != null and not views.has(view):
			views.append(view)
	for i in views.size():
		var view := views[i]
		view.set_meta(&"flying", true)
		view.position = view.target + Vector2(0, DEAL_DROP)
		var tween := view.create_tween()
		tween.tween_interval(DEAL_GAP * i)
		tween.tween_property(view, "position", view.target, FLY_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_callback(func() -> void:
			view.remove_meta(&"flying")
			view.position = view.target)


## The turn ends: these deck cards drop out of the hand, so it shows that they are thrown away.
func toss(cards: Array) -> void:
	for key: String in _cards.keys():
		var view: HandCard = _cards[key]
		if view.instance == null or not cards.has(view.instance):
			continue
		_cards.erase(key)
		_order.erase(view)
		view.name = "Tossed"
		view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tween := view.create_tween().set_parallel()
		tween.tween_property(view, "position:y", view.position.y + 130.0, 0.35).set_ease(Tween.EASE_IN)
		tween.tween_property(view, "modulate:a", 0.0, 0.35)
		tween.chain().tween_callback(view.queue_free)
	_hovered = ""


func _make(key: String) -> HandCard:
	var view := HandCard.new()
	view.key = key
	view.name = "Card_%s" % key.validate_node_name()
	view.clicked.connect(func() -> void:
		if view.instance != null:
			card_clicked.emit(view.instance))
	view.pressed_down.connect(func(at: Vector2) -> void:
		if view.unit != null:
			skill_pressed.emit(view.unit, at))
	view.gui_input.connect(func(event: InputEvent) -> void:
		if view.instance != null:
			card_input.emit(event, view))
	view.hovered.connect(_on_hovered.bind(view))
	_cards[key] = view
	add_child(view)
	return view


func _on_hovered(on: bool, view: HandCard) -> void:
	var key := view.key if on else ""
	if not on and _hovered != view.key:
		return
	_hovered = key
	if on and not sunk and selected_key == "":
		CardReadout.rest_on(view, view.info)
	else:
		CardReadout.hide_for(view)
	# A card also reports this while it is removed or hidden: the tree is busy then, so nothing may move yet.
	_layout.call_deferred()
	hover_changed.emit(view if on else null)


func _drop_readout() -> void:
	for view in _order:
		CardReadout.hide_for(view)


func hovered_card() -> HandCard:
	return _cards.get(_hovered)


func is_filtered(item: Dictionary) -> bool:
	return (filter_element >= 0 and item["element"] != filter_element) or (filter_type >= 0 and item["type"] != filter_type)


func _rank(item: Dictionary) -> float:
	var element := float(ELEMENT_ORDER.find(item["element"]))
	var type := float(item["type"]) if item["type"] >= 0 else 9.0
	match sort_by:
		"type":
			return type * 10.0 + element
		"fit":
			return item.get("fit", 9.0) * 100.0 + element
	return element * 10.0 + type


func _before(a: Dictionary, b: Dictionary) -> bool:
	if is_filtered(a) != is_filtered(b):
		return is_filtered(b)
	var ranks := Vector2(_rank(a), _rank(b))
	return ranks.x < ranks.y if not is_equal_approx(ranks.x, ranks.y) else String(a["key"]) < String(b["key"])


## Cards of the same element or type stand together.
func _group(view: HandCard) -> String:
	var off := view.key != "" and _cards_filtered(view)
	match sort_by:
		"element":
			return "%s %d" % [off, view.element]
		"type":
			return "%s %d" % [off, view.type]
	return "%s %s" % [off, view.outcome]


func _cards_filtered(view: HandCard) -> bool:
	return is_filtered({"element": view.element, "type": view.type})


func _layout() -> void:
	var count := _order.size()
	var gaps := 0
	var gap_before: Array[bool] = []
	for i in count:
		var gap := i > 0 and _group(_order[i]) != _group(_order[i - 1])
		gap_before.append(gap)
		gaps += int(gap)
	var factor := DisplaySettings.card_factor()
	var width := HandCard.SIZE.x * factor
	# A larger card rises less far, so it stays whole on screen.
	var hover_top := minf(HOVER_TOP, 714.0 - HandCard.SIZE.y * factor * HOVER_SCALE)
	var step := 0.0
	if count > 1:
		step = minf(SPACING * factor, (WIDTH - width - gaps * GROUP_GAP) / (count - 1))
	var x := LEFT + maxf(0.0, (WIDTH - (step * (count - 1) + width + gaps * GROUP_GAP)) / 2.0)
	for i in count:
		var view := _order[i]
		if i > 0:
			x += step + (GROUP_GAP if gap_before[i] else 0.0)
		var off := _cards_filtered(view)
		var up := view.key == _hovered and selected_key == ""
		var chosen := view.key == selected_key
		var at := Vector2(x, FILTERED_TOP if off else TOP)
		if sunk:
			at.y += SUNK
		if chosen:
			at.y = SELECTED_TOP
		view.scale = Vector2.ONE
		if up:
			view.scale = Vector2.ONE * HOVER_SCALE
			at = Vector2(clampf(x - 3.0, 330.0, 1280.0 - width * HOVER_SCALE - 4.0), hover_top)
		view.set_state(off, chosen, up)
		# In a crowded hand only the red glow fits; the skill it sets off shows once the card is raised.
		view.face.show_strip((step >= STRIP_ROOM * factor or i == count - 1 or up or chosen) and not (up and view.short != "") \
			and view.refusal == "")
		view.target = at.round()
		if not view.has_meta(&"flying"):
			view.position = view.target
		move_child(view, i)
	for view in _order:
		if view.is_hovered or view.selected:
			move_child(view, -1)


## A skill that just got ready comes from its tile on the rail.
func _fly_in(view: HandCard) -> void:
	if not fly_from.is_valid() or not is_visible_in_tree():
		return
	var from: Vector2 = fly_from.call(view.unit)
	if from == Vector2.INF:
		return
	view.set_meta(&"flying", true)
	view.position = from
	view.scale = Vector2.ONE * 0.3
	var tween := view.create_tween().set_parallel()
	tween.tween_property(view, "position", view.target, FLY_SECONDS).set_trans(Tween.TRANS_SINE)
	tween.tween_property(view, "scale", Vector2.ONE, FLY_SECONDS)
	tween.chain().tween_callback(func() -> void:
		view.remove_meta(&"flying")
		view.position = view.target)
	Sfx.play("card", 1.5)
