extends RefCounted
## The secret recipes on screen: slot, brew, picture, book, pages. Part of tests/run_tests.gd.
## Uses the recipe data only for names and elements, so numbers may change.

var t ## The test run: check(), card() and lib.
var state: Node
var saves: Node
var kit: GDScript ## Loaded late: these need the autoloads.


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")
	saves = t.root.get_node("SaveManager")


func run() -> void:
	var had_recipes: bool = t.lib.rules.recipes_enabled
	var had_charms: bool = t.lib.rules.charms_enabled
	t.lib.rules.recipes_enabled = true
	t.lib.rules.charms_enabled = false
	kit = load("res://scripts/ui/recipe_kit.gd")
	var data: Dictionary = saves._recipe_data.duplicate(true)
	saves._recipe_data.clear()
	saves._recipe_books.clear()
	state.start_run(t.lib.classes[&"warrior"], 5)
	await _test_slot()
	await _test_brew()
	await _test_respin()
	await _test_fx()
	await _test_book()
	await _test_pages()
	await _test_screens()
	saves._recipe_data = data
	saves._recipe_books.clear()
	state.recipe_offer.clear()
	state.recipe_levels.clear()
	t.lib.rules.recipes_enabled = had_recipes
	t.lib.rules.charms_enabled = had_charms


func _recipe(id: StringName) -> RecipeData:
	for recipe: RecipeData in state.recipes():
		if recipe.id == id:
			return recipe
	return null


func _fill(sim: BattleSim, elements: Array) -> void:
	for element: int in elements:
		sim.recipes._add("Card", element, 200, null)


## Four elements that are no recipe.
func _no_recipe() -> Array:
	for a in range(1, 7):
		for b in range(1, 7):
			var found: Array = [a, b, a, b]
			if state.recipes().all(func(r: RecipeData) -> bool:
					return r.right_count(found) < 2 and r.key() != RecipeData.key_of(found)):
				return found
	return []


func _sim() -> BattleSim:
	var sim: BattleSim = t._spell_sim()
	sim.use_recipes(state.recipes(), {})
	sim.start()
	return sim


func _texts(node: Node) -> Array:
	return node.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)


func _test_slot() -> void:
	var recipe := _recipe(&"warrior_elemental_crown")
	var book: RecipeBook = kit.book()
	var sim := _sim()
	var slot: Control = load("res://scripts/ui/recipe_slot.gd").new().setup(sim.recipes, book)
	t.root.add_child(slot)
	await t.process_frame
	t.check(_texts(slot).has("Wait for your turn.") and _texts(slot).has("Recipe slot, free") and not slot.get_node("RecipesButton").visible,
			"closed slot says when it opens, no book button yet")
	t.check(not slot.takes(slot.get_global_rect().get_center()), "a closed slot takes nothing")
	slot.refresh(true)
	t.check(slot.takes(slot.get_global_rect().get_center()) and not slot.takes(Vector2(900, 600)), "an open slot takes a drop on it")
	_fill(sim, [recipe.order[0]])
	slot.refresh(true)
	t.check(_texts(slot).has("No recipe you know. Try something new?"), "nothing known fits")
	book._find(recipe.id, 2)
	slot.refresh(true)
	await t.process_frame
	await t.process_frame
	t.check(_texts(slot).has(recipe.display_name) and _texts(slot).has("1 in order")
			and slot.get_node("Content/Cell_0").get_meta(&"gold") and slot.get_node("Content/Cell_1/Ghost") != null
			and slot.get_node("Content/Cell_1/Ghost").tooltip_text == CardData.element_name(recipe.order[1]),
			"a known recipe shows its gain, a gold edge and the next element")
	t.check(slot.fits(recipe.order[1]).has(recipe) and slot.fits(recipe.order[0]).is_empty(), "which cards fit")
	_fill(sim, [recipe.order[1]])
	slot.refresh(true)
	await t.process_frame
	t.check(slot.get_node_or_null("Content/Cell_2/Ghost") == null, "no ghost beyond the order known")
	t.check(slot.get_node("RecipesButton").visible, "the book button shows once something is known")
	t.check(_texts(slot).has("Drag to reorder.") and not slot.get_node("Brew").visible, "two cards can be reordered")
	_fill(sim, [CardData.Element.DARK, CardData.Element.DARK])
	slot.refresh(true)
	await t.process_frame
	t.check(slot.get_node("Brew").visible and _texts(slot).has("No recipe you know. Try it!"), "two right cards are no recipe")
	sim.recipes.slot.clear()
	_fill(sim, recipe.order)
	slot.refresh(true)
	await t.process_frame
	t.check(_texts(slot).has("Right order!"), "a known recipe in order")
	sim.recipes.slot.clear()
	var secret := _recipe(&"warrior_frozen_flame")
	_fill(sim, secret.order)
	slot.refresh(true)
	await t.process_frame
	t.check(_texts(slot).has("No recipe you know. Try it!") and not _texts(slot).has(secret.display_name), "an unknown one stays secret")
	slot.free()


