class_name LegendShow
extends Control
## What the six Legendary cards and enemy passives look like in a fight: hears their events, ends
## the turn for Stolen Hour, greys the enemies, marks Shared Fate, shows Prism Night beside the Mult
## and Army of the Fallen's count over its card. A child of the battle screen (of()).

const LegendFx := preload("res://scripts/ui/fx/legend_fx.gd")
const STOLEN_GREY := 0.45
## A unit names a passive at most this often.
const PASSIVE_EVERY_MS := 1000
const PASSIVE_COLOR := Color("ffa45c")
const FONT_SIZE := 16
const LINK := Color("8fe3ff")

var _screen: BattleScreen
var _end_turn := false
var _greyed: Array[String] = []
var _prism_until := 0
var _named: Dictionary = {} ## unit id -> ms of its last passive word
var _count_text := ""
var _count_at := Vector2.ZERO
var _prism_text := ""
var _links: Array[Vector2] = []


static func of(screen: BattleScreen) -> LegendShow:
	var found := screen.get_node_or_null("LegendShow") as LegendShow
	if found == null:
		found = LegendShow.new()
		found.name = "LegendShow"
		found._screen = screen
		found.mouse_filter = Control.MOUSE_FILTER_IGNORE
		found.set_anchors_preset(Control.PRESET_FULL_RECT)
		found.z_index = 4
		screen.add_child(found)
	return found


## "Army: 5 will rise"; "" while its card is not looked at.
func count_text() -> String:
	return _count_text


## "2 turns" beside the Mult; "" without Prism Night.
func prism_text() -> String:
	return _prism_text


## Where the link marks of Shared Fate stand: the hero's, then David's.
func links() -> Array[Vector2]:
	return _links


## A card was cast.
func on_spell(event: Dictionary) -> void:
	var card := CardDB.get_card(StringName(event.get("card_id", "")))
	if card == null:
		return
	if LegendCards.is_kind(card, LegendEffect.Kind.STOLEN_HOUR):
		_play(LegendFx.Kind.STOLEN_HOUR, [size / 2.0 - Vector2(0, 80)])
	elif LegendCards.is_kind(card, LegendEffect.Kind.DEJA_VU):
		_play(LegendFx.Kind.DEJA_VU, [Vector2(size.x / 2.0, size.y - 110.0)])
	elif LegendCards.is_kind(card, LegendEffect.Kind.ARMY):
		var feet: Array = []
		for unit in _screen.sim.living(BattleSim.Team.PLAYER):
			feet.append(_screen._stage._token_center(unit.id))
		_play(LegendFx.Kind.ARMY, feet)


## `recall_cards` (Déjà Vu) and `end_turn_request` (Stolen Hour): the deck moves the cards.
func on_deck(event: Dictionary) -> void:
	var ending: bool = event["type"] == "end_turn_request"
	if ending:
		_screen._hand_view.toss(_screen.deck.hand)
	var before := _screen.deck.hand.duplicate()
	_screen.deck.wisp_event(event)
	_screen._refresh_hand()
	if ending:
		_end_turn = true # Once the card that asked is put away and nothing else is on screen.
	else:
		_screen._hand_view.deal(_screen.deck.hand.filter(func(c: CardInstance) -> bool: return not before.has(c)))


func on_event(event: Dictionary, with_shots: bool) -> void:
	match event["type"]:
		"prism_night":
			_prism_until = event["until"]
			if _prism_until > 0 and with_shots:
				_play(LegendFx.Kind.PRISM_NIGHT, [_prism_at() + Vector2(60, -60)])
		"reckoning":
			if with_shots:
				_play(LegendFx.Kind.RECKONING, (event["targets"] as Array).map(_screen._stage._token_center))
		"shared_fate":
			if with_shots and event["target"] != "":
				_play(LegendFx.Kind.SHARED_FATE,
					[_screen._stage._token_center(event["target"]), _screen._stage._token_center("player")])
		"passive":
			if with_shots:
				_say_passive(event)


