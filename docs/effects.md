# Fight effects: what still needs real art

Written by `scripts/dev/fx_list_cli.gd` from `data/effects.json`; don't edit it here.

331 effects: 45 final, 286 dummy (about 2037 PixelLab generations).

| Group | Final | Dummy | Shows nothing | Ugly | Cost |
|---|---|---|---|---|---|
| Spell cards | 5 | 16 | 2 | 10 | 104 |
| Player skills | 0 | 13 | 3 | 0 | 104 |
| Hero skills, combos and Bridges | 8 | 13 | 0 | 9 | 104 |
| Secret recipes | 0 | 24 | 0 | 16 | 288 |
| Element surges | 0 | 6 | 0 | 6 | 36 |
| Skills of merged heroes | 0 | 19 | 0 | 10 | 190 |
| CARDs, SKILLs and ULTIMATEs of heroes | 0 | 85 | 0 | 85 | 586 |
| Enemy skills | 0 | 38 | 20 | 18 | 229 |
| Totems | 0 | 11 | 11 | 0 | 33 |
| Projectiles | 23 | 0 | 0 | 0 | 0 |
| Final bosses | 9 | 18 | 0 | 0 | 90 |
| Boss bans | 0 | 7 | 0 | 7 | 42 |
| Epic tricks | 0 | 7 | 0 | 7 | 42 |
| Burning, thorny and wet cells | 0 | 7 | 0 | 2 | 40 |
| Other | 0 | 22 | 0 | 12 | 149 |

## Priority 1: in almost every fight (26, about 234 generations)

| Effect | Name | Now | Made with | Cost | To draw |
|---|---|---|---|---|---|
| `spell/dark_strike` | Dark Strike (8 cards) | none | nothing | 6 | dark claw slash on one enemy |
| `spell/light_strike` | Light Strike (4 cards) | none | nothing | 6 | golden blade of light on one enemy |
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
| `spell/buff` | Buff (48 cards) | ugly | code | 6 | rising arrows and a shield glint, recolored per element |
| `spell/heal` | Heal (25 cards) | ugly | code | 6 | rising ring of light with small crosses, recolored per element |
| `spell/light` | Light (7 cards) | ugly | code | 8 | pillar of holy light that bursts on the floor |
| `other/shot_hit` | Hit of a projectile | plain | code | 4 | small burst per element |
| `player_skill/blood_magic` | Abyssal Oath | plain | code | 8 | blood runs up from You into a huge dark spear that pierces one enemy and jumps on after a kill; dark field, epic |
| `player_skill/commanders_strike` | Dragonfall | plain | code | 8 | fire dragon that dives over the whole field, a burning blow, then a slash from every hero; dark field, epic |
| `player_skill/last_order` | Rise, My Legion | plain | code | 8 | burning banner slams down, fallen heroes rise from pillars of fire, embers around who can't die; dark field, epic |
| `player_skill/meteor` | Starfall | plain | code | 8 | stars that fall one by one with small craters, and a moon that crashes on the whole field; dark field, epic |
| `recipe/hole` | Pattern hole | plain | code | 12 | black hole that sucks everything in |
| `recipe/storm` | Pattern storm | plain | code | 12 | storm clouds with thick bolts |
| `spell/dark` | Dark (6 cards) | plain | borrowed | 8 | shadow orb that implodes and bursts; now the vortex of Abyssal Drown |
| `spell/neutral_strike` | Neutral Strike (1 cards) | plain | code | 6 | white sword slash without an element |

