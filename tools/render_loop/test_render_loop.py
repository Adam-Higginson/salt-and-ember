"""Tests of render_loop.py (#632), with no Godot: how views are named and
captioned and that the sheet is written.

    python tools/render_loop/test_render_loop.py
"""
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(__file__))
import render_loop  # noqa: E402

RESULT = {"viewpoint": "Deck", "target": "Shrine", "eye": [1, 2, 3], "target_at": [4, 5, 6],
          "seen": 0, "of": 27, "share": 0.0, "verdict": "hidden", "expect": "hidden", "ok": True,
          "blocked_by": ["Wood/common_tree_1#4"]}


class NamingTest(unittest.TestCase):
    def test_a_view_is_found_by_the_name_the_capture_tool_gives_its_file(self):
        paths = ["C:/o/capture_x_2026-p1_from-deck.png", "C:/o/capture_x_2026-p1_overview.png"]
        self.assertEqual(paths[0], render_loop.find_picture(paths, "from_Deck"))
        self.assertIsNone(render_loop.find_picture(paths, "missing"))

    def test_a_camera_given_by_path_is_found_by_its_node_name(self):
        paths = ["C:/o/capture_x_2026-p1_camera.png"]
        self.assertEqual(paths[0], render_loop.find_picture(paths, "Rig/Camera".split("/")[-1]))

    def test_pictures_are_read_from_the_capture_output(self):
        out = "noise\nCAPTURE: C:/o/a.png\nCAPTURE: C:/o/b.png\n"
        self.assertEqual(["C:/o/a.png", "C:/o/b.png"], render_loop.pictures_from(out))

    def test_the_output_must_be_outside_the_repo(self):
        self.assertTrue(render_loop.inside(os.path.join(render_loop.REPO, "x"), render_loop.REPO))
        self.assertFalse(render_loop.inside(tempfile.gettempdir(), render_loop.REPO))


class ViewsTest(unittest.TestCase):
    def test_each_viewpoint_gets_a_view_from_its_eyes_to_the_target(self):
        views, shown = render_loop.viewpoint_views([RESULT])
        self.assertEqual("from_Deck", views[0]["name"])
        self.assertEqual([1, 2, 3], views[0]["position"])
        self.assertEqual([4, 5, 6], views[0]["look_at"])
        self.assertIs(RESULT, shown["from_Deck"])

    def test_two_targets_from_one_viewpoint_keep_their_own_results(self):
        far = dict(RESULT, target="Far", verdict="visible", share=1.0)
        views, shown = render_loop.viewpoint_views([RESULT, far])
        self.assertEqual(["from_Deck", "from_Deck_Far"], [v["name"] for v in views])
        self.assertIs(RESULT, shown["from_Deck"])
        self.assertIs(far, shown["from_Deck_Far"])

    def test_the_caption_says_the_verdict_the_blocker_and_whether_it_was_expected(self):
        text = render_loop.caption_for(RESULT)
        self.assertIn("HIDDEN", text)
        self.assertIn("common_tree_1", text)
        self.assertIn("expected hidden: ok", text)
        self.assertIn("FAILED", render_loop.caption_for(dict(RESULT, ok=False)))


class SheetTest(unittest.TestCase):
    def test_the_sheet_is_written_even_when_a_picture_is_missing(self):
        try:
            import PIL  # noqa: F401
        except ImportError:
            self.skipTest("Pillow is not installed")
        with tempfile.TemporaryDirectory() as folder:
            path = os.path.join(folder, "sheet.png")
            render_loop.compose([("a", "caption", True, None)],
                                render_loop.table_lines([RESULT]), "title", path)
            self.assertTrue(os.path.getsize(path) > 0)


if __name__ == "__main__":
    unittest.main()
