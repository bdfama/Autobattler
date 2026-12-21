# Feedback inbox

The in-game DevChat (press F1 while playing from the editor) writes every message to `inbox.jsonl` in this folder, together with a screenshot in `screenshots/`.
Claude reads this inbox and turns the messages into changes.

This folder has a `.gdignore`, so Godot does not import the screenshots.
