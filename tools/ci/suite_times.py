#!/usr/bin/env python3
"""Puts CI's four part-runs of the tests back together (#857).

Each machine runs a share of the suites and leaves reports/ran_times.txt: a line
"<milliseconds> res://tests/..._test.gd" for every suite that finished. This
  - fails if any suite in tests/ finished on none of them, so a mistake in the
    sharing out can't quietly skip tests;
  - lists the slowest suites on the run's summary page;
  - warns about a suite that is newly over the budget. It never fails a run for
    that: the runners' speeds vary too much.
and writes the merged times, for sharing the suites out next time.

Usage: suite_times.py --ran DIR --old FILE --main FILE --out FILE [--tests DIR]
"""
import argparse
import os
import sys
from pathlib import Path

BUDGET_MS = 20_000
# A suite already near the budget goes over it on a slow machine. Only call it
# newly slow if it also took this many times what it does on main.
GREW = 1.5
SHOWN = 15


def read_times(path):
    times = {}
    if Path(path).is_file():
        for line in Path(path).read_text(encoding="utf-8").splitlines():
            ms, _, suite = line.partition(" ")
            if ms.isdigit() and suite:
                times[suite.strip()] = int(ms)
    return times


def all_suites(tests):
    """Every suite, named as Godot names it."""
    tests = Path(tests)
    return {"res://" + (Path(tests.name) / path.relative_to(tests)).as_posix()
            for path in tests.rglob("*_test.gd")}


def newly_slow(ran, main):
    """The suites over the budget that weren't on main. None if main's unknown."""
    if not main:
        return None
    slow = []
    for suite, ms in sorted(ran.items(), key=lambda each: -each[1]):
        before = main.get(suite)
        if ms > BUDGET_MS and (before is None
                or (before <= BUDGET_MS and ms > before * GREW)):
            slow.append((suite, before, ms))
    return slow


def summary(ran, slow):
    lines = ["### Test time", "",
             f"{len(ran)} suites, {sum(ran.values()) / 60000:.1f} minutes of testing "
             "shared between the machines.", ""]
    if slow is None:
        lines += ["No times from `main` yet to compare with.", ""]
    elif slow:
        lines += [f"**Newly over the {BUDGET_MS // 1000}-second budget:**", ""]
        lines += [f"- `{suite}`: {ms / 1000:.0f} s "
                  + (f"(was {before / 1000:.0f} s)" if before is not None else "(new)")
                  for suite, before, ms in slow] + [""]
    lines += ["| Slowest suites | Seconds |", "|---|---|"]
    slowest = sorted(ran.items(), key=lambda each: -each[1])[:SHOWN]
    lines += [f"| `{suite}` | {ms / 1000:.0f} |" for suite, ms in slowest]
    return "\n".join(lines) + "\n"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--ran", required=True, help="a folder holding every ran_times.txt")
    parser.add_argument("--old", required=True, help="the times this run was shared out by")
    parser.add_argument("--main", required=True, help="the times from main's last run")
    parser.add_argument("--out", required=True, help="where to write the merged times")
    parser.add_argument("--tests", default="tests")
    args = parser.parse_args()

    ran = {}
    for path in Path(args.ran).rglob("ran_times.txt"):
        ran.update(read_times(path))
    suites = all_suites(args.tests)
    slow = newly_slow(ran, read_times(args.main))
    text = summary(ran, slow)
    print(text)
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as page:
            page.write(text)
    for suite, _, ms in slow or []:
        print(f"::warning title=Slow test suite::{suite} took {ms / 1000:.0f} s, over the "
              f"{BUDGET_MS // 1000}-second budget. Can its checks share one running scene, "
              "or use a smaller one?")

    # Suites that have gone are dropped, so the file doesn't grow for ever.
    merged = {**read_times(args.old), **ran}
    Path(args.out).parent.mkdir(parents=True, exist_ok=True)
    Path(args.out).write_text("".join(f"{merged[suite]} {suite}\n"
            for suite in sorted(merged) if suite in suites), encoding="utf-8")

    missing = sorted(suites - set(ran))
    for suite in missing:
        print(f"::error::{suite} did not finish on any machine.")
    if not suites:
        print("::error::No test suites found.")
    return 1 if missing or not suites else 0


if __name__ == "__main__":
    sys.exit(main())
