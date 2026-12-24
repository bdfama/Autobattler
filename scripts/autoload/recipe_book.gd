class_name RecipeBook
extends RefCounted
## What one Player knows of its secret recipes, kept across runs (SaveManager.recipe_book).
## Every change saves itself; `unseen` is the only field the UI writes.

var _recipes: Array[RecipeData] = []
## Recipe id (String) -> cards of the perfect order found (0-4). Having the id means known.
var _known: Dictionary = {}
## Recipe id (String) -> the three elements found of a recipe that is still unknown.
var _hints: Dictionary = {}
var _save: Callable
## Something new since the book was last looked at.
var unseen: bool = false:
	set(value):
		if unseen == value:
			return
		unseen = value
		_changed()


## `data` is what to_json() gave; `save` writes it away.
func _init(recipes: Array[RecipeData] = [], data: Dictionary = {}, save: Callable = Callable()) -> void:
	_recipes = recipes
	var known_data: Variant = data.get("known", {})
	if known_data is Dictionary:
		for id: String in known_data:
			_known[id] = clampi(int(known_data[id]), 0, 4)
	var hint_data: Variant = data.get("hints", {})
	if hint_data is Dictionary:
		for id: String in hint_data:
			if hint_data[id] is Array:
				_hints[id] = hint_data[id].map(func(e: Variant) -> int: return int(e))
	unseen = bool(data.get("unseen", false))
	_save = save # Last, so loading saves nothing.


func to_json() -> Dictionary:
	return {"known": _known, "hints": _hints, "unseen": unseen}


func known(id: StringName) -> bool:
	return _known.has(String(id))


func order_known(id: StringName) -> int:
	return _known.get(String(id), 0)


## The elements found of an unknown recipe, sorted; empty without a hint.
func hint(id: StringName) -> Array:
	return _hints.get(String(id), []).duplicate()


func count() -> int:
	return _known.size()


## Anything found or hinted: the tab of the book shows.
func is_open() -> bool:
	return not _known.is_empty() or not _hints.is_empty()


## The recipe and its whole order.
func learn(id: StringName) -> void:
	_find(id, 4)


## Four elements were brewed. Returns {recipe, is_new, near, near_elements, same, new_hint}: the
## recipe they make, or else an unknown one that shares exactly three of them (its hint). `partial`
## is the partial recipe of the brew and goes first, so one recipe is shown, not two. `same`: near
## is the partial. `new_hint`: a hint was stored that was not there before.
func note_brew(elements: Array, partial: RecipeData = null) -> Dictionary:
	var result := {"recipe": null, "is_new": false, "near": null, "near_elements": [],
		"same": partial == null, "new_hint": false}
	var key := RecipeData.key_of(elements)
	for recipe in _recipes:
		if recipe.key() == key:
			var right := recipe.right_count(elements)
			result["recipe"] = recipe
			result["is_new"] = not known(recipe.id)
			_find(recipe.id, 4 if right >= 3 else right) # With three right the fourth is certain.
			result["same"] = partial == null # `near` stays empty here.
			return result
	if partial != null and not known(partial.id) and _shared(partial, key).size() == 3:
		_note_near(partial, _shared(partial, key), result, partial)
		return result
	# A recipe without a hint goes first, so every near miss can show something new.
	for hinted: bool in [false, true]:
		for recipe in _recipes:
			if known(recipe.id) or _hints.has(String(recipe.id)) != hinted:
				continue
			var shared := _shared(recipe, key)
			if shared.size() != 3:
				continue
			_note_near(recipe, shared, result, partial)
			return result
	return result


## Puts `recipe` in `result` as the near one and stores its hint.
func _note_near(recipe: RecipeData, shared: Array, result: Dictionary, partial: RecipeData) -> void:
	result["near"] = recipe
	result["near_elements"] = shared
	result["same"] = recipe == partial
	if hint(recipe.id) != shared:
		_hints[String(recipe.id)] = shared.duplicate()
		result["new_hint"] = true
		_mark_new()


## The elements of `key` that the recipe needs too, each as often as both have it.
func _shared(recipe: RecipeData, key: Array) -> Array:
	var left := recipe.key()
	var shared: Array = []
	for element: Variant in key:
		if left.has(int(element)):
			left.erase(int(element))
			shared.append(int(element))
	return shared


func _find(id: StringName, order: int) -> void:
	if known(id) and order <= order_known(id):
		return
	_known[String(id)] = maxi(order, order_known(id))
	_hints.erase(String(id))
	_mark_new()


func _mark_new() -> void:
	if unseen:
		_changed()
	else:
		unseen = true


func _changed() -> void:
	if _save.is_valid():
		_save.call()
