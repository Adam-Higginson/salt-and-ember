"""Tests of the approval rules in character.py, with a made-up store: no Blender, no Godot, no art.

    python tools/character/test_approve.py

CI runs this beside the studio tests. Each test builds a store in a temporary folder and points
`character.ROOT` at it; the Godot import step is replaced by a stand-in that can be made to fail.
"""
import json
import io
import os
import shutil
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(__file__))
import character  # noqa: E402


def put(path, text="x"):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)


class FaceBounds(unittest.TestCase):
    def problems(self, **options):
        recipe = dict(name="study", brief="Fitting study", body="body.glb", face="face.vrm",
                      technique="tucked_head", options=options)
        return character.recipe_problems(recipe, "study", files=False)

    def test_beard_opening_needs_a_fitted_beard_and_three_distances(self):
        fit = dict(native_neck=0.018, beard_drop=0.054)
        mouth = [0.076, 0.034, 0.018]
        self.assertEqual([], self.problems(beard_mouth=mouth, **fit))
        self.assertTrue(self.problems(beard_mouth=mouth, native_neck=0.018))
        self.assertTrue(self.problems(beard_mouth=mouth, beard_drop=0.054))
        self.assertTrue(self.problems(beard_mouth=mouth[:2], **fit))
        self.assertTrue(self.problems(beard_mouth=[0.076, 0, 0.018], **fit))
        self.assertIn("0.076,0.034,0.018", character.flags_of(dict(beard_mouth=mouth)))

    def test_jaw_forward_is_a_bounded_distance_for_an_exposed_throat(self):
        fit = dict(native_neck=0.017)
        self.assertEqual([], self.problems(jaw_forward=0.025, **fit))
        self.assertIn("--jaw_forward", character.flags_of(dict(jaw_forward=0.025)))
        self.assertTrue(self.problems(jaw_forward=0.02))
        self.assertTrue(self.problems(jaw_forward=0.02, beard_drop=0.05, **fit))
        for invalid in (-0.001, 0, 0.041, [0.01, 0.02]):
            self.assertTrue(self.problems(jaw_forward=invalid, **fit))

    def test_high_collars_require_the_neck_outline(self):
        self.assertEqual([], self.problems(native_neck=0.012, high_collar=1))
        self.assertTrue(self.problems(high_collar=1))
        self.assertTrue(self.problems(native_neck=0.012, beard_drop=0.054, high_collar=1))

    def test_native_neck_is_an_alternative_to_the_tapered_neck(self):
        self.assertEqual([], self.problems(native_neck=0.021))
        self.assertEqual([], self.problems(native_neck=0.021, bare_scalp=1))
        self.assertTrue(self.problems(native_neck=0.021, neck_join=0.014))
        self.assertTrue(self.problems(native_neck=-0.01))
        self.assertTrue(self.problems(native_neck=0.1))
        self.assertTrue(self.problems(bare_scalp=1))
        self.assertTrue(self.problems(native_neck=0.021, bare_scalp=0))

    def test_optional_bounds_pass_through_in_metres(self):
        options = dict(face_window=[0.09, 0.05, 0.12, 0.08], beard_drop=0.043)
        self.assertEqual([], self.problems(**options))
        self.assertEqual(["--beard_drop", "0.043", "--face_window", "0.09,0.05,0.12,0.08"],
                         character.flags_of(options))
        self.assertEqual([], character.flags_of({}))
        self.assertEqual([], self.problems(neck_join=0.014))
        self.assertTrue(self.problems(neck_join=0.12))

    def test_reject_missing_dimensions_and_invalid_distances(self):
        for window in ([0.1] * 3, [0.1] * 5, [0, 0.05, 0.1, 0.08], [0.09, 0.05, 1, 0.08]):
            self.assertTrue(self.problems(face_window=window))
        for drop in (-0.05, 0, 0.4, True):
            self.assertTrue(self.problems(beard_drop=drop))


