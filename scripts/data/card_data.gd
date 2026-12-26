class_name CardData
extends Resource
## One card. Create a new card in the FileSystem dock:
## right click data/cards > Create New > Resource > CardData, then pick its kind.
##   HERO  - places a unit on the board. Fill in "Hero".
##   SPELL - played during a fight, comes back with the deck. Fill in "Spell".
##   ITEM  - attached to a hero on the board. Fill in "Item".
##   PLAYER - like a spell, but it powers up you, the player (block, thorns...). Fill in "Spell".
##   SKILL - takes a gear slot on a hero. Active: has "Spell" > effects, cast when the
##           hero's mana is full. Passive: no effects, only the bonuses in "Passive skill or
##           item", which always work. Two active skills of different elements on one hero fuse into a
##           combo skill (SkillComboData in data/combos).

enum Kind { HERO, SPELL, ITEM, PLAYER, CURSE, SKILL }
enum Element { NEUTRAL, WATER, EARTH, FIRE, DARK, LIGHT, LIGHTNING }
## How a card acts on the combo (TeamMult). CHAIN: fits after the same or the opposite element and
## raises the Mult. BRIDGE: always fits, adds a little (GameRules.mult_bridge_card), and lets the next Chain card have any
## element. DETONATE: hits with double the Mult and ends the combo.
enum ComboType { CHAIN, BRIDGE, DETONATE }
enum Rarity { COMMON, UNCOMMON, RARE, LEGENDARY, EPIC }
## Every element, in the order the UI lists them. Opposites: TeamMult.OPPOSITES.
const ELEMENTS: Array[Element] = [Element.FIRE, Element.WATER, Element.EARTH, Element.LIGHTNING, Element.LIGHT, Element.DARK]
## Picks the bonuses a spell gets per level (BattleSim.play_spell).
enum SpellGroup { NONE, DAMAGE, HEALING, BUFF, DEBUFF }

## Area of an aimed spell: a circle, a cross, or a horizontal or vertical line across the board.
## CROSS: the aimed cell and its row and column as far as the radius.
enum AimShape { CIRCLE, ROW, COLUMN, CONE, CROSS }

## From this radius a circle is "a large circle" in texts.
const LARGE_RADIUS := 2.0

## Unique id. Leave empty to use the file name.
@export var id: StringName
@export var display_name: String = "New Card"
@export var kind: Kind = Kind.SPELL
@export var element: Element = Element.NEUTRAL
@export var combo_type: ComboType = ComboType.CHAIN
@export var rarity: Rarity = Rarity.COMMON
## Energy to play it.
@export_range(0, 9) var cost: int = 1
@export var art: Texture2D
## Leave empty to build the text automatically.
@export_multiline var description: String = ""
## Story text, shown in the big hover text.
@export_multiline var flavor_text: String = ""

@export_group("Hero")
@export var unit: UnitData

@export_group("Spell")
## What the spell does, in order.
@export var effects: Array[Effect] = []
## Radius in board cells of the circle the spell is aimed at; for ROW and COLUMN half the thickness
## of the line. 0 = not aimed.
@export var aim_radius: float = 0.0
@export var aim_shape: AimShape = AimShape.CIRCLE
@export var spell_group: SpellGroup = SpellGroup.NONE
## A card for one hero that can't be put on David (DavidTarget).
@export var not_on_player: bool = false
## Out of the deck once played, until the next fight (FightDeck).
@export var once_per_battle: bool = false
## Played on David these resolve instead of `effects` and nothing lingers.
@export var you_effects: Array[Effect] = []

@export_group("Stays on the board")
## Turns an aimed spell stays on the cells it hit; 0 = it does not stay.
@export_range(0, 2) var linger_turns: int = 0
## What it does when a turn ends to the units standing in it then: damage (enemies), heal or Block
## (heroes). `amount` is per turn.
@export var linger_effects: Array[Effect] = []
## fire / poison / rain / storm / light / dark; empty = by element.
@export var linger_kind: StringName

@export_group("Player skill")
## The strong one of the pair: needs a full meter (UltimateRules) instead of turns.
@export var ultimate: bool = false
## What it adds after each beaten boss, with {placeholders} of the effect's `values`.
@export var awakenings: Array[String] = []
## Turns it takes to be ready; 0 = the usual (player_charge_turns).
@export_range(0, 9) var charge_turns: int = 0
## Playing it means choosing one of these, which is then what is played.
@export var choices: Array[CardData] = []

@export_group("Skill")
## Mana the hero needs to cast this skill (if the hero has no ability of its own).
@export var skill_mana: int = 60

