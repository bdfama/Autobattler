class_name RunEndTabs
extends RefCounted
## Builds the four tabs of RunEndView into its main area (1020x576).

const HERO_COLORS: Array[Color] = [Color("e8a33c"), Color("8f63d6"), Color("4fb0e8"), Color("d9534a"),
	Color("57b86a"), Color("d879b8"), Color("c9c26a"), Color("7f98a8")]
const BEST := Color("8fe08a")
const ZERO := Color("6d7d7a")
const HERO_COLUMNS: Array = [[&"damage", "Damage", "sword"], [&"per_second", "Per second", "speed"],
	[&"taken", "Taken", "heart"], [&"shield", "Shield", "block"], [&"healing", "Healing", "heal"], [&"kills", "Kills", "crit"]]
const SOURCE_COLUMNS: Array = [[&"damage", "Damage"], [&"uses", "Uses"], [&"per_use", "Per use"], [&"healing", "Healing"], [&"shield", "Shield"]]
const TOP_SOURCES := 7
const CHART := Rect2(18, 94, 984, 264)
const COLUMN_MIN := 30.0 ## Narrower columns make the fight chart scroll.

var view: RunEndView
var stats: RunStats
var area: Control
var lib: ContentLibrary


func _init(p_view: RunEndView, p_area: Control) -> void:
	view = p_view
	area = p_area
	stats = view.stats
	lib = CardDB.library


func _nothing(y: float = 200.0) -> void:
	var head := RunEndView.text(area, "Nothing left to show", Rect2(0, y, 1020, 40), 32, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, UiKit.title_font())
	head.name = "Nothing"
	RunEndView.text(area, "Turn a filter on the left back on.", Rect2(0, y + 46, 1020, 24), 16, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------- shared pieces

## A damage bar per type; `most` fills it.
func _bar(parent: Control, by_type: Dictionary, most: float, where: Rect2) -> void:
	var bar := FightStatsPanel.DamageBar.new()
	bar.position = where.position
	bar.size = where.size
	bar.most = maxi(int(most), 1)
	bar.segments = FightStatsPanel.segments(by_type)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bar)


func _unit(id: StringName) -> UnitData:
	var unit: UnitData = lib.units.get(id)
	if unit == null and lib.cards.has(id):
		unit = (lib.cards[id] as CardData).unit
	return unit


## A hero's portrait, your figure, or a neutral picture for an unknown id.
func _portrait(parent: Control, id: StringName, where: Rect2) -> Control:
	var clip := Control.new()
	clip.name = "Face_%s" % id
	clip.position = where.position
	clip.size = where.size
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(clip)
	var unit := _unit(id)
	var portrait := PortraitView.create_player(where.size) if id == &"you" \
		else PortraitView.create(unit, where.size) if unit != null else null
	if portrait != null:
		clip.add_child(portrait)
		return clip
	var back := TeamScreen.picture(load(PortraitView.DIR + "none.png"), Rect2(Vector2.ZERO, where.size), true)
	clip.add_child(back)
	var figure: TextureRect = null
	if id == &"you":
		var zoom := Vector2.ONE * minf(where.size.x, where.size.y) * 1.3
		figure = TeamScreen.player_picture(Rect2(Vector2.ZERO, zoom), true)
	if figure != null:
		figure.position = Vector2((where.size.x - figure.size.x) / 2.0, maxf((where.size.y - figure.size.y) / 2.0, 0.0)).round()
		clip.add_child(figure)
	else:
		var side := floorf(minf(where.size.x, where.size.y) * 0.6)
		var icon: Texture2D = UiKit.icon_texture("hero")
		clip.add_child(TeamScreen.picture(icon, Rect2(((where.size - Vector2(side, side)) / 2.0).round(), Vector2(side, side)), false))
	return clip


func _hero_name(id: StringName) -> String:
	var known: Dictionary = stats.roster().get(id, {})
	return String(known.get("name", String(id).capitalize()))


