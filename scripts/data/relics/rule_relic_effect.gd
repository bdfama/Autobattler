class_name RuleRelicEffect
extends RelicEffect
## A relic of the Nature + Mech set. `mods` are plain stat changes, `rule` switches on special
## behaviour in RelicRules. All numbers live in `values`; `text` shows them as {name}. Names
## that start with "cost_" are the drawback, which The Rulebreaker's Dice leaves out.

enum Growth {
	NONE,
	WIN, ## +1 stack per win.
	WIN_KEEP_ALIVE, ## +1 per win, -1 when a hero fell.
	FLAWLESS, ## +1 per win without a fallen hero, else half of the stacks are lost.
	HARD_WIN, ## +1 per win in which a hero fell.
	FAST_WIN, ## +1 per win within values.fast seconds (and gold), -1 after values.slow.
	CHANGED, ## +1 per win when the team or its skills changed since the last fight.
}

@export var rule: StringName = &""
@export var values: Dictionary = {}
## Keys of `values` that count times the world of the fight.
@export var per_world: Array[String] = []
## [{"who": String, "when": String, "stat": String, "value": key in `values`, "-key" = minus}].
## See RelicRules for the words that `who`, `when` and `stat` know.
@export var mods: Array[Dictionary] = []
@export_multiline var text: String = ""
@export var growth: Growth = Growth.NONE
@export var max_stacks: int = 0
## Who the relic is for (same words as `who`); it is only offered when you own such a hero.
## "cards:<element>" = or with three cards of that element.
@export var needs: String = ""
## The Rulebreaker's Dice may roll this one.
@export var on_dice: bool = true


func describe() -> String:
	var shown := {}
	for key: String in values:
		var value: float = values[key]
		shown[key] = str(int(value)) if value == floorf(value) else str(snappedf(value, 0.01))
	var line := text.format(GameRules.attack_placeholders(shown, values))
	if growth != Growth.NONE:
		line += " (max %d stacks)" % max_stacks
	return line
