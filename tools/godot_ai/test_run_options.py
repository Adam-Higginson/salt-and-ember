"""Tests of run_options.py (#1181), on made-up editor files: no Godot.

    python tools/godot_ai/test_run_options.py
"""
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_options  # noqa: E402

BEFORE = """[game_view]

select_mode=0

[debug_options]

run_debug_collisions=true
run_instances_config=[{
"arguments": "--mine"
}]

[recent_files]

scenes=["res://scenes/boot.tscn"]
"""


class RunOptionsTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.project = folder.name
        self.options = os.path.join(self.project, ".godot", "editor", "project_metadata.cfg")

    def kept(self):
        with open(self.options, encoding="utf-8") as kept:
            return kept.read()

    def test_a_hidden_editors_games_are_silent_with_vsync_off_and_the_rest_is_kept(self):
        run_options._write(self.options, BEFORE)
        run_options.hide(self.project)
        self.assertIn("--disable-vsync", self.kept())
        self.assertIn("--audio-driver Dummy", self.kept())
        self.assertNotIn("--mine", self.kept())
        self.assertIn("embed_on_play=false", self.kept())
        self.assertIn("boot.tscn", self.kept())

    def test_what_was_there_comes_back_even_after_an_editor_that_was_cut_short(self):
        run_options._write(self.options, BEFORE)
        run_options.hide(self.project)
        run_options.hide(self.project)
        run_options.restore(self.project)
        for line in BEFORE.split("\n"):
            self.assertIn(line, self.kept())
        self.assertNotIn("--disable-vsync", self.kept())

    def test_a_folder_that_never_had_any_is_left_with_none(self):
        run_options.hide(self.project)
        self.assertIn("--disable-vsync", self.kept())
        run_options.restore(self.project)
        self.assertNotIn("debug_options", self.kept())
        # So an editor somebody can see still makes the offer.
        self.assertNotIn("runtime_offered", self.kept())

    def test_restoring_what_was_never_hidden_changes_nothing(self):
        run_options._write(self.options, BEFORE)
        run_options.restore(self.project)
        self.assertEqual(BEFORE, self.kept())


if __name__ == "__main__":
    unittest.main()
