class_name SkillLines
extends RefCounted
## The one line a damaging hero SKILL gets by its element: extra damage on every target, once per target
## per cast, before the Mult, times the level of the hero. The counts are those of FightCounts.

## Element -> extra damage (per hero level) for every `step` of `kind`; `per` ends the text.
const LINES := {
	CardData.Element.FIRE: {"points": 3, "step": 1, "kind": FightCounts.Kind.BURN, "per": "Burn on the target"},
	CardData.Element.EARTH: {"points": 2, "step": 5, "kind": FightCounts.Kind.THORNS, "per": "5 Thorns on your side"},
	CardData.Element.WATER: {"points": 6, "step": 1, "kind": FightCounts.Kind.BLOCK, "per": "Block on your side"},
	CardData.Element.LIGHT: {"points": 2, "step": 10, "kind": FightCounts.Kind.HEALED, "per": "10 HP healed this fight"},
	CardData.Element.DARK: {"points": 8, "step": 1, "kind": FightCounts.Kind.DEATHS, "per": "unit that died this fight"},
	CardData.Element.LIGHTNING: {"points": 4, "step": 1, "kind": FightCounts.Kind.CARDS, "per": "other card played this turn"},
}
## The SKILLs that deal damage of their own.
const DAMAGING: Array[StringName] = [&"ashblossom", &"cinderbark", &"comet", &"cut_throat", &"dawnseeder", &"fire_nova",
	&"frost_shard", &"frostfern", &"holy_ray", &"nightivy", &"prismroot", &"rootquake", &"shadow_bolt", &"shield_toss",
	&"thornmaw", &"vesperthorn", &"whirlwind"]


static func applies(move: HeroMoveData) -> bool:
	return move != null and move.slot == HeroMoveData.Slot.SKILL and DAMAGING.has(move.id)


## The line under the SKILL text; "" = none. `element` is that of the hero.
static func text(move: HeroMoveData, element: int, hero_level: int) -> String:
	if not applies(move) or not LINES.has(move.element_for(element)):
		return ""
	var line: Dictionary = LINES[move.element_for(element)]
	return "+%d damage per %s." % [line["points"] * hero_level, line["per"]]


## The extra of one target for the cast `made` (FusionRules); 0 once that target had it.
static func extra(sim: BattleSim, made: Dictionary, target: BattleUnit) -> int:
	var move := made["data"] as HeroMoveData
	var unit: BattleUnit = made["unit"]
	if not applies(move) or unit.team != BattleSim.Team.PLAYER or unit.companion or not LINES.has(made["element"]):
		return 0
	var done: Dictionary = made.get_or_add("line_done", {})
	if done.has(target.id):
		return 0
	done[target.id] = true
	var line: Dictionary = LINES[made["element"]]
	var count: float = sim.counts.other_cards(sim, unit) if line["kind"] == FightCounts.Kind.CARDS \
		else sim.counts.of(line["kind"], sim, target)
	return int(count / line["step"]) * line["points"] * unit.level
