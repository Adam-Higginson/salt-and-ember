"""Tests of clip.py (the animation artist, #426), with a made-up store: no Blender, no Godot, no art.

    python tools/character/test_clip.py

CI runs this beside test_approve.py. Each test builds a store in a temporary folder and points
`character.ROOT` at it; the steps that need a tool (importing, measuring, the sheet) are replaced
by stand-ins that can be made to fail.
"""
import io
import json
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(__file__))
import character  # noqa: E402
import clip  # noqa: E402

CAST = '''[gd_resource type="Resource" script_class="CharacterParts" format=3]

[resource]
whole = "res://assets/third_party/characters/ada/approved/model.glb"
whole_clips = Dictionary[StringName, String]({
&"Idle": "res://assets/third_party/meshy/ada/idle.glb",
&"Chop": "res://assets/third_party/meshy/kid_anims/meshy_chop.glb"
})
whole_clip_names = Dictionary[StringName, String]({
&"Chop": "retarget_clip"
})
whole_from_packs = PackedStringArray("Roll", "Sword_Heavy_Combo")
whole_scale = 1.0
'''
BASE = "assets/third_party/characters/ada"


def put(path, text="x"):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)


def read(path):
    with open(path, encoding="utf-8") as handle:
        return handle.read()


class Store(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.saved = (character.ROOT, clip.bring_in, clip.measure_clip, clip.take_sheet, clip.to_glb, clip.flow_of)
        character.ROOT = self.folder.name
        self.out, sys.stdout = sys.stdout, io.StringIO()
        self.fail_import = False
        self.report = {"checks": [{"level": "ok", "what": "fine", "fix": ""}], "animations": ["Armature|Pull"]}
        clip.bring_in = self.fake_bring_in
        clip.measure_clip = lambda parts, name, travels: self.report
        self.flow = []
        clip.flow_of = lambda parts, name: self.flow
        clip.take_sheet = lambda parts, name, evidence: put(character.at(evidence + "/sheet.png"), "png")
        clip.to_glb = lambda source, out: put(character.at(out), "glb:" + read(source))
        put(character.at("data/characters/cast/ada.tres"), CAST)
        put(character.at(BASE + "/approved/model.glb"), "the body")
        self.source = os.path.join(self.folder.name, "pull.glb")
        put(self.source, "motion")

    def tearDown(self):
        character.ROOT, clip.bring_in, clip.measure_clip, clip.take_sheet, clip.to_glb, clip.flow_of = self.saved
        sys.stdout = self.out
        self.folder.cleanup()

    def fake_bring_in(self, glb, kind):
        if self.fail_import:
            raise character.Stop("Godot did not import %s" % glb)
        put(character.at(glb + ".import"), "kind=" + kind)

    def cast(self):
        return read(character.at("data/characters/cast/ada.tres"))

    def add(self, name="Pull_Rope", **options):
        return clip.add("ada", name, self.source, **options)


class CastFile(unittest.TestCase):
    def test_a_new_clip_is_listed_and_the_rest_kept(self):
        text = clip.with_clip(CAST, "Pull_Rope", "res://a/pull.glb", "Armature|Pull")
        self.assertEqual(clip.read_block(text, "whole_clips"), {
            "Idle": "res://assets/third_party/meshy/ada/idle.glb",
            "Chop": "res://assets/third_party/meshy/kid_anims/meshy_chop.glb",
            "Pull_Rope": "res://a/pull.glb"})
        self.assertEqual(clip.read_block(text, "whole_clip_names"),
                         {"Chop": "retarget_clip", "Pull_Rope": "Armature|Pull"})
        self.assertIn("whole = ", text)
        self.assertIn("whole_scale = 1.0", text)

    def test_a_clip_named_as_its_file_needs_no_name_entry(self):
        text = clip.with_clip(CAST, "Pull_Rope", "res://a/pull.glb", "")
        self.assertEqual(clip.read_block(text, "whole_clip_names"), {"Chop": "retarget_clip"})

    def test_the_names_list_is_made_when_there_is_none(self):
        bare = CAST.replace('whole_clip_names = Dictionary[StringName, String]({\n&"Chop": "retarget_clip"\n})\n', "")
        text = clip.with_clip(bare, "Pull_Rope", "res://a/pull.glb", "Take 1")
        self.assertEqual(clip.read_block(text, "whole_clip_names"), {"Pull_Rope": "Take 1"})
        self.assertEqual(len(clip.read_block(text, "whole_clips")), 3)
        self.assertEqual(clip.with_clip(bare, "Pull_Rope", "res://a/pull.glb", ""), clip.with_clip(bare, "Pull_Rope", "res://a/pull.glb", None))

    def test_replacing_a_clip_changes_only_that_entry(self):
        text = clip.with_clip(CAST, "Idle", "res://new/idle.glb", "")
        found = clip.read_block(text, "whole_clips")
        self.assertEqual(found["Idle"], "res://new/idle.glb")
        self.assertEqual(list(found), ["Idle", "Chop"])

    def test_a_replaced_pack_clip_is_no_longer_borrowed_from_a_pack(self):
        text = clip.with_clip(CAST, "Roll", "res://a/roll.glb", "")
        self.assertIn('whole_from_packs = PackedStringArray("Sword_Heavy_Combo")', text)
        text = clip.with_clip(text, "Sword_Heavy_Combo", "res://a/cleave.glb", "")
        self.assertIn("whole_from_packs = PackedStringArray()", text)
        self.assertEqual(clip.with_clip(CAST, "Pull_Rope", "res://a.glb", "").count("Roll"), 1)

    def test_a_cast_file_without_clips_is_refused(self):
        with self.assertRaises(character.Stop):
            clip.with_clip("[resource]\nwhole = \"x\"\n", "A", "res://a.glb", "")


class Adding(Store):
    JUMP = {"level": "fail", "kind": "jump", "what": "RightLowerLeg jumps 111 degrees", "fix": "Look."}

    def test_a_clip_with_a_joint_that_jumps_cannot_be_approved(self):
        self.flow = [self.JUMP]
        with self.assertRaises(character.Stop):
            self.add()
        with self.assertRaises(character.Stop):
            clip.approve("ada", "001")

    def test_a_jump_that_is_meant_needs_its_reason_and_keeps_it(self):
        self.flow = [self.JUMP]
        self.add(jump_ok="a clockwork doll")
        folder = character.at(BASE + "/clips/candidates/001/")
        self.assertIn("a clockwork doll", read(folder + "checks.json"))
        self.assertEqual(json.loads(read(folder + "source.json"))["jump_ok"], "a clockwork doll")
        clip.approve("ada", "001")

    def test_a_reason_for_a_jump_excuses_nothing_else(self):
        self.flow = [self.JUMP, {"level": "fail", "kind": "torn", "what": "The left thumb is wrenched", "fix": "Look."}]
        with self.assertRaises(character.Stop):
            self.add(jump_ok="a clockwork doll")

    def still(self, travel):
        self.report = {"checks": [{"level": "fail", "what": "It moves the body (1 cm at the most)", "fix": "Look."}],
                       "animations": ["Armature|Pull"], "travel": travel}

    def test_a_clip_that_only_breathes_needs_its_reason_and_keeps_it(self):
        self.still(.01)
        with self.assertRaises(character.Stop):
            self.add()
        number = self.add(still_ok="sitting still")
        folder = character.at(BASE + "/clips/candidates/%s/" % number)
        self.assertIn("sitting still", read(folder + "checks.json"))
        self.assertEqual(json.loads(read(folder + "source.json"))["still_ok"], "sitting still")
        clip.approve("ada", number)

    def test_a_clip_that_moves_nothing_fails_whatever_the_reason(self):
        self.still(0.0)
        with self.assertRaises(character.Stop):
            self.add(still_ok="sitting still")

    def test_makes_a_numbered_candidate_with_everything_in_it(self):
        number = self.add()
        self.assertEqual(number, "001")
        folder = BASE + "/clips/candidates/001"
        for entry in clip.NEEDED + ("evidence/sheet.png", "build.json"):
            self.assertTrue(os.path.isfile(character.at(folder + "/" + entry)), entry)
        parts = read(character.at(folder + "/parts.tres"))
        self.assertIn('&"Pull_Rope": "res://%s/clip.glb"' % folder, parts)
        self.assertIn('&"Pull_Rope": "Armature|Pull"', parts)
        self.assertEqual(self.add(), "002")

    def test_adding_never_touches_the_cast_file_or_the_approved_character(self):
        before = self.cast()
        self.add()
        self.assertEqual(self.cast(), before)
        self.assertEqual(read(character.at(BASE + "/approved/model.glb")), "the body")

    def test_a_failed_check_keeps_the_candidate_but_stops(self):
        self.report = {"checks": [{"level": "fail", "what": "it does not move", "fix": "x"}], "animations": ["Pull"]}
        with self.assertRaises(character.Stop):
            self.add()
        self.assertIn("failed its checks", clip.blocked("ada", "001"))

    def test_a_file_with_several_clips_needs_a_take(self):
        self.report = {"checks": [], "animations": ["A", "B"]}
        with self.assertRaises(character.Stop):
            self.add()
        checks = character.read_json(character.at(BASE + "/clips/candidates/001/checks.json"))
        self.assertIn("several clips", checks[0]["what"])
        self.report = {"checks": [], "animations": ["A", "B"]}
        self.assertEqual(self.add(take="B"), "002")

    def test_a_wrong_take_fails(self):
        self.report = {"checks": [], "animations": ["A", "B"]}
        with self.assertRaises(character.Stop):
            self.add(take="C")

    def test_a_file_with_no_clip_fails(self):
        self.report = {"checks": [], "animations": []}
        with self.assertRaises(character.Stop):
            self.add()

    def test_a_missing_sheet_is_a_warning_not_a_failure(self):
        def broken(parts, name, evidence):
            raise character.Stop("no pictures")
        clip.take_sheet = broken
        self.assertEqual(self.add(), "001")
        checks = character.read_json(character.at(BASE + "/clips/candidates/001/checks.json"))
        self.assertEqual(checks[-1]["level"], "warn")

    def test_bad_input_is_refused_before_anything_is_made(self):
        for args in (("1bad", self.source), ("Pull", os.path.join(self.folder.name, "none.glb")),
                     ("Pull", os.path.join(self.folder.name, "x.mp4"))):
            put(os.path.join(self.folder.name, "x.mp4"))
            with self.assertRaises(character.Stop):
                clip.add("ada", *args)
        self.assertEqual(clip.candidates_of("ada"), [])

    def test_a_character_with_no_approved_body_is_refused(self):
        os.remove(character.at(BASE + "/approved/model.glb"))
        with self.assertRaises(character.Stop):
            self.add()

    def test_the_kind_follows_the_file(self):
        self.add()
        self.assertEqual(read(character.at(BASE + "/clips/candidates/001/clip.glb.import")), "kind=meshy")


class Approving(Store):
    def approve(self, number="001", **options):
        return clip.approve("ada", number, **options)

    def test_lists_the_clip_and_copies_it(self):
        self.add()
        self.approve()
        found = clip.read_block(self.cast(), "whole_clips")
        self.assertEqual(found["Pull_Rope"], "res://%s/clips/approved/Pull_Rope.glb" % BASE)
        self.assertEqual(clip.read_block(self.cast(), "whole_clip_names")["Pull_Rope"], "Armature|Pull")
        self.assertEqual(read(character.at(BASE + "/clips/approved/Pull_Rope.glb")), "glb:motion")
        history = character.read_json(character.at(BASE + "/clips/history.json"))
        self.assertEqual([(h["clip"], h["candidate"]) for h in history], [("Pull_Rope", "001")])
        self.assertEqual(read(character.at(BASE + "/approved/model.glb")), "the body")

    def test_refuses_a_failed_candidate_and_changes_nothing(self):
        self.report = {"checks": [{"level": "fail", "what": "x", "fix": ""}], "animations": ["P"]}
        with self.assertRaises(character.Stop):
            self.add()
        before = self.cast()
        with self.assertRaises(character.Stop):
            self.approve()
        self.assertEqual(self.cast(), before)
        self.assertFalse(os.path.isdir(character.at(BASE + "/clips/approved")))

    def test_refuses_an_incomplete_candidate(self):
        self.add()
        os.remove(character.at(BASE + "/clips/candidates/001/checks.json"))
        self.assertIn("incomplete", clip.blocked("ada", "001"))
        with self.assertRaises(character.Stop):
            self.approve()

    def test_an_existing_clip_needs_replace(self):
        self.add("Idle")
        before = self.cast()
        with self.assertRaises(character.Stop) as caught:
            self.approve()
        self.assertIn("--replace", str(caught.exception))
        self.assertEqual(self.cast(), before)
        self.approve(replace=True)
        self.assertIn("approved/Idle.glb", clip.read_block(self.cast(), "whole_clips")["Idle"])

    def test_a_replaced_approved_clip_keeps_the_old_one_when_the_import_fails(self):
        self.add()
        self.approve()
        old = read(character.at(BASE + "/clips/approved/Pull_Rope.glb"))
        put(self.source, "better")
        self.add()
        self.fail_import = True
        before = self.cast()
        with self.assertRaises(character.Stop):
            self.approve("002", replace=True)
        self.assertEqual(self.cast(), before)
        self.assertEqual(read(character.at(BASE + "/clips/approved/Pull_Rope.glb")), old)
        self.assertTrue(os.path.isfile(character.at(BASE + "/clips/approved/Pull_Rope.glb.import")))
        self.assertEqual(len(character.read_json(character.at(BASE + "/clips/history.json"))), 1)

    def test_a_failed_backup_never_deletes_the_original(self):
        self.add()
        self.approve()
        put(self.source, "better")
        self.add()
        real, moved = os.replace, []
        def flaky(src, dst):
            moved.append(src)
            if src.endswith(".glb.import") and dst.endswith(".before"):
                raise OSError("locked")
            real(src, dst)
        os.replace = flaky
        try:
            with self.assertRaises(character.Stop):
                self.approve("002", replace=True)
        finally:
            os.replace = real
        self.assertEqual(read(character.at(BASE + "/clips/approved/Pull_Rope.glb")), "glb:motion")
        self.assertTrue(os.path.isfile(character.at(BASE + "/clips/approved/Pull_Rope.glb.import")))

    def test_a_failed_first_approval_leaves_no_file_and_no_listing(self):
        self.add()
        self.fail_import = True
        before = self.cast()
        with self.assertRaises(character.Stop):
            self.approve()
        self.assertEqual(self.cast(), before)
        self.assertFalse(os.path.exists(character.at(BASE + "/clips/approved/Pull_Rope.glb")))
        self.assertFalse(os.path.exists(character.at(BASE + "/clips/history.json")))

    def test_a_failure_after_the_cast_file_is_written_puts_it_back(self):
        self.add()
        before = self.cast()
        real = character.write_json
        def broken(path, value):
            if path.endswith("history.json.tmp"):
                raise OSError("disk full")
            real(path, value)
        character.write_json = broken
        try:
            with self.assertRaises(character.Stop):
                self.approve()
        finally:
            character.write_json = real
        self.assertEqual(self.cast(), before)
        self.assertFalse(os.path.exists(character.at(BASE + "/clips/approved/Pull_Rope.glb")))

    def test_a_changed_revision_is_refused(self):
        self.add()
        with self.assertRaises(character.Stop):
            self.approve(expect="0000000000000000")
        self.approve(expect=character.sha(character.at(BASE + "/clips/candidates/001/clip.glb"))[:16])

    def test_a_replaced_character_is_refused(self):
        self.add()
        put(character.at(BASE + "/approved/model.glb"), "a new body")
        with self.assertRaises(character.Stop) as caught:
            self.approve()
        self.assertIn("changed", str(caught.exception))

    def test_a_leftover_file_nothing_lists_is_not_in_the_way(self):
        self.add()
        put(character.at(BASE + "/clips/approved/Pull_Rope.glb"), "leftover")
        self.approve()
        self.assertEqual(read(character.at(BASE + "/clips/approved/Pull_Rope.glb")), "glb:motion")

    def test_listing_says_what_can_be_approved(self):
        self.add()
        clip.listing("ada")
        self.assertIn("can be approved", sys.stdout.getvalue())


if __name__ == "__main__":
    unittest.main()
