class_name LegendEffect
extends Effect
## The Legendary cards Stolen Hour, Déjà Vu, Prism Night and Army of the Fallen. The rules are in
## LegendCards (BattleSim.legends).

enum Kind {
	STOLEN_HOUR, ## The turn ends; the enemies miss it.
	DEJA_VU, ## The hand becomes the cards of last turn.
	PRISM_NIGHT, ## Every card is every element for 2 turns.
	ARMY, ## The fallen of both sides rise as Spirits.
}

const TEXTS := {
	Kind.STOLEN_HOUR: "The turn ends now and a new one begins. Your heroes attack, Burn and Regen tick, SKILLs move on." \
		+ " The enemies miss their turn.",
	Kind.DEJA_VU: "Your hand becomes the cards you played last turn. Not this card.",
	Kind.PRISM_NIGHT: "For 2 turns every card is every element. Nothing breaks the Mult, and every breakout can go off.",
	Kind.ARMY: "Everything that died this fight, yours and theirs, rises as a Spirit on your side for 2 turns. At most 8.",
}

@export var kind: Kind = Kind.STOLEN_HOUR


func _init() -> void:
	target = Target.YOU # Nothing to aim at or click.


func apply(sim: BattleSim, _source: BattleUnit, level: int, _focus: BattleUnit = null) -> void:
	sim.legends.play(sim, kind, level)


func has_target() -> bool:
	return false


func describe(_level: int) -> String:
	return TEXTS[kind]


func describe_in(level: int, _circle: bool) -> String:
	return describe(level)
