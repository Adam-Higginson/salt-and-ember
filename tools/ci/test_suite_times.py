#!/usr/bin/env python3
"""Tests for suite_times.py, and for how run_tests.sh shares suites between
machines: with a stand-in Godot, so no engine is needed."""
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import suite_times  # noqa: E402

# Says of every suite it's given what gdUnit would.
FAKE_GODOT = """#!/usr/bin/env bash
while [ $# -gt 0 ]; do
    if [ "$1" = "-a" ]; then
        echo "Run Test Suite: $2"
        echo "Statistics: 1 test cases | 0 errors | PASSED 1s 500ms"
        shift
    fi
    shift
done
echo "Overall Summary: 1 test cases | 0 errors | 0 failures | 0 flaky | 0 skipped | 0 orphans |"
"""


class Report(unittest.TestCase):
    def setUp(self):
        self.folder = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.folder)
        for name in ("a", "sub/b", "sub/c"):
            path = self.folder / "tests" / f"{name}_test.gd"
            path.parent.mkdir(parents=True, exist_ok=True)
            path.touch()
        (self.folder / "tests/helper.gd").touch()

    def run_it(self, *parts):
        for i, text in enumerate(parts):
            part = self.folder / f"parts/part-{i}"
            part.mkdir(parents=True)
            (part / "ran_times.txt").write_text(text)
        (self.folder / "old.txt").write_text("7 res://tests/gone_test.gd\n9 res://tests/a_test.gd\n")
        env = {k: v for k, v in os.environ.items() if k != "GITHUB_STEP_SUMMARY"}
        return subprocess.run([sys.executable, str(HERE / "suite_times.py"), "--ran", "parts",
                               "--old", "old.txt", "--main", "main.txt", "--out", "out/new.txt"],
                              cwd=self.folder, env=env, capture_output=True, text=True)

    def test_every_suite_ran(self):
        done = self.run_it("100 res://tests/a_test.gd\n",
                           "200 res://tests/sub/b_test.gd\n300 res://tests/sub/c_test.gd\n")
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual((self.folder / "out/new.txt").read_text(),
                         "100 res://tests/a_test.gd\n200 res://tests/sub/b_test.gd\n"
                         "300 res://tests/sub/c_test.gd\n")

    def test_a_suite_nobody_ran_fails(self):
        done = self.run_it("100 res://tests/a_test.gd\n", "200 res://tests/sub/b_test.gd\n")
        self.assertEqual(done.returncode, 1)
        self.assertIn("::error::res://tests/sub/c_test.gd", done.stdout)

    def test_only_newly_slow_suites_are_called_slow(self):
        main = {"was_slow": 50_000, "near": 19_000, "grew": 5_000}
        ran = {"was_slow": 60_000, "near": 24_000, "grew": 25_000, "new": 21_000, "quick": 10}
        self.assertEqual([each[0] for each in suite_times.newly_slow(ran, main)], ["grew", "new"])
        self.assertIsNone(suite_times.newly_slow(ran, {}))


class SharingOut(unittest.TestCase):
    def test_the_parts_cover_every_suite_once(self):
        folder = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, folder)
        shutil.copy(HERE.parent.parent / "run_tests.sh", folder / "run_tests.sh")
        fake = folder / "godot"
        fake.write_text(FAKE_GODOT, newline="\n")
        fake.chmod(0o755)
        (folder / "tests").mkdir()
        (folder / "reports").mkdir()
        names = [f"res://tests/s{i}_test.gd" for i in range(30)]
        for name in names:
            (folder / name[6:]).touch()
        times = "".join(f"{(i + 1) * 1000} {name}\n" for i, name in enumerate(names))
        ran = []
        for part in range(1, 5):
            # Every machine starts from the same times.
            (folder / "reports/suite_times.txt").write_text(times, newline="\n")
            done = subprocess.run(["bash", "run_tests.sh"], cwd=folder, capture_output=True,
                                  text=True, env={**os.environ, "GODOT_BIN": "./godot",
                                                  "JOBS": "2", "PART": f"{part}/4"})
            self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
            here = suite_times.read_times(folder / "reports/ran_times.txt")
            self.assertGreater(len(here), 3)
            ran += here
        self.assertEqual(sorted(ran), sorted(names))

    def test_a_part_that_makes_no_sense_is_refused(self):
        for part in ("5/4", "0/4", "x", "1/0"):
            done = subprocess.run(["bash", "run_tests.sh"], cwd=HERE.parent.parent,
                                  capture_output=True, text=True,
                                  env={**os.environ, "GODOT_BIN": "run_tests.sh", "PART": part})
            self.assertEqual(done.returncode, 1, part)
            self.assertIn("PART", done.stdout)


if __name__ == "__main__":
    unittest.main()
