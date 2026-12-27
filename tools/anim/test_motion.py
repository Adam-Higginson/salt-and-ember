"""Tests of motion.py (#1006) on made-up movement: no Godot, no Blender, no art.

    python tools/anim/test_motion.py
"""
import json
import math
import os
import struct
import sys
import tempfile
import unittest

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import hand_picture  # noqa: E402
import hand_skin  # noqa: E402
import motion as M  # noqa: E402
import start_at_zero  # noqa: E402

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

    def test_an_arm_thrown_right_round_among_fast_frames_is_a_whip(self):
        def swung(steps):
            turn = np.radians(np.cumsum([0] * 20 + steps + [0] * (40 - len(steps))))
            at = np.zeros((60, len(BONES), 3))
            at[:, BONES.index("RightHand")] = np.stack([np.sin(turn), np.cos(turn), 0 * turn], axis=1) * .25
            return [n["bone"] for n in M.whips(clip({}, at=at))]
        self.assertEqual(swung([60, 120, 60]), ["RightLowerArm"])
        self.assertEqual(swung([20, 60, 80, 60, 20]), [])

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

    def test_a_loop_that_starts_a_frame_late_fails(self):
        def stride(late):
            return {"LeftUpperLeg": lambda f: 40 * math.sin(2 * math.pi * max(f - late, 0) / (59 - late)),
                    "LeftLowerLeg": lambda f: 0}
        still = {bone: (lambda f: 0) for bone in BONES}
        self.assertIn("stall", kinds(clip({**still, **stride(1)}, loops=True)))
        self.assertNotIn("stall", kinds(clip({**still, **stride(0)}, loops=True)))
        self.assertNotIn("stall", kinds(clip({**still, **stride(1)})))

    def test_start_at_zero_moves_the_times_and_nothing_else(self):
        times, poses = np.array([1, 2, 3], "<f4") / 30, np.arange(3, dtype="<f4")
        said = json.dumps({"animations": [{"name": "Walk", "samplers": [{"input": 0, "output": 1}]}],
                           "accessors": [{"bufferView": 0, "count": 3}, {"bufferView": 1, "count": 3}],
                           "bufferViews": [{"byteOffset": 0}, {"byteOffset": 12}]}).encode()
        said += b" " * (-len(said) % 4)
        body = times.tobytes() + poses.tobytes()
        made, late = start_at_zero.moved(struct.pack("<4sIII4s", b"glTF", 2, 28 + len(said) + len(body), len(said),
                                                     b"JSON") + said + struct.pack("<I4s", len(body), b"BIN\0") + body)
        self.assertEqual(struct.unpack("<I", made[8:12])[0], len(made))
        np.testing.assert_allclose(np.frombuffer(made[-24:-12], "<f4"), [0, 1 / 30, 2 / 30], atol=1e-6)
        self.assertEqual(made[-12:], poses.tobytes())
        self.assertAlmostEqual(late["Walk"], 1 / 30, places=5)

    def test_only_a_clip_that_loops_must_meet_its_start(self):
        move = {"Head": eased(5, 55, 40)}
        self.assertIn("loop", kinds(clip(move, loops=True)))
        self.assertNotIn("loop", kinds(clip(move)))


HAND = ["LeftLowerArm", "LeftHand"] + ["Left" + f + p for f in M.FINGERS[1:] for p in ("Proximal", "Intermediate", "Distal")]


def hand(curl):
    """A left hand pointing +Y, palm to +Z. `curl(frame, finger)` is (knuckle, middle) in degrees."""
    at = np.zeros((60, len(HAND), 3))
    for f in range(60):
        at[f, 0] = (0, -1, 0)
        for k, finger in enumerate(M.FINGERS[1:]):
            here, angle = np.array([0.02 * k, 0.1, 0]), 0.0
            for part, more in zip(("Proximal", "Intermediate", "Distal"), curl(f, k) + (0,)):
                at[f, HAND.index("Left" + finger + part)] = here
                angle += math.radians(more)
                here = here + 0.04 * np.array([0, math.cos(angle), math.sin(angle)])
    turn = np.zeros((60, len(HAND), 4))
    turn[:, :, 3] = 1
    return M.Clip("Hand", HAND, at, turn)


def hand_kinds(curl):
    return {n["kind"] for n in M.hands(hand(curl))}