func _say_passive(event: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	var id: String = event["unit"]
	if now - int(_named.get(id, -PASSIVE_EVERY_MS)) < PASSIVE_EVERY_MS:
		return
	var rows := PassiveLines.rows([StringName(event["id"])])
	if rows.is_empty():
		return
	_named[id] = now
	_screen._stage._float_note(id, rows[0]["name"], PASSIVE_COLOR)


func _play(kind: int, points: Array) -> void:
	var fx := LegendFx.new()
	fx.setup(kind, points)
	_screen._fx.add_child(fx)


func _process(_delta: float) -> void:
	refresh()


func refresh() -> void:
	var sim := _screen.sim
	var fighting := sim != null and _screen.phase == BattleScreen.Phase.FIGHT
	if _end_turn and (not fighting or not sim.planning or not _screen._busy()):
		_end_turn = false
		if fighting:
			_screen.end_turn()
	_grey(fighting and sim.legends.stolen.running)
	_prism_text = ""
	if fighting and sim.legends.prism.active(sim) and _screen._mult_view.visible:
		var left := _prism_until - sim.turn + 1
		_prism_text = "%d turn%s" % [left, "" if left == 1 else "s"]
	_links.clear()
	var hero := sim.legends.shared.hero(sim) if fighting else null
	if hero != null and _screen._tokens.has(hero.id):
		_links.append(_screen._tokens[hero.id].over_bars() + Vector2(34, 4))
		_links.append(_screen._you_bar.twin.chest() + Vector2(30, -34))
	_count()
	queue_redraw()


## Army of the Fallen says how many rise while its card is hovered or held.
func _count() -> void:
	_count_text = ""
	var sim := _screen.sim
	if sim == null or _screen.phase != BattleScreen.Phase.FIGHT or not sim.planning or _screen._busy():
		return
	var card: CardInstance = _screen._aim.card if _screen._aim.active() else null
	if card == null and not _screen._aim.active() and _screen._hand_view.is_visible_in_tree():
		var view := _screen._hand_view.hovered_card()
		card = view.instance if view != null else null
	if card == null or not LegendCards.is_kind(card.data, LegendEffect.Kind.ARMY):
		return
	_count_text = "%d will rise" % sim.legends.army.count(sim)
	var shown := _screen._hand_view.card_of(card)
	_count_at = shown.global_position + Vector2(shown.size.x * shown.scale.x / 2.0, -4.0) if shown != null \
		else _screen._you_bar.twin.chest() - Vector2(0, 112)


## Right of the round socket of the Mult, over the enemy tiles.
func _prism_at() -> Vector2:
	var socket: Control = _screen._mult_view.get_node("Last")
	return Vector2(socket.get_global_rect().end.x + 10.0, socket.global_position.y + 14.0)


func _grey(on: bool) -> void:
	if on:
		for unit in _screen.sim.living(BattleSim.Team.ENEMY):
			var token: UnitToken = _screen._tokens.get(unit.id)
			if token != null and not StolenHour.never_misses_turn(unit):
				token.modulate = Color(STOLEN_GREY, STOLEN_GREY, STOLEN_GREY * 1.15, token.modulate.a)
				if not _greyed.has(unit.id):
					_greyed.append(unit.id)
		return
	for id in _greyed:
		var token: UnitToken = _screen._tokens.get(id)
		if token != null:
			token.modulate = Color(1, 1, 1, token.modulate.a)
	_greyed.clear()


func _draw() -> void:
	for at in _links:
		for side: float in [-4.0, 4.0]:
			draw_arc(at + Vector2(side, 0), 6.0, 0.0, TAU, 16, UiKit.OUTLINE, 4.0)
			draw_arc(at + Vector2(side, 0), 6.0, 0.0, TAU, 16, LINK, 2.0)
	if _prism_text != "":
		var at := _prism_at()
		var middle := at + Vector2(18, 20)
		for i in LegendFx.RAINBOW.size():
			draw_arc(middle, 17.0 - i * 2.5, PI, TAU, 20, LegendFx.RAINBOW[i], 2.5)
		_box(at + Vector2(42, 2), "Prism: %s" % _prism_text, Color.WHITE)
	if _count_text != "":
		var font := UiKit.heading_font()
		var width := font.get_string_size(_count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + 14.0
		_box(Vector2(clampf(_count_at.x - width / 2.0, 4.0, size.x - width - 4.0), _count_at.y - 22.0), _count_text, UiKit.GOLD)


func _box(at: Vector2, text: String, color: Color) -> void:
	var font := UiKit.heading_font()
	var width := ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x) + 14.0
	var box := Rect2(at.round(), Vector2(width, 22))
	draw_rect(box, Color(0.02, 0.05, 0.06, 0.94))
	draw_rect(box.grow(-1.0), color, false, 2.0)
	draw_string(font, box.position + Vector2(7, 16), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)
