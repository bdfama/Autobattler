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
## Sources: "What worked" and "What didn't" (static worked / failed / pooled).

## The player pressed OK (emitted once).
signal confirmed

enum Tab { DAMAGE, DEFENSE, SOURCES }

const TAB_NAMES: Array[String] = ["Damage", "Defense", "Sources"]
## The window on the 1280x720 stage (the same on every tab) and the room inside its frame.
const WINDOW := Rect2(60, 184, 1160, 464)
const CONTENT := Rect2(24, 14, 1112, 414)
const LEGEND_Y := 428.0
## Portraits by the number of entries: [most entries, columns, portrait, row height, row gap].
## The last row holds a full board (7x5 cells) and You.
const LAYOUTS: Array = [[2, 2, 180, 192, 10], [4, 2, 140, 152, 12], [6, 2, 112, 122, 10], [8, 2, 88, 96, 6],
	[10, 2, 70, 77, 4], [15, 3, 70, 77, 4], [18, 3, 58, 63, 4], [28, 4, 48, 54, 4], [40, 5, 44, 50, 2]]
## From this portrait size an entry has a big number on a line of its own.
const BIG := 88
const COLUMN_GAP := 10
const WORKED_ROWS := 4
const FAILED_ROWS := 3
## A source did "almost nothing" below this share of the average of all sources that did
## something.
const POOR_SHARE := 0.25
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
## Sources that can be called bad when they did (almost) nothing.
const JUDGED_KINDS: Array[StringName] = [&"spell", &"skill", &"hero_skill", &"relic"]


## A gold star for the best damage dealer.
class Star extends Control:
	func _draw() -> void:
		var points := PackedVector2Array()
		for i in 10:
			var radius := 11.0 if i % 2 == 0 else 4.8
			points.append(size / 2.0 + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * radius)
		draw_colored_polygon(points, UiKit.COIN_COLOR)
		points.append(points[0])
		draw_polyline(points, UiKit.OUTLINE, 1.5)


## A red cross over the portrait of a fallen hero.
class Cross extends Control:
	func _draw() -> void:
		for ends: Array in [[Vector2(2, 2), Vector2(12, 12)], [Vector2(12, 2), Vector2(2, 12)]]:
			draw_line(ends[0], ends[1], UiKit.OUTLINE, 6.0)
			draw_line(ends[0], ends[1], Color("ff6b6b"), 3.0)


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
		_button.icon = UiKit.icon_texture("coin")
		_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
			_build_damage()
		Tab.DEFENSE:
			_build_defense()
		Tab.SOURCES:
			_build_sources()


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


# ---------------------------------------------------------------- judging (no nodes)

static func total(row: Dictionary) -> int:
	return int(row["damage"]) + int(row["healing"]) + int(row["shield"])