@export_group("Passive skill or item")
## Bonuses at item level 1. Each level adds the same amount again.
@export var bonus_attack: int = 0
@export var bonus_hp: int = 0
## Extra attacks per turn (steps of 0.25).
@export var bonus_attacks: float = 0.0
## Percent points of extra critical hit chance.
@export var bonus_crit: int = 0
## Points of Strength.
@export var bonus_strength: int = 0
## Block at the start of a fight, the same at every level.
@export var bonus_block: int = 0
## Points of Thorns at the start of a fight.
@export var bonus_thorns: int = 0
## StatModEffect key -> amount that holds the whole fight ("hurt", "crit_damage", "mend", ...).
@export var bonus_stats: Dictionary = {}
## Effects applied on every hit by the hero holding it, in the element of this card.
## Points for each level of the hero that wears it.
@export var bonus_attack_per_level: int = 0
@export var bonus_magic_per_level: int = 0
@export var bonus_defense_per_level: int = 0
@export var bonus_hp_per_level: int = 0
## A rule of its own (HeroRules), and what it does.
@export var gear_rule: StringName
## Numbers of the rule per hero level; `gear_text` shows them as {key}.
@export var gear_values: Dictionary = {}
## HeroMoveData id of the SKILL this item gives a hero. You use its `effects` instead.
@export var gear_skill: StringName
@export_multiline var gear_text: String = ""
@export var item_on_hit_effects: Array[Effect] = []
## Hit-count passive: every Nth basic attack of the holder gets the bonus below. 0 = off.
@export var every_n_attacks: int = 0
## Extra damage in the element of this card on that attack. Grows with level.
@export var nth_attack_damage: int = 0
## Turns that attack stuns its target (bosses: half).
@export var nth_attack_stun: float = 0.0
@export var nth_attack_stun_per_level: float = 0.0

@export_group("Gives cards")
## The card this skill puts in your deck while its wearer fights (RunState.granted_cards).
@export var granted_card: CardData
@export var granted_count: int = 0
## Thorns of that card on top of its own, per point of the wearer's DEF.
@export var granted_thorns_per_def: float = 0.0

@export_group("Economy")
## Price in the shop. 0 = default price for its rarity.
@export var shop_price: int = 0
## Can show up as a reward or in the shop.
@export var in_reward_pool: bool = true
## Always level 1: no upgrades, raises or spell merges.
@export var fixed_level: bool = false
## Once played it leaves the run's deck (FightDeck.put_away, event `card_gone`).
@export var once_per_run: bool = false

## Only this class (PlayerClassData.id) finds and plays the card. Empty = every class.
@export var for_class: StringName

## First world (act) it is offered in.
@export var min_act: int = 1

## Gold for each enemy the card's own damage kills, and for being in a brewed recipe (in any
## order); per level above 1 comes on top.
@export var gold_on_kill: int = 0
@export var gold_on_kill_per_level: int = 0
@export var gold_in_recipe: int = 0
@export var gold_in_recipe_per_level: int = 0

@export_group("Unlocking")
@export var unlocked_by_default: bool = true
## Gems needed to unlock this card in the main menu.
@export var unlock_cost_gems: int = 0
## Switched off: never offered, listed or dealt (ContentLibrary.active_cards), but still loads by id.
@export var shelved: bool = false

## StatModEffect keys that only matter to a unit that attacks or casts.
const ATTACK_STATS: Array[String] = ["strength", "crit", "crit_damage", "speed", "mana", "hit", "leech", "leech_both", "burn_hits", "reaction_hit"]

## The level bonuses of spells in points (BattleSim); the mark points grow with card_power.
const LEVEL_MARK := 6
const LEVEL_MARK_HIGH := 12
const LEVEL_LOW_HEAL := 8 ## Extra below half HP.
const LEVEL_MEND := 8
const LEVEL_HEAL_CUT := 10

## A merged spell (merge_of): the two cards it was made of, else empty. Never saved as a file.
var halves: Array[CardData] = []
## The card of a hero: what it does (HeroMoveData). A merged hero has both ultimates in one card.
var moves: Array[HeroMoveData] = []
## Effects that come from the first half.
var _first_effects: int = 0
var _first_linger: int = 0
## False while your class wears no items: texts leave out what a card does on You. RunState sets it.
static var on_you_text: bool = true
static var _merged: Dictionary = {} ## id -> merged CardData, so equal merges share one resource.

