class_name VictoryPanel
extends Control
## The screen at the end of a fight, over the dimmed battlefield: who did the damage, what
## worked and what did not, and one button that takes the gold. Icons, bars and numbers;
## the words are in tooltips.

## The player pressed OK (emitted once).
signal confirmed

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
## More team rows than this are drawn lower, so the screen still fits.
const ROOMY_ROWS := 7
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
var _compact: bool = false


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
	_compact = team.size() > ROOMY_ROWS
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
	add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	center.add_child(column)

	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 16)
	column.add_child(top)
	var title := UiKit.title("Victory!" if won else "Defeat")
	title.name = "Title"
	if not won:
		title.add_theme_color_override("font_color", Color("ff8a7a"))
	top.add_child(title)
	var time := UiKit.label("%.1f s" % seconds, 16, UiKit.MUTED)
	time.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(time)

	column.add_child(_build_results())
	if not mult_rows.is_empty():
		_boxes[1].tooltip_text = "Highest " + MultView.breakdown(mult, mult_rows)
	if is_overkill(won, seconds, kind):
		_add_flames()

	var panels := HBoxContainer.new()
	panels.add_theme_constant_override("separation", 24)
	column.add_child(panels)
	_build_team(_panel(panels, 580), team)
	var right := _panel(panels, 500)
	_build_sources(right, sources, enemy_elements, library)

	_button = UiKit.primary_button("  +%d      OK  " % (gold + _interest) if won else "OK", confirm, 0 if won else 260)
	_button.name = "Ok"
	_button.custom_minimum_size.y = 60
	_button.add_theme_font_size_override("font_size", 26)
	_button.focus_mode = Control.FOCUS_NONE
	_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if won:
		_button.icon = UiKit.icon_texture("coin")
		_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_button.tooltip_text = "Take the gold"
	column.add_child(_button)
	return self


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


## A click during the count only finishes it.
func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and counting():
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
	if key.pressed and not key.echo and key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		get_viewport().set_input_as_handled()
		confirm()


## The first press takes the gold (coins fly to the header), a second one skips the flight.
func confirm() -> void:
	if _done:
		return
	if counting():
		finish_count() # This press does not take the gold yet.
		return
	if _collecting or not _won or _gold + _interest <= 0:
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
		return status != null and status.status in [BattleUnit.Status.BURN, BattleUnit.Status.POISON, BattleUnit.Status.REGEN])


## Whether this source should have shown numbers. Buffs, debuffs, energy and draws don't.
static func should_have_numbers(row: Dictionary, library: ContentLibrary) -> bool:
	var id: StringName = row["id"]
	match row["kind"]:
		&"spell":
			var spell: CardData = library.cards.get(id)
			return spell != null and intends_numbers(spell.effects)
		&"skill":
			var skill: CardData = library.cards.get(id)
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
			var template: Dictionary = HeroSkill.TEMPLATES[index]
			return template.has("damage") or (template.has("shield") and not template.has("buff"))
		&"relic":
			var relic := _relic(id, library)
			return relic != null and relic.effects.any(func(effect: RelicEffect) -> bool:
				var triggered := effect as TriggerRelicEffect
				return triggered != null and intends_numbers(triggered.effects))
	return false


static func _relic(id: StringName, library: ContentLibrary) -> RelicData:
	for pool: Dictionary in [library.relics, library.blessings, library.afflictions]:
		if pool.has(id):
			return pool[id]
	return null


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
		box.add_theme_stylebox_override("panel", UiKit.panel_style(Color(UiKit.PANEL, 0.97)))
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



