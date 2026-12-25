class_name PlayerSkillTiles
extends Control
## The two skills of the Player on the plate (keys Q and W): round medallions
## "PlayerSkill_<index>", one per row of BattleSim.player_skill_cards(). A dark cover sweeps
## away while one charges, a ready one has a bright rim and names the skill it sets off
## ("strip" of the row, as on a hand card). Its energy cost is on a crystal on top; charged but
## not paid for ("short" of the row) it is grey with a red crystal.
## An ultimate has no turns: its meter is a ring around the medallion with the percentage on it, which
## fills smoothly (advance()), jumps when it grows and pulses when it is full.

signal pressed(index: int, at: Vector2)
## The pointer came on or left a medallion.
signal hover_changed

const TILE := Vector2(68, 68)
const GAP := 12.0
const COVER := Color(0.04, 0.06, 0.08, 0.76)
const SHORT_FACE := Color(0.42, 0.42, 0.46)
## Behind the reason why a ban or trick stops a skill ("refusal" of the row).
const REFUSED := Color("7a1a16")
const ROUND := "shader_type canvas_item;
void fragment() { if (distance(UV, vec2(0.5)) > 0.5) { discard; } }"
const KEYS: Array[String] = ["Q", "W"]
## The meter of an ultimate: the ring, and how much of it fills per second.
const RING := 6.0
const FILL_SPEED := 0.6
const POP_SECONDS := 0.3

var _tiles: Dictionary = {} ## index -> Button
## The Mult is at HandCard.HOT_MULT or higher.
var hot: bool = false


func _init() -> void:
	name = "PlayerSkills"
	position = PlateArt.SKILLS_AT
	size = Vector2(TILE.x * 2 + GAP, TILE.y)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


## Ready Detonates light up like the hot cards in the hand.
func set_hot(on: bool) -> void:
	hot = on
	var any := false
	for tile: Button in _tiles.values():
		var card: CardInstance = tile.get_meta(&"skill")
		var lit: bool = on and tile.get_meta(&"ready", false) and card.data.combo_type == CardData.ComboType.DETONATE
		(tile.get_node("Heat") as Panel).visible = lit
		var face := SHORT_FACE if tile.get_meta(&"short", false) else Color.WHITE
		(tile.get_node("Picture") as TextureRect).self_modulate = HandCard.HOT_FACE if lit else face
		any = any or lit
	set_process(any or is_processing())
	advance(0.0)


func _process(delta: float) -> void:
	advance(delta)


## The glow of a hot Detonate and the meter of an ultimate; stops by itself when nothing moves.
func advance(delta: float) -> void:
	var beat := HandCard.pulse()
	var moving := false
	for tile: Button in _tiles.values():
		var heat := tile.get_node("Heat") as Panel
		heat.modulate.a = lerpf(0.55, 1.0, beat)
		moving = moving or heat.visible
		if tile.has_meta(&"meter"):
			moving = _advance_meter(tile, delta) or moving
	set_process(moving)


## True while there is something to move.
func _advance_meter(tile: Button, delta: float) -> bool:
	var goal: float = tile.get_meta(&"meter")
	var shown: float = tile.get_meta(&"meter_shown")
	var pop := maxf(float(tile.get_meta(&"pop", 0.0)) - delta, 0.0)
	# A played one empties fast.
	shown = move_toward(shown, goal, delta * maxf(FILL_SPEED, absf(goal - shown) * 4.0) * (1.0 if goal > shown else 3.0))
	tile.set_meta(&"meter_shown", shown)
	tile.set_meta(&"pop", pop)
	tile.scale = Vector2.ONE * (1.0 + 0.16 * sin(pop / POP_SECONDS * PI))
	var full := _glows(tile)
	(tile.get_node("State") as Label).text = "" if goal >= 1.0 and shown >= 0.999 else "%d%%" % roundi(shown * 100.0)
	(tile.get_node("Aura") as Control).visible = full
	(tile.get_node("Aura") as Control).queue_redraw()
	(tile.get_node("Rim") as Control).queue_redraw()
	return full or pop > 0.0 or shown != goal


## A full meter that can be used now.
func _glows(tile: Button) -> bool:
	return tile.get_meta(&"ready", false) and not tile.get_meta(&"short", false) and tile.has_meta(&"meter")


## What the ring of ultimate `index` shows now and where it goes, 0..1; -1 for another skill.
func meter(index: int) -> Vector2:
	var tile: Button = _tiles.get(index)
	if tile == null or not tile.has_meta(&"meter"):
		return Vector2(-1, -1)
	return Vector2(tile.get_meta(&"meter_shown"), tile.get_meta(&"meter"))


func is_glowing(index: int) -> bool:
	return _tiles.has(index) and _glows(_tiles[index])


