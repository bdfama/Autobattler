class_name RunRecipes
extends RefCounted
## The recipe slot between fights (`RunState.recipe_slot`, saved with the run): what is in it stays
## until brewed. Entries are those of RecipeRules.carried(); the run stores the art as its path
## ("art_path"), so a missing picture never breaks a save.


## Call when a fight is won, with BattleSim.recipes.carried().
static func keep(run: Node, entries: Array[Dictionary]) -> void:
	var kept: Array[Dictionary] = []
	for entry in entries:
		var art: Texture2D = entry.get("art")
		var path := art.resource_path if art != null else ""
		kept.append({"name": entry["name"], "element": entry["element"], "worth": entry["worth"],
			"card": _owned(run, entry), "art_path": "" if path.contains("::") else path})
	run.recipe_slot = kept


## What is in the slot now, for RecipeRules.load_slot(). A card that left the deck (removed, merged
## away, a hero's or a fight-only card) keeps its name, element, worth and art, with "card" null.
static func entries(run: Node) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for saved: Dictionary in run.recipe_slot:
		var card := _owned(run, saved)
		var path: String = saved.get("art_path", "")
		var art: Texture2D = null
		if card != null:
			art = card.data.art
		elif path != "" and ResourceLoader.exists(path):
			art = load(path) as Texture2D
		# A card may have leveled up or merged since it went in.
		result.append({"name": card.get_display_name() if card != null else saved["name"],
			"element": int(card.data.element) if card != null else saved["element"],
			"worth": saved["worth"], "card": card, "art": art})
	return result


## The cards of the deck that sit in the slot, so they are not drawn.
static func held(run: Node) -> Array[CardInstance]:
	var result: Array[CardInstance] = []
	for saved: Dictionary in run.recipe_slot:
		var card := _owned(run, saved)
		if card != null:
			result.append(card)
	return result


static func _owned(run: Node, entry: Dictionary) -> CardInstance:
	var card: CardInstance = entry.get("card")
	return card if card != null and run.deck.has(card) else null