func _panel(parent: Control, width: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	var style := UiKit.big_panel_style(Color(UiKit.PANEL, 0.97))
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size.x = width
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	return column


func _build_team(column: VBoxContainer, team: Array[Dictionary]) -> void:
	column.add_child(UiKit.heading("Team", 22))
	var most := 1
	var types := {}
	for entry in team:
		most = maxi(most, entry["damage"])
		types.merge(entry["by_type"])
	if _compact:
		column.add_theme_constant_override("separation", 2)
	for i in team.size():
		var entry := team[i]
		column.add_child(_team_row(entry, most, i == 0 and entry["damage"] > 0, i))
	var legend := HBoxContainer.new()
	legend.add_theme_constant_override("separation", 14)
	legend.alignment = BoxContainer.ALIGNMENT_END
	for part in FightStatsPanel.segments(types):
		legend.add_child(FightStatsPanel.legend_entry(part["type"]))
	column.add_child(legend)


func _team_row(entry: Dictionary, most: int, best: bool, index: int) -> Control:
	var unit: BattleUnit = entry["unit"]
	var fallen: bool = not entry["alive"] and not unit.is_commander
	var parts := FightStatsPanel.segments(entry["by_type"])
	var tip := "%s\nDamage %d, kills %d\nTaken %d, blocked %d\nHealed %d, gave %d block" % [entry["name"],
		entry["damage"], entry["kills"], entry["taken"], entry["blocked"], entry["healing"], entry["shield"]]
	for part in parts:
		tip += "\n%s: %d" % [FightStatsPanel.type_name(part["type"]), part["value"]]
	if fallen:
		tip += "\nFallen: back to the bench"
	var row := _row(tip)
	var side := 34 if _compact else 44
	row.custom_minimum_size.y = side
	row.name = "Team%d" % index
	var mark := Control.new()
	mark.custom_minimum_size = Vector2(24, 24)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if best:
		var star := Star.new()
		star.name = "Best"
		star.size = mark.custom_minimum_size
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.add_child(star)
	row.add_child(mark)
	var portrait := _portrait(unit, side)
	if fallen:
		portrait.modulate = Color(0.45, 0.45, 0.45)
		var cross := Cross.new()
		cross.name = "Fallen"
		cross.position = Vector2(side - 14, side - 14)
		cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(side, side)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(portrait)
		holder.add_child(cross)
		row.add_child(holder)
	else:
		row.add_child(portrait)
	var middle := VBoxContainer.new()
	middle.add_theme_constant_override("separation", 2)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(middle)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(line)
	var name_label := _name_label(entry["name"], UiKit.MUTED.darkened(0.15) if fallen else UiKit.INK)
	line.add_child(name_label)
	if entry["healing"] > 0:
		line.add_child(UiKit.stat("heal", str(entry["healing"]), 15, UiKit.INK))
	if entry["shield"] > 0:
		line.add_child(UiKit.stat("block", str(entry["shield"]), 15, UiKit.INK))
	middle.add_child(_bar(parts, most, 8 if _compact else 14, index))
	row.add_child(_number(entry["damage"], 64))
	return row


func _build_sources(column: VBoxContainer, sources: Array[Dictionary], enemy_elements: Array, library: ContentLibrary) -> void:
	sources = pooled(sources)
	var best := worked(sources, library)
	var bad := failed(sources, library)
	var most := 1
	for row in best:
		most = maxi(most, total(row))
	column.add_child(_section("up", "What worked"))
	for i in best.size():
		var made := _source_row(best[i], most, i, library)
		made.name = "Worked%d" % i
		column.add_child(made)
	if bad.is_empty():
		return
	var gap := Control.new()
	gap.custom_minimum_size.y = 4
	column.add_child(gap)
	column.add_child(_section("down", "What didn't"))
	for i in bad.size():
		var made := _source_row(bad[i]["row"], most, i, library)
		made.name = "Failed%d" % i
		if bad[i]["resisted"]:
			_add_resisted(made, bad[i]["row"], enemy_elements, library)
		column.add_child(made)


func _section(icon: String, text: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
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
	var owned: bool = data["kind"] in [&"skill", &"hero_skill", &"fusion", &"perk", &"bond", &"other"]
	var tip := "%s (%s%s)\nDamage %d (strong %d, weak %d)\nHealing %d, block %d\nUsed %d times" % [data["name"],
		String(data["kind"]).capitalize().to_lower(), ", " + unit.display_name if owned else "", data["damage"],
		data["strong"], data["weak"], data["healing"], data["shield"], data["uses"]]
	var row := _row(tip)
	row.add_child(_source_icon(data, library))
	if owned:
		row.add_child(_portrait(unit, 28))
	var middle := VBoxContainer.new()
	middle.add_theme_constant_override("separation", 2)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(middle)
	middle.add_child(_name_label(data["name"], UiKit.INK))
	middle.add_child(_bar(parts, most, 12, index))
	row.add_child(_number(total(data), 56))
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
	marks.tooltip_text = "%d of %d damage was resisted%s" % [data["weak"], data["damage"],
		" by %s enemies" % CardData.element_name(against) if against != CardData.Element.NEUTRAL else ""]
	marks.mouse_filter = Control.MOUSE_FILTER_PASS
	marks.add_child(_element_icon(element, 22))
	marks.add_child(UiKit.icon("down", 16))
	row.add_child(marks)
	row.move_child(marks, row.get_child_count() - 3)


func _source_icon(data: Dictionary, library: ContentLibrary) -> Control:
	var id: StringName = data["id"]
	var unit: BattleUnit = data["unit"]
	var picture: Control = null
	match data["kind"]:
		&"attack":
			picture = _picture(UiKit.icon_texture("sword"), 22)
		&"bond":
			picture = BondHearts.create(2, 2, 1)
		&"fusion": # Both elements it hits with.
			var pair := HBoxContainer.new()
			pair.add_theme_constant_override("separation", -4)
			for element: int in [int(unit.element), unit.part_element]:
				if element != CardData.Element.NEUTRAL:
					pair.add_child(_element_icon(element, 22))
			picture = pair if pair.get_child_count() > 0 else _picture(UiKit.icon_texture("skill"), 22)
		&"perk":
			picture = _picture(UiKit.icon_texture("level"), 22)
		&"spell", &"skill":
			var piece: CardData = library.cards.get(id)
			if piece != null:
				var art := PieceIcon.picture_texture(piece)
				picture = _picture(art, 36) if art != null else _element_icon(piece.element, 22)
			elif library.combos.has(id):
				picture = _combo_icon(library.combos[id])
		&"reaction":
			if library.combos.has(id):
				picture = _combo_icon(library.combos[id])
		&"tile":
			var tile: BuffTileData = library.buff_tiles.get(id)
			if tile != null:
				picture = _picture(tile.icon, 36)
		&"relic":
			var relic := _relic(id, library)
			if relic != null:
				picture = UiKit.relic_icon(relic, 36)
		&"hero_skill":
			var element: int = unit.element
			if id == &"part_ability":
				element = unit.part_ability.get("element", element)
			elif id != &"ability":
				var hero: UnitData = library.units.get(StringName(String(id).left(String(id).rfind("_"))))
				if hero != null:
					element = hero.element
			picture = _element_icon(element, 22) if element != CardData.Element.NEUTRAL \
				else _picture(UiKit.icon_texture("skill"), 22)
	if picture == null:
		picture = _picture(UiKit.icon_texture("skill"), 22)
	var slot := CenterContainer.new()
	slot.custom_minimum_size = Vector2(40, 40)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(picture)
	return slot


func _combo_icon(combo: SkillComboData) -> Control:
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", -4)
	pair.add_child(_element_icon(combo.element_a, 22))
	pair.add_child(_element_icon(combo.element_b, 22))
	return pair


func _element_icon(element: int, side: int) -> TextureRect:
	return _picture(load(FightStatsPanel.CARD_ICON % CardData.element_name(element as CardData.Element).to_lower()), side)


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


func _portrait(unit: BattleUnit, side: float) -> Control:
	var picture: Panel
	if unit.is_commander:
		picture = PieceIcon.make_you_picture(side)
	else:
		picture = PieceIcon.make_picture(unit.card.data if unit.card != null else null, side, PieceIcon.is_hybrid(unit.card))
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return picture


func _row(tip: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.custom_minimum_size.y = 44
	row.tooltip_text = tip
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	return row


func _name_label(text: String, color: Color) -> Label:
	var label := UiKit.heading(text, 15)
	label.add_theme_color_override("font_color", color)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _number(value: int, width: float) -> Label:
	var label := UiKit.label(str(value), 22, UiKit.INK)
	label.custom_minimum_size.x = width
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


## Fills in over half a second, one row after the other.
func _bar(parts: Array[Dictionary], most: int, height: float, index: int) -> FightStatsPanel.DamageBar:
	var bar := FightStatsPanel.DamageBar.new()
	bar.custom_minimum_size.y = height
	bar.segments = parts
	bar.most = most
	bar.reveal = 0.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.ready.connect(func() -> void:
		bar.create_tween().tween_property(bar, "reveal", 1.0, 0.45).set_delay(0.05 * index).set_ease(Tween.EASE_OUT))
	return bar
