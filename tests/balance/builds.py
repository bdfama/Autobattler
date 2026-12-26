#!/usr/bin/env python3
"""Whole runs per build style (BUILD=<style> of runs.gd, see build_plan.gd).

python3 tests/balance/builds.py [N] [seed] [SET]
N runs per style and bot (default 48) from seed+1, SET as in runs.gd. STYLES="fire spells" plays only those,
CLS=mage another Player, PAYOFF_LEVEL=4 (style burn) its payoff at that level in the final boss fight. The row "plain" is the bot without BUILD (starting deck).
"""
import os
import subprocess
import sys
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
STYLES = "plain water earth fire burn dark light lightning duo mixed heroes spells gold merge".split()
BOTS = {"good": {}, "weak": {"MERGE": "0", "ORDER": "0.6"}}
N = int(sys.argv[1]) if len(sys.argv) > 1 else 48
SEED = int(sys.argv[2]) if len(sys.argv) > 2 else 0
SET = sys.argv[3] if len(sys.argv) > 3 else ""


def play(job):
    style, bot = job
    env = dict(os.environ, N=str(N), SEED=str(SEED), SET=SET, GUARD="1", CLS=os.environ.get("CLS", "warrior"), **BOTS[bot])
    env.pop("BUILD", None)
    if style != "plain":
        env["BUILD"] = style
    with tempfile.TemporaryDirectory() as home:
        env["XDG_DATA_HOME"] = home
        done = subprocess.run(["godot", "--headless", "--path", str(ROOT), "-s", "tests/balance/runs.gd"],
                              env=env, capture_output=True, text=True, timeout=1200)
    out = done.stdout + done.stderr
    bad = [l for l in out.splitlines() if "SCRIPT ERROR" in l or l.startswith("ERROR: BUILD")]
    if done.returncode != 0 or bad or "cleared " not in out:
        sys.exit("%s %s failed:\n%s" % (style, bot, "\n".join(bad or out.splitlines()[-15:])))
    return job, out


def median(values):
    values = sorted(values)
    return str(values[len(values) // 2]) if values else "-"


def mean(values):
    return sum(values) / len(values) if values else 0.0


start = time.time()
styles = os.environ.get("STYLES", "").split() or STYLES
with ThreadPoolExecutor(4) as pool:
    results = dict(pool.map(play, [(s, b) for s in styles for b in BOTS]))

print("%d runs per style and bot, seeds %d-%d, SET=%s" % (N, SEED + 1, SEED + N, SET))
print("%-10s %6s %6s | %-20s | %-20s" % ("style", "good%", "weak%", "HP final start g/w", "HP after a win g/w"))
for style in styles:
    share, before, after = [], [], []
    for bot in BOTS:
        out = results[(style, bot)]
        rows = [l.split() for l in out.splitlines() if l.startswith("B ")]
        share.append(int(out.split("\ncleared ")[1].split("%")[0]))
        before.append(median([int(r[5]) for r in rows if int(r[5]) >= 0]))
        after.append(median([int(r[6]) for r in rows if r[3] == "1"]))
    print("%-10s %6d %6d | %-20s | %-20s" % (style, share[0], share[1], " / ".join(before), " / ".join(after)))

print("\nfinal boss fight, g/w: reached, won, median turns, median biggest share of the boss's bar taken by one card; Burn payoff level (runs)")
print("%-10s %9s %9s %9s %11s   %s" % ("style", "reached", "won", "turns", "share %", "level:runs good | weak (0 = none)"))
for style in styles:
    fights = {bot: [l.split() for l in results[(style, bot)].splitlines() if l.startswith("FB ")] for bot in BOTS}
    if not any(fights.values()):
        continue
    both = lambda f: " / ".join(str(f(fights[bot])) for bot in BOTS)
    levels = " | ".join(" ".join("%s:%d" % (n, [r[2] for r in fights[bot]].count(n)) for n in sorted({r[2] for r in fights[bot]})) for bot in BOTS)
    print("%-10s %9s %9s %9s %11s   %s" % (style, both(len), both(lambda rows: sum(int(r[4]) for r in rows)),
          both(lambda rows: median([int(r[3]) for r in rows])), both(lambda rows: median([round(100 * float(r[7])) for r in rows])), levels))

print("\nwhat the good bot ends with (means per run)")
print("%-10s %7s %6s %7s %9s %11s %7s %6s" % ("style", "in elem", "spells", "heroes", "hero lvls", "gold earned", "unspent", "relics"))
for style in styles:
    rows = [l.split() for l in results[(style, "good")].splitlines() if l.startswith("BS ")]
    if not rows:
        continue
    spells, inside = [], []
    for r in rows:
        count = [int(n) for n in r[3].split("/")]
        spells.append(sum(count))
        if r[4] != "-":
            inside.append(sum(count[int(e)] for e in r[4].split(",")) / max(sum(count), 1))
    print("%-10s %7s %6.1f %7.1f %9.1f %11.0f %7.0f %6.1f" % (
        style, "%d%%" % round(100 * mean(inside)) if inside else "-", mean(spells), mean([int(r[5]) for r in rows]),
        mean([int(r[6]) for r in rows]), mean([int(r[8]) for r in rows]), mean([int(r[7]) for r in rows]),
        mean([int(r[9]) for r in rows])))
print("\nlost fights (world, kind 0 normal 1 elite 2 boss, median turns), all styles")
for bot in BOTS:
    died = {}
    for style in styles:
        for l in results[(style, bot)].splitlines():
            r = l.split()
            if l.startswith("BS ") and r[10] != "-":
                where, turns = r[10].split("t")
                died.setdefault(where, []).append(int(turns))
    print("%-5s %s" % (bot, "  ".join("%s %d (t%s)" % (k, len(v), median(v)) for k, v in sorted(died.items()))))

print("\nclear % by final boss, all styles")
for bot in BOTS:
    boss = {}
    for style in styles:
        for l in results[(style, bot)].splitlines():
            r = l.split()
            if l.startswith("B ") and len(r) > 9:
                boss.setdefault(r[9], []).append(int(r[3]))
    print("%-5s %s" % (bot, "  ".join("%s %d%% (n=%d)" % (k, round(100 * mean(v)), len(v)) for k, v in sorted(boss.items()))))

print("\n%.0f s" % (time.time() - start))