## One row for all basic attacks and one per reaction, whoever did them: a row per hero
## would only repeat the team list.
static func pooled(rows: Array[Dictionary]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var shared: Dictionary = {}
	for row in rows:
		if row["kind"] not in [&"attack", &"reaction"]:
			result.append(row)
			continue
		var key := "%s|%s" % [row["kind"], row["id"] if row["kind"] == &"reaction" else &""]
		if not shared.has(key):
			var first := row.duplicate()
			first["by_type"] = row["by_type"].duplicate()
			if row["kind"] == &"attack":
				first["name"] = "Basic attacks"
			shared[key] = first
			result.append(first)
			continue
		var into: Dictionary = shared[key]
		for number: String in ["damage", "healing", "shield", "uses", "strong", "weak"]:
			into[number] += row[number]
		for type: StringName in row["by_type"]:
			into["by_type"][type] = int(into["by_type"].get(type, 0)) + int(row["by_type"][type])
	return result


## True when the effects only damage, heal or shield, so zeros mean they did nothing.
static func intends_numbers(effects: Array) -> bool:
	return not effects.is_empty() and effects.all(func(effect: Effect) -> bool:
		if effect is DamageEffect or effect is HealEffect or effect is BlockEffect:
			return true
		var status := effect as ApplyStatusEffect
		return status != null and status.status in [BattleUnit.Status.BURN, BattleUnit.Status.REGEN])


## Whether this source should have shown numbers. Buffs, debuffs, energy and draws don't.
static func should_have_numbers(row: Dictionary, library: ContentLibrary) -> bool:
	var id: StringName = row["id"]
	match row["kind"]:
		&"spell":
			var spell: CardData = library.card_or_player_skill(id)
			return spell != null and intends_numbers(spell.effects)
		&"skill":
			var skill: CardData = library.card_or_player_skill(id)
			if skill != null:
				return intends_numbers(skill.effects) or intends_numbers(skill.item_on_hit_effects) or skill.nth_attack_damage > 0
			var combo: SkillComboData = library.combos.get(id)
			return combo != null and intends_numbers(combo.effects)
		&"hero_skill":
			# A hero rotates through its skills: one that had no turn yet did nothing wrong.
			if int(row["uses"]) <= 0:
				return false
			var unit: BattleUnit = row["unit"]
			if id == &"ability":
				return intends_numbers(unit.ability_effects)
			if id == &"part_ability":
				return intends_numbers(unit.part_ability.get("effects", []))
			var index := String(id).get_slice("_", String(id).get_slice_count("_") - 1).to_int()
			if index < 0 or index >= HeroSkill.TEMPLATES.size():
				return false
			var template: Dictionary = HeroSkill.TEMPLATES[index]
			return template.has("damage") or (template.has("shield") and not template.has("buff"))
		&"relic":
			var relic := _relic(id, library)
			return relic != null and relic.effects.any(func(effect: RelicEffect) -> bool:
				var triggered := effect as TriggerRelicEffect
				return triggered != null and intends_numbers(triggered.effects))
	return false


static func _relic(id: StringName, library: ContentLibrary) -> RelicData:
	return SourceIcon.relic_of(id, library)


## Less than POOR_SHARE of the average of the sources that did something.
static func poor_limit(rows: Array[Dictionary]) -> float:
	var sum := 0
	var count := 0
	for row in rows:
		if row["kind"] != &"other" and total(row) > 0:
			sum += total(row)
			count += 1
	return POOR_SHARE * sum / maxi(count, 1)


static func is_poor(row: Dictionary, limit: float, library: ContentLibrary) -> bool:
	return row["kind"] in JUDGED_KINDS and (total(row) == 0 or total(row) < limit) and should_have_numbers(row, library)


## Most of its damage was lowered by the element wheel, and it stayed under the average.
static func is_resisted(row: Dictionary, limit: float) -> bool:
	return row["kind"] not in [&"other", &"attack"] and total(row) * POOR_SHARE < limit and int(row["damage"]) > 0 and int(row["weak"]) * 2 > int(row["damage"])


## The best sources by damage + healing + shield, without those listed as not working.
static func worked(rows: Array[Dictionary], library: ContentLibrary) -> Array[Dictionary]:
	var limit := poor_limit(rows)
	var listed := failed(rows, library).map(func(entry: Dictionary) -> Dictionary: return entry["row"])
	var best: Array[Dictionary] = []
	for row in rows:
		if total(row) > 0 and not is_poor(row, limit, library) and not listed.any(func(r: Dictionary) -> bool: return is_same(r, row)):
			best.append(row)
	best.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return total(a) > total(b))
	return best.slice(0, WORKED_ROWS)


## [{"row", "resisted"}]: first what did (almost) nothing, then what was mostly resisted.
static func failed(rows: Array[Dictionary], library: ContentLibrary) -> Array[Dictionary]:
	var limit := poor_limit(rows)
	var poor: Array[Dictionary] = []
	var resisted: Array[Dictionary] = []
	for row in rows:
		if is_poor(row, limit, library):
			poor.append(row)
		elif is_resisted(row, limit):
			resisted.append(row)
	poor.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return total(a) < total(b))
	resisted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["weak"]) > int(b["weak"]))
	var result: Array[Dictionary] = []
	for row in poor:
		result.append({"row": row, "resisted": false})
	for row in resisted:
		result.append({"row": row, "resisted": true})
	return result.slice(0, FAILED_ROWS)