## Priority 2: often (165, about 1242 generations)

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
| `player_skill/attunement` | Totality | none | nothing | 8 | sun goes black with a white corona over the whole field for a turn |
| `player_skill/echo` | Second Moon | none | nothing | 8 | second moon rises behind You and doubles the next card |
| `player_skill/rally` | War Horn | none | nothing | 8 | war horn with a lightning wave to one hero, whose skill flares up |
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
| `ability/archmage` | Blizzard (Archmage) | ugly | code | 6 | big blizzard storm over all enemies, ice shards and a slow frost ring |
| `ability/dusk_stalker` | Throat Cut (Dusk Stalker) | ugly | code | 6 | fast dark slash from the shadows at one enemy, dusk smoke trail |
| `ability/elite_healer_dark` | Absolution (Elite Healer) | ugly | code | 6 | dark violet healing wave over all allies, shadow wisps lifting every debuff, dark sparkle |
| `ability/elite_healer_earth` | Absolution (Elite Healer) | ugly | code | 6 | green leafy healing wave over all allies, leaves lifting every debuff, earth sparkle |
| `ability/elite_healer_fire` | Absolution (Elite Healer) | ugly | code | 6 | warm orange healing wave over all allies, embers lifting every debuff, fire sparkle |
| `ability/elite_healer_light` | Absolution (Elite Healer) | ugly | code | 6 | bright golden healing wave over all allies, light rays lifting every debuff, halo sparkle |
| `ability/elite_healer_lightning` | Absolution (Elite Healer) | ugly | code | 6 | crackling yellow healing wave over all allies, sparks lifting every debuff, lightning sparkle |
| `ability/elite_healer_water` | Absolution (Elite Healer) | ugly | code | 6 | soft blue healing wave over all allies, bubbles lifting every debuff, water sparkle |
| `ability/ember_mage` | Flame Wave (Ember Mage) | ugly | code | 6 | ring of fire rolling outward across the whole enemy line, embers and burn marks |
| `ability/frost_mage` | Frost Lance (Frost Mage) | ugly | code | 6 | two ice lances flying into random enemies, frost trail that slows them |
| `ability/goblin_shaman` | Mending Brew (Goblin Shaman) | ugly | code | 6 | green healing brew bubbling in a clay pot, soft leaf glow on a wounded ally |
| `ability/grave_caller` | Rise (Grave Caller) | ugly | code | 6 | dark ground cracks open next to the caster and a small boneling claws out of it |
| `ability/grave_cleric` | Bone Ward (Grave Cleric) | ugly | code | 6 | pale bone-white ward circle around allies, shield of dark runes |
| `ability/storm_warden` | Thunder Bulwark (Storm Warden) | ugly | code | 6 | lightning bulwark shield raised over all allies, thunder bolt hitting the enemy |
| `ability/sun_cleric` | Morning Prayer (Sun Cleric) | ugly | code | 6 | golden light beam from above onto a wounded ally, petals of light |
| `ability/tide_cleric` | Cleansing Tide (Tide Cleric) | ugly | code | 6 | blue wave washing over allies, bubbles lifting burn and poison, soft healing sparkle |
| `ability/tide_guard` | Wave Wall (Tide Guard) | ugly | code | 6 | rising wall of water in front of an ally, shield bubble, splash hitting the enemy |
| `ability/void_mage` | Mind Rend (Void Mage) | ugly | code | 6 | dark purple rend beam tearing into the strongest enemy, crackling shock arcs |
| `ban/toll` | Toll | ugly | code | 6 | coins that fly from the card to the boss |
| `fusion/aegis_01` | Bastion Protocol | ugly | code | 10 | walls of light around every hero |
| `fusion/briarwyn` | Thornline | ugly | code | 10 | thorn arrow through a row |
| `fusion/emberroot` | Wildfire Seed | ugly | code | 10 | burning seed and its explosion |
| `fusion/gravemind_unit` | Hostile Takeover | ugly | code | 10 | puppet strings and mind control mark |
| `fusion/hellcoil` | Overheat | ugly | code | 10 | overheating coils with steam and flames |
| `fusion/mosswarden` | Living Fortress | ugly | code | 10 | bark fortress around the hero |
| `fusion/pyroclast` | Siege Mode | ugly | code | 10 | mortar shot and crater |
| `fusion/raincaller` | Monsoon | ugly | code | 10 | monsoon clouds and heavy rain |
| `fusion/solpetal` | Second Dawn | ugly | code | 10 | sunrise with halos |
| `fusion/wildspark` | Phoenix Rush | ugly | code | 10 | phoenix that charges in a line |
| `move/aegis_01` | Bastion Protocol | ugly | code | 10 | big show over the field: A wall of light stops some hits on your team. Then it breaks: some damage for every hit it stopped. |
| `move/bloom_engine` | Repair Swarm | ugly | code | 10 | big show over the field: Heal all heroes for some. Healing above max HP becomes a swarm that attacks the enemies. |
| `move/briarwyn` | Thornline | ugly | code | 10 | big show over the field: A giant arrow through a row for some damage. The row stays full of thorns: some damage each turn, the whole fight. |
| `move/cryo_frame` | Absolute Zero | ugly | code | 10 | big show over the field: Ice on all enemies: Stun this turn and some damage. Damage to one hits them all. Below some HP the ice breaks and they die. A boss has some HP of ice: break it this turn and it loses some of its HP. |
| `move/emberroot` | Wildfire Seed | ugly | code | 10 | big show over the field: Plant a seed in an enemy for some damage. When it dies the seed explodes for some damage around it and jumps to some others with all its Burn. |
| `move/gloomorchid` | Orchid's Kiss | ugly | code | 10 | big show over the field: Kiss one enemy for some damage. At the end of the turn it takes all damage of this turn again. |
| `move/gravemind_unit` | Hostile Takeover | ugly | code | 10 | big show over the field: An enemy fights for you for the rest of the fight with some more ATTACK. A boss hits itself with its own skill. |
| `move/hellcoil` | Overheat | ugly | code | 10 | big show over the field: Attack some times as fast for some turns and can't die. Without a kill Hellcoil is left with 1 HP. |
| `move/lumenleaf` | Prism Split | ugly | code | 10 | big show over the field: Every card you still play this turn goes off again in another element. |
| `move/mosswarden` | Living Fortress | ugly | code | 10 | big show over the field: All enemies attack Mosswarden this turn, who takes all damage for the team. After that all of it goes back some times. |
| `move/nullwing` | Void Twin | ugly | code | 10 | big show over the field: A shadow with the same stats fights along for the rest of the fight and copies every attack and SKILL. |
| `move/pyroclast` | Siege Mode | ugly | code | 10 | big show over the field: Become a cannon for some turns. Every attack hits a 3x3 area for some damage and sets the ground on fire. |
| `move/raincaller` | Monsoon | ugly | code | 10 | big show over the field: It rains for the rest of the fight: some damage to all enemies each turn. Every Water card you play adds some. |
| `move/solpetal` | Second Dawn | ugly | code | 10 | big show over the field: No hero can die this turn. After that every hero has full HP. |
| `move/sporeveil` | Spirit Kin | ugly | code | 10 | big show over the field: All enemies that died this fight come back on your side for some turns with some more ATTACK. |
| `move/stormpiercer` | Eye of the Storm | ugly | code | 10 | big show over the field: Pull all enemies together for some damage. Every attack of your team hits all of them this turn. |
| `move/titan_relay` | Titanfall | ugly | code | 10 | big show over the field: Jump into the biggest group for some damage. Every some Strength makes the crater one cell bigger. |
| `move/voltstrider` | Chain Blink | ugly | code | 10 | big show over the field: Flash past the enemies: some damage for every card you played this fight. |
| `move/wildspark` | Phoenix Rush | ugly | code | 10 | big show over the field: Rush burning through the enemies for some damage each run. Goes on until a run kills nobody. |
| `other/dark_storm` | Eclipse Battery storm | ugly | code | 8 | dark storm cloud that strikes all enemies when a turn ends, bigger as it grows |
| `other/detonate_say` | Detonate line | ugly | code | 6 | HaloWisp flies by after a Detonate and tells in pixel letters what it did |
| `other/passive` | Enemy passive | ugly | code | 6 | A small shield-like emblem flashing under the passive's name over the enemy. |
| `other/tide_rain` | Tidal Pearl rain | ugly | code | 6 | rain over the field that gets heavier with every Water card |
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
| `spell/lightning` | Lightning (5 cards) | ugly | code | 8 | thick bolt from the sky with a shock ring on the floor |
| `spell/lightning_debuff` | Lightning Debuff (4 cards) | ugly | code | 6 | crackling cage of small bolts around an enemy |
| `surge/deep_freeze` | Deep Freeze | ugly | code | 6 | Ice closing around every enemy |
| `surge/firestorm` | Firestorm | ugly | code | 6 | Flames leaping from the most burning enemy to all others |
| `surge/overgrowth` | Overgrowth | ugly | code | 6 | Big thorn roots bursting up under every enemy |
| `surge/soul_rush` | Soul Rush | ugly | code | 6 | Dark souls rushing into the heroes |
| `surge/sunrise` | Sunrise | ugly | code | 6 | Warm sunrise rays settling on the heroes |
| `surge/thunderhead` | Thunderhead | ugly | code | 6 | A storm cloud and a bolt on every enemy |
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
| `other/cheer` | Cheer | plain | code | 4 | HaloWisp flies by after a multi kill and calls out a kind line in pixel letters that fade |
| `other/merge` | Merge animation | plain | code | 14 | energy shell, clash and burst around the two heroes |
| `other/perfect` | PERFECT | plain | code | 8 | HaloWisp comes into view and says PERFECT! in big pixel letters that fade, a sassy line under it; seven entrances |
| `other/round_start` | Round 2 | plain | code | 6 | ROUND 2 banner that slams in over the field, the new enemies drop in with a dust burst |
| `other/wisp_cards` | HaloWisp Legendaries | plain | code | 16 | HaloWisp in four looks: drunk with a mug, hyper with coffee and afterimages, saint with cape and staff, the fourth puffs into a woman in beachwear (halo and wings kept), blows a heart at the mob and puffs back into his grumpy self |
| `other/world_end` | WISPHALO | plain | code | 8 | HaloWisp flies in, casts, and a gold halo off his head grows over the whole field, stronger each turn; a mending look when it heals |
| `player_skill/arcane_barrier` | Mirror Moon | plain | code | 8 | silver moon of water that hangs over your side, then flares and throws the skill back at its caster |
| `player_skill/eclipse_form` | Eclipse Form | plain | code | 8 | sun and moon side by side to choose from; the chosen one fills the screen |
| `player_skill/iron_thorns` | Come at Me | plain | code | 8 | ring of fire around David that pulls the enemies in, a counter flash on each hit |
| `player_skill/lone_wolf_dark` | Moon Form | plain | code | 8 | You as a dark figure in front of a black moon with a purple rim |
| `player_skill/lone_wolf_light` | Sun Form | plain | code | 8 | You as a golden figure in front of a sun with a halo |
| `player_skill/shield_wall` | Dragon Banner | plain | code | 8 | standing banner with a dragon on its cell and a glowing 3x3 floor, stays the whole fight |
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
| `spell/dark_debuff` | Dark Debuff (10 cards) | plain | borrowed | 6 | purple curse mist with a skull |
| `spell/water_debuff` | Water Debuff (2 cards) | plain | borrowed | 6 | frost that creeps up from the floor; now the same splash as damage |
| `zone/dark` | Dark cells | plain | code | 6 | dark smoke with purple sparks over a floor cell |
| `zone/fire` | Burning cells | plain | code | 6 | flames that lick over a floor cell |
| `zone/light` | Sunlit cells | plain | code | 6 | warm light rays on a floor cell |
| `zone/poison` | Poisoned cells | plain | code | 6 | green gas with bubbles over a floor cell |
| `zone/storm` | Stormy cells | plain | code | 6 | small lightning strikes on a floor cell |

