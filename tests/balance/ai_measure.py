"""python3 tests/balance/ai_measure.py FOLDER [RUNS] [TEST_RUNS]
Plays whole runs with the test bot and keeps the raw lines for ai_workbook.py: FOLDER/base.jsonl (RUNS per Player, a multiple of 40)
and FOLDER/test_<name>.jsonl (the first TEST_RUNS of the same seeds with one group of rules changed).
A file that is there already is kept, so a stopped measurement goes on where it was."""
import json
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.abspath(os.path.dirname(__file__) + "/../..")
SEED = 960000
PROCESSES = 4
## Runs without a screen always end with the same boss, so the runs are shared out over the four (by seed).
BOSSES = ["hollow_queen", "worldeater", "first_champion", "moth_empress"]
## name -> SET of runs.gd. Values are for the numbers of 2026-12-24; look at them again after a big rule change.
TESTS = {
    "enemy_hp_up_25": "enemy_hp_factor=6.25,elite_hp_factor=4.5,boss_hp_factor=3.5",
    "enemy_attack_up_25": "enemy_attack_factor=0.4375,elite_attack_factor=0.3875,boss_attack_factor=0.375",
    "less_hp_worlds_2_3": "hp=2.2/1.7/2.8",
    "mult_gains_up_50": "mult_same=0.3,mult_opposite=0.75,mult_bridge=0.6",
    "power_per_win_1.08": "power_per_win=1.08",
    "detonate_factor_3": "detonate_factor=3",
}


def play(player, part, parts, runs, rules):
    env = {**os.environ, "RUNLOG": "1", "REF": "1", "CLS": player, "N": str(runs), "SEED": str(SEED),
           "PART_N": str(part), "PARTS_N": str(parts), "SET": rules, "BOSS": BOSSES[part % len(BOSSES)]}
    out = subprocess.run(["godot", "--headless", "--path", ROOT, "-s", "tests/balance/runs.gd"], env=env,
                         capture_output=True, text=True, timeout=600)
    text = out.stdout + out.stderr
    if "SCRIPT ERROR" in text:
        sys.exit(text[text.index("SCRIPT ERROR"):][:800])
    return [line for line in text.splitlines() if line.startswith(("FIGHT {", "RUN {"))]


def measure(path, runs, rules):
    if os.path.exists(path):
        return
    parts = max(1, runs // 40) * len(BOSSES)
    jobs = [(player, part, parts, runs, rules) for part in range(parts) for player in ("warrior", "mage")]
    with ThreadPoolExecutor(PROCESSES) as pool:
        lines = [line for part in pool.map(lambda job: play(*job), jobs) for line in part]
    with open(path + ".part", "w") as file:
        for line in lines:
            kind, data = line.split(" ", 1)
            file.write(json.dumps({"line": kind, **json.loads(data)}) + "\n")
    os.rename(path + ".part", path)


if __name__ == "__main__":
    folder = sys.argv[1]
    runs = int(sys.argv[2]) if len(sys.argv) > 2 else 120
    test_runs = int(sys.argv[3]) if len(sys.argv) > 3 else 40
    os.makedirs(folder, exist_ok=True)
    measure(folder + "/base.jsonl", runs, "")
    for name, rules in TESTS.items() if test_runs else []:
        measure(f"{folder}/test_{name}.jsonl", test_runs, rules)
