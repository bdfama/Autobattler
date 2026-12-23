extends RefCounted
## The run side of the secret recipes: the book, pages, offers, the shop pack, the flags and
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
	var had: Array = [rules.charms_enabled, rules.recipes_enabled]
	rules.charms_enabled = false
	rules.recipes_enabled = true
	var save_file: String = save_manager.SAVE_PATH
	var old_save := FileAccess.get_file_as_string(save_file) if FileAccess.file_exists(save_file) else ""
	_test_book()
	_test_book_is_saved()
	_test_pages()
	_test_offers_and_shop()
	_test_flags()
	_test_run_save()
	rules.charms_enabled = had[0]
	rules.recipes_enabled = had[1]
	if old_save == "":
		DirAccess.remove_absolute(save_file)
	else:
		FileAccess.open(save_file, FileAccess.WRITE).store_string(old_save)
	save_manager.load_game()
	run_state.end_run(false)
	run_state.deck.clear()
	run_state.board.clear()
	run_state.recipe_offer.clear()
	run_state.recipe_levels.clear()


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
	var near := book.note_brew([5, 1, 3, 1])
	t.check(near["recipe"] == null and near["near"].id == &"b" and near["near_elements"] == [1, 1, 5] and not book.unseen,
			"the same hint again is said but not new")
	var nothing := book.note_brew([1, 5, 3, 3])
	t.check(nothing["recipe"] == null and nothing["near"] == null and nothing["near_elements"].is_empty(), "two of four give nothing")
	book.note_brew([1, 1, 5, 6])
	t.check(book.hint(&"b").is_empty() and book.known(&"b"), "a found recipe needs no hint")
	t.check(book.note_brew([1, 1, 5, 2])["near"] == null, "known recipes give no hint")

	book = _book()
	book.learn(&"a")
	t.check(book.known(&"a") and book.order_known(&"a") == 4 and book.unseen, "a learned recipe has its order")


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
	t.check(run_state.recipe_offer.is_empty() and run_state.recipe_levels.is_empty(), "no pages at the start of a run")
	var all: Array[RecipeData] = run_state.recipes()
	t.check(all.size() == 25 and all.all(func(r: RecipeData) -> bool: return r.for_class == &"warrior"), "the recipes of this Player")
	var book: RecipeBook = save_manager.recipe_book(&"warrior")
	var unknown := func(r: RecipeData) -> bool: return not book.known(r.id)

	var pages: Array[RecipeData] = run_state.random_recipes(3)
	t.check(pages.size() == 3 and pages.all(unknown) and _different(pages), "three new ones when nothing is known")
	book.learn(all[0].id)
	pages = run_state.random_recipes(3)
	t.check(pages.size() == 3 and pages.filter(unknown).size() == 2 and pages.has(all[0]), "two new ones and an upgrade")
	for i in 5:
		book.learn(all[i].id)
	for i in 20:
		pages = run_state.random_recipes(3)
		t.check(pages.size() == 3 and pages.filter(unknown).size() == 2 and _different(pages), "never more than two new ones")
	for recipe in all:
		book.learn(recipe.id)
	pages = run_state.random_recipes(3)
	t.check(pages.size() == 3 and _different(pages), "only upgrades when all are known")

	_forget()
	book = save_manager.recipe_book(&"warrior")
	run_state.apply_recipe_page(all[0])
	t.check(book.order_known(all[0].id) == 4 and run_state.recipe_levels.is_empty(), "a new page is learned")
	run_state.apply_recipe_page(all[0])
	run_state.apply_recipe_page(all[0])
	t.check(run_state.recipe_levels == {all[0].id: 3}, "a known one gets a level")
	run_state.start_run(t.lib.classes[&"warrior"], 5)
	t.check(run_state.recipe_levels.is_empty() and book.known(all[0].id), "levels are of one run, the book stays")


func _different(pages: Array[RecipeData]) -> bool:
	return pages.all(func(r: RecipeData) -> bool: return pages.count(r) == 1)


