class_name BattleWisp
extends Node
## The HaloWisp Legendaries on the battle screen: their shows one after another once the stage is
## clear, the drunk one who stays on the field, and the heart over the charmed mob. A child of the
## battle screen with its own real time; nothing in the fight waits for it.

const WispCardFx := preload("res://scripts/ui/fx/wisp_card_fx.gd")
const STAGE := "res://scripts/ui/wisp_stage.gd"
const GROUP := &"wisp_show"
## A show that waited longer than this is not given.
const MOST_WAIT := 6.0
## Other things HaloWisp does on this screen.
const OTHERS: Array[String] = ["PerfectFx*", "CheerFx*", "DetonateSayFx*", "WorldEndFx*"]

var screen: BattleScreen
## The drunk one while turns are left (on the stage or small), else null.
var drunk: Control
## Shows that wait: {"kind", "target", "stays", "casts": [points], "waited"}.
var queue: Array[Dictionary] = []


static func of(owner_screen: BattleScreen) -> BattleWisp:
	var found := owner_screen.get_node_or_null("WispShows") as BattleWisp
	if found == null:
		found = BattleWisp.new()
		found.name = "WispShows"
		found.screen = owner_screen
		owner_screen.add_child(found)
	return found


## A `halowisp` event. Without `with_shots` (skipped fights) nothing is shown.
func on_event(event: Dictionary, with_shots: bool) -> void:
	var kind: StringName = event["kind"]
	var target: String = event["target"]
	match event["stage"]:
		&"arrive":
			if kind == &"sexy":
				_charm(target)
			if not with_shots:
				return
			if kind == &"drunk":
				_drop_drunk()
			queue.append({"kind": kind, "target": target, "stays": kind == &"drunk", "casts": [], "waited": 0.0})
			_next()
		&"cast":
			if not with_shots:
				return
			var point := _point(target)
			if _live(drunk):
				drunk.hurry()
				drunk.cast_at(point)
			else:
				for entry in queue:
					if entry["kind"] == &"drunk":
						entry["casts"] = [point]
		&"leave":
			_end_drunk()


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	for entry in queue.duplicate():
		entry["waited"] += delta
		if entry["waited"] > MOST_WAIT:
			queue.erase(entry)
			if entry["stays"]: # No show, but he still stands there for his turns.
				_put_on(entry).skip_show()
	_next()


## A show is running or waiting; the Victory screen waits for it.
func busy() -> bool:
	return not queue.is_empty() or not _shows().is_empty()


## The fight is over: the drunk one goes, a show that is on plays out.
func end_fight() -> void:
	_end_drunk()


## Everything gone at once (the Victory screen comes).
func clear() -> void:
	queue.clear()
	drunk = null
	for fx in screen.find_children("Wisp*", "Control", false, false):
		if fx.get_script() == WispCardFx:
			screen.remove_child(fx)
			fx.queue_free()


## True when a big show may come on: no popup or panel open and no other HaloWisp about.
func is_clear() -> bool:
	if not _shows().is_empty():
		return false
	if ResourceLoader.exists(STAGE):
		return load(STAGE).is_clear(screen)
	if screen._info != null or screen._popup_open() or screen._team.selected != null or screen._brewing \
			or (screen._ultimate != null and screen._ultimate.active()) or is_instance_valid(screen._recipe_fx) \
			or screen.get_node_or_null("VictoryPanel") != null:
		return false
	return OTHERS.all(func(pattern: String) -> bool:
		return screen.find_children(pattern, "", false, false).is_empty())


static func _live(fx: Variant) -> bool:
	return is_instance_valid(fx) and not (fx as Node).is_queued_for_deletion()


func _shows() -> Array[Node]:
	return get_tree().get_nodes_in_group(GROUP).filter(func(n: Node) -> bool:
		return not n.is_queued_for_deletion() and screen.is_ancestor_of(n))


func _next() -> void:
	if queue.is_empty() or not is_clear():
		return
	var entry: Dictionary = queue.pop_front()
	var fx := _put_on(entry)
	fx.add_to_group(GROUP)
	screen._play._sound("recipe_perfect", -6.0)
	if not entry["casts"].is_empty():
		fx.hurry()
		for point: Vector2 in entry["casts"]:
			fx.cast_at(point)


func _put_on(entry: Dictionary) -> Control:
	var fx: Control = WispCardFx.new(entry["kind"])
	if entry["kind"] == &"sexy":
		fx.target = _point(entry["target"])
	if entry["stays"]:
		fx.stay()
		drunk = fx
		fx.covered = _drunk_covered.bind(fx)
	else:
		fx.covered = func() -> bool: return screen._info != null or screen._popup_open()
	screen.add_child(fx, true)
	return fx


## The small one hides under panels and beside a big show.
func _drunk_covered(fx: Control) -> bool:
	if screen._info != null or screen._popup_open():
		return true
	return fx.is_small() and (screen._team.selected != null or not _shows().is_empty())


func _end_drunk() -> void:
	for entry in queue:
		entry["stays"] = false
	if _live(drunk):
		drunk.leave()
	drunk = null


## A second drunk card: the new one takes his place.
func _drop_drunk() -> void:
	queue.assign(queue.filter(func(entry: Dictionary) -> bool: return entry["kind"] != &"drunk"))
	if _live(drunk):
		screen.remove_child(drunk)
		drunk.queue_free()
	drunk = null


func _point(unit_id: String) -> Vector2:
	if unit_id != "player" and not screen._tokens.has(unit_id):
		return BoardView.cell_center(Vector2i(3, 4))
	return screen._stage._token_center(unit_id)


## The mob is yours now: a heart over it and your HP bar color.
func _charm(unit_id: String) -> void:
	var token: UnitToken = screen._tokens.get(unit_id)
	if token == null:
		return
	token.set_owned(true)
	token.set_charmed(true)
	token.set_intent([])
	token.set_preview({})
	token.set_weak_to([] as Array[int])
	token.tooltip_text = "%s, fights for you" % token.tooltip_text
