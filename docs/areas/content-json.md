# Content: Exporting and importing all content as JSON

## All content as JSON (Davy edits it, we import it)
- `scripts/dev/content_json_cli.gd -- export <folder>` writes `wisphalo_content.json` and `wisphalo_guide.json` (rules, how to edit, every
  field; prose in `docs/content_guide.json`, `{name}` = a number of `GameRules`). Keep the original next to the file Davy gets.
- `... -- import <edited> --base=<original>` lists the changes, his notes and mistakes; add `--apply` to write the `.tres` files. Do the notes
  and changed `_text` fields (the lines with `!`) by hand. Afterwards: tests, and look at tests that count entries.
- An exported JSON file without `"scale"` uses the old numbers (5x as large) and is converted while importing (`ContentJson.FLAT_FIELDS`).
- A new export field works by itself; a new content folder is one line in `ContentJson.SECTIONS`. Change `docs/content_guide.json` with the rules.