func _test_offers_and_shop() -> void:
	_forget()
	run_state.start_run(t.lib.classes[&"warrior"], 5)
	var node := MapNode.new()
	node.encounter = t.lib.encounters[&"slimes"]
	run_state.map.assign([node])
	run_state.current_node = 0
	for type: MapNode.Type in [MapNode.Type.FIGHT, MapNode.Type.ELITE, MapNode.Type.BOSS]:
		node.type = type
		run_state.recipe_offer.clear()
		run_state.finish_battle("player", 50)
		t.check(run_state.recipe_offer.size() == (0 if type == MapNode.Type.FIGHT else 3)
				and run_state.charm_offer.is_empty(), "pages after node type %d" % type)
	var chosen: RecipeData = run_state.recipe_offer[1]
	t.check(not run_state.take_recipe_offer(3) and run_state.take_recipe_offer(1) and run_state.recipe_offer.is_empty(), "take one page")
	t.check(save_manager.recipe_book(&"warrior").known(chosen.id), "and it is learned")
	run_state.recipe_offer = run_state.random_recipes(3)
	run_state.skip_recipe_offer()
	t.check(run_state.recipe_offer.is_empty(), "skip the offer")

	var kinds := {}
	for i in 60:
		kinds[run_state.shop_pack()] = true
	t.check(kinds.has(&"recipes") and not kinds.has(&"charms"), "the shop sells recipe pages instead of charms")
	var price: int = t.lib.rules.pack_price
	run_state.gold = price
	t.check(run_state.open_pack(&"recipes").is_empty() and run_state.gold == price, "open_pack leaves recipe packs alone")
	var pack: Array[RecipeData] = run_state.open_recipe_pack()
	t.check(pack.size() == t.lib.rules.pack_options and run_state.gold == 0, "the recipe pack is paid")
	t.check(run_state.open_recipe_pack().is_empty(), "no recipe pack without the gold")


func _test_flags() -> void:
	var rules: GameRules = t.lib.rules
	var charm: CharmData = t.lib.charms[&"coin"]
	run_state.start_run(t.lib.classes[&"warrior"], 5)
	t.check(run_state.charm_offer.is_empty() and run_state.random_charms(50).is_empty(), "no charms offered")
	t.check(not run_state.add_charm(charm) and run_state.charms.is_empty(), "none given")
	run_state.gold = rules.pack_price
	t.check(run_state.open_charm_pack().is_empty() and run_state.gold == rules.pack_price, "none sold")

	run_state.charms.assign([charm])
	run_state.charm_offer.assign([charm])
	run_state.settle_charms()
	t.check(run_state.charms.is_empty() and run_state.charm_offer.is_empty(), "charms of an old run are put aside")
	rules.charms_enabled = true
	run_state.settle_charms()
	t.check(run_state.charms == [charm] and run_state.shelved_charms.is_empty(), "and come back with the flag")
	rules.charms_enabled = false

	rules.recipes_enabled = false
	t.check(run_state.random_recipes(3).is_empty() and run_state.open_recipe_pack().is_empty()
			and run_state.gold == rules.pack_price, "no recipes offered or sold when off")
	for i in 60:
		t.check(run_state.shop_pack() != &"recipes", "no recipe pack in the shop when off")
	rules.recipes_enabled = true


func _test_run_save() -> void:
	_forget()
	var saver: GDScript = load("res://scripts/autoload/run_save.gd")
	var real_path: String = saver.file_path
	saver.file_path = SAVE
	run_state.start_run(t.lib.classes[&"warrior"], 5)
	var all: Array[RecipeData] = run_state.recipes()
	run_state.recipe_levels = {all[0].id: 2}
	run_state.recipe_offer.assign([all[1], all[2]])
	t.lib.rules.charms_enabled = true
	run_state.add_charm(t.lib.charms[&"coin"])
	t.lib.rules.charms_enabled = false
	saver.checkpoint("map")
	run_state.recipe_levels = {}
	run_state.recipe_offer.clear()
	t.check(saver.resume() == "map" and run_state.recipe_levels == {all[0].id: 2}
			and run_state.recipe_offer == [all[1], all[2]], "levels and offer are saved")
	t.check(run_state.charms.is_empty() and run_state.shelved_charms.size() == 1, "a resumed run plays without its charms")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	for key: String in ["recipe_levels", "recipe_offer", "shelved_charms"]:
		data["state"].erase(key)
	FileAccess.open(SAVE, FileAccess.WRITE).store_string(JSON.stringify(data))
	t.check(saver.resume() == "map" and run_state.recipe_levels.is_empty() and run_state.recipe_offer.is_empty(), "old runs load")
	saver.clear()
	saver.file_path = real_path
