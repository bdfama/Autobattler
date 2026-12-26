class_name HaloWispEffect
extends Effect
## The four Legendary HaloWisp cards. The rules are in WispCards (BattleSim.wisp_cards).

enum Kind {
	DRUNK, ## A random spell now and at the start of the next 2 turns.
	ADHD, ## The cards in hand get other costs this turn.
	SAINT, ## Mult x2 and a hand full of Bridges; only without doubles in the deck.
	SEXY, ## One mob fights on your side for the rest of the fight.
}

## Also sets `target`: only SEXY is aimed at an enemy, so only that card asks for a click.
@export var kind: Kind = Kind.DRUNK:
	set(value):
		kind = value
		target = Target.ENEMY if value == Kind.SEXY else Target.YOU
## Card text of this effect alone; empty = the short fallback.
@export_multiline var description: String = ""


func _init() -> void:
	target = Target.YOU


func apply(sim: BattleSim, _source: BattleUnit, _level: int, _focus: BattleUnit = null) -> void:
	sim.wisp_cards.play(sim, kind)


func describe(_level: int) -> String:
	if description != "":
		return description
	match kind:
		Kind.DRUNK:
			return "HaloWisp casts a random spell for 3 turns"
		Kind.ADHD:
			return "HaloWisp shuffles the costs of your cards this turn"
		Kind.SAINT:
			return "No spell twice in your deck: fill your hand with Bridges, Mult x2"
	return "Charm a mob: it fights for you"


func describe_in(level: int, _circle: bool) -> String:
	return describe(level)