const DEFAULT_PRICES := {
	Rarity.COMMON: 45,
	Rarity.UNCOMMON: 55,
	Rarity.RARE: 70,
	Rarity.LEGENDARY: 130,
	Rarity.EPIC: 100,
}


func get_shop_price() -> int:
	return shop_price if shop_price > 0 else DEFAULT_PRICES[rarity]


## A new copy of a hero levels up the one you own. Spells keep separate copies in the deck, but
## a new copy during a run upgrades all of them (RunState.acquire). Items exist once (ItemRules).
func merges() -> bool:
	return kind == Kind.HERO


## Spells and player cards are cast during the fight.
func is_castable() -> bool:
	return kind == Kind.SPELL or kind == Kind.PLAYER


## This ULTIMATE and one more in one card (a merged hero).
func with_move(move: HeroMoveData, stats: Dictionary) -> CardData:
	var both: CardData = duplicate()
	both.moves = moves + ([move] as Array[HeroMoveData])
	both.display_name = "%s + %s" % [display_name, move.display_name]
	both.description = "%s\n%s" % [description, move.describe_with(stats)]
	return both


## Gear (items and skills) is equipped in a hero's item slots.
func is_gear() -> bool:
	return kind == Kind.ITEM or kind == Kind.SKILL


## A skill that always works instead of being cast.
func is_passive() -> bool:
	return kind == Kind.SKILL and effects.is_empty()


func is_aimed() -> bool:
	return is_castable() and aim_radius > 0.0


## Aimed cards: the circle is for enemies if any effect targets them, else for allies.
func aims_at_enemies() -> bool:
	return effects.any(func(e: Effect) -> bool: return e != null and e.targets_enemies()) \
		or moves.any(func(m: HeroMoveData) -> bool: return m.pick == HeroMoveData.Pick.ENEMY)


## Castable cards with a SELF effect: played on a chosen unit (BattleSim.play_spell focus).
## Draw and energy effects have no target and don't count.
func needs_target() -> bool:
	return is_castable() and not is_aimed() and effects.any(func(e: Effect) -> bool:
		return e != null and e.target == Effect.Target.SELF and not (e is DrawCardsEffect or e is GainEnergyEffect))


## Real cards: what you draw and play during a fight. Heroes and gear live on the bench
## and in the bag instead.
func is_combat_card() -> bool:
	return is_castable() or kind == Kind.CURSE


## The card text for `level`; {you} in data texts is the figure's name (PlayerClassData.card_name()).
func build_description(level: int = 1) -> String:
	var text := _build_description(level)
	if once_per_battle:
		text = (text + " Once per battle.").strip_edges()
	return PlayerClassData.fill_you(text)


func _build_description(level: int) -> String:
	if description != "":
		return _with_gold(description, level)
	match kind:
		Kind.HERO:
			if is_totem():
				return unit.describe_totem(level)
			return unit.describe() if unit != null else "No unit set."
		Kind.ITEM:
			return _item_description(level)
		_:
			if is_passive():
				var own := "" if not on_you_text or gear_rule != &"" or your_strength(level) == 0 else " On %s: +%d Strength per world." % [PlayerClassData.card_name(), your_strength(level)]
				return _item_description(level) + ("." if own != "" and gear_text == "" and granted_card == null else "") + own
			if not choices.is_empty():
				return "Choose. " + " ".join(PackedStringArray(choices.map(func(c: CardData) -> String:
					return "%s: %s" % [c.display_name, c.build_description(level)])))
			var parts: PackedStringArray = []
			var before := "" # Who the previous effect reached: not named twice.
			var skip := 0
			for i in effects.size():
				var effect := effects[i]
				if skip > 0:
					skip -= 1
				elif effect != null and level >= effect.from_level:
					var who := effect.noun(true) if effect.target != Effect.Target.SELF else ""
					var part := _effect_text(effect, level)
					var plain := effect.noun(is_aimed() and effect.targets_enemies() == aims_at_enemies())
					var named := _named(effect, plain)
					if named != plain:
						who = named
						if not part.contains(named):
							part = part.replace(plain, named).replace(Effect.sentence(plain), Effect.sentence(named))
					if who != before or who == "":
						parts.append(part)
					elif effect.target != Effect.Target.YOU:
						parts.append(_shorten(part, who, effect.is_plural()))
					elif parts[-1].begins_with(who + " gains ") and part.begins_with(who + " gains "):
						parts[-1] += " and " + part.substr((who + " gains ").length())
					else:
						parts.append(part)
					before = who
					skip = _repeats_per_hit(i, level)
					if skip > 0:
						parts.append(_shorten(_effect_text(effects[i + 1], level), effects[i + 1].noun(false), false) + " each time")
			var text := ". ".join(parts) + ("." if parts.size() > 0 else "")
			# Effects word their area as a circle; lines rename it.
			if is_aimed() and _area_words() != "":
				text = text.replace("in the circle", _area_words())
			if not is_aimed() and is_castable():
				# One enemy without an area: the player clicks it (BattleSim.card_picks).
				text = text.replace("the strongest enemy", "the chosen enemy").replace("the weakest enemy", "the chosen enemy")
			if kind == Kind.CURSE:
				return "When drawn: %s Then it leaves your hand." % text if text != "" else "Does nothing. Stays in your hand."
			if kind == Kind.SKILL:
				var cast := GameRules.after_text(skill_turns()) + ": " + text
				if gear_skill == &"":
					return cast
				return "%s On %s: %s" % [_item_description(level), PlayerClassData.card_name(), cast] if on_you_text else _item_description(level)
			if linger_turns > 0:
				text = (text + " " + linger_text(level)).strip_edges()
			if not you_effects.is_empty():
				text += " " + _you_text(level)
			if is_merged_spell():
				text += " " + merge_text(level)
			for stage in range(1, mini(level, awakenings.size() + 1)):
				text += " " + awakening_text(stage)
			text = _with_gold(text, level)
			var bonus := level_bonus_text(level)
			return text + " " + bonus if bonus != "" else text


