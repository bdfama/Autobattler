class_name DavidTarget
extends RefCounted
## A card for ONE hero without an area waits for a click, and David can be that one when an effect on it can
## work on him (heal, Regen, Block, Shield, Thorns, cleanse, dodge): play_spell(card, sim.commander). Every
## single-ally effect then goes to him, but for what only a hero can use (Rage, APT, Crit, SKILL), which is
## skipped. CardData.not_on_player leaves him out. Played without a choice it picks as ever.

const ONE_HERO: Array[Effect.Target] = [Effect.Target.ALLY, Effect.Target.WEAKEST_ALLY, Effect.Target.STRONGEST_ALLY]
const HERO_STATS: Array[String] = ["speed", "crit", "crit_damage", "mana", "burn_hits"]
## BattleBot heals and protects him below this share of his HP.
const BOT_BELOW := 0.5


static func is_one_ally(effect: Effect) -> bool:
	return effect != null and effect.target in ONE_HERO and effect.target_count == 1


## Protection, healing and cleansing: what puts David on the list.
static func helps(effect: Effect) -> bool:
	return effect != null and (effect.covers_player() or effect is CleanseEffect)


static func hero_only(effect: Effect) -> bool:
	if effect is ManaEffect or effect is RiseEffect:
		return true
	if effect is ApplyStatusEffect:
		return (effect as ApplyStatusEffect).status == BattleUnit.Status.RAGE
	return effect is StatModEffect and not effect.covers_player() \
		and (effect as StatModEffect).stats.keys().any(func(key: String) -> bool: return key in HERO_STATS)


## Whether this effect of the card makes the player click who gets it. A weakest-hero effect that is no heal
## picks by itself, and so does a buff on a card that also goes for an enemy.
static func asks_click(data: CardData, effect: Effect) -> bool:
	if not is_one_ally(effect):
		return false
	if effect is HealEffect and effect.target != Effect.Target.STRONGEST_ALLY:
		return true
	return effect.target != Effect.Target.WEAKEST_ALLY and not data.aims_at_enemies()


static func clicks(data: CardData) -> bool:
	return data.effects.any(func(e: Effect) -> bool: return asks_click(data, e))


## Whether David can be chosen for the single-ally effects of this card.
static func takes(data: CardData) -> bool:
	if data.not_on_player:
		return false
	return not data.you_effects.is_empty() or (clicks(data) \
		and data.effects.any(func(e: Effect) -> bool: return is_one_ally(e) and helps(e)))


## Whether David is on the list of a card that asks who gets its SELF effects.
static func takes_self(data: CardData) -> bool:
	return not data.not_on_player and data.effects.any(func(e: Effect) -> bool:
		return e != null and e.target == Effect.Target.SELF and helps(e))


## Whether `card` can be dragged on or clicked at David now (the screen asks this).
static func can(sim: BattleSim, card: CardInstance) -> bool:
	return sim.commander.is_alive() and takes(card.data) and sim.card_refusal(card) == ""


## Whether a single-ally effect of the card that resolves now goes to David (or is skipped, hero_only()).
static func chosen_for(sim: BattleSim, source: BattleUnit, effect: Effect) -> bool:
	return source.is_commander and is_one_ally(effect) and sim._chosen == sim.commander and not sim._reacting \
		and sim._spell.get("david", false)


## David's share of HP is under BOT_BELOW and under that of every hero.
static func bot_wants(sim: BattleSim) -> bool:
	var share := float(sim.commander.hp) / sim.commander.max_hp
	return share < BOT_BELOW and sim.living(BattleSim.Team.PLAYER).all(func(u: BattleUnit) -> bool:
		return u.is_totem() or float(u.hp) / u.max_hp > share)


## Whom BattleBot clicks for a card that asks: David by bot_wants(), else the weakest hero for a heal or
## protection and the strongest for a buff. Null leaves it to the card.
static func bot_pick(sim: BattleSim, data: CardData) -> BattleUnit:
	if data.is_aimed() or not clicks(data):
		return sim.commander if takes(data) and bot_wants(sim) else null
	if takes(data) and bot_wants(sim):
		return sim.commander
	var heroes: Array[BattleUnit] = []
	heroes.assign(sim.living(BattleSim.Team.PLAYER).filter(func(u: BattleUnit) -> bool: return not u.is_totem()))
	if heroes.is_empty():
		return sim.commander if takes(data) else null
	var protects := data.effects.any(func(e: Effect) -> bool: return is_one_ally(e) and helps(e))
	return TargetRules.ranked(heroes, Effect.Target.WEAKEST_ALLY if protects else Effect.Target.STRONGEST_ALLY)
