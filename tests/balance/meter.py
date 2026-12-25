#!/usr/bin/env python3
"""How fast the meter of the ultimate fills: whole runs of the bot, four parts at a time (about a minute).
  python3 tests/balance/meter.py [runs per Player] [rules]    rules: SET of runs.gd, "gains=card:4/detonate:8,ultimate_turn_cap=20"
Per Player and world: what a normal fight gives (median, middle half), and how many normal fights fill the meter.
Bosses and Epics are shown apart. `TRY` = "gains;cap" tries other numbers on the same fights without playing again:
  TRY="hero_skill:5,kill:5;20" """
import json, os, subprocess, sys
from statistics import mean, median, quantiles

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
RUNS = sys.argv[1] if len(sys.argv) > 1 else "24"
SET = sys.argv[2] if len(sys.argv) > 2 else ""
KEEP = os.environ.get("KEEP_LOG", "")  # file with the fights of an earlier call


def play():
    jobs = []
    for player in ("warrior", "mage"):
        for part in range(2):
            env = dict(os.environ, CLS=player, N=RUNS, METER="1", SET=SET, PARTS_N="2", PART_N=str(part))
            jobs.append((player, subprocess.Popen(["godot", "--headless", "--path", ".", "-s", "tests/balance/runs.gd"], cwd=ROOT,
                env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)))
    fights = {"warrior": [], "mage": []}
    for player, job in jobs:
        out = job.communicate()[0]
        if "SCRIPT ERROR" in out:
            print(out[out.index("SCRIPT ERROR"):][:800])
        fights[player] += [json.loads(line[2:]) for line in out.splitlines() if line.startswith("M {")]
    return fights


def value(fight, gains, cap):
    return sum(min(sum(gains.get(k, 0) * n for k, n in turn.items()), cap) for turn in fight["log"])


def show(player, fights, gains, cap):
    print(f"{player}: {gains}, at most {cap} per turn")
    for act in (1, 2, 3, 4):
        for kind, name in ((0, "normal"), (1, "Epic"), (2, "boss")):
            got = [f for f in fights if f["act"] == act and f["kind"] == kind]
            if len(got) < 2:
                continue
            all_values = [value(f, gains, cap) for f in got]
            q = quantiles(all_values, n=4)
            print("  world %d %-6s n=%-3d gain median %3.0f (%.0f-%.0f), fights to fill %.1f, turns %.1f, ultimates played %.2f" % (
                act, name, len(got), median(all_values), q[0], q[2], 100 / max(mean(all_values), 1), mean(f["turns"] for f in got),
                mean(f["used"] for f in got)))


if KEEP and os.path.exists(KEEP):
    fights = json.load(open(KEEP))
else:
    fights = play()
    if KEEP:
        json.dump(fights, open(KEEP, "w"))
for player in fights:
    text = open(os.path.join(ROOT, "data/classes/%s.tres" % player)).read()
    block = text.split("ultimate_gains = {")[1].split("}")[0]
    gains = {p.split(":")[0].strip().strip('"'): float(p.split(":")[1]) for p in block.split(",")}
    rules = open(os.path.join(ROOT, "data/rules.tres")).read()
    cap = float(rules.split("ultimate_turn_cap = ")[1].split("\n")[0]) if "ultimate_turn_cap" in rules else 25.0
    tried = os.environ.get("TRY", "").split(";") if os.environ.get("TRY") else None
    for part in SET.split(","):
        if part.startswith("gains="):
            gains = {p.split(":")[0]: float(p.split(":")[1]) for p in part[6:].split("/")}
        elif part.startswith("ultimate_turn_cap="):
            cap = float(part.split("=")[1])
    if tried:
        gains, cap = {p.split(":")[0]: float(p.split(":")[1]) for p in tried[0].split(",")}, float(tried[1])
    show(player, fights[player], gains, cap)
