extends RefCounted
## Card looks and CardFace. Part of tests/run_tests.gd.
## The UI scripts need the autoloads, so they are loaded here, not named.

var t ## The test run: check(), card(), root and lib.
var _db: Node
var _save: Node
var _run: Node
var _looks: GDScript
var _face: GDScript


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_db = t.root.get_node("CardDB")
	if _db.card_looks.is_empty() or _db.library.classes.is_empty():
		_db.reload()
	_save = t.root.get_node("SaveManager")
	_run = t.root.get_node("RunState")
	_looks = load("res://scripts/data/card_look.gd")
	_face = load("res://scripts/ui/card_face.gd")
	var path: String = _save.SAVE_PATH
	var backup := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	var kept := [_save.card_looks.duplicate(), _save.unlocked_looks.duplicate(), _save.last_class, _run.active, _run.player_class, _save.ignore_locks, _save.won_classes.duplicate()]
	_save.ignore_locks = false
	_save.won_classes = PackedStringArray(["warrior"]) # Opens the Mage.
	_test_files()
	_test_choice()
	_test_save()
	_test_fit()
	_save.card_looks = kept[0]
	_save.unlocked_looks = kept[1]
	_save.last_class = kept[2]
	_run.active = kept[3]
	_run.player_class = kept[4]
	_save.ignore_locks = kept[5]
	_save.won_classes = kept[6]
	if backup != "":
		_write(backup)
	else:
		DirAccess.remove_absolute(path)


func _write(content: String) -> void:
	var file := FileAccess.open(_save.SAVE_PATH, FileAccess.WRITE)
	file.store_string(content)
	file.close()


func _test_files() -> void:
	t.check(_db.card_looks.size() == 4, "four card looks")
	for id: StringName in _db.card_looks:
		var look: Resource = _db.card_looks[id]
		var missing: PackedStringArray = []
		for file in ["bridge", "dark", "earth", "fire", "light", "lightning", "water"]:
			if not ResourceLoader.exists(look.folder.path_join(file + ".png")):
				missing.append(file)
		t.check(missing.is_empty(), "%s has all 7 frames, missing %s" % [id, ", ".join(missing)])
		t.check(look.frame_path(CardData.Element.NEUTRAL, CardData.ComboType.CHAIN).ends_with("light.png")
			and look.frame_path(CardData.Element.FIRE, CardData.ComboType.BRIDGE).ends_with("bridge.png"), "%s picks its frames" % id)
	t.check(_db.card_looks[&"gold"].unlocked_by_default and _db.card_looks[&"crystal"].unlocked_by_default
		and not _db.card_looks[&"rune"].unlocked_by_default and not _db.card_looks[&"tarot"].unlocked_by_default, "gold and crystal are free")


func _test_choice() -> void:
	_save.card_looks = {}
	_save.unlocked_looks = PackedStringArray()
	_run.active = false
	for pair in [["warrior", &"gold"], ["mage", &"crystal"]]:
		_save.last_class = pair[0]
		t.check(_looks.current().id == pair[1], "%s plays with %s" % [pair[0], pair[1]])
	_save.last_class = "warrior"
	_run.active = true
	_run.player_class = _db.get_class_data(&"mage")
	t.check(_looks.current().id == &"crystal", "the running class counts, not the last one")
	_save.set_card_look(&"mage", &"rune")
	t.check(not _save.owns_look(&"rune") and _looks.current().id == &"crystal", "a look not owned falls back")
	_save.unlocked_looks.append("rune")
	t.check(_looks.current().id == &"rune", "an owned choice wins")
	_save.set_card_look(&"mage", &"nothing")
	t.check(_looks.current().id == &"crystal", "an unknown look falls back")


func _test_save() -> void:
	_save.unlocked_looks = PackedStringArray(["tarot"])
	_save.set_card_look(&"warrior", &"tarot")
	_save.card_looks = {}
	_save.unlocked_looks = PackedStringArray()
	_save.load_game()
	t.check(_save.card_looks.get("warrior") == "tarot" and _save.owns_look(&"tarot"), "looks are saved and loaded")
	_save.ignore_locks = false
	_write(JSON.stringify({"version": 3, "gems": 5}))
	_save.load_game()
	_save.ignore_locks = false
	t.check(_save.card_looks.is_empty() and _save.unlocked_looks.is_empty() and _save.owns_look(&"gold"), "an old save keeps working")


## Every combat card on every look: the name stays in two lines, the text inside its box.
func _test_fit() -> void:
	var bad: PackedStringArray = []
	var covered: PackedStringArray = []
	var cards: Array = t.lib.active_cards().filter(func(c: CardData) -> bool: return c.is_combat_card())
	for look_id: StringName in _db.card_looks:
		for data: CardData in cards:
			for width: float in [120.0, 144.0, 192.0]:
				var face: Control = _face.make({"title": data.display_name, "level": 4, "element": data.element,
					"combo_type": data.combo_type, "text": data.build_description(4), "cost": "3", "chip": "3x",
					"rarity": data.rarity}, width, _db.card_looks[look_id])
				t.root.add_child(face)
				var title: Label = face.find_child("Title", true, false)
				var rules: RichTextLabel = face.find_child("Rules", true, false)
				var fits_name := title.get_line_count() <= 2
				if not fits_name or rules.get_content_height() > rules.size.y + 3 or rules.position.y < 0.0 \
						or rules.position.y + rules.size.y > face.size.y:
					bad.append("%s %s %d%s" % [look_id, data.id, width, "" if fits_name else " name %d lines, %d px, %s" % [title.get_line_count(), title.get_theme_font_size("font_size"), title.size]])
				var plate: Control = face.find_child("TextPlate", true, false)
				var room: float = _db.card_looks[look_id].art_rect.position.y + _face.PICTURE_ROOM
				if data.id == &"tidal_guard" and width >= 144.0 and plate != null and plate.position.y < room * width / _face.BASE.x - 2.5:
					covered.append("%s %s %d" % [look_id, data.id, width])
				face.free()
	t.check(covered.is_empty(), "Tidal Guard's text leaves the picture in view: %s" % ", ".join(covered.slice(0, 12)))
	t.check(bad.is_empty(), "%d cards fit: %s" % [cards.size(), ", ".join(bad.slice(0, 12))])
	_test_piece_fit()


## Heroes, items and skills are drawn as a loose picture with text: it stays inside the card.
func _test_piece_fit() -> void:
	var bad: PackedStringArray = []
	var view_script: GDScript = load("res://scripts/ui/card_view.gd")
	for data: CardData in t.lib.active_cards():
		if data.is_combat_card():
			continue
		for compact: bool in [false, true]:
			var view: Control = view_script.new().setup(data, 1, false, compact)
			t.root.add_child(view)
			for rules: RichTextLabel in view.find_children("*", "RichTextLabel", true, false):
				if rules.get_content_height() > rules.size.y + 3 or rules.position.y + rules.size.y > view.size.y + 3:
					bad.append("%s%s" % [data.id, " compact" if compact else ""])
			view.free()
	t.check(bad.is_empty(), "item and hero texts fit: %s" % ", ".join(bad.slice(0, 12)))