func refresh(rows: Array[Dictionary]) -> void:
	for index: int in _tiles.keys():
		if index >= rows.size():
			var old: Button = _tiles[index]
			remove_child(old)
			old.queue_free()
			_tiles.erase(index)
	for row in rows:
		var index: int = row["index"]
		var card: CardInstance = row["card"]
		var tile: Button = _tiles.get(index)
		if tile == null:
			tile = _make(index)
		if not tile.has_meta(&"skill") or tile.get_meta(&"skill") != card:
			tile.set_meta(&"skill", card)
			(tile.get_node("Picture") as TextureRect).texture = card.data.art
			(tile.get_node("Element") as TextureRect).texture = MultView.element_icon(card.data.element, 18).texture
			(tile.get_node("Type") as TextureRect).texture = CardFace.combo_icon(card.data.combo_type, 22).texture
		var ready: bool = row["ready"]
		var spent: bool = row.get("spent", false) # Once per fight, done.
		var refusal: String = row.get("refusal", "")
		var short: bool = row.get("short", false) or refusal != ""
		tile.set_meta(&"ready", ready)
		tile.set_meta(&"short", short)
		(tile.get_node("Picture") as TextureRect).self_modulate = SHORT_FACE if short else Color.WHITE
		var turns: int = row["turns"]
		var ultimate: bool = row.get("ultimate", false)
		if ultimate:
			_set_meter(tile, row["charge"])
		elif tile.has_meta(&"meter"):
			tile.remove_meta(&"meter")
			(tile.get_node("Aura") as Control).visible = false
		if not ultimate:
			(tile.get_node("State") as Label).text = "Used" if spent else "" if ready else "%d turn%s" % [turns, "" if turns == 1 else "s"]
		var cover := tile.get_node("Uncharged") as Control
		cover.set_meta(&"left", 0.0 if ready else 1.0 - float(row["charge"]))
		cover.set_meta(&"count", 0 if ready or spent else row["charge_turns"])
		cover.set_meta(&"even", ultimate)
		cover.queue_redraw()
		var cost := card.get_cost()
		var price := tile.get_node("Cost") as Control
		price.visible = cost > 0
		price.set_meta(&"short", row.get("short", false))
		(price.get_node("Number") as Label).text = str(cost)
		price.queue_redraw()
		var element: CardData.Element = card.data.element
		var rim := Color.WHITE if row.get("aiming", false) else PlateArt.BRASS_DARK
		if ready and not short and not row.get("aiming", false):
			rim = UiKit.element_color(element).lightened(0.45)
		tile.set_meta(&"rim", rim)
		(tile.get_node("Rim") as Control).queue_redraw()
		_show_strip(tile, row.get("strip", ["", "", Color.WHITE]) if refusal == "" else ["", refusal, REFUSED])


func _set_meter(tile: Button, charge: float) -> void:
	if not tile.has_meta(&"meter"):
		tile.set_meta(&"meter_shown", charge) # As it stands when you first see it.
	elif charge > float(tile.get_meta(&"meter")) + 0.0001:
		tile.set_meta(&"pop", POP_SECONDS)
	tile.set_meta(&"meter", charge)
	_advance_meter(tile, 0.0)
	set_process(true)


## The part of the medallion that is still dark, 0..1.
func uncharged(index: int) -> float:
	return (_tiles[index] as Button).get_node("Uncharged").get_meta(&"left", 0.0)


func is_ready(index: int) -> bool:
	return _tiles.has(index) and (_tiles[index] as Button).get_meta(&"ready", false)


func count() -> int:
	return _tiles.size()


## Over the lower half of a tile: the skill it sets off.
func _show_strip(tile: Button, strip: Array) -> void:
	var note := tile.get_node("Strip") as Label
	note.visible = strip[1] != ""
	if note.visible:
		note.text = strip[1]
		note.add_theme_stylebox_override("normal", UiKit.panel_style(strip[2], UiKit.OUTLINE, 1))


