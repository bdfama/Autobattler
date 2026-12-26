class_name DavidHeal
extends RefCounted
## A card that heals one hero can be put on David too: play_spell(card, sim.commander). Everything on it for one
## hero then goes to him; what cannot work on him is skipped by the effect itself. Played without a choice it
## picks as ever.

const ONE_HERO: Array[Effect.Target] = [Effect.Target.ALLY, Effect.Target.WEAKEST_ALLY, Effect.Target.STRONGEST_ALLY]
## BattleBot heals him below this share of his HP.
const BOT_BELOW := 0.5


static func is_one_hero_heal(effect: Effect) -> bool:
	return effect is HealEffect and effect.target in [Effect.Target.ALLY, Effect.Target.WEAKEST_ALLY] and effect.target_count == 1


static func takes(effects: Array) -> bool:
	return effects.any(is_one_hero_heal)


## Whether `card` can be dragged on or clicked at David now (the screen asks this).
static func can(sim: BattleSim, card: CardInstance) -> bool:
	return sim.commander.is_alive() and takes(card.data.effects) and sim.card_refusal(card) == ""


## Whether an effect for one hero of the card that resolves now goes to David.
static func chosen_for(sim: BattleSim, source: BattleUnit, target: Effect.Target, count: int) -> bool:
	return source.is_commander and count == 1 and target in ONE_HERO and sim._chosen == sim.commander and not sim._reacting \
		and takes(sim._spell.get("effects", []))


## David's share of HP is under BOT_BELOW and under that of every hero.
static func bot_wants(sim: BattleSim) -> bool:
	var share := float(sim.commander.hp) / sim.commander.max_hp
	return share < BOT_BELOW and sim.living(BattleSim.Team.PLAYER).all(func(u: BattleUnit) -> bool:
		return u.is_totem() or float(u.hp) / u.max_hp > share)
