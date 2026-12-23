"""Sums the output of `final_boss.sh play`: win rate and fight length per boss and team set."""
import glob, sys

FINAL = ["hollow_queen", "worldeater", "first_champion", "moth_empress"]
OLD = ["shade_knight", "ember_tyrant", "tide_leviathan"]
SETS = ["warrior", "mage", "solo"]

rows = {}
for name in SETS:
    for path in glob.glob("%s/%s.*.out" % (sys.argv[1], name)):
        for line in open(path):
            if line.startswith("F "):
                _, team, boss, win, seconds = line.split()
                rows.setdefault((boss, name), []).append((int(win), float(seconds)))
            else:
                print(line.strip())


def cell(bosses, name):
    data = [r for b in bosses for r in rows.get((b, name), [])]
    if not data:
        return "-"
    times = sorted(t for _, t in data)
    return "%3.0f%% %3.0fs p90 %3.0f ot %2.0f%% n=%d" % (
        100 * sum(w for w, _ in data) / len(data), times[len(times) // 2], times[int(len(times) * 0.9)],
        100 * sum(t >= 90 for t in times) / len(times), len(data))


for label, bosses in [(b, [b]) for b in FINAL + OLD] + [("FINAL avg", FINAL), ("OLD avg", OLD)]:
    print("%-15s" % label, " | ".join("%s %s" % (s, cell(bosses, s)) for s in SETS))