## The element most of the row's elemental damage had, NEUTRAL if none.
static func main_element(row: Dictionary) -> CardData.Element:
	var element := CardData.Element.NEUTRAL
	var most := 0
	for type: StringName in FightStatsPanel.ELEMENT_TYPES:
		if int(row["by_type"].get(type, 0)) > most:
			most = int(row["by_type"][type])
			element = FightStatsPanel.ELEMENT_TYPES[type]
	return element


## The element the row attacked with: of its elemental damage, else its unit's (basic attacks).
static func attack_element(row: Dictionary) -> CardData.Element:
	var element := main_element(row)
	if element == CardData.Element.NEUTRAL and row["kind"] == &"attack":
		element = (row["unit"] as BattleUnit).element
	return element


## The enemy element that lowered this damage, NEUTRAL if unknown.
static func resisting(row: Dictionary, enemy_elements: Array, rules: GameRules) -> CardData.Element:
	var attack := attack_element(row)
	for element: int in enemy_elements:
		if BattleSim.element_factor(rules, attack, element) < 1.0:
			return element as CardData.Element
	return CardData.Element.NEUTRAL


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
			line.add_child(_picture(UiKit.icon_texture("sword" if i == 0 else "coin"), 22))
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
	var mark := _row(UiKit.interest_rule())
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



# ---------------------------------------------------------------- damage and defense

func _build_damage() -> void:
	var most := 1
	var types := {}
	for entry in _team:
		most = maxi(most, entry["damage"])
		types.merge(entry["by_type"])
	var order := _ranked(func(entry: Dictionary) -> int: return entry["damage"])
	var layout := _layout(order.size())
	for i in order.size():
		var entry := order[i]
		var parts := FightStatsPanel.segments(entry["by_type"])
		var tip := "%s\nDamage %d, kills %d" % [entry["name"], entry["damage"], entry["kills"]]
		for part in parts:
			tip += "\n%s: %d" % [FightStatsPanel.type_name(part["type"]), part["value"]]
		var best: bool = i == 0 and entry["damage"] > 0
		var column := _entry("Team%d" % i, entry, i, layout, best, tip)
		var side: int = layout[2]
		var line := _line(8)
		column.add_child(line)
		var kills := UiKit.label("%d %s" % [entry["kills"], "kill" if entry["kills"] == 1 else "kills"], 15, UiKit.MUTED)
		kills.name = "Kills"
		kills.size_flags_vertical = Control.SIZE_SHRINK_END if side >= BIG else Control.SIZE_SHRINK_CENTER
		kills.modulate.a = 1.0 if entry["kills"] > 0 else 0.4
		var number := _number(entry["damage"], _number_size(side))
		if side >= BIG:
			line.add_child(number)
			var room := Control.new()
			room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			room.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_child(room)
			line.add_child(kills)
			column.move_child(_name_of(entry, column, side), 0)
		else:
			line.add_child(_name_of(entry, null, side, column.size.x - (130 if side >= 58 else 56)))
			if side >= 58:
				line.add_child(kills)
			else:
				kills.free()
			line.add_child(number)
		column.add_child(_bar(parts, most, _bar_height(side), i))
	var legend := _legend()
	for part in FightStatsPanel.segments(types):
		legend.add_child(FightStatsPanel.legend_entry(part["type"]))


