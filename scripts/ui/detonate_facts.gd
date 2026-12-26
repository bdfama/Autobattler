class_name DetonateFacts
extends RefCounted
## What a Detonate did, read from the events of BattleSim (DetonateSayFx). Pure: no screen, no autoloads.

## With this relic a Detonate keeps the Mult: no `mult` event then, only its flash.
const KEEPS_RELIC := &"endless_fuse"
## Events with which somebody else starts to act: the damage of a hero skill ends there.
const ACTS: Array[String] = ["attack", "spell", "skill", "ability", "boss_skill"]
const WHAT := {FightCounts.Kind.BURN: "Burn", FightCounts.Kind.POISON: "Poison", FightCounts.Kind.THORNS: "Thorns",
	FightCounts.Kind.BLOCK: "Block", FightCounts.Kind.MULT: "Mult", FightCounts.Kind.HEALED: "Healing"}


## Where from `from` on the Detonate ends the Mult, or Endless Fuse flashes instead; -1 = no Detonate.
static func end_of(events: Array[Dictionary], from: int) -> int:
	for i in range(from, events.size()):
		var event := events[i]
		if (event["type"] == "mult" and event["id"] == TeamMult.DETONATE) \
				or (event["type"] == "relic" and event["id"] == KEEPS_RELIC):
			return i
	return -1


## {"mult": the Mult that was used, "over": it went back to x1} of the event end_of() found;
## `now` is the Mult of the sim, which is the one used when it was kept.
static func mult_of(event: Dictionary, now: float) -> Dictionary:
	if event["type"] == "relic":
		return {"mult": now, "over": false}
	var used: float = event["value"] - event["gain"]
	return {"mult": used, "over": used > 1.0}


## All `damage` and `lose_hp` on enemies from `from` up to `to`.
static func damage(events: Array[Dictionary], from: int, to: int, is_enemy: Callable) -> int:
	var sum := 0
	for i in range(from, to):
		var event := events[i]
		if event["type"] in ["damage", "lose_hp"] and is_enemy.call(event["target"]):
			sum += int(event["amount"])
	return sum


## Where the damage of the hero skill at `from` ends.
static func skill_end(events: Array[Dictionary], from: int) -> int:
	for i in range(from + 1, events.size()):
		var event := events[i]
		if event["type"] in ACTS and event.get("unit", "") != events[from]["unit"]:
			return i
	return events.size()


## PERFECT or a cheer comes with these events: he keeps quiet.
static func others_speak(events: Array[Dictionary]) -> bool:
	return events.any(func(e: Dictionary) -> bool: return e["type"] in ["perfect", "big_play"])


## What the card counts, "" for a card that counts nothing to name.
static func what_of(card: CardData) -> String:
	if card != null:
		for effect in card.effects:
			if effect is CountDamageEffect and WHAT.has(effect.count):
				return WHAT[effect.count]
	return ""
