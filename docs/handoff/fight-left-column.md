# Heroes on the left too, panels that move and close

Davy's F1 notes of 26 Dec, 15:11-15:14 (screenshots /mnt/project-files/f1_notes_26dec/15-1*.png), after playing the new fight screen:
- "My heroes should stand on the left too, now all kinds of things lie over them."
- "Maybe just make them draggable, with a small cross to close if you don't like it."
- "I want to see Spiritmask's HP too and how much damage she is going to take."

1. One column left (x 8, 262 wide, from under the Mult row to the plate at y 528): first your heroes, then the enemies, a small gap between them. Hero tiles look
   like the enemy tiles with a green HP bar and green edge: face, name, HP number, Block, loss of this turn ("-24" or red "Falls", from
   TurnForecast) with the blinking part on the bar, statuses, element, and what the hero rail told: turns until the SKILL is ready / "In hand". From
   turn 1 on, for every hero on the field, also one without a charging SKILL. A click opens the details; a card or gear for a hero can be dropped or
   clicked on it, as on the rail now. Fallen: the tile stays grey with a skull and who did it until the next planning is over (then the separate chip can go).
   Summons (Spirits, golems) get no tile of their own unless there is room; they stay in the numbers over the board. The rail on the right goes (class too when nothing else uses it).
   Tiles share the height: big when there are few, two-line compact ones when many. HP numbers never vanish.
2. Panels that move: Recipe, boss rule, bans/tricks, damage monitor, log and the details panel can be dragged by their top edge and have a small
   cross (`icon_close`). They stay on the screen, clear of the header, and keep their place between fights and program starts (SaveManager setting). A closed panel becomes a
   small button with its icon (recipe, boss, ban, ...) in a row right under the header at the right edge; a click brings it back to its place. Double click on the top edge = default place.
   Damage and Log keep their header buttons, details close as they do now (no button left behind). In the tutorial nothing can be closed, and panels stand in
   their default place. By default no panel covers another one.