func _build_defense() -> void:
	var most := 1
	for entry in _team:
		most = maxi(most, entry["taken"])
	var order := _ranked(_defended)
	var layout := _layout(order.size())
	for i in order.size():
		var entry := order[i]
		var blocked := mini(entry["blocked"], entry["taken"])
		var lost: int = entry["taken"] - blocked
		var tips: Array[String] = ["Damage taken: %d\nBlock absorbed %d, HP lost %d" % [entry["taken"], blocked, lost],
			"Block given: %d" % entry["shield"], "Healing done: %d" % entry["healing"]]
		var column := _entry("Defense%d" % i, entry, i, layout, i == 0 and _defended(entry) > 0,
			"%s\n%s" % [entry["name"], "\n".join(tips)])
		var side: int = layout[2]
		column.add_child(_name_of(entry, null, side, column.size.x))
		var line := _line(16 if side >= BIG else 6)
		column.add_child(line)
		var values: Array = [["Taken", "heart", entry["taken"]], ["Block", "block", entry["shield"]],
			["Healed", "heal", entry["healing"]]]
		for v in values.size():
			var stat := UiKit.stat(values[v][1], str(values[v][2]), _value_size(side), UiKit.INK, tips[v])
			if side < BIG:
				var picture := stat.get_child(0) as TextureRect
				picture.texture = UiKit.icon_texture(values[v][1], 16)
				picture.custom_minimum_size = Vector2(16, 16)
				stat.add_theme_constant_override("separation", 3)
				stat.custom_minimum_size.x = 44
			else:
				stat.custom_minimum_size.x = 92
			stat.name = values[v][0]
			if values[v][2] == 0:
				stat.modulate.a = 0.35
			line.add_child(stat)
		var parts: Array[Dictionary] = [{"type": &"block", "value": blocked}, {"type": &"hp", "value": lost}]
		column.add_child(_bar(parts, most, _bar_height(side), i))
	var legend := _legend()
	for swatch: Array in [[&"block", "Absorbed", "Damage taken that block absorbed"],
			[&"hp", "HP lost", "Damage taken that cost HP"]]:
		var entry := _line(6)
		entry.tooltip_text = swatch[2]
		entry.mouse_filter = Control.MOUSE_FILTER_PASS
		var color := ColorRect.new()
		color.color = FightStatsPanel.type_color(swatch[0])
		color.custom_minimum_size = Vector2(14, 14)
		color.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		color.mouse_filter = Control.MOUSE_FILTER_IGNORE
		entry.add_child(color)
		entry.add_child(UiKit.label(swatch[1], 15, UiKit.MUTED))
		legend.add_child(entry)


static func _defended(entry: Dictionary) -> int:
	return int(entry["taken"]) + int(entry["shield"]) + int(entry["healing"])


## The team, the highest `score` first; equals keep their order.
func _ranked(score: Callable) -> Array[Dictionary]:
	var order := range(_team.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var first: int = score.call(_team[a])
		var second: int = score.call(_team[b])
		return first > second or (first == second and a < b))
	var result: Array[Dictionary] = []
	for i: int in order:
		result.append(_team[i])
	return result


static func _layout(count: int) -> Array:
	for layout: Array in LAYOUTS:
		if count <= int(layout[0]):
			return layout
	return LAYOUTS.back()


static func _number_size(side: int) -> int:
	if side >= 140:
		return 52
	if side >= 112:
		return 44
	return 34 if side >= BIG else (26 if side >= 70 else 20)


static func _value_size(side: int) -> int:
	if side >= 140:
		return 30
	if side >= 112:
		return 26
	return 22 if side >= BIG else 15


static func _bar_height(side: int) -> float:
	if side >= 140:
		return 22.0
	return 18.0 if side >= BIG else (8.0 if side >= 58 else 5.0)


## One hero or You: a panel with the framed portrait; returns the column beside it.
func _entry(node_name: String, entry: Dictionary, index: int, layout: Array, best: bool, tip: String) -> VBoxContainer:
	var columns: int = layout[1]
	var side: int = layout[2]
	var height: int = layout[3]
	var gap: int = layout[4]
	var rows := ceili(_team.size() / float(columns))
	var width := floorf((CONTENT.size.x - (columns - 1) * COLUMN_GAP) / columns)
	var top := CONTENT.position.y + floorf((CONTENT.size.y - rows * height - (rows - 1) * gap) / 2.0)
	var panel := Panel.new()
	panel.name = node_name
	panel.position = Vector2(CONTENT.position.x + (index % columns) * (width + COLUMN_GAP),
		top + floori(index / float(columns)) * (height + gap))
	panel.size = Vector2(width, height)
	panel.tooltip_text = tip
	var fallen := _is_fallen(entry)
	if fallen:
		panel.tooltip_text += "\nFallen: back to the bench"
	panel.add_theme_stylebox_override("panel", _card_style(best))
	_body.add_child(panel)
	var inset := floorf((height - side) / 2.0)
	var portrait := _portrait(entry["unit"], side, best, fallen)
	portrait.position = Vector2(inset, inset)
	panel.add_child(portrait)
	if best:
		var star := Star.new()
		star.name = "Best"
		star.size = Vector2(24, 24)
		star.position = portrait.position - Vector2(7, 7)
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(star)
	var column := VBoxContainer.new()
	column.name = "Info"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 6 if side >= 112 else (2 if side >= 70 else (0 if side >= 58 else -2)))
	column.position = Vector2(inset + side + (16 if side >= BIG else 8), 0)
	column.size = Vector2(width - column.position.x - (16 if side >= BIG else 8), height)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(column)
	return column