## "On DAVID: gain 3 Regen."
func _you_text(level: int) -> String:
	var parts: PackedStringArray = []
	for effect in you_effects:
		if effect != null:
			var part := effect.describe(level - 1)
			# "On DAVID:" already says who.
			parts.append((part.left(1).to_lower() + part.substr(1)).trim_prefix("the chosen hero "))
	return "On %s: %s." % [PlayerClassData.card_name(), ". ".join(parts)]


## "in the row", "in a cross"...; "" keeps "in the circle".
func _area_words() -> String:
	match aim_shape:
		AimShape.ROW:
			return "in the row"
		AimShape.COLUMN:
			return "in the column"
		AimShape.CROSS:
			return "in a cross"
		AimShape.CIRCLE:
			return "in a large circle" if aim_radius >= LARGE_RADIUS else ""
	return ""


## Who `effect` reaches as a card says it: David is named on a protecting or healing card for all heroes and
## on a card for one hero that he can be chosen for; a clicked hero is "a hero".
func _named(effect: Effect, plain: String) -> String:
	if not is_castable() or plain == "":
		return plain
	if effect.target == Effect.Target.ALL_ALLIES:
		return plain + HealRules.and_you() if effect.covers_player() and not ShieldRules.names_you(effects, effect) else plain
	if not DavidTarget.asks_click(self, effect):
		return plain
	# With `you_effects` David gets something else, told apart.
	var david := you_effects.is_empty() and DavidTarget.takes(self) and not DavidTarget.hero_only(effect)
	if is_aimed():
		return "%s or %s" % [plain, PlayerClassData.card_name()] if david else plain
	var one := "a hero or totem" if effect is HealEffect and (effect as HealEffect).missing_percent > 0 else "a hero"
	return "%s or %s" % [PlayerClassData.card_name(), one] if david else one


## Damage a card that grows with your build does now, without the Mult; -1 = it does not grow.
## `level` is the card level (CardInstance.effect_level()).
func live_damage(sim: BattleSim, level: int) -> int:
	return LiveDamage.of(self, sim, level)


## live_damage() with nothing built up yet.
func base_damage(sim: BattleSim, level: int) -> int:
	return LiveDamage.of(self, sim, level, false)


func gold_text(level: int = 1) -> String:
	var parts: PackedStringArray = []
	if gold_on_kill > 0:
		parts.append("Kill: +%d gold." % (gold_on_kill + gold_on_kill_per_level * (level - 1)))
	if gold_in_recipe > 0:
		parts.append("In a recipe: +%d gold." % (gold_in_recipe + gold_in_recipe_per_level * (level - 1)))
	return " ".join(parts)


func _with_gold(text: String, level: int) -> String:
	var gold := gold_text(level)
	if gold == "":
		return text
	return gold if text == "" else text + " " + gold


