class_name CharmData
extends Resource
## A charm: one of the few seats that raise the team's Mult (TeamMult). Charms apply left
## to right after the base gains, so adding first and multiplying later gives more.

enum Op { ADD, TIMES, COPY, KEEP }

@export var id: StringName
@export var display_name: String = "New Charm"
@export var art: Texture2D
@export var rarity: CardData.Rarity = CardData.Rarity.COMMON
@export var op: Op = Op.ADD
## What counts. ADD: reaction, crit, kill, card, same, opposite, dusk, big_card, skill, time, heroes, elements, gold, bosses.
## TIMES: mono, few_heroes, front, merged, unmerged, cards. COPY: mirror.
## KEEP: forgive, soften, link.
@export var rule: StringName
## ADD: Mult per count. TIMES: the factor. soften: the share of a broken combo that stays.
@export var amount: float = 0.0
## Threshold of the rule: seconds (time), gold, energy (big_card), or number of heroes or cards.
## forgive: wrong elements per fight that break nothing.
@export var need: int = 0
## link: the elements (CardData.Element) that chain with each other.
@export var elements: Array[int] = []
## Player class that gets it offered (PlayerClassData.id); empty = every class.
@export var for_class: StringName = &""
## Does nothing for a player without heroes, so it is not offered to one.
@export var needs_heroes: bool = false
## {amount}, {percent} (amount as a percentage) and {need} are filled in by build_description().
@export_multiline var text: String = ""


func build_description() -> String:
	return text.format({"amount": str(snappedf(amount, 0.01)).trim_suffix(".0"), "percent": roundi(amount * 100.0), "need": need})
