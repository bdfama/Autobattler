#!/bin/bash
# The whole test suite in 12 parts, 4 at a time. Exit code 0 = all passed, without script errors.
# Every part gets its own user folder, so they can't touch each other's saves.
cd "$(dirname "$0")/.." || exit 1
parts=${1:-12}
export out=$(mktemp -d) parts
seq 1 "$parts" | xargs -P 4 -I{} bash -c 'PART="{}/$parts" XDG_DATA_HOME="$out/user{}" godot --headless --path . -s tests/run_tests.gd > "$out/{}.log" 2>&1; echo $? > "$out/{}.code"'
grep -hE "FAIL|SLOW|SCRIPT ERROR|Parse Error|checks, " -A2 "$out"/*.log | grep -vE "^--|^WARNING|^$|at: _free_rids"
grep -qvx 0 "$out"/*.code && exit 1
grep -q "SCRIPT ERROR" "$out"/*.log && exit 1
rm -rf "$out"