class Hands(unittest.TestCase):
    def test_a_relaxed_hand_and_a_fist_are_both_fine(self):
        self.assertEqual(hand_kinds(lambda f, k: (15 + 5 * k, 25 + 5 * k)), set())
        self.assertEqual(hand_kinds(lambda f, k: (80, 95)), set())
        self.assertEqual(hand_kinds(lambda f, k: (95, 100)), set())

    def test_a_flat_hand_is_a_paddle(self):
        self.assertEqual(hand_kinds(lambda f, k: (2, 3)), {"paddle"})

    def test_a_finger_folded_the_wrong_way_is_told_by_name(self):
        found = M.hands(hand(lambda f, k: (20, -40 if k == 1 and f == 30 else 30)))
        self.assertEqual([(n["kind"], n["bone"], n["at"]) for n in found], [("backwards", "LeftMiddleProximal", 1.0)])

    def test_fingers_that_close_as_one_are_a_mitten(self):
        close = lambda late: lambda f, k: (10 + eased(10 + late * k, 30 + late * k, 60)(f), 20)
        self.assertEqual(hand_kinds(close(0)), {"mitten"})
        self.assertEqual(hand_kinds(close(2)), set())


def skinned():
    """A left hand of flat strips, pointing +Y with its palm to +Z, each finger three bones long."""
    bones = [dict(name="LeftHand", parent=-1, at=[0, 0, 0], rest=[0, 0, 0, 1])]
    points, who, triangles, places = [], [], [], [np.zeros(3)]

    def strip(owner, low, high, across=0.01):
        first = len(points)
        points.extend([low + [-across, 0, 0], low + [across, 0, 0], high + [-across, 0, 0], high + [across, 0, 0]])
        who.extend([owner] * 4)
        triangles.extend([first, first + 1, first + 2, first + 1, first + 3, first + 2])
        return first

    strip(0, np.zeros(3), np.array([0, 0.1, 0]), 0.04)
    for k, finger in enumerate(M.FINGERS):
        parts = ("Metacarpal", "Proximal", "Distal") if finger == "Thumb" else ("Proximal", "Intermediate", "Distal")
        here, parent = np.array([0.04, 0.055, 0]) if finger == "Thumb" else np.array([0.05 - 0.02 * k, 0.1, 0]), 0
        for part in parts:
            bones.append(dict(name="Left" + finger + part, parent=parent, at=list(here - places[parent]), rest=[0, 0, 0, 1]))
            places.append(here)
            parent = len(bones) - 1
            first = strip(parent, here, here + [0, 0.04, 0])
            if part == "Metacarpal":
                # The web between the thumb and the palm.
                triangles.extend([2, first, first + 2, 3, first + 3, first + 2, 2, first + 3, first + 1])
            here = here + [0, 0.04, 0]
    holds = [[1, 0, 0, -p[0], 0, 1, 0, -p[1], 0, 0, 1, -p[2]] for p in places]
    return hand_skin.Hand("Left", dict(bones=bones, size=1.0, skins=[dict(
        corners=np.concatenate(points).tolist(), who=who, much=[1.0] * len(who), each=1,
        triangles=triangles, bone=list(range(len(bones))), holds=holds)]))


def skin_kinds(bends):
    """The marks for a hand held with each named bone bent towards the palm, in degrees."""
    made = skinned()
    turn = np.zeros((60, len(made.bones), 4))
    turn[:, :, 3] = 1
    for i, name in enumerate(made.bones):
        angle = math.radians(next((a for part, a in bends.items() if part in name), 0)) / 2
        turn[:, i, 0], turn[:, i, 3] = math.sin(angle), math.cos(angle)
    held = M.Clip("Held", made.bones, np.zeros((60, len(made.bones), 3)), turn)
    held.skin = {"Left": made}
    return {n["kind"] for n in M.skin(held)}


class Skin(unittest.TestCase):
    FOLDED = {"ThumbProximal": 60, "ThumbDistal": 60, "Proximal": 90, "Intermediate": 95, "Distal": 40}

    def test_an_open_hand_and_a_real_fist_are_fine(self):
        self.assertEqual(skin_kinds({}), set())
        self.assertEqual(skin_kinds(self.FOLDED), set())

    def test_a_thumb_turned_right_round_tears(self):
        self.assertEqual(skin_kinds({"ThumbMetacarpal": 150}), {"torn"})

    def test_a_fist_with_its_thumb_up_is_told(self):
        self.assertIn("thumb out", skin_kinds(dict(self.FOLDED, ThumbProximal=0, ThumbDistal=0)))

    def test_fingers_through_the_palm_are_told(self):
        self.assertIn("buried", skin_kinds(dict(self.FOLDED, Proximal=165, Intermediate=15, Distal=0)))


