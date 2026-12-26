extends RefCounted
## Map texts name no enemy level; a card's name sits in the middle of its title bar.
## Part of tests/run_tests.gd.

const NAMES := ["Heat Exhaustion", "Flow State", "Judgement"]

var t ## The test run: check(), root and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_no_levels()
	_test_title_place()


func _test_no_levels() -> void:
	var info: GDScript = load("res://scripts/ui/world_info.gd")
	var levels := RegEx.create_from_string("\\bLv ?\\d")
	var bad: PackedStringArray = []
	for id: StringName in t.lib.encounters:
		var encounter: EncounterData = t.lib.encounters[id]
		for text: String in [encounter.describe(), info.enemies_text(encounter)]:
			if levels.search(text) != null:
				bad.append("%s: %s" % [id, text])
	t.check(bad.is_empty(), "no map text has a level: %s" % ", ".join(bad.slice(0, 6)))
	var pair := EncounterData.new()
	for level in [1, 2]:
		var slot := EncounterSlot.new()
		slot.unit = UnitData.new()
		slot.unit.display_name = "Shaman"
		slot.level = level
		pair.enemies.append(slot)
	t.check(info.enemies_text(pair) == "2x Shaman" and pair.describe() == "2x Shaman", "levels count together: " + pair.describe())


## The capitals of a one-line name are centered on the dark bar, descenders stay inside it.
func _test_title_place() -> void:
	var face_script: GDScript = load("res://scripts/ui/card_face.gd")
	var looks: Dictionary = t.root.get_node("CardDB").card_looks
	var server := TextServerManager.get_primary_interface()
	var bad: PackedStringArray = []
	for look_id: StringName in looks:
		for width: float in [96.0, 120.0, 144.0, 192.0, 300.0]:
			for said: String in NAMES:
				var face: Control = face_script.make({"title": said, "element": CardData.Element.FIRE,
					"text": "x"}, width, looks[look_id])
				t.root.add_child(face)
				var title: Label = face.find_child("Title", true, false)
				if face.find_child("NamePlate", true, false) == null:
					var font := title.get_theme_font("font")
					var font_size := title.get_theme_font_size("font_size")
					var line := TextLine.new()
					line.add_string(said, font, font_size)
					var height := line.get_line_ascent() + line.get_line_descent()
					var baseline := title.position.y + floorf((title.size.y - height) / 2.0) + line.get_line_ascent()
					var rid: RID = font.get_rids()[0]
					var glyph := server.font_get_glyph_index(rid, font_size, "H".unicode_at(0), 0)
					# The glyph's box has a pixel of padding around the letter.
					var top: float = baseline + server.font_get_glyph_offset(rid, Vector2i(font_size, 0), glyph).y + 1.0
					var k: float = width / face_script.BASE.x
					var bar := Rect2(looks[look_id].name_rect.position * k, looks[look_id].name_rect.size * k)
					var off := (top + baseline) / 2.0 - bar.get_center().y
					var under := 0.0
					if said.contains("g") or said.contains("y") or said.contains("p"):
						under = line.get_line_descent() - 1.0
					if absf(off) > 1.5 or top < bar.position.y - 1.0 or baseline + under > bar.end.y + 1.0:
						bad.append("%s %d %s: off %.1f, %.1f-%.1f in %.1f-%.1f" % [look_id, width, said, off, top,
							baseline + under, bar.position.y, bar.end.y])
				face.free()
	t.check(bad.is_empty(), "names sit in the middle of the bar: %s" % ", ".join(bad.slice(0, 8)))
