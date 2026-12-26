class_name VictoryPanel
extends Control
## The screen at the end of a fight, over the dimmed battlefield: the three results, a window
## with the tabs Damage, Defense and Sources (Q/E or click), and one button that takes the
## gold. Portraits, icons, bars and numbers; the words are in tooltips.
##
## Notes (newer than the VictoryPanel lines in scripts/ui/CLAUDE.md): results on top, one window
## with the tabs Damage, Defense and Sources (Q/E or click; TeamScreen.tab_button / style_tab),
## OK below. Entries size by their count (LAYOUTS, up to a full board and You, no scrolling).
## Defense: "shield" and "healing" are what a unit gave, the bar is `blocked` + HP lost.
## Sources: "What worked" and "What didn't" (VictoryJudge).

## The player pressed OK (emitted once).
signal confirmed

enum Tab { DAMAGE, DEFENSE, SOURCES }

const TAB_NAMES: Array[String] = ["Damage", "Defense", "Sources"]
## The window on the 1280x720 stage (the same on every tab) and the room inside its frame.
const WINDOW := Rect2(60, 184, 1160, 464)
const CONTENT := Rect2(24, 14, 1112, 414)
## Above the smoke and light of BattleFx, below the popups.
const Z := 55
const COIN_SECONDS := 0.4
## Where the coin of the run header is, for the flying coins.
const HEADER_COIN := Vector2(130, 12)
const COIN_GAP := 0.06
## Seconds each of the three results counts up.
const COUNT_SECONDS := 0.45
## A fight won within this time was overkill: flames on the damage. About the fastest
## quarter of the fights of each kind.
const OVERKILL_SECONDS := {EncounterData.Kind.NORMAL: 7.0, EncounterData.Kind.ELITE: 11.0, EncounterData.Kind.BOSS: 14.0}
## The results in the order they count: node name, SaveManager record key, tooltip.
const RESULTS: Array = [["ResultDamage", "damage", "Total damage of your team"],
	["ResultMult", "mult", "Highest Mult"], ["ResultGold", "gold", "Gold won"]]
var _won: bool = false
var _gold: int = 0
var _interest: int = 0
## Fast win gold (RunState.fast_gold), paid on top like the interest.
var _fast: int = 0
var _button: Button
var _collecting: bool = false
var _done: bool = false
var _values: Array[int] = [0, 0, 0]
var _records: Array[bool] = [false, false, false]
var _boxes: Array[PanelContainer] = []
var _numbers: Array[Label] = []
var _tags: Array[Label] = []
var _flames: PixelFlames
var _seconds: float = 0.0
## How many results have finished counting.
var _landed: int = 0
var _count: Tween
var tab: Tab = Tab.DAMAGE
var _team: Array[Dictionary] = []
var _sources: Array[Dictionary] = []
var _enemy_elements: Array = []
var _library: ContentLibrary
var _tabs: Array[Button] = []
var _body: Control
## The bars fill slower when the screen opens than after a tab switch.
var _switched: bool = false


