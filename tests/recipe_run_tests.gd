extends RefCounted
## The run side of the secret recipes: the book, pages, the shop pack, the flags and
## the saves. Part of tests/run_tests.gd.

const SAVE := "user://test_recipes.json"

var t ## The test run: check(), lib and its helpers.
var run_state: Node
var save_manager: Node


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	run_state = t._fresh_run()
	save_manager = t.root.get_node("SaveManager")
	var rules: GameRules = t.lib.rules
	var had: bool = rules.recipes_enabled
	rules.recipes_enabled = true
	var save_file: String = save_manager.SAVE_PATH
	var old_save := FileAccess.get_file_as_string(save_file) if FileAccess.file_exists(save_file) else ""
	_test_book()
	_test_book_all_open()
	_test_book_is_saved()
	_test_pages()
	_test_offers_and_shop()
	_test_flags()
	_test_run_save()
	_test_slot()
	rules.recipes_enabled = had
	if old_save == "":
		DirAccess.remove_absolute(save_file)
	else:
		FileAccess.open(save_file, FileAccess.WRITE).store_string(old_save)
	save_manager.load_game()
	run_state.end_run(false)
	run_state.deck.clear()
	run_state.board.clear()


func _recipe(id: String, order: Array[int]) -> RecipeData:
	var recipe := RecipeData.new()
	recipe.id = StringName(id)
	recipe.order = order
	return recipe


func _book() -> RecipeBook:
	var recipes: Array[RecipeData] = [_recipe("a", [1, 2, 3, 4]), _recipe("b", [1, 1, 5, 6]), _recipe("c", [2, 2, 2, 2])]
	return RecipeBook.new(recipes)


func _test_book() -> void:
	var book := _book()
	t.check(book.count() == 0 and not book.is_open() and not book.unseen and book.hint(&"a").is_empty(), "the book starts empty")

	var found := book.note_brew([1, 2, 4, 3])
	t.check(found["recipe"].id == &"a" and found["is_new"] and found["near"] == null, "any order finds the recipe")
	t.check(book.known(&"a") and book.order_known(&"a") == 2 and book.is_open() and book.unseen, "two right cards are known")
	book.unseen = false
	found = book.note_brew([4, 3, 2, 1])
	t.check(not found["is_new"] and book.order_known(&"a") == 2 and not book.unseen, "a worse order changes nothing")
	book.note_brew([1, 2, 3, 4])
	t.check(book.order_known(&"a") == 4 and book.unseen, "a better order is kept")
	book.note_brew([2, 2, 2, 2])
	t.check(book.order_known(&"c") == 4 and book.count() == 2, "four equal elements are known at once")

	book = _book()
	book.note_brew([1, 1, 5, 2])
	t.check(book.count() == 0 and book.hint(&"b") == [1, 1, 5] and book.is_open() and book.unseen, "three of four give a hint")
	book.unseen = false
	var near := book.note_brew([1, 1, 5, 3])
	t.check(near["recipe"] == null and near["near"].id == &"b" and near["near_elements"] == [1, 1, 5] and not book.unseen,
			"the same hint again is said but not new")
	var nothing := book.note_brew([5, 1, 3, 1])
	t.check(nothing["recipe"] == null and nothing["near"] == null and nothing["near_elements"].is_empty(), "three of four in another order give nothing")
	book.note_brew([1, 1, 5, 6])
	t.check(book.hint(&"b").is_empty() and book.known(&"b"), "a found recipe needs no hint")
	t.check(book.note_brew([1, 1, 5, 2])["near"] == null, "known recipes give no hint")

	book = _book()
	book.learn(&"a")
	t.check(book.known(&"a") and book.order_known(&"a") == 4 and book.unseen, "a learned recipe has its order")


func _test_book_all_open() -> void:
	var reads: bool = save_manager.reads_lock_choice
	var locks: bool = save_manager.ignore_locks
	save_manager.reads_lock_choice = true
	save_manager.ignore_locks = true
	var book: RecipeBook = save_manager.recipe_book(&"warrior")
	var all: Array[RecipeData] = t.root.get_node("CardDB").recipes_of(&"warrior")
	t.check(book.is_open() and book.count() == all.size() and all.all(func(r: RecipeData) -> bool:
		return book.known(r.id) and book.order_known(r.id) == 4), "the development version shows the whole book")
	var kept := book.to_json()["known"] as Dictionary
	var before := kept.size()
	book.learn(all[0].id)
	t.check(kept.get(String(all[0].id)) == 4 and kept.size() <= before + 1, "what you really found is still kept")
	save_manager.ignore_locks = false
	t.check(save_manager.recipe_book(&"warrior").count() == kept.size(), "a new player discovers them")
	save_manager.reads_lock_choice = reads
	save_manager.ignore_locks = locks


