"""Tests of moves.py, on made-up moves and feet: no Kimodo, no Blender, no Godot, no art.

    python tools/kimodo/test_moves.py
"""
import json
import contextlib
import io
import os
import struct
import sys
import tempfile
import unittest
from unittest import mock

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import feet  # noqa: E402
import moves  # noqa: E402
from moves import C, clips  # noqa: E402

CAST = '''[gd_resource type="Resource" script_class="CharacterParts" format=3]

[resource]
whole_clips = Dictionary[StringName, String]({
&"Idle": "res://assets/third_party/meshy/ada/idle.glb",
&"Chop": "res://assets/third_party/meshy/kid_anims/meshy_chop.glb"
})
whole_clip_names = Dictionary[StringName, String]({
&"Chop": "retarget_clip"
})
'''


class KimodoTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.work = folder.name
        root = tempfile.TemporaryDirectory()
        self.addCleanup(root.cleanup)
        patched = mock.patch.object(C, "ROOT", root.name)
        patched.start()
        self.addCleanup(patched.stop)
        os.makedirs(C.at(C.CAST))
        clips.write_text(C.at(C.CAST + "/ada.tres"), CAST)

    def says(self, moves):
        with open(os.path.join(self.work, "moves.json"), "w", encoding="utf-8") as handle:
            json.dump(moves, handle)

    def take(self, frames=30):
        stem = os.path.join(self.work, "jump_00")
        open(stem + ".bvh", "w").close()
        np.savez(stem + ".npz", foot_contacts=np.ones((frames, 6)))
        return stem


class Moves(KimodoTest):
    def test_only_moves_with_no_takes_are_made_unless_named(self):
        self.says({"jump": ["jumps", 3], "walk": ["walks", 5.5]})
        self.take()
        self.assertEqual(moves.moves_of(self.work), {"walk": ("walks", 5.5)})
        self.assertEqual(moves.moves_of(self.work, ["jump"]), {"jump": ("jumps", 3)})

    def test_a_move_that_cannot_be_made_is_refused_before_kimodo_loads(self):
        for said in ({"jump": "jumps"}, {"jump": ["jumps", 11]}, {"jump": ["jumps", 0]}, {"jump": [" ", 3]},
                      {"../jump": ["jumps", 3]}, ["jumps"]):
            with self.subTest(said), self.assertRaises(C.Stop):
                self.says(said)
                moves.moves_of(self.work)
        self.says({"jump": ["jumps", 3]})
        with self.assertRaises(C.Stop):
            moves.moves_of(self.work, ["hop"])

    def test_takes_are_kept_out_of_the_repo(self):
        with self.assertRaisesRegex(C.Stop, "outside the repo"):
            moves.takes(C.at("takes"))


class Fit(KimodoTest):
    def test_what_cannot_be_fitted_is_refused_before_anything_is_written(self):
        take = self.take(30)
        for words in ((take, "Jump", ["ada"], 0, 30), (take, "Jump", ["ada"], 9, 9), (take, "Jump", ["ada"], -1, 9),
                      (take, "Jump", ["bob"], 0, 9), (take, "a jump", ["ada"], 0, 9), (take + "1", "Jump", ["ada"], 0, 9),
                      (take, "Jump", ["ada"], 0, 9, False, "Hop")):
            with self.subTest(words), self.assertRaises(C.Stop):
                moves.fit(*words)
        self.assertFalse(os.path.exists(C.at(moves.TRIALS)))

    def test_before_is_the_clip_asked_for_or_the_one_it_would_replace(self):
        self.assertIsNone(moves.before(CAST, "Jump", None))
        for clip, was in (("Jump", "Chop"), ("Chop", None)):
            text = moves.before(CAST, clip, was)
            self.assertIn("meshy_chop.glb", clips.read_block(text, "whole_clips")[clip])
            self.assertEqual(clips.read_block(text, "whole_clip_names")[clip], "retarget_clip")

    def test_before_names_a_clip_only_as_the_game_would_find_it(self):
        path = C.at("assets/third_party/meshy/ada/idle.glb")
        os.makedirs(os.path.dirname(path))
        for inside, listed in (("Idle", "Idle"), ("Animation", None)):
            said = json.dumps({"animations": [{"name": inside}]}).encode()
            with open(path, "wb") as handle:
                handle.write(struct.pack("<5I", 0, 2, 0, len(said), 0) + said)
            names = clips.read_block(moves.before(CAST, "Jump", "Idle"), "whole_clip_names")
            self.assertEqual(names.get("Jump"), listed)

    def test_an_idle_is_fitted_under_another_name(self):
        with self.assertRaisesRegex(C.Stop, "Trial_Idle"):
            moves.fit("take_00", "Idle", ["ada"], 0, 60)

    def test_a_clip_is_put_in_ready_for_the_games_skeleton(self):
        source = os.path.join(self.work, "raw.glb")
        clips.write_text(source, "new")
        os.makedirs(C.at("trial"))
        shared = os.path.join(self.work, "main_checkout.glb")
        clips.write_text(shared, "old")
        os.link(shared, C.at("trial/jump.glb"))
        moves.put_clip(source, "trial/jump.glb")
        self.assertEqual(clips.read_text(C.at("trial/jump.glb")), "new")
        self.assertEqual(clips.read_text(shared), "old", "a linked file's original was written to")
        settings = clips.read_text(C.at("trial/jump.glb.import"))
        self.assertIn('"bone_map/LeftLowerLeg":&"LeftShin"', settings)
        self.assertIn('source_file="res://trial/jump.glb"', settings)


