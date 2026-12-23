#!/usr/bin/env python3
"""Runs tests/run_tests.gd in four parts at the same time (about a minute instead of three).

    python3 tests/run_parallel.py

Each part is a copy of run_tests.gd with some of its test calls, and its own user folder, so
saves never mix. Exit code 0 = everything passed.
"""
import os
import re
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SLOW = [["_test_rule_relics()"], ["_balance_report()", "_test_spell_offers()"]]

source = open(os.path.join(ROOT, "tests/run_tests.gd"), encoding="utf-8").read()
start = source.index("\t_test_content_loads()\n")
end = source.index('\tprint("\\n%d checks')
calls = source[start:end].splitlines()
slow = [call for group in SLOW for call in group]
rest = [call for call in calls if call.strip() not in slow]
half = len(rest) * 2 // 5
parts = [["\t" + call for call in group] for group in SLOW] + [rest[:half], rest[half:]]

failed = False
checks = 0
with tempfile.TemporaryDirectory() as folder:
    running = []
    for i, part in enumerate(parts):
        script = os.path.join(folder, "part_%d.gd" % i)
        with open(script, "w", encoding="utf-8") as file:
            file.write(source[:start] + "\n".join(part) + "\n" + source[end:])
        log = open(os.path.join(folder, "log_%d" % i), "w+", encoding="utf-8")
        env = dict(os.environ, XDG_DATA_HOME=os.path.join(folder, "data_%d" % i))
        running.append((subprocess.Popen(["godot", "--headless", "--path", ROOT, "-s", script],
                                         stdout=log, stderr=subprocess.STDOUT, env=env), log))
    for process, log in running:
        code = process.wait()
        log.seek(0)
        text = log.read()
        found = re.search(r"(\d+) checks, (\d+) failed", text)
        checks += int(found[1]) if found else 0
        if code != 0 or not found or "SCRIPT ERROR" in text:
            failed = True
            print(text[-6000:])
print("%d checks in %d parts: %s" % (checks, len(parts), "FAILED" if failed else "all passed"))
sys.exit(1 if failed else 0)