func _test_book_is_saved() -> void:
	var id: StringName = t.root.get_node("CardDB").recipes_of(&"warrior")[0].id
	_forget()
	var book: RecipeBook = save_manager.recipe_book(&"warrior")
	t.check(book == save_manager.recipe_book(&"warrior") and book != save_manager.recipe_book(&"mage"), "one book per class")
	book.learn(id)
	save_manager.load_game()
	book = save_manager.recipe_book(&"warrior")
	t.check(book.order_known(id) == 4 and book.unseen and not save_manager.recipe_book(&"mage").known(id), "the book saves itself")
	book.unseen = false
	save_manager.load_game()
	t.check(not save_manager.recipe_book(&"warrior").unseen, "also that it was looked at")
	var recipe: RecipeData = t.root.get_node("CardDB").recipes_of(&"mage")[0]
	var three := recipe.order.slice(0, 3)
	three.sort()
	save_manager.recipe_book(&"mage")._hints[String(recipe.id)] = three
	save_manager.save_game()
	save_manager.load_game()
	t.check(save_manager.recipe_book(&"mage").hint(recipe.id) == three, "hints come back as numbers")

	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(save_manager.SAVE_PATH))
	data.erase("recipe_books")
	FileAccess.open(save_manager.SAVE_PATH, FileAccess.WRITE).store_string(JSON.stringify(data))
	save_manager.load_game()
	t.check(save_manager.recipe_book(&"warrior").count() == 0, "old saves load")


func _forget() -> void:
	save_manager._recipe_books.clear()
	save_manager._recipe_data.clear()


func _test_pages() -> void:
	_forget()
	run_state.start_run(t.lib.classes[&"warrior"], 5)
	var all: Array[RecipeData] = run_state.recipes()
	t.check(all.size() == 25 and all.all(func(r: RecipeData) -> bool: return r.for_class == &"warrior"), "the recipes of this Player")
	var book: RecipeBook = save_manager.recipe_book(&"warrior")

	var pages: Array[RecipeData] = run_state.random_recipes(3)
	t.check(pages.size() == 3 and _different(pages), "three different new recipes")
	run_state.apply_recipe_page(all[0])
	t.check(book.order_known(all[0].id) == 4, "a page is learned")
	for i in 20:
		t.check(not run_state.random_recipes(3).has(all[0]), "a known recipe is not offered again")
	for i in range(1, all.size() - 1):
		book.learn(all[i].id)
	t.check(run_state.random_recipes(3) == ([all[all.size() - 1]] as Array[RecipeData]), "only unknown recipes")
	book.learn(all[all.size() - 1].id)
	t.check(run_state.random_recipes(3).is_empty() and not run_state.shop_packs().has(&"recipes"), "no pack when all are known")


func _different(pages: Array[RecipeData]) -> bool:
	return pages.all(func(r: RecipeData) -> bool: return pages.count(r) == 1)


func _test_offers_and_shop() -> void:
	_forget()
	run_state.start_run(t.lib.classes[&"warrior"], 5)
	var node := MapNode.new()
	node.encounter = t.lib.encounters[&"slimes"]
	node.type = MapNode.Type.ELITE
	run_state.map.assign([node])
	run_state.current_node = 0
	run_state.finish_battle("player", 50)
	t.check(run_state.open_rewards().is_empty(), "an Epic gives only its gold")

	var kinds := {}
	for i in 60:
		for kind: StringName in run_state.shop_packs():
			kinds[kind] = true
	t.check(kinds.has(&"recipes"), "the shop sells recipe pages")
	var price: int = t.lib.rules.pack_price
	run_state.gold = price
	t.check(run_state.open_pack(&"recipes").is_empty() and run_state.gold == price, "open_pack leaves recipe packs alone")
	var pack: Array[RecipeData] = run_state.open_recipe_pack()
	t.check(pack.size() == t.lib.rules.pack_options and run_state.gold == 0, "the recipe pack is paid")
	t.check(run_state.open_recipe_pack().is_empty(), "no recipe pack without the gold")


func _test_flags() -> void:
	var rules: GameRules = t.lib.rules
	run_state.start_run(t.lib.classes[&"warrior"], 5)
	run_state.gold = rules.pack_price
	rules.recipes_enabled = false
	t.check(run_state.random_recipes(3).is_empty() and run_state.open_recipe_pack().is_empty()
			and run_state.gold == rules.pack_price, "no recipes offered or sold when off")
	for i in 60:
		t.check(not run_state.shop_packs().has(&"recipes"), "no recipe pack in the shop when off")
	rules.recipes_enabled = true


