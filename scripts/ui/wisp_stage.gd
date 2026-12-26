class_name WispStage
extends Node
## When HaloWisp may come in a fight (PERFECT, cheer, Detonate line; WISPHALO is not his business).
## A request waits until nothing else is on screen, at most one appearance per fight (one BattleSim),
## and he leaves at once when something opens over him. Fights with an Elite or boss keep him for
## PERFECT; none in the tutorial. Real time, holds nothing. A child of the battle screen.

## Later kinds take the place of a waiting earlier one.
enum Kind { DETONATE, CHEER, PERFECT }

const GROUP := &"wisp_stage"
## Anything in this group keeps him away while it is visible (Legendary cards).
const SHOW_GROUP := &"wisp_show"
## A waiting line is dropped after this long; PERFECT waits until the fight ends.
const PATIENCE := 6.0
const LINES: Array[String] = ["PerfectFx*", "CheerFx*", "DetonateSayFx*"]

var _screen: BattleScreen
var _on: Node ## The one on screen now.
var _waiting := {} ## {"kind", "build", "sim", "age"}
var _used: int = 0 ## The sim that had its one appearance.


func _init(screen: BattleScreen = null) -> void:
	name = "WispStage"
	_screen = screen
	process_mode = Node.PROCESS_MODE_ALWAYS # The pause menu sends him away too.
	add_to_group(GROUP)


## `build` returns the effect (a Node) and plays its sound; it runs when he really appears.
func request(kind: Kind, build: Callable) -> void:
	var sim := _screen.sim
	if sim == null or RunState.tutorial.on or _used == sim.get_instance_id() or (kind != Kind.PERFECT and _can_be_perfect()):
		return
	if not _waiting.is_empty() and _waiting["sim"] == sim.get_instance_id() and kind < _waiting["kind"]:
		return
	_waiting = {"kind": kind, "build": build, "sim": sim.get_instance_id(), "age": 0.0}


## He is on screen or still to come.
func speaks() -> bool:
	return is_instance_valid(_on) or not _waiting.is_empty()


## Takes him off the screen and forgets who waits.
func clear() -> void:
	_leave()
	_waiting = {}


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if is_instance_valid(_on) and _interrupted(_screen):
		_leave()
	if _waiting.is_empty():
		return
	var over := _screen.phase == BattleScreen.Phase.DONE and not _screen._outro.is_valid()
	if over or _screen.sim == null or _screen.sim.get_instance_id() != _waiting["sim"]:
		_waiting = {}
		return
	if get_tree().paused:
		return
	_waiting["age"] += delta
	if _waiting["kind"] != Kind.PERFECT and _waiting["age"] >= PATIENCE:
		_waiting = {}
	elif is_clear(_screen):
		_on = (_waiting["build"] as Callable).call()
		_used = _waiting["sim"]
		_waiting = {}
		_screen.add_child(_on)


## Nothing else is up: he may come.
static func is_clear(screen: BattleScreen) -> bool:
	if screen.preparing() or _interrupted(screen):
		return false
	if screen._fx_hold or screen._number_left > 0.0 or screen._fx.get_child_count() > 0 or screen._fusion.playing():
		return false
	return not LINES.any(func(pattern: String) -> bool:
		return not screen.find_children(pattern, "", false, false).is_empty())


## Something that also sends him away when it opens while he is there.
static func _interrupted(screen: BattleScreen) -> bool:
	var tree := screen.get_tree()
	if tree.paused or screen._info != null or screen._popup_open() or screen._stats.visible or screen._log.visible \
			or screen._team.summary.visible or screen._team.hero_panel.visible:
		return true
	if screen._ultimate.playing() or screen._boss_fx.playing() or screen._brewing or is_instance_valid(screen._recipe_fx):
		return true
	if screen.get_children().any(func(c: Node) -> bool:
			return not c.is_queued_for_deletion() and (c is VictoryPanel or c is RoundBanner or c is RelicList
				or c is OfferPopup or c is AwakeningPopup or c is RecipeBookView or String(c.name).contains("SurgeFx")
				or String(c.name).contains("WorldEndFx") or c.name == &"Banner")):
		return true
	if tree.get_nodes_in_group(SHOW_GROUP).any(func(n: Node) -> bool:
			return not n is CanvasItem or (n as CanvasItem).is_visible_in_tree()):
		return true
	return tree.get_nodes_in_group(AchievementToast.GROUP).any(func(n: AchievementToast) -> bool: return n.showing())


## An Elite or boss in either round: PERFECT can happen (BlowLimit).
func _can_be_perfect() -> bool:
	return [RunState.first_encounter(), RunState.current_encounter()].any(func(e: EncounterData) -> bool:
		return e.kind != EncounterData.Kind.NORMAL)


func _leave() -> void:
	if is_instance_valid(_on):
		_on.free()
	_on = null