class Store(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.old_root, self.old_import = character.ROOT, character.bring_into_godot
        character.ROOT = self.folder.name
        self.old_out, sys.stdout = sys.stdout, io.StringIO()
        self.imports = []
        self.import_fails = False
        character.bring_into_godot = self.fake_import
        put(character.at("data/characters/recipes/ada.json"), json.dumps({"name": "ada", "reference": "ref.png"}))
        put(character.at("data/characters/vroid/boy_tucked.tres"), '[resource]\nwhole = "res://x.glb"\n')
        character.PARTS_FROM = "data/characters/vroid/boy_tucked.tres"

    def tearDown(self):
        character.ROOT, character.bring_into_godot = self.old_root, self.old_import
        sys.stdout = self.old_out
        self.folder.cleanup()

    def fake_import(self, model):
        self.imports.append(model)
        if self.import_fails:
            raise character.Stop("Godot did not import %s" % model)

    def candidate(self, number, model="model-%s", level="ok", leave_out=None):
        folder = "assets/third_party/characters/ada/candidates/" + number
        for entry in character.NEEDED:
            if entry == leave_out:
                continue
            body = model % number if entry == "model.glb" else "{}"
            if entry == "checks.json":
                body = json.dumps([{"level": level, "what": "a check", "fix": ""}])
            if entry == "build.json":
                body = json.dumps({"built": "2026-12-07T10:00:00"})
            put(character.at(folder + "/" + entry), body)
        put(character.at(folder + "/evidence/look.png"), "png")
        return folder

    def approved_dir(self):
        return character.at("assets/third_party/characters/ada/approved")

    def model_of(self, where):
        with open(where + "/model.glb", encoding="utf-8") as handle:
            return handle.read()


class Approving(Store):
    def test_first_approval_copies_the_candidate_and_writes_history(self):
        self.candidate("001")
        character.approve("ada", "001")
        self.assertEqual(self.model_of(self.approved_dir()), "model-001")
        history = character.history_of("ada")
        self.assertEqual([h["candidate"] for h in history], ["001"])
        self.assertEqual(history[0]["revision"], character.revision_of("assets/third_party/characters/ada/approved"))
        self.assertTrue(os.path.isfile(character.at("data/characters/cast/ada.tres")))

    def test_a_second_approval_needs_replace(self):
        self.candidate("001")
        self.candidate("002")
        character.approve("ada", "001")
        with self.assertRaises(character.Stop):
            character.approve("ada", "002")
        self.assertEqual(self.model_of(self.approved_dir()), "model-001")

    def test_replacing_keeps_the_history_and_the_cast_file(self):
        self.candidate("001")
        self.candidate("002")
        character.approve("ada", "001")
        cast = character.at("data/characters/cast/ada.tres")
        with open(cast, "rb") as handle:
            before = handle.read()
        character.approve("ada", "002", replace=True)
        self.assertEqual(self.model_of(self.approved_dir()), "model-002")
        with open(cast, "rb") as handle:
            self.assertEqual(handle.read(), before)
        history = character.history_of("ada")
        self.assertEqual([h["candidate"] for h in history], ["001", "002"])
        self.assertEqual(history[1]["replaced"], "001")
        self.assertFalse(os.path.isdir(self.approved_dir() + "_before"))

    def test_history_is_seeded_from_an_approval_made_before_it_existed(self):
        put(character.at("assets/third_party/characters/ada/approved/approved.json"),
            json.dumps({"candidate": "003", "approved": "2026-12-01T09:00:00", "replaced": None}))
        put(character.at("assets/third_party/characters/ada/approved/model.glb"), "old")
        self.candidate("004")
        character.approve("ada", "004", replace=True)
        self.assertEqual([h["candidate"] for h in character.history_of("ada")], ["003", "004"])


class Refusing(Store):
    def test_a_failed_candidate_is_refused(self):
        self.candidate("001", level="fail")
        with self.assertRaises(character.Stop):
            character.approve("ada", "001")
        self.assertFalse(os.path.isdir(self.approved_dir()))

    def test_an_incomplete_candidate_is_refused(self):
        for gap in character.NEEDED:
            shutil.rmtree(character.at("assets/third_party/characters/ada"), ignore_errors=True)
            self.candidate("001", leave_out=gap)
            self.assertIn("incomplete", character.blocked_reason("ada", "001"))
            with self.assertRaises(character.Stop):
                character.approve("ada", "001")
        self.assertFalse(os.path.isdir(self.approved_dir()))

    def test_a_candidate_with_no_checks_is_refused(self):
        self.candidate("001")
        put(character.at("assets/third_party/characters/ada/candidates/001/checks.json"), "[]")
        self.assertNotEqual(character.blocked_reason("ada", "001"), "")

    def test_an_unknown_candidate_is_refused(self):
        with self.assertRaises(character.Stop):
            character.approve("ada", "009")

    def test_a_changed_revision_is_refused(self):
        self.candidate("001")
        reviewed = character.revision_of("assets/third_party/characters/ada/candidates/001")
        put(character.at("assets/third_party/characters/ada/candidates/001/model.glb"), "rebuilt, different")
        with self.assertRaises(character.Stop) as caught:
            character.approve("ada", "001", expect=reviewed)
        self.assertIn("not the revision that was reviewed", str(caught.exception))
        self.assertFalse(os.path.isdir(self.approved_dir()))

    def test_the_reviewed_revision_is_accepted(self):
        self.candidate("001")
        reviewed = character.revision_of("assets/third_party/characters/ada/candidates/001")
        character.approve("ada", "001", expect=reviewed)
        self.assertTrue(os.path.isfile(self.approved_dir() + "/approved.json"))


class NeverHalfApproved(Store):
    def approve_once(self):
        self.candidate("001")
        self.candidate("002")
        character.approve("ada", "001")
        return character.history_of("ada")

    def test_a_failed_import_puts_the_old_character_back(self):
        history = self.approve_once()
        self.import_fails = True
        with self.assertRaises(character.Stop):
            character.approve("ada", "002", replace=True)
        self.assertEqual(self.model_of(self.approved_dir()), "model-001")
        self.assertEqual(character.history_of("ada"), history)
        self.assertFalse(os.path.isdir(self.approved_dir() + "_before"))
        with open(self.approved_dir() + "/approved.json", encoding="utf-8") as handle:
            self.assertEqual(json.load(handle)["candidate"], "001")

    def test_a_failed_first_approval_leaves_nothing(self):
        self.candidate("001")
        self.import_fails = True
        with self.assertRaises(character.Stop):
            character.approve("ada", "001")
        self.assertFalse(os.path.isdir(self.approved_dir()))
        self.assertEqual(character.history_of("ada"), [])

    def test_an_unexpected_error_is_still_rolled_back(self):
        history = self.approve_once()

        def explode(model):
            raise RuntimeError("the disk went")
        character.bring_into_godot = explode
        with self.assertRaises(character.Stop):
            character.approve("ada", "002", replace=True)
        self.assertEqual(self.model_of(self.approved_dir()), "model-001")
        self.assertEqual(character.history_of("ada"), history)

    def test_a_failed_history_write_is_rolled_back(self):
        history = self.approve_once()
        real = os.replace

        def refuse(a, b):
            raise OSError("no space")
        os.replace = refuse
        try:
            with self.assertRaises(character.Stop):
                character.approve("ada", "002", replace=True)
        finally:
            os.replace = real
        self.assertEqual(self.model_of(self.approved_dir()), "model-001")
        self.assertEqual(character.history_of("ada"), history)

    def test_a_failed_set_aside_leaves_the_live_character_alone(self):
        self.approve_once()
        real = os.rename

        def locked(a, b):
            raise OSError("the file is in use")
        os.rename = locked
        try:
            with self.assertRaises(character.Stop):
                character.approve("ada", "002", replace=True)
        finally:
            os.rename = real
        self.assertEqual(self.model_of(self.approved_dir()), "model-001")
        self.assertTrue(os.path.isfile(self.approved_dir() + "/approved.json"))

    def test_status_writes_nothing(self):
        folder = self.candidate("001")
        before = sorted(os.listdir(character.at(folder)))
        character.status("ada")
        self.assertEqual(sorted(os.listdir(character.at(folder))), before)

    def test_a_killed_run_is_put_back_by_the_next_one(self):
        self.approve_once()
        # What a run killed after setting the old one aside leaves: no approved, a "_before".
        os.rename(self.approved_dir(), self.approved_dir() + "_before")
        os.makedirs(self.approved_dir())
        put(self.approved_dir() + "/model.glb", "half a copy")
        self.import_fails = True
        with self.assertRaises(character.Stop):
            character.approve("ada", "002", replace=True)
        self.assertEqual(self.model_of(self.approved_dir()), "model-001")
        self.assertTrue(os.path.isfile(self.approved_dir() + "/approved.json"))

    def test_a_run_killed_before_the_history_was_written_is_recorded_by_the_next(self):
        self.approve_once()
        self.candidate("002")
        character.approve("ada", "002", replace=True)
        history = character.at("assets/third_party/characters/ada/history.json")
        # Killed after approved.json: the new approval is whole, the history lacks it.
        with open(history, encoding="utf-8") as handle:
            entries = json.load(handle)
        put(history, json.dumps(entries[:1]))
        os.makedirs(self.approved_dir() + "_before")
        put(self.approved_dir() + "_before/model.glb", "old")
        self.candidate("003")
        character.approve("ada", "003", replace=True)
        with open(history, encoding="utf-8") as handle:
            numbers = [entry["candidate"] for entry in json.load(handle)]
        self.assertEqual(numbers, ["001", "002", "003"])

    def test_a_stale_before_folder_is_dropped_when_the_new_one_is_whole(self):
        self.approve_once()
        os.makedirs(self.approved_dir() + "_before")
        put(self.approved_dir() + "_before/model.glb", "stale")
        character.approve("ada", "002", replace=True)
        self.assertEqual(self.model_of(self.approved_dir()), "model-002")
        self.assertFalse(os.path.isdir(self.approved_dir() + "_before"))


class Status(Store):
    def test_it_says_which_candidates_can_be_approved_and_why_not(self):
        self.candidate("001")
        self.candidate("002", level="fail")
        character.approve("ada", "001")
        found = character.status("ada")
        self.assertTrue(found["art"])
        self.assertEqual(found["approved"]["candidate"], "001")
        by_number = {c["number"]: c for c in found["candidates"]}
        self.assertEqual(by_number["001"]["blocked"], "")
        self.assertTrue(by_number["001"]["approved"])
        self.assertEqual(by_number["002"]["worst"], "fail")
        self.assertIn("failed its checks", by_number["002"]["blocked"])
        self.assertEqual(by_number["001"]["revision"], found["approved"]["revision"])
        json.dumps(found)

    def test_it_carries_the_feedback_beside_a_candidate(self):
        folder = self.candidate("001")
        put(character.at(folder + "/feedback.md"), "The eyes are too wide.")
        self.assertEqual(character.status("ada")["candidates"][0]["feedback"], "The eyes are too wide.")

    def test_it_works_with_no_art(self):
        found = character.status("ada")
        self.assertFalse(found["art"])
        self.assertEqual(found["candidates"], [])
        self.assertEqual(found["reference"], "")

    def test_the_revision_follows_the_model(self):
        folder = self.candidate("001")
        first = character.revision_of(folder)
        put(character.at(folder + "/model.glb"), "something else entirely")
        self.assertNotEqual(character.revision_of(folder), first)


if __name__ == "__main__":
    unittest.main()
