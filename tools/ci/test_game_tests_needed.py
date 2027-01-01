#!/usr/bin/env python3
"""Tests for game_tests_needed.py: skipping is only for what the game never reads."""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from game_tests_needed import needed  # noqa: E402


class NeededTest(unittest.TestCase):
    def test_python_tools_and_guidance_are_skipped(self):
        self.assertFalse(needed(["tools/art/art.py", "tools/art/test_art.py", "CLAUDE.md",
                                 ".claude/rules/builds.md", "docs/look.md"]))

    def test_anything_the_game_or_a_sweep_reads_runs_them(self):
        for name in ("scripts/player.gd", "data/story/registry.txt", "project.godot",
                     "tools/capture/capture.gd", "tools/story/list_problems.tscn",
                     "tools/textures/originals/oak.png", "tools/studio/studio.sh",
                     "scripts/helper.py", "assets/placeholder/a.glb.import"):
            self.assertTrue(needed([name]), name)

    def test_what_decides_how_they_run_runs_them(self):
        for name in ("run_tests.sh", ".github/workflows/tests.yml", "tools/ci/suite_times.py",
                     "tools/ci/game_tests_needed.py"):
            self.assertTrue(needed([name]), name)

    def test_one_such_file_among_many_is_enough(self):
        self.assertTrue(needed(["tools/art/art.py", "scripts/player.gd"]))

    def test_not_knowing_what_changed_runs_them(self):
        self.assertTrue(needed([]))
        self.assertTrue(needed(["", "\n"]))


if __name__ == "__main__":
    unittest.main()