## `gold` is what the fight pays, 0 for a lost one. `enemy_elements` is used to show what
## resisted a source, `mult` is the highest Mult (`mult_rows` = TeamMult.rows()), `kind` sets what counts as overkill,
## `interest` is paid on top of `gold` and shown apart.
func setup(won: bool, seconds: float, gold: int, team: Array[Dictionary], sources: Array[Dictionary],
		enemy_elements: Array, library: ContentLibrary, mult: float = 1.0,
		kind: EncounterData.Kind = EncounterData.Kind.NORMAL, interest: int = 0, mult_rows: Array = []) -> VictoryPanel:
	_won = won
	_gold = gold
	_interest = interest if won else 0
	_seconds = seconds
	_team.assign(team.map(FightStatsPanel.in_hp))
	_sources = sources
	_enemy_elements = enemy_elements
	_library = library
	var damage := 0
	for entry in team:
		damage += int(entry["damage"])
	_values = [damage, roundi(mult * 100.0), gold] # The Mult in hundredths.
	if won:
		for i in RESULTS.size():
			_records[i] = SaveManager.beat_record(RESULTS[i][1], _values[i])
	z_index = Z
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.05, 0.06, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(1280, 720)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(stage)

	var top := _band(stage, 4, 48, 16)
	var title := UiKit.title("Victory!" if won else "Defeat")
	title.name = "Title"
	if not won:
		title.add_theme_color_override("font_color", Color("ff8a7a"))
	top.add_child(title)
	var time := UiKit.label("%.1f s" % seconds, 16, UiKit.MUTED)
	time.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(time)

	var results := _build_results()
	results.position = Vector2(0, 54)
	results.size = Vector2(1280, 60)
	stage.add_child(results)
	if not mult_rows.is_empty():
		_boxes[1].tooltip_text = "Highest " + MultView.breakdown(mult, mult_rows)
	if is_overkill(won, seconds, kind):
		_add_flames()

	_build_window(stage)

	var bottom := _band(stage, 656, 56, 0)
	_button = UiKit.primary_button("  +%d      OK  " % (gold + _interest) if won else "OK", confirm, 260)
	_button.name = "Ok"
	_button.custom_minimum_size.y = 56
	_button.add_theme_font_size_override("font_size", 26)
	_button.focus_mode = Control.FOCUS_NONE
	if won:
		UiKit.button_icon(_button, "coin", 22)
		_button.tooltip_text = "Take the gold"
	bottom.add_child(_button)
	show_tab(Tab.DAMAGE)
	_switched = true
	return self


## The line under the results about the fast win gold: what `turns` earned (`bonus`), or with
## nothing the most turns that still pay (`within`). Counted in the total of the button.
func show_fast_win(turns: int, bonus: int, within: int) -> void:
	if not _won:
		return
	_fast = bonus
	var line := _band(_button.get_parent().get_parent() as Control, 115, 24, 6)
	line.name = "FastWin"
	var said := "Fast win: %d turn%s  +%d gold" % [turns, "" if turns == 1 else "s", bonus] if bonus > 0 \
			else "Win within %d turn%s for extra gold" % [within, "" if within == 1 else "s"]
	var words := UiKit.heading(said, 17, UiKit.BETTER if bonus > 0 else UiKit.MUTED)
	words.name = "Value"
	words.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	words.add_theme_constant_override("outline_size", 5)
	line.add_child(words)
	_button.text = "  +%d      OK  " % (_gold + _interest + _fast)


## Beside the fast win line: the items stolen in the fight (Sticky Fingers), already in your bag.
func show_stolen(items: Array[CardData]) -> void:
	var line := find_child("FastWin", true, false) as HBoxContainer
	if items.is_empty() or line == null:
		return
	var names := items.map(func(item: CardData) -> String: return item.display_name)
	var words := UiKit.heading("   Stolen: %s" % ", ".join(names), 17, UiKit.GOLD)
	words.name = "Stolen"
	words.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	words.add_theme_constant_override("outline_size", 5)
	line.add_child(words)


## The tooltip of the gold result: what the won gold is made of. `rows` = BattleSim.gold_rows().
func show_gold_parts(rows: Array[Dictionary]) -> void:
	var earned := 0
	var heroes: PackedStringArray = []
	var shared := {GoldRules.RECIPE: 0, GoldRules.CARD: 0, GoldRules.RELIC: 0}
	for row in rows:
		var kind: StringName = row["kind"]
		var amount: int = row["amount"]
		earned += amount
		if shared.has(kind):
			shared[kind] += amount
		elif kind == GoldRules.BENCH:
			heroes.append("Bench (%s): %d" % [row["name"], amount])
		else:
			heroes.append("%s (%s): %d" % ["Bounty" if kind == GoldRules.KILL else "Plunder", _hero_name(row["unit"]), amount])
	var lines: PackedStringArray = [String(RESULTS[2][2]), "Fight reward: %d" % (_gold - earned)]
	lines.append_array(heroes)
	for part: Array in [[GoldRules.RECIPE, "Recipes"], [GoldRules.CARD, "Cards"], [GoldRules.RELIC, "Relics"]]:
		if shared[part[0]] > 0:
			lines.append("%s: %d" % [part[1], shared[part[0]]])
	if _interest > 0:
		lines.append("Interest: %d" % _interest)
	if _fast > 0:
		lines.append("Fast win: %d" % _fast)
	_boxes[2].tooltip_text = "\n".join(lines)