## Priority 3: now and then (95, about 561 generations)

| Effect | Name | Now | Made with | Cost | To draw |
|---|---|---|---|---|---|
| `ban/closed_book` | Closed Book | ugly | code | 6 | recipe book clapped shut with a chain and padlock |
| `ban/element_lock` | Element Lock | ugly | code | 6 | element sign wrapped in chains |
| `ban/hostage` | Hostage | ugly | code | 6 | iron cage that drops over a hero and later breaks open |
| `ban/no_bridge` | Broken Bridges | ugly | code | 6 | wooden bridge that snaps in two |
| `ban/one_bang` | One Bang | ugly | code | 6 | fuse that is snuffed out |
| `ban/small_hand` | Small Hand | ugly | code | 6 | claw that pulls a card away |
| `move/ashblossom` | Ash Rebirth | ugly | code | 6 |  |
| `move/backstab` | Backstab | ugly | code | 6 | short effect: Jump behind an enemy for some damage. Double at full HP. |
| `move/bark_up` | Bark Up | ugly | code | 6 | short effect: Mosswarden gets some Thorns. Enemies nearby attack Mosswarden this turn. |
| `move/battle_roar` | Battle Roar | ugly | code | 6 | short effect: Enemies nearby get 1 Weak and attack this hero this turn. |
| `move/bear_trap` | Bear Trap | ugly | code | 6 | short effect: Stun one enemy for 1 turn. The next hit on it is a Crit. |
| `move/blessing` | Blessing | ugly | code | 6 | short effect: The next CARD of a hero of your choice is free. |
| `move/blood_fuel` | Blood Fuel | ugly | code | 6 | short effect: Costs some HP. Get some energy. Once per turn. |
| `move/briar_shot` | Briar Shot | ugly | code | 6 | short effect: An arrow through a row: some damage. Can Crit. |
| `move/burning_charge` | Burning Charge | ugly | code | 6 | short effect: Rush through a row for some damage. One extra attack this turn. |
| `move/chain_arc` | Chain Arc | ugly | code | 6 | short effect: Lightning jumps over some enemies for some damage each. |
| `move/cinderbark` | Ember Shell | ugly | code | 6 |  |
| `move/comet` | Comet | ugly | code | 6 | short effect: A comet on a big circle for some damage, and some more for each card of this turn. |
| `move/cut_throat` | Cut Throat | ugly | code | 6 | short effect: A heavy blow for some damage. A kill makes the SKILL ready again. |
| `move/dawnseeder` | Sunseed Turrets | ugly | code | 6 |  |
| `move/downpour` | Downpour | ugly | code | 6 | short effect: Deal some damage to a whole column. |
| `move/ebb_and_flow` | Ebb and Flow | ugly | code | 6 | short effect: Take your last Water card back in your hand. |
| `move/ember_seed` | Ember Seed | ugly | code | 6 | short effect: Give some Burn to one enemy. |
| `move/fire_nova` | Fire Nova | ugly | code | 6 | short effect: a ring of fire that rolls over all enemies |
| `move/flash_step` | Flash Step | ugly | code | 6 | short effect: Jump to an enemy for some damage. Free after another Lightning card. |
| `move/frost_shard` | Frost Shard | ugly | code | 6 | short effect: a spear of ice into one enemy |
| `move/frostfern` | Glass Garden | ugly | code | 6 |  |
| `move/harvest` | Harvest | ugly | code | 6 | short effect: All Regen of your team works one extra time right now. |
| `move/heatwave` | Heatwave | ugly | code | 6 | short effect: Give some Burn to all enemies in a cone. |
| `move/holy_ray` | Holy Ray | ugly | code | 6 | short effect: a beam of light from above on one enemy |
| `move/ice_wall` | Ice Wall | ugly | code | 6 | short effect: Cryo-Frame gets 1 Block. Enemies nearby attack Cryo-Frame this turn. |
| `move/lightburst` | Lightburst | ugly | code | 6 | short effect: Give all heroes some Strength. |
| `move/mana_surge` | Mana Surge | ugly | code | 6 | short effect: Get 1 energy and draw 1 card. |
| `move/moonwillow` | Moon Bond | ugly | code | 6 |  |
| `move/night_kiss` | Night Kiss | ugly | code | 6 | short effect: Give some Poison and 1 Weak to one enemy. |
| `move/nightivy` | Thousand Eyes | ugly | code | 6 |  |
| `move/offering` | Offering | ugly | code | 6 | short effect: Give up a spirit. Draw some cards. |
| `move/open_grave` | Open Grave | ugly | code | 6 | short effect: Play your last Dark card again for free. |
| `move/overcharge` | Overcharge | ugly | code | 6 | short effect: Stormpiercer attacks some extra times this turn, and all its attacks jump to a second enemy. |
| `move/overdrive` | Overdrive | ugly | code | 6 | short effect: Costs some HP. Do all attacks of a turn right now. |
| `move/power_line` | Power Line | ugly | code | 6 | short effect: Another hero also gets all Strength of Titan Relay this turn. |
| `move/pride` | Pride | ugly | code | 6 | short effect: Every hero with full HP attacks right now. |
| `move/prismroot` | Rainbow Shot | ugly | code | 6 |  |
| `move/provoke` | Provoke | ugly | code | 6 | short effect: All enemies have to attack this hero this turn. |
| `move/purify` | Purify | ugly | code | 6 | short effect: Take all debuffs off your team. Each one heals that hero for some. |
| `move/raise_the_banner` | Raise the Banner | ugly | code | 6 | short effect: All heroes attack one extra time this turn. |
| `move/refract` | Refract | ugly | code | 6 | short effect: Your next card hits some extra enemies. |
| `move/repair_bloom` | Repair Bloom | ugly | code | 6 | short effect: Heal a hero for some and give 3 Regen. |
| `move/root_snare` | Root Snare | ugly | code | 6 | short effect: Stun one enemy for 1 turn and deal some damage. Attacks of Briarwyn on it always Crit this turn. |
| `move/rootquake` | Faultline | ugly | code | 6 |  |
| `move/sanctuary` | Sanctuary | ugly | code | 6 | short effect: Heroes nearby heal some and get some Regen. |
| `move/shadow_bolt` | Shadow Bolt | ugly | code | 6 | short effect: a dark bolt into one enemy |
| `move/shadow_copy` | Shadow Copy | ugly | code | 6 | short effect: Your next hero card goes off twice. |
| `move/shatter` | Shatter | ugly | code | 6 | short effect: Deal some damage. Double on an enemy with a debuff, also Burn or Poison. |
| `move/shield_slam` | Shield Slam | ugly | code | 6 | short effect: Use up all Block of Aegis-01: some damage for each. |
| `move/shield_toss` | Shield Toss | ugly | code | 6 | short effect: Deal some damage. Your weakest hero gets 1 Block. |
| `move/shield_up` | Shield Up | ugly | code | 6 | short effect: Aegis-01 gets 1 Block. |
| `move/smoke_bomb` | Smoke Bomb | ugly | code | 6 | short effect: Can't be hit this turn, and all attacks Crit. |
| `move/soul_drain` | Soul Drain | ugly | code | 6 | short effect: Deal some damage and heal your weakest hero for the same. |
| `move/spark_loop` | Spark Loop | ugly | code | 6 | short effect: Draw some cards. |
| `move/spirit_call` | Spirit Call | ugly | code | 6 | short effect: A spirit fights for you for some turns: some HP, some ATTACK. |
| `move/stoke` | Stoke | ugly | code | 6 | short effect: Double all Burn on one enemy. |
| `move/sunbeam` | Sunbeam | ugly | code | 6 | short effect: Heal a hero for some and deal some damage to all enemies in the column of that hero. |
| `move/take_aim` | Take Aim | ugly | code | 6 | short effect: The first attack of this turn deals some times as much damage. |
| `move/thorn_burst` | Thorn Burst | ugly | code | 6 | short effect: Deal some times the Thorns of Mosswarden as damage to all enemies nearby. |
| `move/thornmaw` | Devour | ugly | code | 6 |  |
| `move/thunderclap` | Thunderclap | ugly | code | 6 | short effect: Land beside an enemy: some damage and 1 Shock to everything around it. some Strength for each enemy hit. |
| `move/tidebloom` | Tide of Life | ugly | code | 6 |  |
| `move/vesperthorn` | Strangler's Shadow | ugly | code | 6 |  |
| `move/whirlwind` | Whirlwind | ugly | code | 6 | short effect: Attack every enemy around it some times. |
| `move/wildfire` | Wildfire | ugly | code | 6 | short effect: Copy the Burn of one enemy to all enemies around it, and deal some damage to all of them. |
| `move/wither` | Wither | ugly | code | 6 | short effect: Deal some times the Poison on an enemy as damage. The Poison stays. |
| `other/army_of_the_fallen` | Army of the Fallen | ugly | code | 6 | Green ghosts rising out of the ground around your heroes. |
| `other/deja_vu` | Déjà Vu | ugly | code | 6 | Two pale blue arrows turning over the hand while last turn's cards come back. |
| `other/jump_puff` | Landing of an Assassin | ugly | code | 2 | puff of dust |
| `other/prism_night` | Prism Night | ugly | code | 6 | A night rainbow that arcs open beside the Mult, and a small rainbow sign that stays. |
| `other/reckoning` | Reckoning | ugly | code | 6 | A blade of light dropping on every judged enemy with a golden ring on impact. |
| `other/shared_fate` | Shared Fate | ugly | code | 6 | A glowing thread tying David to the chosen hero, then two linked rings on both. |
| `other/stolen_hour` | Stolen Hour | ugly | code | 6 | A golden clock face whose hand sweeps around once while the enemies stand frozen in grey. |
| `other/strip_blessings` | Strip Blessings (Elite Healer) | ugly | code | 6 | pale wave from the healer that pulls the shields and glows off your heroes |
| `spell/earth_strike` | Earth Strike (1 cards) | ugly | code | 6 | a heavy stone or root slams into one enemy and throws up dust and bits of earth |
| `spell/light_debuff` | Light Debuff (3 cards) | ugly | code | 6 | blinding flash with stars |
| `spell/lightning_strike` | Lightning Strike (4 cards) | ugly | code | 6 | a jagged lightning bolt snaps down on one enemy with a crackle of sparks |
| `trick/hexer` | Hexer | ugly | code | 6 | purple hex scroll that flies into the draw pile |
| `trick/taxer` | Taxer | ugly | code | 6 | tax stamp on the first card |
| `trick/trapper` | Trapper | ugly | code | 6 | bear trap that slides into the draw pile |
| `boss/choke` | Choke | plain | code | 5 | cough of grey smoke |
| `boss/dizzy` | Dizzy | plain | code | 5 | ring of dizzy stars and butterflies |
| `boss/first_champion_attack` | First Champion attack | plain | code | 5 | white and red sword crescent |
| `boss/grow` | Grow | plain | code | 5 | green growth pulse with sprouting motes on the boss |
| `boss/moth_empress_attack` | Moth Empress attack | plain | code | 5 | burst of rainbow dust |
| `boss/strike` | Strike | plain | code | 5 | red cross slash |
| `other/spirit` | Spirit of Spirit Kin | plain | code | 8 | small fox spirit with a mask, idle animation |
| `other/steam_burst` | Fireball on a Water enemy | plain | code | 5 | hissing cloud of steam |
| `other/tipping_point` | Tipping Point | plain | code | 6 | a scale tips over on the unit and its number doubles |

## Final (45)

`boss/bite`, `boss/first_champion`, `boss/hand_close`, `boss/hand_open`, `boss/hollow_queen`, `boss/hollow_queen_attack`, `boss/moth_empress`, `boss/worldeater`, `boss/worldeater_attack`, `shot/dark_arrow`, `shot/dark_crescent`, `shot/dark_orb`, `shot/drone_disc`, `shot/earth_arrow`, `shot/earth_orb`, `shot/fire_arrow`, `shot/fire_orb`, `shot/light_arrow`, `shot/light_orb`, `shot/lightning_arrow`, `shot/lightning_orb`, `shot/meteor`, `shot/poison_glob`, `shot/prism`, `shot/skull`, `shot/steel_bolt`, `shot/storm_feather`, `shot/sun_beam`, `shot/thorn_seed`, `shot/water_arrow`, `shot/water_drill`, `shot/water_orb`, `skill/bloom`, `skill/drown`, `skill/fire`, `skill/hellfire`, `skill/magma`, `skill/plague`, `skill/steam`, `skill/water`, `spell/earth_debuff`, `spell/fire`, `spell/fire_strike`, `spell/water`, `spell/water_strike`
