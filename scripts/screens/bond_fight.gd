class_name BondFight
extends RefCounted
## The bond card in a fight: extra in the hand, once per fight, never in the draw or discard pile.

const NOT_READY := "Only while the hero closest to you is standing, and once per fight."

var card: CardInstance ## null without one.
var sim: BattleSim


static func is_bond(piece: CardInstance) -> bool:
	return piece.data.effects.any(func(e: Effect) -> bool: return e is BondEffect)


func start(p_sim: BattleSim, hand: Array[CardInstance]) -> void:
	sim = p_sim
	card = RunState.bond_card()
	if card != null:
		hand.append(card)


func allows(piece: CardInstance) -> bool:
	return not is_bond(piece) or (sim != null and sim.bond_ready())


## The cards a fight can still wait for.
func castable(hand: Array[CardInstance]) -> Array[CardInstance]:
	if card == null or not hand.has(card) or sim.bond_ready():
		return hand
	var rest := hand.duplicate()
	rest.erase(card)
	return rest


## Cards that count towards the hand limit.
func held(hand: Array[CardInstance]) -> int:
	return hand.size() - (1 if card != null and hand.has(card) else 0)


## A small heart in place of the uses of the card, and why it can't be played.
func dress(views: Array[CardView]) -> void:
	for view in views:
		if card == null or view.instance != card:
			continue
		if not view.has_node("BondMark"):
			var mark := BondHearts.create(2, 2, 1)
			mark.name = "BondMark"
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			# Over the uses box (it has no charges), clear of the cost.
			mark.position = Vector2(roundf((view.custom_minimum_size.x - mark.size.x) / 2.0), 30.0)
			view.add_child(mark)
		view.tooltip_text = "" if allows(card) else NOT_READY