func _hero_name(unit_id: String) -> String:
	for entry in _team:
		if (entry["unit"] as BattleUnit).id == unit_id:
			return entry["name"]
	return "Hero"


## A centered line across the stage.
func _band(stage: Control, y: float, height: float, separation: int) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", separation)
	line.position = Vector2(0, y)
	line.size = Vector2(1280, height)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(line)
	return line


## The tabs with Q and E beside them, and the framed window under them.
func _build_window(stage: Control) -> void:
	var window := Control.new()
	window.name = "Window"
	window.position = WINDOW.position
	window.size = WINDOW.size
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(window)
	var frame := TeamScreen.frame("frame_large_brass", WINDOW.size, 30, 1)
	frame.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	frame.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	window.add_child(frame)
	_body = Control.new()
	_body.name = "Body"
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.add_child(_body)
	var left := 640.0 - (TAB_NAMES.size() * 228.0 - 8.0) / 2.0
	for i in TAB_NAMES.size():
		var b := TeamScreen.tab_button(TAB_NAMES[i])
		b.pressed.connect(show_tab.bind(i))
		stage.add_child(b)
		_tabs.append(b)
	for key: Array in [["Q", -1, left - 50.0, "PrevTab"], ["E", 1, left + TAB_NAMES.size() * 228.0 + 6.0, "NextTab"]]:
		var b := UiKit.button(key[0], turn.bind(key[1]), 36)
		b.name = key[3]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(36, 36)
		b.position = Vector2(key[2], WINDOW.position.y - 44.0)
		stage.add_child(b)


func turn(way: int) -> void:
	show_tab(wrapi(tab + way, 0, TAB_NAMES.size()) as Tab)


func show_tab(which: Tab) -> void:
	tab = which
	var left := 640.0 - (TAB_NAMES.size() * 228.0 - 8.0) / 2.0
	for i in _tabs.size():
		TeamScreen.style_tab(_tabs[i], left + i * 228.0, WINDOW.position.y + 2.0, i == tab)
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	match tab:
		Tab.DAMAGE:
			VictoryTeamTabs.build_damage(self)
		Tab.DEFENSE:
			VictoryTeamTabs.build_defense(self)
		Tab.SOURCES:
			VictorySourcesTab.build(self)


func _ready() -> void:
	get_viewport().gui_release_focus() # So Enter and Space reach this screen.
	if not _won:
		Sfx.play("lose")
	elif not MusicPlayer.play_win():
		Sfx.play("win") # Music is off, so the short sound takes over.
	_count = create_tween()
	for i in RESULTS.size():
		_count.tween_method(_show_value.bind(i), 0.0, 1.0, COUNT_SECONDS)
		_count.tween_callback(_land)


## A click during the count only finishes it; on a tab it also switches.
func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and counting():
		var at := click.position
		if not _tabs.any(func(b: Button) -> bool: return b.get_global_rect().has_point(at)):
			get_viewport().set_input_as_handled()
		finish_count()


func counting() -> bool:
	return _landed < RESULTS.size()


func finish_count() -> void:
	if _count != null:
		_count.kill()
	while counting():
		_land()


static func is_overkill(won: bool, seconds: float, kind: EncounterData.Kind) -> bool:
	return won and seconds <= float(OVERKILL_SECONDS[kind])


func _show_value(share: float, index: int) -> void:
	var text := _text_of(index, roundi(_values[index] * share))
	if _numbers[index].text == text:
		return
	_numbers[index].text = text
	Sfx.play("count", 0.8 + 0.8 * share)


static func _text_of(index: int, value: int) -> String:
	return MultView.text_of(value / 100.0) if RESULTS[index][1] == "mult" else str(value)