class HandPicture(unittest.TestCase):
    def test_every_finger_shows_in_its_own_colour(self):
        made = skinned()
        picture = np.asarray(hand_picture.row(made, made.rest)).reshape(-1, 3).astype(float)
        way = picture / np.linalg.norm(picture, axis=1, keepdims=True)
        for finger in M.FINGERS:
            colour = np.array(hand_picture.COLOURS[finger], float)
            self.assertGreater(int((way @ (colour / np.linalg.norm(colour)) > .9995).sum()), 50, finger)


class Feet(unittest.TestCase):
    def leg(self, ankle, toes):
        at = np.zeros((60, 3, 3))
        for f in range(60):
            at[f] = [(0, 0.5, 0), ankle(f), toes(f)]
        turn = np.zeros((60, 3, 4))
        turn[:, :, 3] = 1
        return {n["kind"] for n in M.feet(M.Clip("Leg", ["LeftLowerLeg", "LeftFoot", "LeftToes"], at, turn))}

    def test_a_standing_foot_is_fine(self):
        self.assertEqual(self.leg(lambda f: (0, 0.1, 0), lambda f: (0, 0.02, 0.15)), set())

    def test_toes_through_the_floor_are_told(self):
        self.assertIn("sinks", self.leg(lambda f: (0, 0.1, 0), lambda f: (0, -0.03 if 20 < f < 26 else 0.02, 0.15)))

    def test_a_body_that_leaves_the_ground_is_not_told_where_the_floor_is(self):
        up = eased(3, 20, 1.0)
        self.assertNotIn("sinks", self.leg(lambda f: (0, 0.1 + up(f), 0), lambda f: (0, 0.02 + up(f), 0.15)))

    def test_a_foot_held_up_on_nothing_is_told(self):
        up = eased(5, 15, 0.08)
        self.assertIn("hovers", self.leg(lambda f: (0, 0.1 + up(f), 0), lambda f: (0, 0.02 + up(f), 0.15)))

    def test_a_step_and_a_heel_off_the_floor_are_not_hovering(self):
        step = lambda f: 0.08 * math.sin(math.pi * min(max((f - 20) / 18, 0), 1))
        self.assertNotIn("hovers", self.leg(lambda f: (0, 0.1 + step(f), 0), lambda f: (0, 0.02 + step(f), 0.15)))
        heel = eased(5, 15, 0.08)
        self.assertNotIn("hovers", self.leg(lambda f: (0, 0.1 + heel(f), 0), lambda f: (0, 0.02, 0.15)))

    def test_a_foot_that_starts_on_a_stool_is_not_hovering(self):
        self.assertNotIn("hovers", self.leg(lambda f: (0, 0.5, 0), lambda f: (0, 0.42, 0.15)))

    def test_a_heel_that_lifts_on_a_stiff_boot_is_told(self):
        lift = lambda f: (0, 0.1 + eased(10, 30, 0.1)(f), 0)
        self.assertIn("stiff toes", self.leg(lift, lambda f: (0, 0.02, 0.15)))


class Played(unittest.TestCase):
    """Frames as a running game draws them, some twice as long as others."""
    TIMES = np.cumsum([0.017 + 0.017 * (f % 3 == 0) for f in range(60)])

    def drawn(self, told):
        made = clip({"RightLowerLeg": told})
        return M.jumps(M.Clip("Played", BONES, made.at, made.turn, 45.0, times=list(self.TIMES)))

    def test_a_long_frame_is_not_taken_for_a_jump(self):
        self.assertEqual(self.drawn(lambda f: 300 * self.TIMES[f]), [])

    def test_a_pop_between_two_drawn_frames_is(self):
        found = self.drawn(lambda f: 0 if f < 30 else 60)
        self.assertEqual([n["bone"] for n in found], ["RightLowerLeg"])
        self.assertAlmostEqual(found[0]["at"], self.TIMES[29] - self.TIMES[0], places=2)


class Film(unittest.TestCase):
    def test_it_shows_every_frame_twice_then_slows_round_the_fault(self):
        shown = M.slowly(60, 30, 1.0)
        self.assertGreaterEqual(min(shown.count(f) for f in range(60)), 2)
        self.assertGreater(shown.count(30), shown.count(5))