## The source's art (as on the victory screen), else the icon of its main damage type.
func _source_picture(parent: Control, row: Dictionary, center: Vector2, side: int) -> void:
	var hero := _unit(row["hero"])
	var element: int = hero.element if hero != null else CardData.Element.NEUTRAL
	var small := roundi(side * 0.72)
	var picture := SourceIcon.find(row["kind"], row["id"], lib, element, CardData.Element.NEUTRAL, -1, side, small)
	if picture == null:
		var top: StringName = &"other"
		var most := 0
		for type: StringName in row["by_type"]:
			if row["by_type"][type] > most:
				most = row["by_type"][type]
				top = type
		picture = TeamScreen.picture(FightStatsPanel.type_icon(top), Rect2(), false)
		picture.custom_minimum_size = Vector2(small, small)
	elif picture is HBoxContainer: # A pair of elements has to fit in the same place.
		for icon: Control in picture.get_children():
			icon.custom_minimum_size = Vector2.ONE * floorf((side + 4) / 2.0)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var slot := CenterContainer.new()
	slot.position = center - Vector2(side, side) / 2.0
	slot.size = Vector2(side, side)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(picture)
	parent.add_child(slot)


## A column head that sorts when clicked; the chosen one is gold with an arrow.
func _sort_head(key: StringName, words: String, icon: String, where: Rect2, chosen: bool, pressed: Callable) -> void:
	var clear := Color(0, 0, 0, 0)
	var b := RunEndView.button(area, "Sort_%s" % key, where, false, pressed, clear, clear, Color(1, 1, 1, 0.08))
	b.tooltip_text = "Sort by %s" % words.to_lower()
	var color := UiKit.GOLD if chosen else RunEndView.MUTED
	RunEndView.text(b, words, Rect2(0, where.size.y - 28, where.size.x, 20), 15, color, HORIZONTAL_ALIGNMENT_CENTER, UiKit.medium_font())
	if icon != "":
		RunEndView.picture(b, UiKit.icon_texture(icon), Rect2((where.size.x - 20) / 2.0, 0, 20, 20))
	if chosen:
		var arrow := Polygon2D.new()
		var x := where.size.x / 2.0
		arrow.polygon = PackedVector2Array([Vector2(x - 6, where.size.y - 7), Vector2(x + 6, where.size.y - 7), Vector2(x, where.size.y - 1)])
		arrow.color = UiKit.GOLD
		b.add_child(arrow)


## A scrolling list; returns the control the rows go on.
func _list(where: Rect2, content_height: float) -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.position = where.position
	scroll.size = where.size
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	area.add_child(scroll)
	var content := Control.new()
	content.name = "Rows"
	content.custom_minimum_size = Vector2(1004, content_height)
	scroll.add_child(content)
	view.restore_scroll(scroll)
	return content


## A row of chips from x = `at.x`; returns where the next one goes.
func _chip(parent: Control, node_name: String, words: String, at: Vector2, height: float, chosen: bool, pressed: Callable) -> float:
	var width := ceilf(UiKit.medium_font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x) + 30.0
	var b := RunEndView.button(parent, node_name, Rect2(at, Vector2(width, height)), chosen, pressed)
	b.text = words
	return at.x + width + 6.0


# ---------------------------------------------------------------- overview