class Options(KimodoTest):
    def test_a_mistyped_option_is_not_ignored(self):
        with self.assertRaisesRegex(C.Stop, "no --form"):
            moves.main(["fit", "take", "Jump", "ada", "--form=3", "--to=9"])
        with self.assertRaisesRegex(C.Stop, "--from needs"):
            moves.main(["fit", "take", "Jump", "ada", "--to=9"])


class Feet(unittest.TestCase):
    def said(self, balls):
        standing = {"LeftToes": [0, .02, 0], "RightToes": [0, .02, 0]}
        return {"scale": 2.0, "clips": {"Idle": [standing], "Walk": [
            {"LeftToes": ball, "RightToes": [0, .02, 0]} for ball in balls]}}

    def test_a_foot_is_down_for_three_frames_or_more(self):
        self.assertEqual(feet.runs([0, 1, 1, 0, 1, 1, 1, 0, 1, 1, 1, 1]), [(4, 6), (8, 11)])
        self.assertEqual(feet.runs([]), [])

    def test_only_movement_while_it_is_down_is_a_slide(self):
        said = self.said([[0, .02, 0], [0, .02, .01], [0, .03, .02], [0, .3, .5], [0, .3, .9]])
        down = np.zeros((5, 6))
        down[:3, 1] = 1
        slide, height = feet.slides(said, "Walk", down)["Left"]
        self.assertAlmostEqual(slide, 4.0)
        self.assertAlmostEqual(height, 2.0)
        self.assertEqual(feet.slides(said, "Walk", down)["Right"], (0.0, 0.0))

    def test_a_walk_on_the_spot_may_carry_its_feet_back(self):
        said = self.said([[0, .02, -.1 * t] for t in range(5)])
        slide, _ = feet.slides(said, "Walk", np.ones((5, 6)), (0, 0, .4))["Left"]
        self.assertAlmostEqual(slide, 0.0)

    def test_a_walk_goes_round_where_the_same_foot_lands_in_the_same_pose(self):
        # Two joints: the hips going forward, and a foot that swings once in 30 frames. The first stride is longer.
        at = np.arange(100)
        swing = np.sin(at / 30 * 2 * np.pi) * np.where(at < 25, 1.5, 1.0)
        joints = np.stack([np.stack([0 * at, 0 * at, at * .04], 1), np.stack([0 * at, 0 * at, at * .04 + swing], 1)], 1)
        contacts = np.zeros((100, 6))
        for lands in (8, 38, 68):
            contacts[lands:lands + 15, 0] = 1
        found = feet.rounds(joints, contacts)
        self.assertEqual(found[0][:2], (38, 68))
        self.assertAlmostEqual(found[0][2], 0.0, places=6)
        self.assertEqual(feet.rounds(joints, np.zeros((100, 6))), [])

    def _room(self, *free):
        said = io.StringIO()
        with mock.patch.object(moves, "free_memory", side_effect=free), mock.patch.object(moves, "ROOM_EVERY", 0), \
                mock.patch.object(moves, "on_the_card", return_value="a game"), contextlib.redirect_stdout(said):
            moves.wait_for_room(patience=0.0 if len(free) == 1 else 60.0)
        return said.getvalue()

    def test_kimodo_waits_for_room_on_the_card_and_says_what_has_it(self):
        self.assertEqual(self._room(23.0), "")
        self.assertIn("a game", self._room(5.0, 5.0, 23.0))
        with self.assertRaisesRegex(C.Stop, "only 5 GB.*a game"):
            self._room(5.0)


if __name__ == "__main__":
    unittest.main()
