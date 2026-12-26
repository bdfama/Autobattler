class_name LegendEffect
extends Effect
## The Legendary cards Stolen Hour, Déjà Vu, Prism Night, Army of the Fallen, Reckoning and Shared Fate.
## The rules are in LegendCards (BattleSim.legends).

enum Kind {
	STOLEN_HOUR, ## The turn ends; the enemies miss it.
	DEJA_VU, ## The hand becomes the cards of last turn.
	PRISM_NIGHT, ## Every card is every element for 2 turns.
	ARMY, ## The fallen of both sides rise as Spirits.
	RECKONING, ## Damage per different status on each enemy, which then go.
	SHARED_FATE, ## David and one hero share their gains.
}

const TEXTS := {
	Kind.STOLEN_HOUR: "The turn ends now and a new one begins. Your heroes attack, Burn and Regen tick, SKILLs move on." \
		+ " The enemies miss their turn.",
	Kind.DEJA_VU: "Your hand becomes the cards you played last turn. Not this card.",
	Kind.PRISM_NIGHT: "For 2 turns every card is every element. Nothing breaks the Mult, and every breakout can go off.",
	Kind.ARMY: "Everything that died this fight, yours and theirs, rises as a Spirit on your side for 2 turns. At most 8.",
	Kind.RECKONING: "Deal 20 damage to every enemy for each different status on it: Burn, Poison, Weak, Shock, Stun,"
		+ " Silence, Slow, Blind. Then remove them.",
	Kind.SHARED_FATE: "Pick a hero. For the rest of the fight, every Block, Shield, Thorns, Regen and heal that %s"
		+ " gets, that hero gets too, and the other way round.",
}

@export var kind: Kind = Kind.STOLEN_HOUR:
	set(value):
		kind = value
		# Shared Fate asks for a click on a hero; the others have nothing to aim at or click.
		target = Target.ALLY if value == Kind.SHARED_FATE else Target.YOU


func _init() -> void:
	target = Target.YOU


func apply(sim: BattleSim, _source: BattleUnit, level: int, _focus: BattleUnit = null) -> void:
	sim.legends.play(sim, kind, level)


func has_target() -> bool:
	return false


func describe(_level: int) -> String:
	return TEXTS[kind] % PlayerClassData.card_name() if kind == Kind.SHARED_FATE else TEXTS[kind]


func describe_in(level: int, _circle: bool) -> String:
	return describe(level)