func _make(index: int) -> Button:
	var tile := Button.new()
	tile.name = "PlayerSkill_%d" % index
	tile.position = Vector2(index * (TILE.x + GAP), 0)
	tile.size = TILE
	tile.pivot_offset = TILE / 2.0
	tile.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		tile.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_add_heat(tile)
	_add_aura(tile)
	_add_face(tile)
	for part: Array in [["State", "", Vector2(0, TILE.y * 0.5 - 13), Vector2(TILE.x, 26), 24],
			["Key", KEYS[index % 2], Vector2(TILE.x - 14, TILE.y - 18), Vector2(18, 18), 16]]:
		var label := HandCard._pixel_label(part[4])
		label.name = part[0]
		label.text = part[1]
		label.position = part[2]
		label.size = part[3]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
		label.add_theme_constant_override("outline_size", 6)
		tile.add_child(label)
	for part: Array in [["Element", Vector2(-4, TILE.y - 18), 20.0], ["Type", Vector2(-5, 2), 20.0]]:
		var icon := TextureRect.new()
		icon.name = part[0]
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.position = part[1]
		icon.size = Vector2.ONE * part[2]
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(icon)
	_add_cost(tile)
	_add_strip(tile)
	tile.mouse_entered.connect(func() -> void:
		SkillInfo.show_for(tile, SkillInfo.of_player(tile.get_meta(&"skill")))
		hover_changed.emit())
	tile.mouse_exited.connect(func() -> void:
		CardReadout.hide_for(tile)
		hover_changed.emit())
	tile.tree_exiting.connect(func() -> void: CardReadout.hide_for(tile))
	tile.gui_input.connect(func(event: InputEvent) -> void:
		if CardZoom.wants(event):
			tile.accept_event()
			CardZoom.open_face(self, FightCards.own_face(tile.get_meta(&"skill"))))
	tile.button_down.connect(func() -> void: pressed.emit(index, tile.get_global_mouse_position()))
	add_child(tile)
	_tiles[index] = tile
	return tile


## The glow of a hot Detonate, behind the medallion.
func _add_heat(tile: Button) -> void:
	var heat := Panel.new()
	heat.name = "Heat"
	heat.show_behind_parent = true
	heat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heat.size = TILE
	var halo := StyleBoxFlat.new()
	halo.bg_color = HandCard.HOT_COLOR
	halo.set_corner_radius_all(int(TILE.x))
	halo.set_expand_margin_all(4)
	halo.shadow_color = Color(HandCard.HOT_COLOR, 0.75)
	halo.shadow_size = 12
	heat.add_theme_stylebox_override("panel", halo)
	heat.visible = false
	tile.add_child(heat)


## Light that breathes and sparks that circle a full ultimate, behind the medallion.
func _add_aura(tile: Button) -> void:
	var aura := Control.new()
	aura.name = "Aura"
	aura.show_behind_parent = true
	aura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aura.visible = false
	aura.draw.connect(func() -> void:
		var card: CardInstance = tile.get_meta(&"skill")
		var color := UiKit.element_color(card.data.element)
		var beat := HandCard.pulse()
		var time := Time.get_ticks_msec() / 1000.0
		var hot_color := UltimateShow.bright(color)
		for i in 2:
			BossFx.glow(aura, TILE / 2.0, 66.0 + 12.0 * beat, Color(color, 0.75 + 0.25 * beat))
		BossFx.glow(aura, TILE / 2.0, 56.0, Color(hot_color, 0.5 + 0.5 * beat))
		for i in 8:
			var way := Vector2.from_angle(TAU * i / 8.0 + time * 1.1)
			var side := way.orthogonal() * 5.0
			aura.draw_colored_polygon(PackedVector2Array([TILE / 2.0 + way * 38.0 + side, TILE / 2.0 + way * (50.0 + 7.0 * beat), TILE / 2.0 + way * 38.0 - side]),
				Color(hot_color, 0.6 + 0.4 * beat)))
	tile.add_child(aura)


## The round picture, the cover of what still charges and the brass rim.
func _add_face(tile: Button) -> void:
	var back := Control.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.draw.connect(func() -> void: back.draw_circle(TILE / 2.0, TILE.x / 2.0, PlateArt.WOOD_DARK))
	tile.add_child(back)
	var picture := TextureRect.new()
	picture.name = "Picture"
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.position = Vector2(3, 3)
	picture.size = TILE - Vector2(6, 6)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = ROUND
	var material_round := ShaderMaterial.new()
	material_round.shader = shader
	picture.material = material_round
	tile.add_child(picture)
	var cover := Control.new()
	cover.name = "Uncharged"
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.draw.connect(_draw_cover.bind(cover))
	tile.add_child(cover)
	var rim := Control.new()
	rim.name = "Rim"
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rim.draw.connect(_draw_rim.bind(tile, rim))
	tile.add_child(rim)


## Dark over what is still to charge, clockwise from the top, with a line per turn.
func _draw_cover(cover: Control) -> void:
	var left: float = cover.get_meta(&"left", 0.0)
	if left <= 0.0:
		return
	var center := TILE / 2.0
	var radius := TILE.x / 2.0 - 2.0
	if cover.get_meta(&"even", false): # The ring tells how far an ultimate is.
		cover.draw_circle(center, radius, Color(COVER, 0.52))
	elif left >= 0.999:
		cover.draw_circle(center, radius, COVER)
	else:
		var pie: PackedVector2Array = [center]
		for step in 33:
			pie.append(center + Vector2.from_angle(-PI / 2.0 + TAU * (1.0 - left * (1.0 - step / 32.0))) * radius)
		cover.draw_colored_polygon(pie, COVER)
	var count: int = cover.get_meta(&"count", 0)
	for i in count if count > 1 else 0:
		cover.draw_line(center, center + Vector2.from_angle(-PI / 2.0 + TAU * i / count) * radius,
			Color(UiKit.INK, 0.5), 2.0)


