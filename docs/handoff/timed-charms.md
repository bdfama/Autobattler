# Timed charms

Goal: all 20 charms become timed and 9 new ones are added. Approved by Davy on 2026-12-23.
Texts, charge times and rules: https://claude.ai/artifact/GSsZSrv3NV2rNFh2g9ChjT

## Done
- `scripts/battle/charm_sequence.gd`: the lap (who charges, goes off, rests), with `tests/charm_sequence_tests.gd`.
- Icons of the 9 new charms in `art/charms/`: earthheart, kindle, jolt, tide, dawn, dusk, firecracker, patience, fuse.

## To do (after Chain, Bridge and Detonate are on main)
- `CharmData`: charge seconds and timed effects; rewrite `data/charms/*.tres` and add the 9 new ones.
- `BattleSim`/`TeamMult`: run the sequence, apply the effects, events for the UI. Charms no longer count passively.
- `CharmBar`: what charges, what goes off, what is next, the rest, a charm that passes without effect.
- Bot, old saves, content JSON and guide, CLAUDE.md files; then measure whole runs.

## Decisions
- A lap lasts at least 15 s. An x charm counts once per combo: again after a break or a Detonate.
- A break or Detonate wipes Mult won from charms, but never touches the sequence.
- "Chain jumps to X" keeps the Mult and sets the element the next card has to fit.