class Mending(unittest.TestCase):
    """mend_pops.py: a snap goes, and everything else stays where it was."""

    @staticmethod
    def turning(degrees):
        half = np.radians(np.array(degrees, float)) / 2
        return np.stack([np.cos(half), np.sin(half), np.zeros(len(half)), np.zeros(len(half))], axis=1)

    def test_a_snap_is_shared_out_and_the_poses_are_kept(self):
        import mend_pops
        # A knee that goes from 0 to 60 degrees in one frame.
        track = self.turning([0] * 15 + [60] * 15)
        self.assertTrue(mend_pops.pops(mend_pops.speeds(track)))
        mended = mend_pops.evened([track])[0]
        self.assertFalse(mend_pops.pops(mend_pops.speeds(mended)))
        for frame in (0, 5, 24, 29):
            self.assertAlmostEqual(abs(float(np.dot(mended[frame], track[frame]))), 1.0, places=4)

    def test_a_smooth_move_is_left_alone(self):
        import mend_pops
        track = self.turning(30 * (1 - np.cos(np.linspace(0, np.pi, 30))))
        np.testing.assert_allclose(mend_pops.evened([track])[0], track, atol=1e-9)

    def test_a_loop_still_meets_itself(self):
        import mend_pops
        track = self.turning([0] * 3 + [50] * 14 + [0] * 13)
        mended = mend_pops.evened([track], loops=True)[0]
        self.assertAlmostEqual(abs(float(np.dot(mended[0], mended[-1]))), 1.0, places=6)



class ArmRoom(unittest.TestCase):
    """arm_room.py: what it writes in a cast file, and what counts as inside a body."""

    CAST = ('[gd_resource type="Resource" uid="uid://abc"]\n[resource]\nwhole = "body.glb"\n'
            'whole_clips = Dictionary[StringName, String]({\n&"Walk": "res://a/Walk.glb",\n'
            '&"Sweep": "res://a/Sweep.glb",\n&"Wave": "res://x/clips/approved/Wave.glb"\n})\n')

    def test_a_second_fit_replaces_only_the_clips_it_was_asked_for(self):
        import arm_room
        nothing = (0, 0, 0)
        once = arm_room.write_room(self.CAST, {"Walk": {"L": (10, 0, -2), "R": nothing},
                                               "Idle": {"L": (5, 0, 0), "R": (3, 0, 0)}})
        self.assertIn('&"Walk": Vector3(10, 0, -2)', once)
        self.assertEqual(once.count('&"Walk": Vector3'), 1)
        twice = arm_room.write_room(once, {"Walk": {"L": nothing, "R": (7, 0, 0)}})
        self.assertEqual(twice.count("left_arm_room"), 1)
        self.assertNotIn("Vector3(10, 0, -2)", twice)
        self.assertIn('&"Walk": Vector3(7, 0, 0)', twice)
        self.assertEqual(twice.count('&"Idle": Vector3'), 2)
        self.assertEqual(arm_room.ROOM.sub("", twice), self.CAST)

    def test_full_hands_and_clips_made_for_this_body_are_left_alone(self):
        import arm_room
        self.assertEqual(arm_room.free_clips(self.CAST), ["Walk"])

    def test_a_clip_read_by_another_skeletons_bones_is_told(self):
        said = json.dumps({"nodes": [{"name": n} for n in ("Hips", "Spine02", "LeftArm", "RightArm", "LeftFoot")]}).encode()
        with tempfile.TemporaryDirectory() as folder:
            glb = os.path.join(folder, "Call.glb")
            with open(glb, "wb") as f:
                f.write(struct.pack("<5I", 0x46546C67, 2, 20 + len(said), len(said), 0x4E4F534A) + said)
            for hips, wrong in (("Hips", []), ("pelvis", ["Hips"])):
                with open(glb + ".import", "w", encoding="utf-8") as f:
                    f.write('"bone_map/Hips":&"%s","bone_map/Spine":&"Spine02","bone_map/Jaw":&""' % hips)
                self.assertEqual(M.other_bones(glb), wrong)

    def test_a_point_in_the_body_is_told_from_one_beside_it(self):
        import arm_room
        corners = np.array([[0, 0, 0], [1, 0, 0], [0, 1, 0], [0, 0, 1]], float)
        faces = corners[[[0, 2, 1], [0, 1, 3], [0, 3, 2], [1, 2, 3]]]
        inside, beside = np.abs(arm_room.winding(np.array([[0.1, 0.1, 0.1], [1.0, 1.0, 1.0]]), faces))
        self.assertAlmostEqual(inside, 1.0, places=6)
        self.assertAlmostEqual(beside, 0.0, places=6)


if __name__ == "__main__":
    unittest.main()