func _draw_rim(tile: Button, rim: Control) -> void:
	var color: Color = tile.get_meta(&"rim", PlateArt.BRASS_DARK)
	var lit: bool = tile.get_meta(&"ready", false) and not tile.get_meta(&"short", false)
	var center := TILE / 2.0
	var radius := TILE.x / 2.0
	if tile.has_meta(&"meter"):
		_draw_ring(tile, rim, center, radius)
		return
	rim.draw_arc(center, radius, 0.0, TAU, 48, UiKit.OUTLINE, 9.0)
	rim.draw_arc(center, radius, 0.0, TAU, 48, PlateArt.BRASS if lit else PlateArt.BRASS_DARK, 5.0)
	rim.draw_arc(center, radius - 3.0, 0.0, TAU, 48, color, 3.0 if lit else 1.0)
	if lit:
		rim.draw_arc(center, radius + 4.0, 0.0, TAU, 48, Color(color, 0.55), 3.0)


## The meter: a dark groove that fills clockwise from the top in the color of the element, with a bright head.
func _draw_ring(tile: Button, rim: Control, center: Vector2, radius: float) -> void:
	var shown: float = tile.get_meta(&"meter_shown")
	var color := UiKit.element_color((tile.get_meta(&"skill") as CardInstance).data.element)
	if tile.get_meta(&"short", false):
		color = SHORT_FACE.lightened(0.2)
	var full := _glows(tile)
	var pop: float = tile.get_meta(&"pop", 0.0) / POP_SECONDS
	rim.draw_arc(center, radius, 0.0, TAU, 64, UiKit.OUTLINE, RING + 6.0)
	rim.draw_arc(center, radius, 0.0, TAU, 64, Color("24333a"), RING)
	rim.draw_arc(center, radius - RING / 2.0 - 1.5, 0.0, TAU, 64, PlateArt.BRASS_LIGHT if full else PlateArt.BRASS, 2.0)
	if shown > 0.004:
		var stop := -PI / 2.0 + TAU * minf(shown, 1.0)
		rim.draw_arc(center, radius, -PI / 2.0, stop, 64, UltimateShow.bright(color) if full else color.lightened(0.12 + 0.6 * pop), RING)
		rim.draw_arc(center, radius + 1.0, -PI / 2.0, stop, 64, color.lightened(0.7), 1.5)
		if not full:
			rim.draw_circle(center + Vector2.from_angle(stop) * radius, RING * 0.7 + 2.0 * pop, color.lightened(0.75))
	if tile.get_meta(&"rim", PlateArt.BRASS_DARK) == Color.WHITE: # Being aimed.
		rim.draw_arc(center, radius + RING, 0.0, TAU, 64, Color.WHITE, 3.0)


## The energy it costs, on a crystal over the top of the medallion.
func _add_cost(tile: Button) -> void:
	var price := Control.new()
	price.name = "Cost"
	price.position = Vector2(TILE.x / 2.0 - 13, -13)
	price.size = Vector2(26, 28)
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price.visible = false
	price.draw.connect(func() -> void:
		PlateArt.crystal(price, price.size / 2.0, price.size, 1.0,
			EnergyMeter.SHORT if price.get_meta(&"short", false) else EnergyMeter.BLUE))
	var number := UiKit.heading("", 17, Color.WHITE)
	number.name = "Number"
	number.size = price.size
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	number.add_theme_constant_override("outline_size", 5)
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price.add_child(number)
	tile.add_child(price)


func _add_strip(tile: Button) -> void:
	var strip := UiKit.small_label("", 11, Color.WHITE)
	strip.name = "Strip"
	strip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	strip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	strip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	strip.position = Vector2(-4, TILE.y * 0.5 - 8)
	strip.size = Vector2(TILE.x + 8, 30)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.visible = false
	tile.add_child(strip)


func covers(point: Vector2) -> bool:
	return is_visible_in_tree() and _tiles.values().any(
		func(t: Button) -> bool: return t.get_global_rect().has_point(point))


## The tile under the pointer, -1 = none.
func hovered_index() -> int:
	for index: int in _tiles:
		if is_visible_in_tree() and (_tiles[index] as Button).is_hovered():
			return index
	return -1