static func _card_style(best: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("2f2418", 0.92) if best else Color(0.05, 0.09, 0.11, 0.75)
	style.border_color = Color("f0cf8e") if best else Color("5d4a31")
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	return style


static func _is_fallen(entry: Dictionary) -> bool:
	return not entry["alive"] and not (entry["unit"] as BattleUnit).is_commander


## The name, on a line of `width` or added to `column` over its full width.
func _name_of(entry: Dictionary, column: VBoxContainer, side: int, width: float = 0.0) -> Label:
	var color := UiKit.MUTED.darkened(0.15) if _is_fallen(entry) else (UiKit.INK if side < BIG else UiKit.GOLD)
	var label := _name_label(entry["name"], color, 22 if side >= 140 else (18 if side >= BIG else 15))
	label.name = "Name"
	if column != null:
		width = column.size.x
		column.add_child(label)
	UiKit.fit_label(label, width, 11)
	return label


## The framed portrait with level badge; greyed with a red cross when fallen.
func _portrait(unit: BattleUnit, side: int, best: bool, fallen: bool, badges: bool = true) -> Control:
	var box := Control.new()
	box.name = "Portrait"
	box.custom_minimum_size = Vector2(side, side)
	box.size = box.custom_minimum_size
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var factor := 2 if side >= 80 else 1
	var face := Control.new()
	face.size = box.size
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(face)
	face.add_child(TeamScreen.frame("frame_small_hot" if best else "frame_small_dim", box.size, 20, factor))
	var inset := 9.0 if factor == 2 else 5.0
	var inner := Control.new()
	inner.position = Vector2.ONE * inset
	inner.size = Vector2.ONE * (side - inset * 2.0)
	inner.clip_contents = true
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(inner)
	var portrait := PortraitView.create_player(inner.size) if unit.is_commander else PortraitView.create(unit.data, inner.size,
		unit.card.origin if unit.card != null else CardInstance.Origin.NONE, UnitSprite.merged_look(unit.card))
	# Your figure is small pixel art: it may run off the bottom, so it is drawn a size up.
	var player := TeamScreen.player_picture(Rect2(Vector2.ZERO, inner.size * (1.5 if side < 112 else 1.3)), true) if unit.is_commander and portrait == null else null
	if player != null:
		player.position = Vector2((inner.size.x - player.size.x) / 2.0, maxf((inner.size.y - player.size.y) / 2.0, 0.0)).round()
		inner.add_child(player)
	elif portrait != null:
		inner.add_child(portrait)
	else:
		var disc: Control = PieceIcon.make_you_picture(inner.size.x) if unit.is_commander \
			else PieceIcon.make_picture(unit.card.data if unit.card != null else null, inner.size.x,
				UnitSprite.merged_look(unit.card), unit.level)
		inner.add_child(disc)
	if fallen:
		face.modulate = Color(0.4, 0.4, 0.42)
		var cross := Cross.new()
		cross.name = "Fallen"
		cross.scale = Vector2.ONE * maxf(side / 56.0, 1.0)
		cross.position = Vector2(side - 14.0 * cross.scale.x - 3.0, 3.0)
		cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(cross)
	if badges and not unit.is_commander:
		var badge := 24.0 if side >= BIG else (17.0 if side >= 58 else 14.0)
		var back := ColorRect.new()
		back.name = "LevelBadge"
		back.color = UiKit.BUTTON
		back.size = Vector2(badge, badge)
		back.position = box.size - back.size - Vector2(2, 2)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(back)
		var level := UiKit.small_label(str(unit.level), 17 if side >= BIG else (12 if side >= 58 else 10), UiKit.INK)
		level.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		level.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.add_child(level)
		if side >= BIG and unit.card != null and unit.card.origin != CardInstance.Origin.NONE:
			var origin := UiKit.origin_badge(unit.card.origin)
			origin.position = Vector2(2, side - origin.size.y - 2)
			box.add_child(origin)
	return box


func _line(separation: int) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", separation)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


## The centered line at the bottom of the window.
func _legend() -> HBoxContainer:
	var legend := _line(22)
	legend.name = "Legend"
	legend.alignment = BoxContainer.ALIGNMENT_CENTER
	legend.position = Vector2(CONTENT.position.x, LEGEND_Y)
	legend.size = Vector2(CONTENT.size.x, 22)
	_body.add_child(legend)
	return legend


# ---------------------------------------------------------------- sources

func _build_sources() -> void:
	var sources := pooled(_sources)
	var best := worked(sources, _library)
	var bad := failed(sources, _library)
	var most := 1
	for row in best:
		most = maxi(most, total(row))
	var width := floorf((CONTENT.size.x - 24.0) / 2.0)
	var columns: Array[VBoxContainer] = []
	for i in 2:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 10)
		column.position = CONTENT.position + Vector2(i * (width + 24.0), 2)
		column.size = Vector2(width, CONTENT.size.y)
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_body.add_child(column)
		column.add_child(_section("up" if i == 0 else "down", "What worked" if i == 0 else "What didn't"))
		columns.append(column)
	var rule := ColorRect.new()
	rule.color = Color("5d4a31")
	rule.position = CONTENT.position + Vector2(width + 11.0, 8)
	rule.size = Vector2(2, CONTENT.size.y - 16.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(rule)
	var types := {}
	for i in best.size():
		var made := _source_row(best[i], most, i, _library)
		made.name = "Worked%d" % i
		columns[0].add_child(_source_card(made, i == 0))
		_note_types(types, best[i])
	for i in bad.size():
		var made := _source_row(bad[i]["row"], most, i, _library)
		made.name = "Failed%d" % i
		if bad[i]["resisted"]:
			_add_resisted(made, bad[i]["row"], _enemy_elements, _library)
		columns[1].add_child(_source_card(made, false))
		_note_types(types, bad[i]["row"])
	for i in 2:
		if (best if i == 0 else bad).is_empty():
			var none := UiKit.label("Nothing", 18, UiKit.MUTED.darkened(0.2))
			none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			none.custom_minimum_size.y = 76
			none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			columns[i].add_child(none)
	var legend := _legend()
	for part in FightStatsPanel.segments(types):
		legend.add_child(FightStatsPanel.legend_entry(part["type"]))
	for type: StringName in [&"heal", &"block"]:
		if types.has(type):
			legend.add_child(FightStatsPanel.legend_entry(type))


func _note_types(types: Dictionary, row: Dictionary) -> void:
	types.merge(row["by_type"])
	if row["healing"] > 0:
		types[&"heal"] = true
	if row["shield"] > 0:
		types[&"block"] = true


func _source_card(row: Control, best: bool) -> PanelContainer:
	var card := PanelContainer.new()
	var style := _card_style(best)
	style.set_content_margin_all(8)
	style.content_margin_left = 12
	style.content_margin_right = 12
	card.add_theme_stylebox_override("panel", style)
	card.custom_minimum_size.y = 76
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	return card


func _section(icon: String, text: String) -> HBoxContainer:
	var line := _line(8)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(UiKit.icon(icon))
	line.add_child(UiKit.heading(text, 22))
	return line


## Icon, owner (for hero sources), name over a bar, and the number with what it mostly was.
func _source_row(data: Dictionary, most: int, index: int, library: ContentLibrary) -> HBoxContainer:
	var unit: BattleUnit = data["unit"]
	var parts := FightStatsPanel.segments(data["by_type"])
	if data["healing"] > 0:
		parts.append({"type": &"heal", "value": data["healing"]})
	if data["shield"] > 0:
		parts.append({"type": &"block", "value": data["shield"]})
	var owned: bool = data["kind"] in [&"skill", &"hero_skill", &"fusion", &"perk", &"other"]
	var tip := "%s (%s%s)\nDamage %d (strong %d, weak %d)\nHealing %d, block %d\nUsed %d times" % [data["name"],
		String(data["kind"]).capitalize().to_lower(), ", " + unit.display_name if owned else "", data["damage"],
		data["strong"], data["weak"], data["healing"], data["shield"], data["uses"]]
	var row := _row(tip)
	row.add_theme_constant_override("separation", 10)
	row.add_child(_source_icon(data, library))
	if owned:
		row.add_child(_portrait(unit, 48, false, false, false))
	var middle := VBoxContainer.new()
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_theme_constant_override("separation", 4)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(middle)
	middle.add_child(_name_label(data["name"], UiKit.INK, 17))
	middle.add_child(_bar(parts, most, 18, index))
	var number := _number(total(data), 26)
	number.custom_minimum_size.x = 64
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(number)
	# Plain numbers are damage; healing and block get their icon.
	var most_of: StringName = &""
	if maxi(data["healing"], data["shield"]) > data["damage"]:
		most_of = &"heal" if data["healing"] >= data["shield"] else &"block"
	var what: Control = Control.new() if most_of == &"" else _picture(FightStatsPanel.type_icon(most_of), 22)
	what.custom_minimum_size = Vector2(22, 22)
	what.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(what)
	return row


## "Resisted": the resisting element (or the row's own) with a down arrow.
func _add_resisted(row: HBoxContainer, data: Dictionary, enemy_elements: Array, library: ContentLibrary) -> void:
	var against := resisting(data, enemy_elements, library.rules)
	var element := against if against != CardData.Element.NEUTRAL else attack_element(data)
	var marks := HBoxContainer.new()
	marks.name = "Resisted"
	marks.add_theme_constant_override("separation", 0)
	marks.tooltip_text = "%d of %d damage was weak hits%s" % [data["weak"], data["damage"],
		" against %s enemies" % CardData.element_name(against) if against != CardData.Element.NEUTRAL else ""]
	marks.mouse_filter = Control.MOUSE_FILTER_PASS
	marks.add_child(SourceIcon.element_icon(element, 22))
	marks.add_child(UiKit.icon("down", 16))
	row.add_child(marks)
	row.move_child(marks, row.get_child_count() - 3)


func _source_icon(data: Dictionary, library: ContentLibrary) -> Control:
	var unit: BattleUnit = data["unit"]
	var element: int = unit.element if unit != null else CardData.Element.NEUTRAL
	var part_element: int = unit.part_element if unit != null else CardData.Element.NEUTRAL
	var ability_element: int = int(unit.part_ability.get("element", element)) if unit != null else -1
	var picture := SourceIcon.create(data["kind"], data["id"], library, element, part_element, ability_element)
	var slot := CenterContainer.new()
	slot.custom_minimum_size = Vector2(40, 40)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(picture)
	return slot


func _picture(texture: Texture2D, side: int) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(side, side)
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _row(tip: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.custom_minimum_size.y = 44
	row.tooltip_text = tip
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	return row


func _name_label(text: String, color: Color, size: int) -> Label:
	var label := UiKit.heading(text, size)
	label.add_theme_color_override("font_color", color)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _number(value: int, size: int) -> Label:
	var label := UiKit.label(UiKit.number(value), size, UiKit.INK)
	label.name = "Number"
	label.add_theme_font_override("font", UiKit.title_font() if size >= 26 else UiKit.heading_font())
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if value == 0:
		label.modulate.a = 0.4
	return label


## Fills in from the left, one entry after the other.
func _bar(parts: Array[Dictionary], most: int, height: float, index: int) -> FightStatsPanel.DamageBar:
	var bar := FightStatsPanel.DamageBar.new()
	bar.custom_minimum_size.y = height
	bar.segments = parts
	bar.most = most
	bar.reveal = 0.0
	bar.mouse_filter = Control.MOUSE_FILTER_PASS # Hovering a part names it.
	bar.show_numbers = true
	var seconds := 0.25 if _switched else 0.45
	var delay := (0.01 if _switched else 0.05) * index
	bar.ready.connect(func() -> void:
		bar.create_tween().tween_property(bar, "reveal", 1.0, seconds).set_delay(delay).set_ease(Tween.EASE_OUT))
	return bar