## "Stays 2 turns: 100 damage at the end of each turn to enemies in it."; empty when it does not stay.
func linger_text(level: int = 1) -> String:
	if linger_turns <= 0:
		return ""
	var parts: PackedStringArray = []
	for effect in linger_effects:
		if effect is DamageEffect:
			parts.append("%d damage at the end of each turn to enemies in it" % (effect as DamageEffect).get_amount(level - 1))
		elif effect is HealEffect:
			parts.append("%d healing at the end of each turn to heroes in it" % (effect as HealEffect).get_amount(level - 1))
		elif effect is BlockEffect:
			parts.append("1 Block at the end of each turn to heroes in it")
	var text := "Stays %d turn%s: %s." % [linger_turns, "" if linger_turns == 1 else "s", " and ".join(parts)]
	return text.replace("to heroes in it", "to heroes in it" + HealRules.and_you()) if you_effects.is_empty() else text


func lingering_kind() -> StringName:
	if linger_kind != &"":
		return linger_kind
	return {Element.FIRE: &"fire", Element.WATER: &"rain", Element.EARTH: &"poison", Element.LIGHTNING: &"storm",
		Element.LIGHT: &"light", Element.DARK: &"dark"}.get(element, &"light")


## The bonus a castable card has at `level` because of its spell_group; "" = none.
func level_bonus_text(level: int) -> String:
	if not is_castable() or level < 2:
		return ""
	var parts: PackedStringArray = []
	match spell_group:
		SpellGroup.DAMAGE:
			parts.append("marks react +%d damage" % (LEVEL_MARK_HIGH if level >= 4 else LEVEL_MARK))
			if level >= 3 and not effects.any(func(e: Effect) -> bool: return e is DamageEffect and e.pierce >= 100):
				parts.append("+15% ignores Block")
			if level >= 4:
				parts.append("20% Crit")
		SpellGroup.HEALING:
			parts.append("+%d below half HP" % LEVEL_LOW_HEAL)
			if level >= 3:
				parts.append("heals %d HP over 1 turn" % LEVEL_MEND)
			if level >= 4:
				parts.append("cleanses 1, overheal becomes Block")
		SpellGroup.BUFF:
			if level >= 3:
				parts.append("next skill %s sooner" % GameRules.charge_text(GameRules.charge_share(10)))
			if level >= 4:
				parts.append("kills renew it")
		SpellGroup.DEBUFF:
			if level >= 3:
				parts.append("enemies get %d less from heals" % LEVEL_HEAL_CUT)
			if level >= 4:
				parts.append("jumps once on death")
	return "Bonus: %s." % ", ".join(parts) if not parts.is_empty() else ""


## "They get ..." or "Apply 3 Burn" instead of naming the same targets again.
static func _shorten(text: String, who: String, plural: bool) -> String:
	var owner := "their" if plural else "its"
	for mine: String in [who + "'s", who + "'"] + (["an enemy's"] if who.begins_with("the enemy") else []):
		text = text.replace(Effect.sentence(mine), Effect.sentence(owner)).replace(mine, owner)
	# "Deal 10 damage. Stun it for 1 turn."
	if who == "the enemy":
		text = text.replace(" an enemy ", " it ")
	var subject := "They" if plural else "It"
	var object := "them" if plural else "it"
	if Effect.sentence(who) == who:
		# A name ("DAVID or a hero"): capitals only where a sentence starts.
		if text.begins_with(who):
			text = subject + text.substr(who.length())
		return text.replace(who, object)
	return text.replace(Effect.sentence(who), subject).replace(" to " + who, "").replace(who, object)


## How many effects after `i` are told as one "... each time": the same status once for every hit.
func _repeats_per_hit(i: int, level: int) -> int:
	var hit := effects[i] as DamageEffect
	if hit == null or hit.hits < 2 or i + hit.hits >= effects.size():
		return 0
	var first := effects[i + 1] as ApplyStatusEffect
	if first == null:
		return 0
	for k in range(2, hit.hits + 1):
		var other := effects[i + k] as ApplyStatusEffect
		if other == null or other.target != first.target or _effect_text(other, level) != _effect_text(first, level):
			return 0
	return hit.hits


## Effects on the aimed side only reach the circle, and say so.
func _effect_text(effect: Effect, level: int) -> String:
	return effect.describe_in(level - 1, is_aimed() and effect.targets_enemies() == aims_at_enemies())


