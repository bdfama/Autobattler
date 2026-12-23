class_name CharmData
extends Resource
## A timed charm. During a fight the charms charge one at a time, from left to right
## (CharmSequence); a full one goes off and does everything its fields say (CharmRules).
## A field at its default does nothing, so an effect is a mix of a few fields.

@export var id: StringName
@export var display_name: String = "New Charm"
@export var art: Texture2D
@export var rarity: CardData.Rarity = CardData.Rarity.COMMON
## Seconds it charges: about 2 = rush, 3 = build-up, 5 or more = stall.
@export var charge_seconds: float = 3.0

@export_group("Condition")
## What must be true when it goes off, else the whole charm passes without effect. Empty = always.
## front, merged, unmerged, heroes: at least `need` such heroes at the start of the fight
## (unmerged: and none merged). mono: at least `need` heroes, all of one element.
## cards: `need` cards played since last time. first: only the first time in a fight.
@export var condition: StringName = &""
@export var need: int = 0

@export_group("Mult")
## Added to the Mult.
@export var add: float = 0.0
## Multiplies `add` by a count. Empty = once. card: cards played since last time.
## gold: per `per_amount` gold. elements: different elements among your heroes.
## bosses: bosses beaten this run. laps: how often it went off in this fight, this time included.
@export var per: StringName = &""
@export var per_amount: int = 1
## Multiplies the Mult, once per combo: again after a break or a Detonate. 1 = off.
@export var times: float = 1.0

@export_group("Chain")
## The chain jumps to this element (CardData.Element) and keeps its Mult. With several,
## they take turns.
@export var jump: Array[int] = []
## Jumps to the element all heroes share (with condition mono).
@export var jump_to_heroes: bool = false
## What the next cards get for `window_seconds`. same, opposite: the next card of the same or
## opposite element gives `window_amount` times its Mult. big_card: the next card of at least
## `window_need` energy gives `window_amount` extra Mult. detonate: the next Detonate uses
## `window_amount` times the Mult. link: the two `elements` chain with each other.
@export var window: StringName = &""
@export var window_seconds: float = 0.0
@export var window_amount: float = 0.0
@export var window_need: int = 0
@export var elements: Array[int] = []
## Help against a wrong element. soften: until it goes off again a break leaves `guard_amount`
## of the Mult. forgive: the next wrong element breaks nothing (never more than one saved up).
@export var guard: StringName = &""
@export var guard_amount: float = 0.0

@export_group("Team")
## Shield and healing for the whole team and You, as a share of max HP (0.1 = 10%).
@export var shield: float = 0.0
@export var heal: float = 0.0
## The shield only goes to heroes in the front rows.
@export var shield_front_only: bool = false
## One special effect. reaction: `special_amount` extra Mult if a reaction happened in the last
## 3 s. crit: the next attack of every hero is a crit. mana: merged heroes gain `special_amount`
## of a mana bar. burn: all enemies burn. cleanse: removes debuffs from your side. hurry: the next
## charm charges `special_amount` times as fast. pain: You lose `special_amount` of max HP, never
## the last one. repeat: sets off the charm to its left again.
@export var special: StringName = &""
@export var special_amount: float = 0.0

@export_group("Offer")
## Player class that gets it offered (PlayerClassData.id); empty = every class.
@export var for_class: StringName = &""
## Does nothing for a player without heroes, so it is not offered to one.
@export var needs_heroes: bool = false
## Filled in by build_description(): {add}, {times}, {need}, {per_amount}, {seconds}
## (window_seconds), {window} (window_amount), {window_need}, {shield}, {heal}, {guard},
## {special} and {special_percent}; shield, heal and guard as percentages.
@export_multiline var text: String = ""


func build_description() -> String:
	return text.format({"add": _number(add), "times": _number(times), "need": need, "per_amount": per_amount,
		"seconds": _number(window_seconds), "window": _number(window_amount), "window_need": window_need,
		"shield": roundi(shield * 100.0), "heal": roundi(heal * 100.0), "guard": roundi(guard_amount * 100.0),
		"special": _number(special_amount), "special_percent": roundi(special_amount * 100.0)})


static func _number(value: float) -> String:
	return str(snappedf(value, 0.01)).trim_suffix(".0")
