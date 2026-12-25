# Fight effects: what still needs real art

Written by `scripts/dev/fx_list_cli.gd` from `data/effects.json`; don't edit it here.

235 effects: 45 final, 190 dummy (about 1460 PixelLab generations).

| Group | Final | Dummy | Shows nothing | Ugly | Cost |
|---|---|---|---|---|---|
| Spell cards | 5 | 14 | 2 | 8 | 92 |
| Player skills | 0 | 13 | 13 | 0 | 104 |
| Hero skills, combos and Bridges | 8 | 13 | 0 | 9 | 104 |
| Secret recipes | 0 | 24 | 0 | 16 | 288 |
| Skills of merged heroes | 0 | 30 | 9 | 12 | 300 |
| Bond skills | 0 | 21 | 0 | 12 | 168 |
| Enemy skills | 0 | 20 | 20 | 0 | 121 |
| Totems | 0 | 11 | 11 | 0 | 33 |
| Projectiles | 23 | 0 | 0 | 0 | 0 |
| Final bosses | 9 | 17 | 0 | 0 | 85 |
| Boss bans | 0 | 7 | 0 | 7 | 42 |
| Epic tricks | 0 | 7 | 0 | 7 | 42 |
| Burning, thorny and wet cells | 0 | 7 | 0 | 2 | 40 |
| Other | 0 | 6 | 0 | 1 | 41 |

## Priority 1: in almost every fight (26, about 234 generations)

| Effect | Name | Now | Made with | Cost | To draw |
|---|---|---|---|---|---|
| `player_skill/blood_magic` | Abyssal Oath | none | nothing | 8 | blood runs up from You into a huge dark spear that pierces one enemy and jumps on after a kill; dark field, epic |
| `player_skill/commanders_strike` | Dragonfall | none | nothing | 8 | fire dragon that dives over the whole field, a burning blow, then a slash from every hero; dark field, epic |
| `player_skill/last_order` | Rise, My Legion | none | nothing | 8 | burning banner slams down, fallen heroes rise from pillars of fire, embers around who can't die; dark field, epic |
| `player_skill/meteor` | Starfall | none | nothing | 8 | stars that fall one by one with small craters, and a moon that crashes on the whole field; dark field, epic |
| `spell/dark_strike` | Dark Strike (2 cards) | none | nothing | 6 | dark claw slash on one enemy |
| `spell/light_strike` | Light Strike (1 cards) | none | nothing | 6 | golden blade of light on one enemy |
| `recipe/beam` | Pattern beam | ugly | code | 12 | huge beam of light with an impact |
| `recipe/four` | Pattern four | ugly | code | 12 | four seals that spin and merge |
| `recipe/ice` | Pattern ice | ugly | code | 12 | ice crystals out of the floor |
| `recipe/pillar` | Pattern pillar | ugly | code | 12 | column of elements with a white core |
| `recipe/ring` | Pattern ring | ugly | code | 12 | shock rings with debris |
| `recipe/spikes` | Pattern spikes | ugly | code | 12 | rock spikes out of the floor |
| `recipe/sun` | Pattern sun | ugly | code | 12 | painted sun that crashes down |
| `recipe/wave` | Pattern wave | ugly | code | 12 | tidal wave across the whole field |
| `skill/dark` | Dark skill | ugly | borrowed | 8 | dark bolt with a purple trail and burst; now a white blob (recolored fireball) |
| `skill/earth` | Earth skill | ugly | code | 8 | rocks and roots that burst out of the floor |
| `skill/light` | Light skill | ugly | code | 8 | holy light that comes down with a star burst |
| `skill/lightning` | Lightning skill | ugly | code | 8 | thick bolt with a bright core and sparks; now a thin line |
| `spell/buff` | Buff (35 cards) | ugly | code | 6 | rising arrows and a shield glint, recolored per element |
| `spell/heal` | Heal (29 cards) | ugly | code | 6 | rising ring of light with small crosses, recolored per element |
| `spell/light` | Light (8 cards) | ugly | code | 8 | pillar of holy light that bursts on the floor |
| `other/shot_hit` | Hit of a projectile | plain | code | 4 | small burst per element |
| `recipe/hole` | Pattern hole | plain | code | 12 | black hole that sucks everything in |
| `recipe/storm` | Pattern storm | plain | code | 12 | storm clouds with thick bolts |
| `spell/dark` | Dark (10 cards) | plain | borrowed | 8 | shadow orb that implodes and bursts; now the vortex of Abyssal Drown |
| `spell/neutral_strike` | Neutral Strike (1 cards) | plain | code | 6 | white sword slash without an element |