func overview() -> void:
	var totals := stats.overview()
	var rows := stats.hero_rows()
	var damage: int = totals["damage"]
	if totals["fights"] == 0 or damage <= 0:
		_nothing()
		return
	var tiles: Array = [
		["Damage", RunStats.short(damage), UiKit.icon_texture("sword")],
		["Biggest hit", RunStats.short(totals["biggest"]), UiKit.icon_texture("crit")],
		["Best Mult", "x%s" % String.num(totals["mult"], 1), load("res://art/ui/combo_detonate.png")],
		["Fights won", "%d / %d" % [totals["won"], totals["fights"]], load("res://art/icons/node_fight.png")],
		["Time in fights", RunStats.clock(totals["seconds"]), UiKit.icon_texture("speed")],
		["Cards played", RunStats.short(totals["cards"]), UiKit.icon_texture("skill")]]
	for i in tiles.size():
		var tile := RunEndView.box(area, Rect2(3 + i % 3 * 226, 3 + (i / 3) * 108, 214, 96))
		tile.name = "Tile_%d" % i
		RunEndView.picture(tile, tiles[i][2], Rect2(17, 14, 22, 22))
		RunEndView.text(tile, tiles[i][0], Rect2(46, 14, 160, 22), 16, RunEndView.MUTED)
		var value := RunEndView.text(tile, tiles[i][1], Rect2(17, 36, 190, 46), 44, UiKit.GOLD, HORIZONTAL_ALIGNMENT_LEFT, UiKit.title_font())
		value.name = "Value"

	var best := RunEndView.box(area, Rect2(3, 222, 666, 351))
	RunEndView.text(best, "What did the most damage", Rect2(19, 12, 600, 30), 27, UiKit.GOLD, HORIZONTAL_ALIGNMENT_LEFT, UiKit.title_font())
	var sources := stats.source_rows(&"damage", false).filter(func(r: Dictionary) -> bool: return r["damage"] > 0)
	for i in mini(sources.size(), TOP_SOURCES):
		var row: Dictionary = sources[i]
		var y := 50.0 + i * 41.0
		_source_picture(best, row, Vector2(37, y + 20), 34)
		var label := RunEndView.text(best, row["name"], Rect2(65, y + 8, 158, 24), 17, UiKit.INK, HORIZONTAL_ALIGNMENT_LEFT, UiKit.medium_font())
		UiKit.fit_label(label, 158, 15)
		_portrait(best, row["hero"], Rect2(233, y + 3, 34, 34)).tooltip_text = _hero_name(row["hero"])
		_bar(best, row["by_type"], sources[0]["damage"], Rect2(279, y + 15, 244, 10))
		RunEndView.text(best, RunStats.short(row["damage"]), Rect2(533, y + 8, 66, 24), 17, UiKit.INK, HORIZONTAL_ALIGNMENT_RIGHT, UiKit.heading_font())
		RunEndView.text(best, "%d%%" % roundi(100.0 * row["damage"] / damage), Rect2(605, y + 8, 44, 24), 16, RunEndView.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)

	var top: Dictionary = rows[0]
	var card := RunEndView.box(area, Rect2(684, 3, 333, 570))
	card.name = "BestHero"
	_portrait(card, top["id"], Rect2(3, 3, 327, 340))
	RunEndView.text(card, "Most valuable hero", Rect2(19, 352, 300, 22), 16, RunEndView.MUTED)
	var hero_name := RunEndView.text(card, top["name"], Rect2(19, 376, 300, 40), 38, UiKit.GOLD, HORIZONTAL_ALIGNMENT_LEFT, UiKit.title_font())
	hero_name.name = "Name"
	UiKit.fit_label(hero_name, 300, 24)
	RunEndView.text(card, "%s damage, %d%% of the team" % [RunStats.short(top["damage"]), roundi(100.0 * top["damage"] / damage)],
		Rect2(19, 420, 300, 24), 18, UiKit.INK, HORIZONTAL_ALIGNMENT_LEFT, UiKit.heading_font())
	for i in range(1, mini(rows.size(), 5)):
		var row: Dictionary = rows[i]
		var y := 455.0 + (i - 1) * 22.0
		var label := RunEndView.text(card, row["name"], Rect2(19, y, 110, 22), 15, UiKit.INK)
		UiKit.fit_label(label, 110, 12)
		_bar(card, row["by_type"], top["damage"], Rect2(137, y + 6, 124, 10))
		RunEndView.text(card, "%d%%" % roundi(100.0 * row["damage"] / damage), Rect2(269, y, 44, 22), 15, RunEndView.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)


# ---------------------------------------------------------------- heroes