func _item_description(level: int) -> String:
	var parts: PackedStringArray = []
	var stats: PackedStringArray = []
	for entry: Array in [[bonus_attack_per_level, "ATTACK"], [bonus_magic_per_level, "MAGIC"], [bonus_defense_per_level, "DEFENSE"], [bonus_hp_per_level, "HP"]]:
		if entry[0] != 0:
			stats.append("%+d %s" % [gear_points(entry[0], level), entry[1]])
	if not stats.is_empty():
		parts.append(StatModEffect.join_words(stats) + " per hero level")
	if bonus_attack != 0:
		parts.append("+%d attack" % (bonus_attack * level))
	if bonus_hp != 0:
		parts.append("+%d HP" % (bonus_hp * level))
	if bonus_block != 0:
		parts.append("start with %d Block" % bonus_block)
	if bonus_thorns != 0:
		parts.append("start with %d Thorns" % (bonus_thorns * level))
	if bonus_attacks != 0.0:
		parts.append(GameRules.attacks_text(bonus_attacks * level))
	if bonus_crit != 0:
		parts.append("+%d%% Crit" % (bonus_crit * level))
	if bonus_strength != 0:
		parts.append("%+d Strength" % (bonus_strength * level))
	if not bonus_stats.is_empty():
		parts.append(StatModEffect.stat_text(gear_stats(level)))
	for effect in item_on_hit_effects:
		if effect is DamageEffect:
			var damage := effect as DamageEffect
			parts.append("+%d %s damage on attack" % [damage.get_amount(level - 1), element_name(element).to_lower()])
		elif effect != null:
			parts.append("on attack: " + effect.describe(level - 1))
	if every_n_attacks > 0 and nth_attack_damage != 0:
		var which := "other" if every_n_attacks == 2 else _ordinal(every_n_attacks)
		parts.append("every %s attack deals +%d %s damage" % [which, nth_attack_damage * level, element_name(element).to_lower()])
	if every_n_attacks > 0 and nth_attack_stun > 0.0:
		var turns := nth_attack_stun + nth_attack_stun_per_level * (level - 1)
		parts.append("after every %d attacks, the next one Stuns for %s" % [every_n_attacks - 1, GameRules.duration_text(turns)])
	if granted_card != null:
		parts.append(_granted_text(level))
	var text := ", ".join(parts)
	if gear_text != "":
		var shown := {}
		for key: String in gear_values:
			shown[key] = str(gear_points(gear_values[key], level))
		text += (". " if text != "" else "") + gear_text.format(shown) + "."
	if gear_skill != &"":
		var move := HeroMoveData.by_id(gear_skill)
		text += ". SKILL %s: %s" % ["every turn" if move.charge == 1 else "every %d turns" % move.charge, move.describe_with({})]
	return text


## Points at a level of the item (half as much again per level) for a hero of this level.
static func gear_points(per_level: float, level: int, hero_level: int = 1) -> int:
	return roundi(per_level * hero_level * (level + 1) / 2.0)


## Strength an item gives You in this world: You have no ATTACK, MAGIC or DEFENSE of your own.
func your_strength(level: int, world: int = 1) -> int:
	return gear_points(bonus_attack_per_level + bonus_magic_per_level + bonus_defense_per_level, level) * world


func _granted_text(level: int) -> String:
	var text := "%d extra %s cards in your deck, one starts in your hand. Each: %s" % [granted_count, granted_card.display_name,
		granted_card.team_thorns_text(level)]
	return text + " More Thorns the higher the DEF of its hero" if granted_thorns_per_def > 0.0 else text.trim_suffix(".")


## Text of a card that hits one enemy and gives everybody on your side Thorns.
func team_thorns_text(level: int, extra: int = 0) -> String:
	var damage := 0
	var thorns := extra
	for effect in effects:
		if effect is DamageEffect:
			damage = (effect as DamageEffect).get_amount(level - 1)
		elif effect is ApplyStatusEffect and effect.target == Effect.Target.ALL_ALLIES:
			thorns += (effect as ApplyStatusEffect).get_stacks(level - 1)
	return "Deal %d damage to the chosen enemy. Your whole team gets %d Thorns, %s too." % [damage, thorns, PlayerClassData.card_name()]


## The copy of a granted card a wearer with this much DEF gives.
func with_thorns(level: int, extra: int, wearer: String) -> CardData:
	var card: CardData = duplicate()
	var own: Array[Effect] = []
	for effect in effects:
		var copy: Effect = effect.duplicate()
		if copy is ApplyStatusEffect and copy.status == BattleUnit.Status.THORNS:
			copy.stacks += extra
		own.append(copy)
	card.effects = own
	card.description = team_thorns_text(level, extra)
	if extra > 0:
		card.description += " (%d from the DEF of %s)" % [extra, wearer]
	return card


## bonus_stats at an item level.
func gear_stats(level: int) -> Dictionary:
	var out := {}
	for stat: String in bonus_stats:
		out[stat] = float(bonus_stats[stat]) * level
	return out


