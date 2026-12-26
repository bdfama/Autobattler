class_name ArmyOfTheFallen
extends RefCounted
## Army of the Fallen: a Spirit for every unit of either side that died this fight (both rounds), up to
## SpiritRules.MOST: they came back, so the lower limit of ordinary Spirits does not hold them; one per sim, in LegendCards. Summons, called enemies, Spirits, bombs and totems do not
## count. A fallen hero stays fallen and can still be bought back.

const NOBODY := "Nobody has fallen yet"

## BattleUnit -> true.
var _dead: Dictionary = {}


## A unit that is not summoned died.
func note(unit: BattleUnit) -> void:
	if not unit.is_commander and not unit.is_totem() and not unit.flags.has(TrickRules.BOMB) \
			and not unit.flags.has(CallRules.CALLED):
		_dead[unit] = true


## Spirits the card raises now, for its text.
func count(_sim: BattleSim) -> int:
	return mini(_dead.size(), SpiritRules.MOST)


func refusal(sim: BattleSim) -> String:
	return NOBODY if count(sim) == 0 else ""


func play(sim: BattleSim, level: int) -> void:
	var effect := SpiritEffect.new()
	effect.returned = true
	for i in count(sim):
		if sim.finished:
			return
		effect.summon(sim, level, sim.current_source(), sim._current_element as CardData.Element)
	BuildRelics.flush(sim) # A Spirit that made room may have something to say.