## Priority 2: often (116, about 868 generations)

| Effect | Name | Now | Made with | Cost | To draw |
|---|---|---|---|---|---|
| `ability/bog_witch` | Hex Bolt (Bog Witch) | none | nothing | 5 | green hex bolt |
| `ability/coil_golem` | Overload (Coil Golem) | none | nothing | 5 | electric discharge ring |
| `ability/dawn_lion` | Dawn Claw (Dawn Lion) | none | nothing | 5 | golden claw slash |
| `ability/elder_treant` | Strangling Roots (Elder Treant) | none | nothing | 8 | roots that strangle |
| `ability/ember_tyrant` | Firestorm (Ember Tyrant) | none | nothing | 8 | rain of fire |
| `ability/fire_imp` | Cinder Spit (Fire Imp) | none | nothing | 5 | spat glowing cinders |
| `ability/goblin` | Dirty Trick (Goblin) | none | nothing | 5 | sand in the eyes |
| `ability/lava_golem` | Magma Slam (Lava Golem) | none | nothing | 5 | burning fist and lava crack |
| `ability/marble_sentinel` | Aegis of the Sun (Marble Sentinel) | none | nothing | 5 | sun shield |
| `ability/ophan` | Gaze of the Heavens (The Ophan) | none | nothing | 8 | gaze of burning eyes |
| `ability/seraph_archer` | Sunpiercer (Seraph Archer) | none | nothing | 5 | sun arrow |
| `ability/shade_knight` | Shadow Cleave (Shade Knight) | none | nothing | 8 | shadow slash |
| `ability/skeleton` | Rusting Grip (Skeleton) | none | nothing | 5 | rusty hand that grabs |
| `ability/slime` | Sticky Goo (Slime) | none | nothing | 5 | goo splash |
| `ability/sparkmite` | Static Nip (Sparkmite) | none | nothing | 5 | small shock |
| `ability/storm_harpy` | Chain Lightning (Storm Harpy) | none | nothing | 5 | chain of lightning |
| `ability/stormhorn` | Thunder Stomp (Stormhorn) | none | nothing | 8 | thunder stomp |
| `ability/tide_leviathan` | Crushing Wave (Tide Leviathan) | none | nothing | 8 | crushing wave |
| `ability/void_lich` | Soul Drain (Void Lich) | none | nothing | 8 | stolen soul |
| `ability/voltfang` | Thunder Bite (Voltfang) | none | nothing | 5 | lightning bite |
| `player_skill/arcane_barrier` | Mirror Moon | none | nothing | 8 | silver moon of water that hangs over your side, then flares and throws the skill back at its caster |
| `player_skill/attunement` | Totality | none | nothing | 8 | sun goes black with a white corona over the whole field for a turn |
| `player_skill/echo` | Second Moon | none | nothing | 8 | second moon rises behind You and doubles the next card |
| `player_skill/eclipse_form` | Eclipse Form | none | nothing | 8 | sun and moon side by side to choose from; the chosen one fills the screen |
| `player_skill/iron_thorns` | Come at Me | none | nothing | 8 | ring of fire around David that pulls the enemies in, a counter flash on each hit |
| `player_skill/lone_wolf_dark` | Moon Form | none | nothing | 8 | You as a dark figure in front of a black moon with a purple rim |
| `player_skill/lone_wolf_light` | Sun Form | none | nothing | 8 | You as a golden figure in front of a sun with a halo |
| `player_skill/rally` | War Horn | none | nothing | 8 | war horn with a lightning wave to one hero, whose skill flares up |
| `player_skill/shield_wall` | Dragon Banner | none | nothing | 8 | standing banner with a dragon on its cell and a glowing 3x3 floor, stays the whole fight |
| `totem/bomb_totem` | Bomb Totem | none | nothing | 3 | fuse and explosion |
| `totem/dawn_totem` | Dawn Totem | none | nothing | 3 | rays of light |
| `totem/dusk_totem` | Dusk Totem | none | nothing | 3 | dark pulse |
| `totem/echo_totem` | Echo Totem | none | nothing | 3 | sound ring |
| `totem/ember_totem` | Ember Totem | none | nothing | 3 | sparks and heat |
| `totem/grove_totem` | Grove Totem | none | nothing | 3 | healing leaves |
| `totem/prism_totem` | Prism Totem | none | nothing | 3 | rainbow glint |
| `totem/stone_totem` | Stone Totem | none | nothing | 3 | stone shield |
| `totem/storm_totem` | Storm Totem | none | nothing | 3 | small bolts |
| `totem/thorn_totem` | Thorn Totem | none | nothing | 3 | thorns around it |
| `totem/tide_totem` | Tide Totem | none | nothing | 3 | water ring |
| `ban/toll` | Toll | ugly | code | 6 | coins that fly from the card to the boss |
| `fusion/aegis_01` | Bastion Protocol | ugly | code | 10 | walls of light around every hero |
| `fusion/briarwyn` | Thornline | ugly | code | 10 | thorn arrow through a row |
| `fusion/emberroot` | Wildfire Seed | ugly | code | 10 | burning seed and its explosion |
| `fusion/gravemind_unit` | Hostile Takeover | ugly | code | 10 | puppet strings and mind control mark |
| `fusion/hellcoil` | Overheat | ugly | code | 10 | overheating coils with steam and flames |
| `fusion/mosswarden` | Living Fortress | ugly | code | 10 | bark fortress around the hero |
| `fusion/nightivy` | Thousand Eyes | ugly | code | 10 | eyes in the dark and black arrows |
| `fusion/pyroclast` | Siege Mode | ugly | code | 10 | mortar shot and crater |
| `fusion/raincaller` | Monsoon | ugly | code | 10 | monsoon clouds and heavy rain |
| `fusion/solpetal` | Second Dawn | ugly | code | 10 | sunrise with halos |
| `fusion/tidebloom` | Tide of Life | ugly | code | 10 | big wave of life |
| `fusion/wildspark` | Phoenix Rush | ugly | code | 10 | phoenix that charges in a line |
| `recipe/black_thunder` | Black Thunder | ugly | borrowed | 12 | big version for the whole field; now pictures of other elements |
| `recipe/dawn_bloom` | Dawn Bloom | ugly | borrowed | 12 | big version for the whole field; now pictures of other elements |
| `recipe/plasma_burst` | Plasma Burst | ugly | borrowed | 12 | big version for the whole field; now pictures of other elements |
| `recipe/prism_mist` | Prism Mist | ugly | borrowed | 12 | big version for the whole field; now pictures of other elements |
| `recipe/solar_flare` | Solar Flare | ugly | borrowed | 12 | big version for the whole field; now pictures of other elements |
| `recipe/starflash` | Starflash | ugly | borrowed | 12 | big version for the whole field; now pictures of other elements |
| `recipe/storm_surge` | Storm Surge | ugly | borrowed | 12 | big version for the whole field; now pictures of other elements |
| `recipe/thunderquake` | Thunderquake | ugly | borrowed | 12 | big version for the whole field; now pictures of other elements |
| `skill/blackbolt` | Black Thunder | ugly | code | 8 | black bolt with a purple edge |
| `skill/dawn` | Dawn Bloom | ugly | code | 8 | flower of light that opens |
| `skill/eclipse` | Eclipse | ugly | borrowed | 8 | black sun with a burning rim |
| `skill/flash` | Starflash | ugly | code | 8 | star that flashes with bolts |
| `skill/quake` | Thunderquake | ugly | code | 8 | cracked floor with lightning out of the cracks |
| `spell/earth` | Earth (6 cards) | ugly | borrowed | 8 | rock spikes and roots that break out of the floor; now the rings of Bloom Tide |
| `spell/fire_debuff` | Fire Debuff (5 cards) | ugly | code | 6 | smouldering floor with a melting armor mark |
| `spell/lightning` | Lightning (6 cards) | ugly | code | 8 | thick bolt from the sky with a shock ring on the floor |
| `spell/lightning_debuff` | Lightning Debuff (4 cards) | ugly | code | 6 | crackling cage of small bolts around an enemy |
| `trick/bomber` | Bomber | ugly | code | 6 | round bomb with a burning fuse, and a large explosion |
| `trick/freezer` | Freezer | ugly | code | 6 | ice block that grows over a card, with a frost breath from the leader |
| `trick/jailer` | Jailer | ugly | code | 6 | padlock with chains that closes around a hero |
| `trick/thief` | Thief | ugly | code | 6 | grabbing hand with a bag of coins, coins that burst out at its death |
| `zone/rain` | Rain | ugly | code | 5 | rain with puddles |
| `zone/thorns` | Thorny cells | ugly | code | 5 | thorn vines over a floor cell |
| `boss/burning_wings` | Burning Wings | plain | code | 5 | white fire along the wings |
| `boss/cold_grip` | Cold Grip | plain | code | 5 | ice crystals |
| `boss/duel` | Challenge | plain | code | 5 | spotlight and three big red slashes |
| `boss/eat_recipe` | Tear Out a Page | plain | code | 5 | torn recipe page |
| `boss/kaleidoscope` | Kaleidoscope | plain | code | 5 | turning prism shards |
| `boss/last_toll` | Last Toll | plain | code | 5 | shock when a fist lands |
| `boss/magma_breath` | Magma Breath | plain | code | 5 | stream of magma |
| `boss/metamorphosis` | Metamorphosis | plain | code | 5 | cocoon that bursts open |
| `boss/molten_shell` | Molten Shell | plain | code | 5 | cracking shell with lava chunks |
| `boss/seal_element` | Silent Bell | plain | code | 5 | violet chains and padlock |
| `boss/shatter_chain` | Shatter Chain | plain | code | 5 | cracks and shards for the Mult number |
| `boss/toxic_bloom` | Toxic Bloom | plain | code | 5 | poison flower that bursts |
| `fusion/bloom_engine` | Repair Swarm | plain | code | 10 | swarm of repair drones |
| `fusion/cryo_frame` | Absolute Zero | plain | code | 10 | cold front and ice blocks |
| `fusion/gloomorchid` | Orchid's Kiss | plain | code | 10 | dark orchid that closes on an enemy |
| `fusion/lumenleaf` | Prism Split | plain | code | 10 | prism that splits a ray |
| `fusion/nullwing` | Void Twin | plain | code | 10 | portal of the shadow copy |
| `fusion/sporeveil` | Spirit Kin | plain | code | 10 | wave of fox spirits |
| `fusion/stormpiercer` | Eye of the Storm | plain | code | 10 | whirlpool with a storm eye |
| `fusion/titan_relay` | Titanfall | plain | code | 10 | landing crater with dust |
| `fusion/voltstrider` | Chain Blink | plain | code | 10 | blink trail of lightning |
| `other/merge` | Merge animation | plain | code | 14 | energy shell, clash and burst around the two heroes |
| `other/world_end` | World End | plain | code | 8 | sky cracking and a shockwave over the whole field, stronger each turn |
| `recipe/abyssal_drown` | Abyssal Drown | plain | borrowed | 12 | big version for the whole field; now the small combo picture |
| `recipe/bloom_tide` | Bloom Tide | plain | borrowed | 12 | big version for the whole field; now the small combo picture |
| `recipe/hellfire` | Hellfire | plain | borrowed | 12 | big version for the whole field; now the small combo picture |
| `recipe/magma_eruption` | Magma Eruption | plain | borrowed | 12 | big version for the whole field; now the small combo picture |
| `recipe/plague_spores` | Plague Spores | plain | borrowed | 12 | big version for the whole field; now the small combo picture |
| `recipe/steam_blast` | Steam Blast | plain | borrowed | 12 | big version for the whole field; now the small combo picture |
| `skill/plasma` | Plasma Burst | plain | borrowed | 8 | blue and orange plasma ball that bursts |
| `skill/prism` | Prism Mist | plain | borrowed | 8 | water prism that throws rainbow rays |
| `skill/solar` | Solar Flare | plain | borrowed | 8 | sun disc that explodes |
| `skill/surge` | Storm Surge | plain | borrowed | 8 | wave with lightning running through it |
| `spell/dark_debuff` | Dark Debuff (6 cards) | plain | borrowed | 6 | purple curse mist with a skull |
| `spell/water_debuff` | Water Debuff (5 cards) | plain | borrowed | 6 | frost that creeps up from the floor; now the same splash as damage |
| `zone/dark` | Dark cells | plain | code | 6 | dark smoke with purple sparks over a floor cell |
| `zone/fire` | Burning cells | plain | code | 6 | flames that lick over a floor cell |
| `zone/light` | Sunlit cells | plain | code | 6 | warm light rays on a floor cell |
| `zone/poison` | Poisoned cells | plain | code | 6 | green gas with bubbles over a floor cell |
| `zone/storm` | Stormy cells | plain | code | 6 | small lightning strikes on a floor cell |