func _brew(elements: Array, note: Dictionary) -> Control:
	var sim := _sim()
	_fill(sim, elements)
	sim.recipes.seal()
	var brew: Control = load("res://scripts/ui/recipe_brew.gd").new()
	t.root.add_child(brew)
	brew.play(sim.recipes.pending(), note, sim.recipes.slot.duplicate())
	return brew


func _test_brew() -> void:
	var recipe := _recipe(&"warrior_elemental_crown")
	var brew := _brew(recipe.order.duplicate(), {"recipe": recipe, "is_new": true, "near": null})
	var done := [0]
	brew.finished.connect(func() -> void: done[0] += 1)
	brew.advance(0.6)
	t.check(_texts(brew).has("NICE!") and _texts(brew).has("New recipe!"), "NICE at once")
	brew.skip()
	t.check(_texts(brew).has("PERFECT!") and brew.find_child("Total", true, false) != null and done[0] == 0,
			"a click jumps to the wheel's result")
	var wheel: Control = brew.get_node("Wheel")
	t.check(wheel.part_at_top() == wheel.lit, "the wheel stops on the rolled part")
	brew.skip()
	brew.skip()
	t.check(done[0] == 1, "the next click ends it, once")
	await t.process_frame
	var wrong: Array = recipe.order.duplicate()
	wrong.reverse()
	brew = _brew(wrong, {"recipe": recipe, "is_new": false, "near": null})
	brew.advance(0.6)
	brew.skip()
	t.check(_texts(brew).has("NICE!") and not _texts(brew).has("PERFECT!") and _texts(brew).has("Wrong order"),
			"the wrong order: half damage in the sum")
	brew.free()
	brew = _brew(_no_recipe(), {"recipe": null, "near": recipe, "near_elements": [1, 1, 1]})
	brew.advance(0.6)
	t.check(_texts(brew).has("No recipe") and _texts(brew).has("Half damage, no effect. Your Mult stays.")
			and _texts(brew).has("Almost! Only the last one is wrong:") and brew.get_node_or_null("Wheel") == null, "a miss, almost")
	brew.speed = 4.0
	brew.advance(1.0)
	await t.process_frame
	t.check(not is_instance_valid(brew), "a miss ends by itself, faster at speed 4")
	await _test_marks()