static func _ordinal(n: int) -> String:
	var suffix := "th"
	if n % 100 < 11 or n % 100 > 13:
		suffix = ["th", "st", "nd", "rd"][n % 10] if n % 10 < 4 else "th"
	return "%d%s" % [n, suffix]


static func element_name(value: Element) -> String:
	return Element.keys()[value].capitalize()


## Turns a skill card on a hero or You needs; 0 for a passive.
func skill_turns() -> int:
	if is_passive():
		return 0
	return 2 if combo_type == ComboType.DETONATE else 1


## Turns a skill of your own (Kind.PLAYER) needs to charge; 0 for an ultimate, which has a meter.
func player_charge_turns() -> int:
	if ultimate:
		return 0
	if charge_turns > 0:
		return charge_turns
	return 3 if combo_type == ComboType.DETONATE else 2


## What the ultimate adds from beaten boss `stage` (1..3) on; "" without one.
func awakening_text(stage: int) -> String:
	if stage < 1 or stage > awakenings.size():
		return ""
	for effect in effects:
		if effect is PlayerSkillEffect:
			return PlayerClassData.fill_you(awakenings[stage - 1]).format((effect as PlayerSkillEffect).filled(stage))
	return PlayerClassData.fill_you(awakenings[stage - 1])


static func combo_type_name(value: ComboType) -> String:
	return String(ComboType.find_key(value)).capitalize()


static func combo_type_text(value: ComboType) -> String:
	match value:
		ComboType.BRIDGE:
			return "Always fits. Keeps the Mult, and the next card may have any element."
		ComboType.DETONATE:
			return "Hits with double the Mult, then the combo starts over."
	return "Raises the Mult after the same or the opposite element. A wrong element breaks the combo."


## Whether the card is played in a fight, so whether its combo type matters.
func has_combo_type() -> bool:
	return kind in [Kind.SPELL, Kind.PLAYER] or (kind == Kind.SKILL and not is_passive())


static func rarity_name(value: Rarity) -> String:
	return Rarity.keys()[value].capitalize()


static func kind_name(value: Kind) -> String:
	return Kind.keys()[value].capitalize()


func is_totem() -> bool:
	return kind == Kind.HERO and unit != null and unit.totem


func fits_class(class_id: StringName) -> bool:
	return for_class == &"" or for_class == class_id


## Only makes heroes on the board hit harder or cast sooner: nothing for You, no shield or healing.
func only_buffs_hero_attacks() -> bool:
	return is_castable() and not effects.is_empty() and effects.all(func(e: Effect) -> bool:
		return e != null and not e.targets_enemies() and e.target != Effect.Target.SELF and _is_attack_buff(e))


static func _is_attack_buff(effect: Effect) -> bool:
	if effect is ApplyStatusEffect:
		return (effect as ApplyStatusEffect).status == BattleUnit.Status.STRENGTH
	if effect is StatModEffect:
		return (effect as StatModEffect).stats.keys().all(func(key: String) -> bool: return key in ATTACK_STATS)
	return effect is ManaEffect


# ---------------------------------------------------------------- merged spells (only the Mage)

func is_merged_spell() -> bool:
	return halves.size() == 2


