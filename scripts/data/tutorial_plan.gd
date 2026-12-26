class_name TutorialPlan
extends RefCounted
## The fixed content of world 1 of the tutorial (TutorialRun): one Water + Fire build on the
## way to Boiling Sea. Ids only; the logic is in TutorialRun.

## World 1 is drawn from this seed, whatever seed the tutorial was started with.
const SEED := 20261
const RECIPE := &"warrior_boiling_sea"

## Per node of the world: the encounter and its opening (&"" = one round).
const ENCOUNTERS: Array[StringName] = [&"goblins", &"goblin_heist", &"moth_empress"]
const OPENINGS: Array[StringName] = [&"", &"goblins", &"stray_golem"]
const BOSS := &"moth_empress"
const BAN := &"toll"
## The mild passive of the lead per node, in place of the random one: "main" / "opening" -> id.
const PASSIVES: Array[Dictionary] = [{}, {"main": &"sharp_eyes"}, {"main": &"clear_mind"}]
## Added to the start deck: the tutorial shows with it that a card can go on the Player.
const CARD_FOR_YOU := &"dewdrop_mend"

## Start relic pick: relic -> the two cards that come with it.
const START_RELICS := {
	&"burning_hourglass": [&"fireball", &"tidal_surge"],
	&"iron_heart": [&"plasma_bolt", &"tidal_surge"],
	&"thorn_crown": [&"fireball", &"tidal_surge"],
}
## Card rewards of the first fight and relics of the boss chest.
const REWARDS: Array[StringName] = [&"fireball", &"tidal_wave", &"inferno", &"dewdrop_mend"]
const BOSS_RELICS: Array[StringName] = [&"phoenix_feather", &"furnace_sigil", &"tidal_heart"]

## One shop per node. A required hero or relic stands first in its section.
const SHOPS: Array[Dictionary] = [
	{"heroes": [&"bloom_engine", &"emberroot"], "gear": [&"fire_attack", &"living_roots"],
		"cards": [&"plasma_bolt", &"coolant_flush"], "relics": [&"soul_lantern", &"powder_keg"]},
	# The first hero here is the card of your merged hero (TutorialRun).
	{"heroes": [&"hellcoil"], "gear": [&"fire_nova", &"frost_shard"],
		"cards": [&"fireball", &"tidal_renewal"], "relics": [&"tidal_pearl", &"warrior_spirit"]},
	{"heroes": [&"pyroclast", &"raincaller"], "gear": [&"frost_edge", &"fire_nova"],
		"cards": [&"inferno", &"tidal_wave"], "relics": [&"powder_keg", &"spell_prism"]},
]
const SHOP_PACKS: Array[StringName] = [&"cards", &"element"]
const PACK_ELEMENT := CardData.Element.FIRE

## Level choices. Cryo-Frame at level 1, the silent choice of Bloom Engine when bought, and the
## merged hero at level 2 (its CARDs and SKILL, and the PASSIVE it gets by itself: the first new one).
const START_PERKS: Array[StringName] = [&"cold_armor", &"guardian", &"skill_moonwillow", &"card_ice_wall"]
const SHOP_HERO_PERK := &"skill_tidebloom"
const MERGED_PERKS: Array[StringName] = [&"card_shatter", &"card_harvest", &"skill_provoke"]
const MERGED_PASSIVES: Array[StringName] = [&"thick_bark", &"rising_tide"]

## The order the draw pile is in, per node: these first, every other card after them.
const DRAW_ORDER: Array[Array] = [
	[&"fire_strike", &"water_strike", &"fire_strike", &"tidal_guard", &"strike",
		&"dewdrop_mend", &"war_cry", &"water_strike", &"tidal_surge", &"fireball", &"war_cry",
		&"berserk", &"plasma_bolt", &"tidal_surge", &"tidal_surge", &"fireball"],
	[&"fire_strike", &"water_strike", &"fire_strike", &"water_strike", &"strike",
		&"war_cry", &"tidal_guard", &"fireball", &"tidal_surge", &"berserk",
		&"tidal_wave", &"inferno", &"plasma_bolt", &"tidal_surge", &"dewdrop_mend", &"war_cry", &"tidal_surge", &"fireball"],
	[&"fire_strike", &"water_strike", &"fire_strike", &"tidal_guard", &"strike",
		&"war_cry", &"water_strike", &"fireball", &"tidal_surge", &"berserk",
		&"tidal_wave", &"inferno", &"plasma_bolt", &"tidal_surge", &"dewdrop_mend", &"war_cry", &"tidal_surge", &"fireball"],
]