## Priority 3: now and then (39, about 268 generations)

| Effect | Name | Now | Made with | Cost | To draw |
|---|---|---|---|---|---|
| `ban/closed_book` | Closed Book | ugly | code | 6 | recipe book clapped shut with a chain and padlock |
| `ban/element_lock` | Element Lock | ugly | code | 6 | element sign wrapped in chains |
| `ban/hostage` | Hostage | ugly | code | 6 | iron cage that drops over a hero and later breaks open |
| `ban/no_bridge` | Broken Bridges | ugly | code | 6 | wooden bridge that snaps in two |
| `ban/one_bang` | One Bang | ugly | code | 6 | fuse that is snuffed out |
| `ban/small_hand` | Small Hand | ugly | code | 6 | claw that pulls a card away |
| `bond/briarwyn` | Two Arrows, One Heart | ugly | code | 8 | two crossing arrows |
| `bond/emberroot` | Shared Flame | ugly | code | 8 | shared fireball |
| `bond/hellcoil` | Full Throttle | ugly | code | 8 | flames out of the exhausts |
| `bond/lumenleaf` | Standing Ovation | ugly | code | 8 | music notes and spotlights |
| `bond/mosswarden` | Shoulder to Shoulder | ugly | code | 8 | shared leaf shield |
| `bond/pyroclast` | Climb On | ugly | code | 8 | You on its shoulders |
| `bond/raincaller` | Dance in the Rain | ugly | code | 8 | whirlwind |
| `bond/stormpiercer` | Cover My Blind Side | ugly | code | 8 | crosshair and shot trail |
| `bond/tidebloom` | High Tide | ugly | code | 8 | tide that rolls back |
| `bond/titan_relay` | Stand Tall | ugly | code | 8 | giant with a ground shock |
| `bond/voltstrider` | Catch! | ugly | code | 8 | lightning dash |
| `bond/wildspark` | Lead the Charge | ugly | code | 8 | burning charge |
| `other/jump_puff` | Landing of an Assassin | ugly | code | 2 | puff of dust |
| `spell/light_debuff` | Light Debuff (2 cards) | ugly | code | 6 | blinding flash with stars |
| `trick/hexer` | Hexer | ugly | code | 6 | purple hex scroll that flies into the draw pile |
| `trick/taxer` | Taxer | ugly | code | 6 | tax stamp on the first card |
| `trick/trapper` | Trapper | ugly | code | 6 | bear trap that slides into the draw pile |
| `bond/aegis_01` | Priority: You | plain | code | 8 | energy beam with an impact |
| `bond/bloom_engine` | Spare Parts | plain | code | 8 | flying gears that become a shield |
| `bond/cryo_frame` | Cold Front | plain | code | 8 | frost ring and ice block |
| `bond/gloomorchid` | Last Waltz | plain | code | 8 | dance of petals |
| `bond/gravemind_unit` | Two Minds | plain | code | 8 | mind threads between two enemies |
| `bond/nightivy` | One Breath | plain | code | 8 | dark arrows |
| `bond/nullwing` | Out of the Dark | plain | code | 8 | smoke and a double slash |
| `bond/solpetal` | Sunrise Vow | plain | code | 8 | pillar of sunrise |
| `bond/sporeveil` | Fox Fire | plain | code | 8 | fox fires |
| `boss/choke` | Choke | plain | code | 5 | cough of grey smoke |
| `boss/dizzy` | Dizzy | plain | code | 5 | ring of dizzy stars and butterflies |
| `boss/first_champion_attack` | First Champion attack | plain | code | 5 | white and red sword crescent |
| `boss/moth_empress_attack` | Moth Empress attack | plain | code | 5 | burst of rainbow dust |
| `boss/strike` | Strike | plain | code | 5 | red cross slash |
| `other/spirit` | Spirit of Spirit Kin | plain | code | 8 | small fox spirit with a mask, idle animation |
| `other/steam_burst` | Fireball on a Water enemy | plain | code | 5 | hissing cloud of steam |