## The next result has its final number: a pop, and what it earned.
func _land() -> void:
	var index := _landed
	_landed += 1
	_numbers[index].text = _text_of(index, _values[index])
	var box := _boxes[index]
	box.pivot_offset = box.size / 2.0
	box.scale = Vector2.ONE * 1.12
	box.create_tween().tween_property(box, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _records[index]:
		_tags[index].visible = true
		Sfx.play("record")
	if index == 0 and _flames != null:
		_flames.visible = true
		Sfx.play("flames")


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		get_viewport().set_input_as_handled()
		confirm()
	elif key.keycode in [KEY_Q, KEY_E]:
		get_viewport().set_input_as_handled()
		turn(-1 if key.keycode == KEY_Q else 1)


## The first press takes the gold (coins fly to the header), a second one skips the flight.
func confirm() -> void:
	if _done:
		return
	if counting():
		finish_count() # This press does not take the gold yet.
		return
	if _collecting or not _won or _gold + _interest + _fast <= 0:
		_finish()
		return
	_collecting = true
	var from := _button.global_position + Vector2(40, 18)
	var flight := create_tween().set_parallel()
	for i in 6:
		var coin := UiKit.icon("coin")
		coin.position = from
		coin.size = Vector2(22, 22)
		add_child(coin)
		flight.tween_property(coin, "position", HEADER_COIN, COIN_SECONDS).set_delay(i * COIN_GAP) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		flight.tween_callback(func() -> void: Sfx.play("coin", 1.0 + 0.08 * i)).set_delay(i * COIN_GAP)
	flight.chain().tween_callback(_finish)


func _finish() -> void:
	if _done:
		return
	_done = true
	_button.disabled = true
	confirmed.emit()


# ---------------------------------------------------------------- building

func _build_results() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Results"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	for i in RESULTS.size():
		var box := PanelContainer.new()
		box.name = RESULTS[i][0]
		var style := UiKit.panel_style(Color(UiKit.PANEL, 0.97))
		style.set_content_margin_all(6)
		box.add_theme_stylebox_override("panel", style)
		box.custom_minimum_size = Vector2(250, 60)
		box.tooltip_text = RESULTS[i][2]
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 10)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(line)
		if RESULTS[i][1] != "mult":
			line.add_child(VictoryWidgets.picture(UiKit.icon_texture("sword" if i == 0 else "coin"), 22))
		var number := UiKit.label(_text_of(i, 0), 40, UiKit.GOLD)
		number.name = "Number"
		number.add_theme_font_override("font", UiKit.title_font())
		number.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
		number.add_theme_constant_override("outline_size", 10 if i == 0 else 6)
		line.add_child(number)
		if RESULTS[i][1] == "gold" and _interest > 0:
			line.add_child(_interest_mark())
		var tag := UiKit.heading("New best!", 15)
		tag.name = "NewBest"
		tag.add_theme_color_override("font_color", UiKit.GLOW)
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tag.visible = false
		line.add_child(tag)
		row.add_child(box)
		_boxes.append(box)
		_numbers.append(number)
		_tags.append(tag)
	return row


## The interest beside the won gold: "+n" and a coin.
func _interest_mark() -> HBoxContainer:
	var mark := VictoryWidgets.row(UiKit.interest_rule())
	mark.name = "Interest"
	mark.add_theme_constant_override("separation", 3)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var value := UiKit.heading("+%d" % _interest, 20, UiKit.BETTER)
	value.name = "Value"
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.add_child(value)
	mark.add_child(UiKit.icon("coin", 16))
	return mark


## Fire behind the damage number; it lights up when the number has counted.
func _add_flames() -> void:
	var number := _numbers[0]
	_flames = PixelFlames.new(Vector2(136, 92))
	_flames.name = "Flames"
	_flames.show_behind_parent = true
	_flames.visible = false
	number.add_child(_flames)
	number.resized.connect(func() -> void:
		_flames.position = Vector2((number.size.x - _flames.size.x) / 2.0, number.size.y - _flames.size.y + 4.0))
	_boxes[0].tooltip_text = "Overkill: won in %.1f s" % _seconds
