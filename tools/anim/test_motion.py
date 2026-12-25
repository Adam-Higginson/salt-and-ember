"""Tests of motion.py (#1006) on made-up movement: no Godot, no Blender, no art.

    python tools/anim/test_motion.py
"""
import math
import os
import sys
import unittest

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import motion as M  # noqa: E402

BONES = ["Hips", "Spine", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "LeftMiddleProximal",
         "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
         "RightUpperLeg", "RightLowerLeg", "RightFoot"]


def clip(angles, frames=60, loops=False, at=None):
    """`angles`: a bone's angle in degrees on each frame, as a function; the rest breathe."""
    turn = np.zeros((frames, len(BONES), 4))
    for b, bone in enumerate(BONES):
        for f in range(frames):
            told = angles.get(bone, lambda f, b=b: 2 * math.sin(f / 9 + b))
            half = math.radians(told(f)) / 2
            turn[f, b] = (math.sin(half), 0, 0, math.cos(half))
    place = np.zeros((frames, len(BONES), 3)) if at is None else at
    return M.Clip("Made_Up", BONES, place, turn, 30.0, loops)


def kinds(made):
    return {n["kind"] for n in M.judge(made)}


def eased(start, end, size):
    def told(f):
        u = min(max((f - start) / (end - start), 0), 1)
        return size * u * u * (3 - 2 * u)
    return told


class Glitches(unittest.TestCase):
    def test_a_smooth_move_is_no_glitch(self):
        self.assertNotIn("jump", kinds(clip({"LeftLowerArm": eased(10, 25, 100)})))

    def test_a_fast_strike_that_builds_up_is_no_glitch(self):
        path = np.cumsum([0] * 20 + [10, 28, 45, 28, 10] + [0] * 40)
        self.assertNotIn("jump", kinds(clip({"RightUpperArm": lambda f: path[f]})))

    def test_a_joint_that_flips_in_one_frame_fails(self):
        found = M.jumps(clip({"RightLowerLeg": lambda f: 0 if f < 30 else 90}))
        self.assertEqual([(n["level"], n["bone"], n["at"]) for n in found], [("fail", "RightLowerLeg", 0.97)])

    def test_a_finger_counts_too(self):
        self.assertIn("jump", kinds(clip({"LeftMiddleProximal": lambda f: 0 if f < 30 else 40})))

    def test_a_flip_over_two_frames_fails(self):
        self.assertIn("jump", kinds(clip({"RightLowerLeg": lambda f: 45 * min(max(f - 30, 0), 2)})))

    def test_a_joint_and_its_chain_are_one_fault(self):
        flip = lambda f: 0 if f < 30 else 60
        self.assertEqual(len(M.jumps(clip({"RightLowerLeg": flip, "RightUpperLeg": flip, "RightFoot": flip}))), 1)

    def test_the_other_side_of_a_quaternion_is_the_same_pose(self):
        made = clip({})
        made.turn[30:] *= -1
        again = M.Clip("Made_Up", BONES, made.at, made.turn)
        self.assertEqual(M.jumps(again), [])

    def test_a_shaking_hand_is_told(self):
        at = np.zeros((60, len(BONES), 3))
        at[20:30, BONES.index("LeftHand"), 0] = [0.02 * (f % 2) for f in range(10)]
        self.assertIn("jitter", kinds(clip({}, at=at)))


class Stiffness(unittest.TestCase):
    def test_a_breathing_body_is_not_frozen(self):
        self.assertNotIn("frozen", kinds(clip({})))

    def test_a_body_that_stops_dead_is_frozen(self):
        still = {b: (lambda f: 2 * math.sin(min(f, 30) / 9)) for b in BONES}
        self.assertIn("frozen", kinds(clip(still)))

    def test_a_move_with_no_ease_is_told(self):
        self.assertIn("no ease", kinds(clip({"LeftUpperArm": lambda f: 10 * min(max(f - 20, 0), 10)})))
        self.assertNotIn("no ease", kinds(clip({"LeftUpperArm": eased(15, 40, 100)})))

    def test_limbs_that_set_off_as_one_are_told(self):
        parts = ("LeftUpperArm", "RightUpperArm", "Spine", "Head", "Hips")
        self.assertIn("together", kinds(clip({p: eased(20, 40, 60) for p in parts})))
        self.assertNotIn("together", kinds(clip({p: eased(10 + 4 * i, 34 + 4 * i, 60) for i, p in enumerate(parts)})))

    def test_mirrored_arms_are_told(self):
        swing = lambda late: lambda f: 30 * math.sin((f - late) / 5)
        both = lambda late: {"LeftUpperArm": swing(0), "LeftLowerArm": swing(0),
                             "RightUpperArm": swing(late), "RightLowerArm": swing(late)}
        self.assertIn("twinned", kinds(clip(both(0))))
        self.assertNotIn("twinned", kinds(clip(both(3))))


class Contact(unittest.TestCase):
    def test_a_foot_that_skates_is_told_and_one_that_lifts_is_not(self):
        at = np.zeros((60, len(BONES), 3))
        at[:, BONES.index("LeftFoot"), 0] = np.linspace(0, 0.4, 60)
        self.assertIn("slide", kinds(clip({}, at=at)))
        at[1:-1, BONES.index("LeftFoot"), 1] = 0.2
        self.assertNotIn("slide", kinds(clip({}, at=at)))

    def test_a_wrist_folded_past_what_it_can_do_is_told(self):
        at = np.zeros((60, len(BONES), 3))
        at[:, BONES.index("LeftHand")] = (0, 1, 0)
        at[:, BONES.index("LeftMiddleProximal")] = (0, 1.1, 0)
        self.assertNotIn("wrist", kinds(clip({}, at=at)))
        at[30, BONES.index("LeftMiddleProximal")] = (0.1, 0.95, 0)
        self.assertIn("wrist", kinds(clip({}, at=at)))

    def test_only_a_clip_that_loops_must_meet_its_start(self):
        move = {"Head": eased(5, 55, 40)}
        self.assertIn("loop", kinds(clip(move, loops=True)))
        self.assertNotIn("loop", kinds(clip(move)))


class Film(unittest.TestCase):
    def test_it_shows_every_frame_twice_then_slows_round_the_fault(self):
        shown = M.slowly(60, 30, 1.0)
        self.assertGreaterEqual(min(shown.count(f) for f in range(60)), 2)
        self.assertGreater(shown.count(30), shown.count(5))


if __name__ == "__main__":
    unittest.main()