## The spell that does the work of `a` and `b` for the price of the dearest. A Detonate half makes
## it a Detonate, a Chain half a Chain. The same pair always gives the same resource.
## `detonate` makes a damaging pair a Detonate anyway; its id ends in "!".
static func merge_of(a: CardData, b: CardData, detonate := false) -> CardData:
	detonate = detonate and can_become_detonate(a, b)
	var merged_id := StringName("%s+%s%s" % [a.id, b.id, "!" if detonate else ""])
	if _merged.has(merged_id):
		return _merged[merged_id]
	var card := CardData.new()
	card.id = merged_id
	card.halves = [a, b]
	card.display_name = "%s + %s" % [a.display_name, b.display_name]
	card.kind = Kind.SPELL if Kind.SPELL in [a.kind, b.kind] else Kind.PLAYER
	card.element = a.element if a.element != Element.NEUTRAL else b.element
	card.combo_type = ComboType.BRIDGE
	for type: ComboType in [ComboType.CHAIN, ComboType.DETONATE]:
		if type in [a.combo_type, b.combo_type]:
			card.combo_type = type
	if detonate:
		card.combo_type = ComboType.DETONATE
	card.rarity = a.rarity if DEFAULT_PRICES[a.rarity] >= DEFAULT_PRICES[b.rarity] else b.rarity
	card.cost = maxi(a.cost, b.cost)
	card.art = _merged_art(a.art, b.art)
	card.effects.assign(a.effects + b.effects)
	card._first_effects = a.effects.size()
	card.linger_turns = maxi(a.linger_turns, b.linger_turns)
	card.linger_effects.assign(a.linger_effects + b.linger_effects)
	card._first_linger = a.linger_effects.size()
	card.linger_kind = a.linger_kind if a.linger_turns > 0 else b.linger_kind
	# Attacks decide where a mixed spell is aimed.
	var aimed := a
	if not a.is_aimed() or (b.is_aimed() and b.aims_at_enemies() and not a.aims_at_enemies()):
		aimed = b
	card.aim_radius = aimed.aim_radius
	card.aim_shape = aimed.aim_shape
	card.not_on_player = a.not_on_player or b.not_on_player
	card.once_per_battle = a.once_per_battle or b.once_per_battle
	card.spell_group = a.spell_group if a.spell_group != SpellGroup.NONE else b.spell_group
	card.gold_on_kill = maxi(a.gold_on_kill, b.gold_on_kill)
	card.gold_on_kill_per_level = maxi(a.gold_on_kill_per_level, b.gold_on_kill_per_level)
	card.gold_in_recipe = maxi(a.gold_in_recipe, b.gold_in_recipe)
	card.gold_in_recipe_per_level = maxi(a.gold_in_recipe_per_level, b.gold_in_recipe_per_level)
	card.in_reward_pool = false
	card.for_class = a.for_class if a.for_class != &"" else b.for_class
	_merged[merged_id] = card
	return card


## A merge of these two can be made a Detonate: it deals damage and isn't one by itself.
static func can_become_detonate(a: CardData, b: CardData) -> bool:
	return not ComboType.DETONATE in [a.combo_type, b.combo_type] \
		and (a.effects + b.effects).any(func(e: Effect) -> bool: return e is DamageEffect)


## Both pictures in one, split by a bright diagonal seam: `a` top left, `b` bottom right.
static func _merged_art(a: Texture2D, b: Texture2D) -> Texture2D:
	if a == null or b == null or a == b:
		return a if a != null else b
	var image := a.get_image()
	var other := b.get_image()
	if image == null or other == null:
		return a
	for picture: Image in [image, other]:
		if picture.is_compressed():
			picture.decompress()
		picture.convert(Image.FORMAT_RGBA8)
	var width := image.get_width()
	var height := image.get_height()
	other.resize(width, height, Image.INTERPOLATE_LANCZOS)
	var seam := maxi(width / 40, 2)
	for y in height:
		# Steeper than the diagonal, so both subjects keep their middle.
		var x := clampi(roundi(width * lerpf(0.72, 0.28, y / float(height))), 0, width)
		image.blit_rect(other, Rect2i(x, y, width - x, 1), Vector2i(x, y))
		image.fill_rect(Rect2i(x - seam, y, seam * 2, 1), Color(1.0, 0.86, 0.5))
		image.fill_rect(Rect2i(x - seam / 2, y, seam, 1), Color(1.0, 0.98, 0.9))
	return ImageTexture.create_from_image(image)


## Element of one of `effects`: that of the half it comes from.
func effect_element(index: int) -> Element:
	if not is_merged_spell():
		return element
	return halves[0 if index < _first_effects else 1].element


## Element of one of `linger_effects`, like effect_element().
func linger_element(index: int) -> Element:
	if not is_merged_spell():
		return element
	return halves[0 if index < _first_linger else 1].element


## The skill a merged spell of two elements sets off when played; null for equal elements.
func merge_combo() -> SkillComboData:
	if not is_merged_spell():
		return null
	for combo: SkillComboData in BattleSim.combos:
		if combo.matches(halves[0].element, halves[1].element):
			return combo
	return null


## Both halves have the same element: more damage instead of a combo.
func has_same_element_bonus() -> bool:
	return is_merged_spell() and halves[0].element == halves[1].element


## Short text for the front of the card, so its picture keeps its room.
func merge_face_text(level: int) -> String:
	var combo := merge_combo()
	return "Casts both, then %s." % combo.display_name if combo != null else ("Casts both. " + merge_text(level)).strip_edges()


func merge_text(level: int) -> String:
	if has_same_element_bonus():
		return "Same element: +%d%% damage." % GameRules.SAME_ELEMENT_MERGE_BONUS
	var combo := merge_combo()
	return "%s: %s" % [combo.display_name, combo.build_description(level)] if combo != null else ""