func _test_run_save() -> void:
	_forget()
	var saver: GDScript = load("res://scripts/autoload/run_save.gd")
	var real_path: String = saver.file_path
	saver.file_path = SAVE
	run_state.start_run(t.lib.classes[&"warrior"], 5)
	saver.checkpoint("map")
	t.check(saver.resume() == "map", "the run resumes")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	# What an older run had and is gone now is ignored.
	for key: String in ["charms", "shelved_charms", "last_bond_gains", "recipe_levels", "recipe_elements", "recipe_offer", "buff_tiles", "tile_offer"]:
		data["state"][key] = {"a": [{"r": "res://data/buff_tiles/gone.tres"}]}
	FileAccess.open(SAVE, FileAccess.WRITE).store_string(JSON.stringify(data))
	t.check(saver.resume() == "map", "old runs load")
	saver.clear()
	saver.file_path = real_path


func _entry(card: CardInstance, name: String, art: Texture2D = null) -> Dictionary:
	return {"name": name, "element": 2, "worth": 7, "art": art, "card": card, "turn": 3}


func _test_slot() -> void:
	var saver: GDScript = load("res://scripts/autoload/run_save.gd")
	var real_path: String = saver.file_path
	saver.file_path = SAVE
	run_state.start_run(t.lib.classes[&"warrior"], 5)
	t.check(RunRecipes.entries(run_state).is_empty(), "a new run has an empty slot")
	var cards: Array[CardInstance] = run_state.draw_pile()
	var first: CardInstance = cards[0]
	var merged := CardInstance.new(CardData.merge_of(cards[1].data, cards[2].data))
	run_state.deck.append(merged)
	var stray := CardInstance.new(first.data) # A hero's or a fight-only card: not in the deck.
	var art: Texture2D = load("res://art/backgrounds/main_menu.png")
	var made: Array[Dictionary] = [_entry(first, "First"), _entry(null, "Skill", art), _entry(merged, "Merged"), _entry(stray, "Stray")]
	RunRecipes.keep(run_state, made)
	var kept := RunRecipes.entries(run_state)
	t.check(kept.size() == 4 and kept[0]["card"] == first and kept[2]["card"] == merged and not kept[0].has("turn"), "the slot is kept in order")
	t.check(kept[0]["name"] == first.get_display_name() and kept[0]["element"] == int(first.data.element), "an entry follows its card")
	t.check(kept[3]["card"] == null and kept[3]["name"] == "Stray" and kept[3]["element"] == 2 and kept[3]["worth"] == 7,
			"a card outside the deck stays as an entry without a card")
	var deck: FightDeck = run_state.fight_deck()
	var drawn: Array = deck.hand + deck.pile
	t.check(not drawn.has(first) and not drawn.has(merged) and drawn.has(cards[1]), "slotted cards are not in the fight deck")
	t.check(run_state.draw_pile().has(first), "they stay in the draw pile of the run")

	saver.checkpoint("map")
	run_state.recipe_slot.clear()
	t.check(saver.resume() == "map", "a run with a filled slot resumes")
	var back := RunRecipes.entries(run_state)
	var pile: Array[CardInstance] = run_state.draw_pile()
	t.check(back.size() == 4 and pile.any(func(c: CardInstance) -> bool: return is_same(c, back[0]["card"]))
			and pile.any(func(c: CardInstance) -> bool: return is_same(c, back[2]["card"])), "the saved cards are those of the deck")
	t.check(back[1]["card"] == null and back[1]["name"] == "Skill" and back[1]["element"] == 2 and back[1]["worth"] == 7
			and back[1]["art"] == art, "a hero skill entry comes back")
	t.check(back[2]["card"].data.is_merged_spell() and back[2]["art"] == back[2]["card"].data.art, "a merged spell comes back")

	var removed: CardInstance = back[0]["card"]
	run_state.remove_card(removed)
	back = RunRecipes.entries(run_state)
	t.check(back.size() == 4 and back[0]["card"] == null and back[0]["name"] == "First", "a removed card keeps its entry")

	# The data of the merged spell's card leaves the game: the card and its entry go.
	saver.checkpoint("map")
	var half: String = cards[2].data.resource_path
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	for object: Dictionary in data["objects"]:
		var saved: Variant = object["f"].get("data")
		if saved is Dictionary and saved.has("m"):
			saved["m"][1] = half.get_base_dir().path_join("gone.tres")
	FileAccess.open(SAVE, FileAccess.WRITE).store_string(JSON.stringify(data))
	t.check(saver.resume() == "map" and RunRecipes.entries(run_state).size() == 3, "a card that left the game leaves the slot")

	run_state.end_run(false)
	t.check(run_state.recipe_slot.is_empty(), "the end of a run empties the slot")
	RunRecipes.keep(run_state, made)
	run_state.start_run(t.lib.classes[&"warrior"], 5)
	t.check(run_state.recipe_slot.is_empty(), "so does a new run")
	saver.clear()
	saver.file_path = real_path
