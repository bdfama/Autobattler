class_name RecipeBook
extends RefCounted
## What one Player knows of its secret recipes, kept across runs (SaveManager.recipe_book).
## Every change saves itself; `unseen` is the only field the UI writes.

var _recipes: Array[RecipeData] = []
## Recipe id (String) -> cards of the perfect order found (0-4). Having the id means known.
var _known: Dictionary = {}
## Recipe id (String) -> the first three elements, in order, of a recipe that is still unknown.
var _hints: Dictionary = {}
var _save: Callable
## Shows every recipe with its whole order (development version); what was really found is still kept.
var all_open: bool = false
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
	return all_open or _known.has(String(id))


func order_known(id: StringName) -> int:
	return 4 if all_open else int(_known.get(String(id), 0))


## The first elements of an unknown recipe, in order; empty without a hint.
func hint(id: StringName) -> Array:
	return _hints.get(String(id), []).duplicate()


func count() -> int:
	return _recipes.size() if all_open else _known.size()


## Anything found or hinted: the tab of the book shows.
func is_open() -> bool:
	return all_open or not _known.is_empty() or not _hints.is_empty()


## The recipe and its whole order.
func learn(id: StringName) -> void:
	_find(id, 4)


## Four elements were brewed. Returns {recipe, is_new, near, near_elements, new_hint}: the recipe
## they make, or else an unknown one whose first three elements are right and only the last is
## wrong (its hint). `new_hint`: a hint was stored that was not there before.
func note_brew(elements: Array) -> Dictionary:
	var result := {"recipe": null, "is_new": false, "near": null, "near_elements": [], "new_hint": false}
	var key := RecipeData.key_of(elements)
	for recipe in _recipes:
		if recipe.key() == key:
			result["recipe"] = recipe
			result["is_new"] = not known(recipe.id)
			_find(recipe.id, recipe.right_count(elements))
			return result
	# A recipe without a hint goes first, so every near miss can show something new.
	for hinted: bool in [false, true]:
		for recipe in _recipes:
			if known(recipe.id) or _hints.has(String(recipe.id)) != hinted or recipe.right_count(elements) != 3:
				continue
			var found: Array = recipe.order.slice(0, 3)
			result["near"] = recipe
			result["near_elements"] = found
			if hint(recipe.id) != found:
				_hints[String(recipe.id)] = found.duplicate()
				result["new_hint"] = true
				_mark_new()
			return result
	return result


func _find(id: StringName, order: int) -> void:
	if order <= int(_known.get(String(id), -1)):
		return
	_known[String(id)] = order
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
