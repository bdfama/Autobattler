# Why did my hero die?

Goal (Davy, 26 Dec: "my hero suddenly died again"): before a turn it is plain which enemy hits which hero and for how much,
and that a hero may fall; afterwards what killed it. The answer must be visible without hovering.

1. `battle`: one function that tells, while planning, what every unit of yours can lose this turn: per source (enemy id, attack or skill
   name, hits, damage; own statuses such as Burn and Poison; World End) and the total after Block, Shield and DEFENSE. Same rules as the fight, crits
   apart, changes nothing. Tests compare it with the turn that then really runs. Also list every way a hero can lose HP or die that no plan announces
   (walking on to a next target, thorns, own cards, boss passives, round 2, summons): real bugs are fixed, the rest is reported.
2. `ui`: over each hero its expected loss ("-24", on its HP bar the lost part blinks, like David's), a clear warning in red when it can
   fall this turn (skull icon). In the enemy tile the small face of whom it hits, next to the plan. In the details of a hero: "This turn" with the
   list of sources. Above 5 enemies the list keeps this readable. Nothing while the turn runs.
   Afterwards: the chip of a fallen hero says who and how much ("Bloom Engine: Slime, 24"), clear of the enemy list and the Mult.
   Tutorial: one short sentence in the existing step about enemy plans.