## The relic "Second Spin": the show waits after the wheel for one paid spin more, or Keep.
func _test_respin() -> void:
	var recipe := _recipe(&"warrior_elemental_crown")
	var relics: Array[RelicData] = [load("res://data/relics/second_spin.tres")]
	var sim := _sim()
	sim.relic_rules = RelicRules.create(relics, {}, sim.rng)
	_fill(sim, recipe.order.duplicate())
	t.check(sim.recipes.respin_cost() == 0 and not sim.recipes.respin(), "no spin before the slot is sealed")
	sim.recipes.seal()
	t.check(sim.recipes.respin_cost() == 10, "one more spin costs 10 gold")
	var brew: Control = load("res://scripts/ui/recipe_brew.gd").new()
	brew.respin_cost = sim.recipes.respin_cost()
	brew.respin = func() -> Dictionary:
		sim.recipes.respin()
		return sim.recipes.pending()
	t.root.add_child(brew)
	brew.play(sim.recipes.pending(), {"recipe": recipe, "is_new": false, "near": null}, sim.recipes.slot.duplicate())
	var done := [0]
	brew.finished.connect(func() -> void: done[0] += 1)
	brew.skip()
	brew.advance(10.0)
	brew.skip()
	var again: Button = brew.find_child("SpinAgain", true, false)
	t.check(again != null and done[0] == 0, "the show waits for your choice")
	again.pressed.emit()
	t.check(sim.recipes.respin_cost() == 0, "once per recipe")
	brew.skip()
	var plan := sim.recipes.pending()
	t.check(brew.find_child("SpinAgain", true, false) == null and brew.get_node("Wheel").lit == plan["part"]
			and brew.find_children("Total", "", true, false).size() == 1
			and brew.find_children("Sum_Wheel", "", true, false).size() == 1, "the new result replaces the old one")
	brew.skip()
	t.check(done[0] == 1, "and the next click ends it")
	await t.process_frame


## The three cards of a near recipe are marked, the wrong last one is not.
func _test_marks() -> void:
	var recipe := _recipe(&"warrior_elemental_crown")
	var brew := _brew(_no_recipe(), {"recipe": null, "near": recipe, "near_elements": recipe.order.slice(0, 3)})
	brew.advance(0.6)
	t.check(_marked(brew, &"near") == 3 and brew.get_node_or_null("Wheel") == null, "a near miss marks three cards")
	brew.free()


func _marked(brew: Control, key: StringName) -> int:
	return brew.find_children("Card_*", "Panel", true, false).filter(
			func(c: Panel) -> bool: return c.get_meta(key, false)).size()


func _test_fx() -> void:
	for recipe: RecipeData in [_recipe(&"warrior_elemental_crown"), _recipe(&"warrior_solar_flare")]:
		var fx: Control = load("res://scripts/ui/recipe_fx.gd").new()
		t.root.add_child(fx)
		var seen: Array[String] = []
		fx.hit.connect(func() -> void: seen.append("hit"))
		fx.finished.connect(func() -> void: seen.append("done"))
		fx.play(recipe, recipe.order, [Vector2(600, 300)] as Array[Vector2])
		fx.advance(0.8)
		t.check(seen.is_empty(), "%s: no hit yet" % recipe.id)
		fx.advance(0.1)
		t.check(seen == ["hit"] and (recipe.fx != &"" or not fx.find_children("*", "AnimatedSprite2D", true, false).is_empty()),
				"%s hits at 0.85 s" % recipe.id)
		await t.process_frame
		fx.advance(2.0)
		t.check(seen == ["hit", "done"], "%s ends" % recipe.id)
		await t.process_frame


func _test_book() -> void:
	var known := _recipe(&"warrior_elemental_crown")
	var hinted := _recipe(&"warrior_solar_flare")
	var secret := _recipe(&"warrior_frozen_flame")
	var book: RecipeBook = kit.book()
	book._hints[String(hinted.id)] = [3, 3, 3]
	book.unseen = true
	var host := Control.new()
	t.root.add_child(host)
	var button: Button = load("res://scripts/ui/recipe_book_button.gd").new()
	button.host = host
	host.add_child(button)
	t.check(button.visible, "the book button shows")
	button.pressed.emit()
	await t.process_frame
	var view: Control = host.get_node("RecipeBook")
	t.check(view.find_children("Entry_*", "Control", true, false).size() == state.recipes().size()
			and _texts(view).has("%d of %d found" % [book.count(), state.recipes().size()]), "every recipe and the count")
	t.check(view.find_child("Entry_%s" % known.id, true, false).find_child("Title", true, false).text == known.display_name,
			"a known one has its name")
	var almost: Node = view.find_child("Entry_%s" % hinted.id, true, false)
	t.check(almost.find_children("Unknown*", "Label", true, false).size() == 1, "a hinted one shows 3 and a question mark")
	var hidden: Node = view.find_child("Entry_%s" % secret.id, true, false)
	t.check(_texts(hidden).has("Secret recipe") and not _texts(hidden).has(secret.display_name)
			and hidden.find_children("Unknown*", "Label", true, false).size() == 4, "the others stay secret")
	t.check(t.paused and not book.unseen, "the game stands still and the news is seen")
	view.free()
	t.check(not t.paused, "and goes on after")
	host.free()