## Priority 4: not in the game now (9, about 90 generations)

| Effect | Name | Now | Made with | Cost | To draw |
|---|---|---|---|---|---|
| `fusion/ashblossom` | Ash Rebirth | none | nothing | 10 | ash cloud and rebirth in fire |
| `fusion/cinderbark` | Ember Shell | none | nothing | 10 | ember shell that explodes |
| `fusion/dawnseeder` | Sunseed Turrets | none | nothing | 10 | light flowers that shoot |
| `fusion/frostfern` | Glass Garden | none | nothing | 10 | ice glass that shatters |
| `fusion/moonwillow` | Moon Bond | none | nothing | 10 | moon ray between two heroes |
| `fusion/prismroot` | Rainbow Shot | none | nothing | 10 | rainbow shot that bounces |
| `fusion/rootquake` | Faultline | none | nothing | 10 | crack in the floor along a column |
| `fusion/thornmaw` | Devour | none | nothing | 10 | plant maw that bites |
| `fusion/vesperthorn` | Strangler's Shadow | none | nothing | 10 | shadow vines that drag an enemy |

## Final (45)

`boss/bite`, `boss/first_champion`, `boss/hand_close`, `boss/hand_open`, `boss/hollow_queen`, `boss/hollow_queen_attack`, `boss/moth_empress`, `boss/worldeater`, `boss/worldeater_attack`, `shot/dark_arrow`, `shot/dark_crescent`, `shot/dark_orb`, `shot/drone_disc`, `shot/earth_arrow`, `shot/earth_orb`, `shot/fire_arrow`, `shot/fire_orb`, `shot/light_arrow`, `shot/light_orb`, `shot/lightning_arrow`, `shot/lightning_orb`, `shot/meteor`, `shot/poison_glob`, `shot/prism`, `shot/skull`, `shot/steel_bolt`, `shot/storm_feather`, `shot/sun_beam`, `shot/thorn_seed`, `shot/water_arrow`, `shot/water_drill`, `shot/water_orb`, `skill/bloom`, `skill/drown`, `skill/fire`, `skill/hellfire`, `skill/magma`, `skill/plague`, `skill/steam`, `skill/water`, `spell/earth_debuff`, `spell/fire`, `spell/fire_strike`, `spell/water`, `spell/water_strike`
