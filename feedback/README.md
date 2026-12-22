# Feedback inbox

The in-game DevChat (press F1 while playing from the editor) writes every message to `inbox.jsonl` in this folder, together with a screenshot in `screenshots/`.

- Every note is also pushed to the `feedback-notes` branch on GitHub (`scripts/dev/notes_sync.gd`), so Claude can read notes when the computer is off: `git fetch origin feedback-notes`, then `git show FETCH_HEAD:inbox.jsonl`. The branch is public, like the repository. It has its own git directory (`.notes_git`), so game branches are never touched.
- `fixed.txt` lists the `time` of every note that is done. Add a line when you fix one: the game marks those notes "fixed" at the next start. Never edit the `feedback-notes` branch by hand.

This folder has a `.gdignore`, so Godot does not import the screenshots.