func heroes() -> void:
	var rows := stats.hero_rows(view.hero_sort)
	if rows.is_empty():
		_nothing()
		return
	var all := 0
	var most := 0
	var maxima := {}
	for row in rows:
		all += row["damage"]
		most = maxi(most, row["damage"])
		for column: Array in HERO_COLUMNS:
			maxima[column[0]] = maxf(maxima.get(column[0], 0.0), row[String(column[0])])
	# Columns: portrait 78, name 176, six of 108, share 92.
	for i in HERO_COLUMNS.size():
		var key: StringName = HERO_COLUMNS[i][0]
		_sort_head(key, HERO_COLUMNS[i][1], HERO_COLUMNS[i][2], Rect2(256 + i * 108, 0, 108, 50), view.hero_sort == key, func() -> void:
			view.hero_sort = key
			view.refresh())
	RunEndView.text(area, "Share", Rect2(904, 22, 92, 20), 16, RunEndView.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	var list := _list(Rect2(0, 54, 1020, 522), rows.size() * 86.0 - 6.0)
	for i in rows.size():
		var row: Dictionary = rows[i]
		var id: StringName = row["id"]
		var b := RunEndView.button(list, "Hero_%s" % id, Rect2(0, i * 86, 1004, 80), false, view.show_hero.bind(id), RunEndView.ROW_FILL)
		b.tooltip_text = "Show the cards and skills of %s" % row["name"]
		var face := _portrait(b, id, Rect2(2, 2, 76, 76))
		if id != &"you":
			var badge := RunEndView.rect(face, Rect2(56, 56, 20, 20), UiKit.BUTTON)
			RunEndView.text(badge, str(row["level"]), Rect2(0, -1, 20, 20), 15, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER, UiKit.heading_font())
		var hero_name := RunEndView.text(b, row["name"], Rect2(92, 7, 152, 28), 25, UiKit.GOLD, HORIZONTAL_ALIGNMENT_LEFT, UiKit.title_font())
		UiKit.fit_label(hero_name, 152, 15)
		RunEndView.text(b, "%d %s" % [row["fights"], "fight" if row["fights"] == 1 else "fights"], Rect2(92, 36, 80, 20), 15, RunEndView.MUTED)
		RunEndView.text(b, "Best fight", Rect2(164, 36, 80, 20), 15, RunEndView.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
		_bar(b, row["by_type"], most, Rect2(92, 60, 152, 10))
		for c in HERO_COLUMNS.size():
			var key: StringName = HERO_COLUMNS[c][0]
			var value: float = row[String(key)]
			var x := 256.0 + c * 108.0
			var color := ZERO if value <= 0.0 else (BEST if value >= maxima[key] else UiKit.INK)
			var number := RunEndView.text(b, RunStats.short(value) if value > 0.0 else "-", Rect2(x, 16, 108, 26), 20, color, HORIZONTAL_ALIGNMENT_CENTER, UiKit.heading_font())
			number.name = "Value_%s" % key
			var best: float = row["best"].get(String(key), 0.0)
			RunEndView.text(b, RunStats.short(best) if best > 0.0 else "-", Rect2(x, 42, 108, 20), 15, RunEndView.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		RunEndView.rect(b, Rect2(904, 2, 98, 76), Color("2f2418"))
		RunEndView.rect(b, Rect2(904, 2, 2, 76), RunEndView.EDGE)
		RunEndView.text(b, "%d%%" % roundi(100.0 * row["damage"] / maxi(all, 1)), Rect2(906, 2, 96, 76), 32, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, UiKit.title_font())


# ---------------------------------------------------------------- cards and skills

func cards() -> void:
	var at := Vector2(0, 0)
	for group in RunStats.GROUPS:
		if group == &"recipe" and not stats.has_group(group):
			continue
		at.x = _chip(area, "Group_%s" % (group if group != &"" else &"all"), RunStats.GROUP_NAMES[group], at, 36, stats.group == group, func() -> void:
			stats.group = group
			view.refresh())
	var next := _chip(area, "Owner_all", "Everyone", Vector2(3, 46), 44, stats.owner == &"", func() -> void:
		stats.owner = &""
		view.refresh())
	var rows := stats.source_rows(view.source_sort)
	var roster := stats.roster()
	# Long runs have more heroes than fit: the portraits scroll.
	var width := minf(roster.size() * 50.0 + 2.0, 780.0 - next)
	var strip := ScrollContainer.new()
	strip.name = "Owners"
	strip.position = Vector2(next - 1, 45)
	strip.size = Vector2(width, 56 if roster.size() * 50.0 > width else 46)
	strip.follow_focus = true
	strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	area.add_child(strip)
	var faces := Control.new()
	faces.custom_minimum_size = Vector2(roster.size() * 50.0 + 2.0, 46)
	strip.add_child(faces)
	view.restore_scroll(strip)
	var i := 0
	for id: StringName in roster:
		var chosen := stats.owner == id
		var b := RunEndView.button(faces, "Owner_%s" % id, Rect2(1 + i * 50, 1, 44, 44), chosen, func() -> void:
			stats.owner = id
			view.refresh())
		b.tooltip_text = roster[id]["name"]
		_portrait(b, id, Rect2(2, 2, 40, 40))
		if chosen:
			var ring := Panel.new()
			ring.size = Vector2(44, 44)
			ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var style := RunEndView.flat(Color.TRANSPARENT, UiKit.TRIM_LIGHT, 3)
			style.draw_center = false
			style.set_expand_margin_all(2)
			ring.add_theme_stylebox_override("panel", style)
			b.add_child(ring)
		i += 1
	var shown := "%d shown" % rows.size()
	if stats.owner != &"":
		shown = "%s, %s" % [_hero_name(stats.owner), shown]
	var note := RunEndView.text(area, shown, Rect2(next + width + 8, 56, 1012 - next - width, 24), 16, RunEndView.MUTED)
	note.name = "Shown"
	UiKit.fit_label(note, 1012 - next - width, 15)

	# Columns: icon 54, name 190, owner 46, bar, five of 92.
	for c in SOURCE_COLUMNS.size():
		var key: StringName = SOURCE_COLUMNS[c][0]
		_sort_head(key, SOURCE_COLUMNS[c][1], "", Rect2(546 + c * 92, 92, 92, 48), view.source_sort == key, func() -> void:
			view.source_sort = key
			view.refresh())
	if rows.is_empty():
		_nothing(240)
		return
	var most := 1
	for row in rows:
		most = maxi(most, row["damage"])
	var list := _list(Rect2(0, 146, 1020, 430), rows.size() * 54.0 - 4.0)
	for r in rows.size():
		var row: Dictionary = rows[r]
		var panel := Panel.new()
		panel.name = "Source_%d" % r
		panel.position = Vector2(0, r * 54)
		panel.size = Vector2(1004, 50)
		panel.add_theme_stylebox_override("panel", RunEndView.flat(RunEndView.ROW_FILL, RunEndView.EDGE, 2))
		panel.mouse_filter = Control.MOUSE_FILTER_PASS
		panel.tooltip_text = "%s (%s)" % [row["name"], _hero_name(row["hero"])]
		list.add_child(panel)
		_source_picture(panel, row, Vector2(29, 25), 42)
		var label := RunEndView.text(panel, row["name"], Rect2(56, 13, 188, 24), 17, UiKit.INK, HORIZONTAL_ALIGNMENT_LEFT, UiKit.medium_font())
		label.name = "Name"
		UiKit.fit_label(label, 188, 15)
		_portrait(panel, row["hero"], Rect2(249, 5, 40, 40))
		_bar(panel, row["by_type"], most, Rect2(304, 20, 228, 10))
		for c in SOURCE_COLUMNS.size():
			var key: StringName = SOURCE_COLUMNS[c][0]
			var value: float = row[String(key)]
			RunEndView.text(panel, RunStats.short(value) if value > 0.0 else "-", Rect2(544 + c * 92, 13, 92, 24), 17,
				UiKit.INK if value > 0.0 else ZERO, HORIZONTAL_ALIGNMENT_CENTER,
				UiKit.heading_font() if key == view.source_sort else null)


# ---------------------------------------------------------------- fights

func fights() -> void:
	var at := Vector2.ZERO
	for choice: Array in [["By_hero", "By hero", true], ["By_type", "By damage type", false]]:
		at.x = _chip(area, choice[0], choice[1], at, 36, view.by_hero == choice[2], func() -> void:
			view.by_hero = choice[2]
			view.refresh())
	at.x += 24
	for choice: Array in [["Share", "Share", true], ["Amount", "Amount", false]]:
		at.x = _chip(area, choice[0], choice[1], at, 36, view.share == choice[2], func() -> void:
			view.share = choice[2]
			view.refresh())
	var shown := stats.shown()
	if shown.is_empty():
		_nothing()
		return
	if view.fight not in shown:
		view.fight = shown[-1]
	var parts := {}
	var most := 1
	var used := {}
	for i in shown:
		var part := stats.fight_parts(i)
		parts[i] = part
		most = maxi(most, part["damage"])
		used.merge(part["heroes"] if view.by_hero else part["types"])
	var keys: Array[StringName] = []
	var colors := {}
	var roster := stats.roster()
	var order: Array = roster.keys() if view.by_hero else RunStats.TYPES
	for i in order.size():
		var key: StringName = order[i]
		colors[key] = HERO_COLORS[i % HERO_COLORS.size()] if view.by_hero else FightStatsPanel.type_color(key)
		if used.has(key):
			keys.append(key)
	_legend(keys, colors, roster)
	RunEndView.box(area, Rect2(3, 82, 1014, 320))
	_chart(shown, parts, most, keys, colors)
	_details(view.fight, parts[view.fight])


## Two lines of swatches; a long run's extra heroes scroll.
func _legend(keys: Array[StringName], colors: Dictionary, roster: Dictionary) -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "Legend"
	scroll.position = Vector2(0, 42)
	scroll.size = Vector2(1020, 38)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	area.add_child(scroll)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 16)
	flow.add_theme_constant_override("v_separation", 0)
	scroll.add_child(flow)
	for key in keys:
		var entry := HBoxContainer.new()
		entry.add_theme_constant_override("separation", 6)
		var swatch := ColorRect.new()
		swatch.color = colors[key]
		swatch.custom_minimum_size = Vector2(14, 14)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		entry.add_child(swatch)
		entry.add_child(UiKit.label(String(roster[key]["name"]) if view.by_hero else FightStatsPanel.type_name(key), 15, UiKit.INK))
		flow.add_child(entry)


func _chart(shown: Array[int], parts: Dictionary, most: int, keys: Array[StringName], colors: Dictionary) -> void:
	var slot := maxf(CHART.size.x / shown.size(), COLUMN_MIN)
	var width := minf(slot - 6.0, 60.0)
	var scroll := ScrollContainer.new()
	scroll.name = "Chart"
	scroll.position = Vector2(CHART.position.x, 88)
	scroll.size = Vector2(CHART.size.x, 310)
	scroll.follow_focus = true
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	area.add_child(scroll)
	var plot := Control.new()
	plot.name = "Plot"
	plot.custom_minimum_size = Vector2(floorf(slot * shown.size()), 298)
	scroll.add_child(plot)
	var top := CHART.position.y - scroll.position.y
	for n in shown.size():
		var i := shown[n]
		var fight: Dictionary = stats.fights[i]
		var x := roundf(n * slot + (slot - width) / 2.0)
		var chosen := i == view.fight
		var clear := Color(0, 0, 0, 0)
		var b := RunEndView.button(plot, "Fight_%d" % i, Rect2(x, top, width, CHART.size.y), false, func() -> void:
			view.fight = i
			view.refresh(), clear, clear, Color(1, 1, 1, 0.11))
		b.tooltip_text = "%s, world %d, floor %d" % [fight["name"], int(fight["act"]), int(fight["floor"])]
		var values: Dictionary = parts[i]["heroes" if view.by_hero else "types"]
		var total: int = parts[i]["damage"]
		var height := (260.0 if total > 0 else 0.0) if view.share else 260.0 * total / most
		var sum := 0
		for key in keys:
			var value := int(values.get(key, 0))
			if value <= 0:
				continue
			var from := roundf(height * sum / total)
			sum += value
			var to := roundf(height * sum / total)
			RunEndView.rect(b, Rect2(0, CHART.size.y - to, width, to - from), colors[key])
		if chosen:
			var ring := Panel.new()
			ring.name = "Chosen"
			ring.size = b.size
			ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var style := RunEndView.flat(Color(1, 1, 1, 0.08), UiKit.TRIM_LIGHT, 2)
			style.set_expand_margin_all(2)
			ring.add_theme_stylebox_override("panel", style)
			b.add_child(ring)
		var mid := n * slot + slot / 2.0
		var kind := RunStats.kind_of(fight)
		if kind > 0:
			RunEndView.picture(plot, load("res://art/icons/node_%s.png" % RunEndView.KIND_ICONS[kind]), Rect2(roundf(mid - 12), top + 268, 24, 24))
		else:
			RunEndView.text(plot, str(int(fight["floor"])), Rect2(mid - 14, top + 268, 28, 24), 15, RunEndView.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		if n > 0 and int(stats.fights[shown[n - 1]]["act"]) != int(fight["act"]):
			RunEndView.rect(plot, Rect2(roundf(n * slot) - 1, 0, 2, 298), Color(UiKit.TRIM, 0.6))
	# A long run opens on the chosen (last) fight.
	var place := shown.find(view.fight)
	view.restore_scroll(scroll, Vector2i(maxi(int((place + 1) * slot - CHART.size.x), 0), 0))


func _details(index: int, part: Dictionary) -> void:
	var fight: Dictionary = stats.fights[index]
	var panel := RunEndView.box(area, Rect2(3, 416, 1014, 157))
	panel.name = "Details"
	var head := RunEndView.text(panel, String(fight["name"]), Rect2(19, 14, 270, 32), 30, UiKit.GOLD, HORIZONTAL_ALIGNMENT_LEFT, UiKit.title_font())
	head.name = "Name"
	UiKit.fit_label(head, 270, 18)
	var act := int(fight["act"])
	var world := "World %s" % RunEndView.ROMAN[act] if act <= RunStats.worlds() else "Eternal %d" % (act - RunStats.worlds())
	RunEndView.text(panel, "%s, floor %d" % [world, int(fight["floor"])], Rect2(19, 48, 270, 22), 16, RunEndView.MUTED)
	RunEndView.picture(panel, load("res://art/icons/node_%s.png" % RunEndView.KIND_ICONS[RunStats.kind_of(fight)]), Rect2(19, 82, 28, 28))
	var won: bool = fight["won"]
	var result := RunEndView.text(panel, "Won" if won else "Lost", Rect2(55, 84, 40, 24), 18,
		BEST if won else UiKit.WORSE, HORIZONTAL_ALIGNMENT_LEFT, UiKit.heading_font())
	result.name = "Result"
	result.reset_size()
	RunEndView.text(panel, "in %s" % RunStats.clock(float(fight["seconds"])), Rect2(55 + result.size.x + 8, 84, 100, 24), 18, UiKit.INK, HORIZONTAL_ALIGNMENT_LEFT, UiKit.heading_font())
	var lines: Array = [["Damage", RunStats.short(part["damage"])], ["Biggest hit", RunStats.short(float(fight["biggest"]))],
		["Best Mult", "x%s" % String.num(float(fight["mult"]), 1)], ["Cards played", str(int(fight["cards"]))],
		["Chains broken", str(int(fight["breaks"]))]]
	for i in lines.size():
		var y := 10.0 + i * 28.0
		RunEndView.text(panel, lines[i][0], Rect2(307, y, 220, 24), 17, RunEndView.MUTED)
		RunEndView.text(panel, lines[i][1], Rect2(440, y, 196, 24), 17, UiKit.INK, HORIZONTAL_ALIGNMENT_RIGHT, UiKit.heading_font())
	var best: Array = part["heroes"].keys()
	best.sort_custom(func(a: StringName, b: StringName) -> bool: return part["heroes"][a] > part["heroes"][b])
	best = best.slice(0, 4)
	for i in best.size():
		var x := 995.0 - (best.size() - i) * 84.0 + 10.0
		var face := _portrait(panel, best[i], Rect2(x, 29, 74, 74))
		face.mouse_filter = Control.MOUSE_FILTER_PASS
		face.tooltip_text = _hero_name(best[i])
		RunEndView.text(panel, RunStats.short(part["heroes"][best[i]]), Rect2(x, 106, 74, 22), 16, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER, UiKit.heading_font())
