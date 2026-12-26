class_name RecipeData
extends Resource
## A secret recipe of one Player: four cards of the right elements in the recipe slot become a
## super skill. It is always a Detonate. The elements decide which recipe it is; every card in
## the right place, counted from the first until the first wrong one, adds +1 to its Mult.
## A field at its default does nothing (RecipeRules reads them).

## An element of a slot that counts as any element (relic Blank Page).
const ANY := -1

@export var id: StringName
@export var display_name: String = "New Recipe"
## The Player whose book it is in (PlayerClassData.id).
@export var for_class: StringName = &"warrior"
## The perfect order, four CardData.Element values.
@export var order: Array[int] = []
## What it does besides damage, for the book.
@export_multiline var text: String = ""
## Works, but borrows the picture and effects of `combo`. To be replaced by a skill of its own.
@export var dummy: bool = false
@export var combo: SkillComboData
## Picture of the skill in the fight screen (RecipeFx); empty for a dummy.
@export var fx: StringName = &""

@export_group("Damage")
## Every enemy, or else only the one with the most HP.
@export var hits_all: bool = true
## Share of (the four cards together x Detonate x Mult x wheel) that each target takes.
@export var power: float = 0.4

@export_group("Enemies hit")
@export var burn: int = 0
@export var poison: int = 0
@export var stun_turns: float = 0.0
@export var silence_turns: int = 0
@export var blind_turns: int = 0
## Washes the enemies to their back row / drags them together in the middle. Bosses stay.
@export var push_back: bool = false
@export var pull_together: bool = false

@export_group("Your side")
## Healing for the team and You, as a share of max HP.
@export var heal: float = 0.0
## HP each hero and You heal, like a card heal (grows with the world on heroes, never on You).
@export var heal_flat: int = 0
## Regen for each hero and You.
@export var regen: int = 0
## The heroes attack faster for this long.
@export var haste_turns: float = 0.0
## Fills the mana of every hero / the charge of your own skills.
@export var charge_heroes: bool = false
@export var charge_own_skills: bool = false
## The Mult the next combo starts at.
@export var next_mult: float = 1.0


## The four elements sorted, so that recipes and slots compare whatever the order.
static func key_of(elements: Array) -> Array:
	var key := elements.duplicate()
	key.sort()
	return key


func key() -> Array:
	return key_of(order)


## The slot with every ANY as an element this recipe needs: the one of its own place when it is
## free, else the first one left. ANY stays when nothing is left.
func filled(elements: Array) -> Array:
	var left := key()
	for element: int in elements:
		if element != ANY:
			left.erase(element)
	var result := elements.duplicate()
	for i in result.size():
		if int(result[i]) == ANY and not left.is_empty():
			result[i] = order[i] if i < order.size() and left.has(order[i]) else left[0]
			left.erase(result[i])
	return result


## A full slot that makes this recipe, in any order.
func fits(elements: Array) -> bool:
	return elements.size() == order.size() and missing(elements) != null


## How many cards are right, counted from the first until the first wrong one.
func right_count(elements: Array) -> int:
	var count := 0
	var full := filled(elements)
	while count < mini(full.size(), order.size()) and int(full[count]) == order[count]:
		count += 1
	return count


## Per element of a slot: 2 = right in its place, counted like right_count; 1 = in the recipe but
## not placed right (each element of the recipe counts once); 0 = not in it.
func matches(elements: Array) -> Array[int]:
	var right := right_count(elements)
	var left: Array = order.slice(right)
	var full := filled(elements)
	var result: Array[int] = []
	for i in elements.size():
		if i < right:
			result.append(2)
			continue
		var at := left.find(int(full[i]))
		result.append(1 if at >= 0 else 0)
		if at >= 0:
			left.remove_at(at)
	return result


## The elements still missing after these, sorted; null when they don't fit this recipe.
func missing(elements: Array) -> Variant:
	var left := key()
	for element: int in filled(elements):
		if not left.has(element):
			return null
		left.erase(element)
	return left
