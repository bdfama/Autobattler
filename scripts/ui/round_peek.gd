class_name RoundPeek
extends PanelContainer
## Who comes in the next round of a fight in two rounds: its name and a small portrait per kind
## of enemy. While you prepare it names round 1 too; in the fight only what is still to come.

const WIDTH := 380.0
const FACE := 36.0

var _first: Label
var _lines: Array[Label] = []
var _faces: Container


static func create(first: EncounterData, next: EncounterData) -> RoundPeek:
	var panel := RoundPeek.new()
	panel._build(first, next)
	return panel


## "2x Imp, Shaman" of round 1 and of round 2, each with its label; one line per round.
static func both(first: EncounterData, last: EncounterData) -> String:
	return "Round 1: %s\nRound 2: %s" % [WorldInfo.enemies_text(first), WorldInfo.enemies_text(last)]


## In the fight: only the round still to come.
func set_compact() -> void:
	if not _faces.visible: # The fight has room for them again.
		_faces.visible = true
		for line in _lines:
			if line.autowrap_mode != TextServer.AUTOWRAP_OFF:
				line.custom_minimum_size.x = WIDTH - 130.0
		reset_size()
	if not _first.visible:
		return
	_first.visible = false
	custom_minimum_size.x = 0
	reset_size()


## While preparing under little room: only the names, over the whole width.
func set_short() -> void:
	_faces.visible = false
	for line in _lines:
		if line.autowrap_mode != TextServer.AUTOWRAP_OFF:
			line.custom_minimum_size.x = WIDTH - 24.0
	reset_size()


## Once in the tree: many faces stand in two columns when the panel would leave the screen.
func keep_width() -> void:
	if get_combined_minimum_size().x <= WIDTH:
		return
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for face in _faces.get_children():
		_faces.remove_child(face)
		grid.add_child(face)
	var row := _faces.get_parent()
	row.remove_child(_faces)
	_faces.queue_free()
	grid.name = "Faces"
	row.add_child(grid)
	_faces = grid
	var over := get_combined_minimum_size().x - WIDTH
	if over > 0.0:
		for line in _lines:
			line.custom_minimum_size.x = maxf(line.custom_minimum_size.x - over, 0.0)
	reset_size()


func bottom() -> float:
	return position.y + get_combined_minimum_size().y


func _build(first: EncounterData, next: EncounterData) -> void:
	name = "RoundPeek"
	custom_minimum_size.x = WIDTH
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = "Round 2 comes when round 1 is beaten.\n%s" % both(first, next)
	var style := UiKit.panel_style(Color(UiKit.INSET, 0.94), UiKit.TRIM, 2)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 1)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(column)
	_first = UiKit.label("Round 1: %s" % _who(first), 15, UiKit.INK)
	_first.name = "First"
	column.add_child(_first)
	var title := UiKit.heading("Round 2: %s" % _who(next), 16, UiKit.GOLD)
	title.name = "Next"
	column.add_child(title)
	_lines = [_first, title]
	for i in 2:
		if WorldInfo.elite_count([first, next][i]) > 0:
			var line: Label = [_first, title][i]
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			line.custom_minimum_size.x = WIDTH - 130.0
	var faces := HBoxContainer.new()
	_faces = faces
	faces.name = "Faces"
	faces.add_theme_constant_override("separation", 8)
	faces.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(faces)
	var counts := {}
	for slot in next.enemies:
		if slot != null and slot.unit != null:
			counts[slot.unit] = counts.get(slot.unit, 0) + 1
	for unit: UnitData in counts:
		faces.add_child(_face(unit, counts[unit]))


## A round by its name; with Elites by who they are.
func _who(encounter: EncounterData) -> String:
	return encounter.display_name if WorldInfo.elite_count(encounter) == 0 else WorldInfo.enemies_text(encounter)


func _face(unit: UnitData, count: int) -> Control:
	var box := HBoxContainer.new()
	box.name = "Face_%s" % unit.id
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.tooltip_text = unit.display_name if count == 1 else "%dx %s" % [count, unit.display_name]
	var picture: Control = PortraitView.create(unit, Vector2(FACE, FACE))
	if picture == null:
		var rect := TextureRect.new()
		var used := AtlasTexture.new() # Only the body: some pictures have much empty room.
		used.atlas = unit.art
		used.region = Rect2(unit.art.get_image().get_used_rect()) if unit.art != null else Rect2()
		rect.texture = used
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.custom_minimum_size = Vector2(FACE, FACE)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture = rect
	box.add_child(picture)
	if count > 1:
		var times := UiKit.label("x%d" % count, 15, UiKit.INK)
		times.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(times)
	return box