func _test_pages() -> void:
	var known := _recipe(&"warrior_elemental_crown")
	var new_one := _recipe(&"warrior_frozen_flame")
	state.recipe_offer.assign([known, new_one])
	var host := Control.new()
	t.root.add_child(host)
	var script: GDScript = load("res://scripts/ui/recipe_page_picker.gd")
	var picker: Control = script.open_offer(host)
	await t.process_frame
	t.check(picker != null and _texts(picker).has("Choose a page") and _texts(picker).has("Lv 2: double damage")
			and _texts(picker).has("New recipe"), "pages to learn or upgrade")
	picker.find_child("Page_1", true, false).pressed.emit()
	t.check(kit.book().known(new_one.id) and state.recipe_offer.is_empty(), "taking a page learns it")
	await t.process_frame
	state.recipe_offer.assign([known])
	picker = script.open_offer(host)
	await t.process_frame
	picker.find_child("Skip", true, false).pressed.emit()
	t.check(state.recipe_offer.is_empty() and not state.recipe_levels.has(known.id), "skipping takes none")
	await t.process_frame
	var page: RecipeData = t.root.get_node("CardDB").recipe_boosts()[0]
	state.recipe_elements[int(page.boost)] = 1
	state.recipe_offer.assign([page])
	picker = script.open_offer(host)
	await t.process_frame
	t.check(_texts(picker).has("+50% damage") and _texts(picker).has("Now +50%") and _texts(picker).has("Upgrade your recipes for this run.")
			and picker.find_child("BigElement", true, false) != null, "an element page")
	var messages: Array = []
	picker.finished.connect(func(message: String) -> void: messages.append(message))
	picker.find_child("Page_0", true, false).pressed.emit()
	t.check(messages == ["Upgraded: %s." % page.display_name] and state.recipe_elements[int(page.boost)] == 2, "and taking it")
	await t.process_frame
	state.recipe_elements.clear()
	host.free()


func _test_screens() -> void:
	state.recipe_offer.assign([_recipe(&"warrior_solar_flare")])
	var map: Control = load("res://scenes/screens/map.tscn").instantiate()
	t.root.add_child(map)
	await t.process_frame
	t.check(map.get_node_or_null("RecipePagePicker") != null and map.find_children("Charm_*", "Button", true, false).is_empty()
			and map.get_node_or_null("RecipesButton") != null, "the map: pages, the book button, no charm seats")
	map.free()
	var host := Control.new()
	t.root.add_child(host)
	var team: Control = load("res://scripts/ui/team_screen.gd").open(host, 2)
	await t.process_frame
	t.check(team.find_children("Charm_*", "Button", true, false).is_empty() and team.get_node_or_null("RecipesButton") != null,
			"the Relics tab has no charm seats")
	host.free()
	state.recipe_offer.clear()
	state.gold = 999
	var shop: Control = load("res://scenes/screens/shop.tscn").instantiate()
	t.root.add_child(shop)
	await t.process_frame
	shop.set("_pack", &"recipes")
	shop.set("_pack_sold", false)
	shop._build()
	shop._buy_pack()
	await t.process_frame
	var picker: Control = shop.get_node_or_null("RecipePagePicker")
	t.check(picker != null and state.gold == 999 - t.lib.rules.pack_price, "the shop sells a recipe pack")
	if picker != null:
		picker.find_child("Skip", true, false).pressed.emit()
	await t.process_frame
	shop.free()
