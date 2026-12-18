"""Tests of the temporal review: frames, sheets, sound, telemetry and the sequence brief.

Built against AVIs this file makes itself, so nothing here needs Godot, a recording, or
Codex. Run it directly:

    py tools/director/test_footage.py
"""

import io
import json
import os
import struct
import sys
import tempfile
import unittest
from unittest import mock

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(HERE)), "tools", "live"))

import footage                                           # noqa: E402
import visual_review                                     # noqa: E402

sys.path.insert(0, os.path.join(os.path.dirname(HERE), "live"))
import cut                                               # noqa: E402


def jpeg(colour, size=(64, 48)):
    from PIL import Image

    kept = io.BytesIO()
    Image.new("RGB", size, colour).save(kept, "JPEG", quality=80)
    return kept.getvalue()


def make_avi(path, pictures, fps=30, sound=None):
    """A minimal MJPEG AVI shaped like the ones Godot's movie writer leaves behind."""
    def chunk(tag, payload):
        return tag + struct.pack("<I", len(payload)) + payload + b"\0" * (len(payload) & 1)

    avih = struct.pack("<IIIIIIIIII", int(round(1000000 / fps)), 0, 0, 0, len(pictures),
                       0, 1 if sound is None else 2, 0, 64, 48) + b"\0" * 16
    video = chunk(b"strh", b"vids" + b"MJPG" + struct.pack("<IHHIIIIIIII", 0, 0, 0, 0, 1,
                                                           int(fps), 0, len(pictures), 0, 0, 0)
                  + b"\0" * 8)
    video += chunk(b"strf", struct.pack("<IiiHHIIiiII", 40, 64, 48, 1, 24, 0, 0, 0, 0, 0, 0))
    strl = [chunk(b"LIST", b"strl" + video)]
    body = b"".join(chunk(b"00dc", picture) for picture in pictures)
    if sound is not None:
        channels, width, rate, samples = sound
        audio = chunk(b"strh", b"auds" + b"\0" * 4
                      + struct.pack("<IHHIIIIIIII", 0, 0, 0, 0, 1, rate, 0, len(samples),
                                    0, 0, channels * width) + b"\0" * 8)
        audio += chunk(b"strf", struct.pack("<HHIIHH", 1, channels, rate,
                                            rate * channels * width, channels * width,
                                            width * 8))
        strl.append(chunk(b"LIST", b"strl" + audio))
        body += chunk(b"01wb", samples)
    hdrl = chunk(b"LIST", b"hdrl" + chunk(b"avih", avih) + b"".join(strl))
    movi = chunk(b"LIST", b"movi" + body)
    rest = hdrl + movi
    with open(path, "wb") as handle:
        handle.write(b"RIFF" + struct.pack("<I", 4 + len(rest)) + b"AVI " + rest)
    return path


COLOURS = [(10, 10, 10), (200, 30, 30), (30, 200, 30), (30, 30, 200), (220, 220, 40),
           (220, 40, 220), (40, 220, 220), (255, 255, 255), (90, 90, 90), (140, 20, 80)]


class ReadingFootage(unittest.TestCase):

    def setUp(self):
        self.folder = tempfile.mkdtemp()
        self.pictures = [jpeg(c) for c in COLOURS]
        self.avi = make_avi(os.path.join(self.folder, "take.avi"), self.pictures, fps=10)

    def test_it_reads_the_rate_and_length_from_the_file(self):
        clip = footage.Footage(self.avi)
        self.assertAlmostEqual(clip.fps, 10, places=3)
        self.assertEqual(len(clip.frames), 10)
        self.assertAlmostEqual(clip.seconds, 1.0, places=3)

    def test_a_frame_comes_out_byte_for_byte(self):
        # The movie writer records MJPEG, so a frame is already a JPEG. Re-encoding it would
        # throw away quality for nothing, and Astra would be judging our compression.
        clip = footage.Footage(self.avi)
        _, _, picture = clip.frame_at(0.3)
        self.assertEqual(picture, self.pictures[3])
        self.assertTrue(picture.startswith(b"\xff\xd8"))

    def test_a_time_lands_on_the_frame_that_was_on_screen(self):
        clip = footage.Footage(self.avi)
        self.assertEqual(clip.frame_at(0.0)[0], 0)
        self.assertEqual(clip.frame_at(0.5)[0], 5)
        self.assertEqual(clip.frame_at(0.94)[0], 9)

    def test_times_outside_the_clip_are_pulled_inside_it(self):
        clip = footage.Footage(self.avi)
        self.assertEqual(clip.frame_at(-5)[0], 0)
        self.assertEqual(clip.frame_at(900)[0], 9)

    def test_sampling_keeps_order_and_asks_for_no_frame_twice(self):
        clip = footage.Footage(self.avi)
        taken = clip.sample(0, 1.0, 100)        # far faster than the clip was recorded
        self.assertEqual([index for index, _, _ in taken], list(range(10)))

    def test_sampling_a_range_returns_only_that_range(self):
        clip = footage.Footage(self.avi)
        taken = clip.sample(0.3, 0.6, 10)
        self.assertEqual([index for index, _, _ in taken], [3, 4, 5])

    def test_a_backwards_or_empty_range_returns_nothing(self):
        clip = footage.Footage(self.avi)
        self.assertEqual(clip.sample(0.6, 0.3, 10), [])
        self.assertEqual(clip.sample(0.5, 0.5, 10), [])

    def test_footage_that_is_not_an_avi_is_refused(self):
        bad = os.path.join(self.folder, "not.avi")
        with open(bad, "wb") as handle:
            handle.write(b"this is not a RIFF file at all")
        with self.assertRaises(footage.Unreadable):
            footage.Footage(bad)

    def test_missing_footage_is_refused(self):
        with self.assertRaises(footage.Unreadable):
            footage.Footage(os.path.join(self.folder, "nothing.avi"))


class WritingThingsOut(unittest.TestCase):

    def setUp(self):
        self.folder = tempfile.mkdtemp()
        self.avi = make_avi(os.path.join(self.folder, "take.avi"),
                            [jpeg(c) for c in COLOURS], fps=10)
        self.clip = footage.Footage(self.avi)

    def test_each_frame_is_written_with_its_own_time_in_the_name(self):
        taken = self.clip.sample(0.2, 0.5, 10)
        written = footage.write_frames(self.clip, taken, os.path.join(self.folder, "out"))
        self.assertEqual([w["frame"] for w in written], [2, 3, 4])
        for one in written:
            self.assertTrue(os.path.exists(one["file"]))
            self.assertIn(f"f{one['frame']:05d}", one["file"])

    def test_a_sheet_is_one_picture_holding_every_sampled_frame(self):
        from PIL import Image

        taken = self.clip.sample(0, 1.0, 10)
        out = os.path.join(self.folder, "sheet.png")
        where, size = footage.write_sheet(self.clip, taken, out, title="a title")
        self.assertTrue(os.path.exists(where))
        with Image.open(where) as sheet:
            self.assertEqual(sheet.size, size)
            # Room for ten frames means it cannot be one frame wide or one frame tall.
            self.assertGreater(sheet.width, 200)
            self.assertGreater(sheet.height, 200)

    def test_a_sheet_of_nothing_is_refused_rather_than_written_blank(self):
        with self.assertRaises(footage.Unreadable):
            footage.write_sheet(self.clip, [], os.path.join(self.folder, "empty.png"))

    def test_sound_comes_out_as_a_wav_with_the_shape_it_went_in_with(self):
        import wave

        samples = b"\x01\x02" * 800
        noisy = make_avi(os.path.join(self.folder, "loud.avi"), [jpeg((1, 2, 3))] * 4,
                         fps=10, sound=(2, 2, 48000, samples))
        out = footage.write_sound(footage.Footage(noisy), os.path.join(self.folder, "s.wav"))
        self.assertIsNotNone(out)
        with wave.open(out) as handle:
            self.assertEqual(handle.getnchannels(), 2)
            self.assertEqual(handle.getframerate(), 48000)
            self.assertEqual(handle.getsampwidth(), 2)
            self.assertEqual(handle.readframes(handle.getnframes()), samples)

    def test_a_silent_recording_says_so_instead_of_writing_an_empty_wav(self):
        self.assertIsNone(footage.write_sound(self.clip, os.path.join(self.folder, "n.wav")))

    def test_keeping_a_take_files_it_by_chapter_scene_and_shot(self):
        notes = os.path.join(self.folder, "notes")
        with mock.patch.object(footage, "notes_store", return_value=notes):
            target, _ = footage.keep(self.avi, "chapter-one", 3, "Twin Seat Wide")
        self.assertTrue(os.path.exists(target))
        self.assertIn(os.path.join("chapter-one", "scene-03", "twin-seat-wide"), target)
        self.assertEqual(os.path.getsize(target), os.path.getsize(self.avi))

    def test_keeping_a_second_take_never_overwrites_the_first(self):
        notes = os.path.join(self.folder, "notes")
        with mock.patch.object(footage, "notes_store", return_value=notes):
            first, _ = footage.keep(self.avi, "chapter-one", 1, "rise")
            second, _ = footage.keep(self.avi, "chapter-one", 1, "rise")
        self.assertNotEqual(first, second)
        self.assertTrue(os.path.exists(first))


class WhereKeptFootageGoes(unittest.TestCase):

    def test_the_env_var_puts_footage_beside_the_screenplay_not_above_it(self):
        told = os.path.join("C:", os.sep, "notes", "director", "screenplay")
        with mock.patch.dict(os.environ, {"SALT_EMBER_SCREENPLAY_DIR": told}):
            where = footage.notes_store()
        self.assertEqual(where, os.path.join("C:", os.sep, "notes", "director", "footage"))

    def test_a_trailing_slash_does_not_move_it(self):
        told = os.path.join("C:", os.sep, "notes", "director", "screenplay") + os.sep
        with mock.patch.dict(os.environ, {"SALT_EMBER_SCREENPLAY_DIR": told}):
            where = footage.notes_store()
        self.assertEqual(where, os.path.join("C:", os.sep, "notes", "director", "footage"))


class CameraTelemetry(unittest.TestCase):

    def setUp(self):
        self.folder = tempfile.mkdtemp()

    def _track(self, readings):
        path = os.path.join(self.folder, "track.jsonl")
        with io.open(path, "w", encoding="utf-8", newline="\n") as handle:
            for one in readings:
                handle.write(json.dumps(one) + "\n")
        return path

    def test_a_still_camera_is_reported_as_still(self):
        same = [{"frame": i, "seconds": i / 10, "fov": 40.0,
                 "position": [1.0, 2.0, 3.0], "rotation_degrees": [0.0, 0.0, 0.0]}
                for i in range(10)]
        said = visual_review.camera_notes(self._track(same), [0, 5, 9])
        self.assertIn("STILL", said)
        self.assertNotIn("MOVES", said)

    def test_a_drifting_camera_is_reported_as_moving(self):
        # The trap this exists for: a camera that eases forward across a shot looks static in
        # any one frame, and the scene file records only where it ends up.
        drift = [{"frame": i, "seconds": i / 10, "fov": 40.0,
                  "position": [1.0 + i * 0.1, 2.0, 3.0], "rotation_degrees": [0.0, 0.0, 0.0]}
                 for i in range(10)]
        said = visual_review.camera_notes(self._track(drift), [0, 5, 9])
        self.assertIn("MOVES", said)
        self.assertIn("path travelled 0.900 m", said)

    def test_a_camera_that_pans_in_place_is_not_called_still(self):
        # Position alone says nothing: a tripod that never moves can swing the whole frame.
        panning = [{"frame": i, "seconds": i / 10, "fov": 40.0, "position": [1.0, 2.0, 3.0],
                    "rotation_degrees": [0.0, -40.0 + i * 2.0, 0.0]} for i in range(10)]
        said = visual_review.camera_notes(self._track(panning), [0, 5, 9])
        self.assertIn("MOVES", said)
        self.assertIn("it turns", said)
        self.assertNotIn("STILL", said)

    def test_a_camera_that_zooms_in_place_is_not_called_still(self):
        zooming = [{"frame": i, "seconds": i / 10, "fov": 40.0 - i, "position": [1.0, 2.0, 3.0],
                    "rotation_degrees": [0.0, 0.0, 0.0]} for i in range(10)]
        said = visual_review.camera_notes(self._track(zooming), [0, 9])
        self.assertIn("MOVES", said)
        self.assertIn("the fov changes", said)

    def test_turning_past_180_degrees_is_not_counted_as_a_whole_circle(self):
        wrapped = [{"frame": 0, "seconds": 0.0, "fov": 40.0, "position": [0.0, 0.0, 0.0],
                    "rotation_degrees": [0.0, 179.0, 0.0]},
                   {"frame": 1, "seconds": 0.1, "fov": 40.0, "position": [0.0, 0.0, 0.0],
                    "rotation_degrees": [0.0, -179.0, 0.0]}]
        said = visual_review.camera_notes(self._track(wrapped), [])
        self.assertIn("net turn 2.00 deg", said)

    def test_the_summary_covers_only_the_stretch_under_review(self):
        # A cut later in the recording must not be described as happening in these pictures.
        with_cut = [{"frame": i, "seconds": i / 10, "fov": 40.0,
                     "position": [0.0, 0.0, 0.0] if i < 50 else [90.0, 0.0, 0.0],
                     "rotation_degrees": [0.0, 0.0, 0.0]} for i in range(100)]
        track = self._track(with_cut)
        early = visual_review.camera_notes(track, list(range(0, 21)))
        self.assertIn("STILL", early)
        self.assertIn("0.00s to 2.00s", early)
        self.assertNotIn("90.000", early)
        whole = visual_review.camera_notes(track, list(range(0, 100)))
        self.assertIn("MOVES", whole)

    def test_a_frame_on_the_very_edge_is_not_dropped_by_rounding(self):
        # avih stores whole microseconds, so 30 fps reads back as 30.0003 and frame 135
        # lands on 4.499955s instead of 4.5. Matching on frame numbers sidesteps it.
        rows = [{"frame": i, "seconds": round(i / 30.0, 4), "fov": 40.0,
                 "position": [0.0, 0.0, 0.0] if i < 135 else [90.0, 0.0, 0.0],
                 "rotation_degrees": [0.0, 0.0, 0.0]} for i in range(160)]
        sampled = list(range(0, 136, 15))        # ends exactly on the cut at 135
        said = visual_review.camera_notes(self._track(rows), sampled)
        self.assertIn("MOVES", said)             # the cut IS in the pictures sent
        self.assertIn("90.000", said)

    def test_a_range_holding_no_readings_says_nothing_at_all(self):
        one = [{"frame": 0, "seconds": 0.0, "fov": 40.0, "position": [0.0, 0.0, 0.0],
                "rotation_degrees": [0.0, 0.0, 0.0]}]
        self.assertEqual(visual_review.camera_notes(self._track(one), [900, 910]), "")

    def test_measured_readings_are_never_called_authored(self):
        one = [{"frame": 0, "seconds": 0.0, "fov": 40.0,
                "position": [0.0, 0.0, 0.0], "rotation_degrees": [0.0, 0.0, 0.0]}]
        said = visual_review.camera_notes(self._track(one), [0])
        self.assertIn("MEASURED CAMERA", said)
        self.assertNotIn("AUTHORED", said)

    def test_no_telemetry_invents_none(self):
        self.assertEqual(visual_review.camera_notes("", [0]), "")
        self.assertEqual(visual_review.camera_notes(os.path.join(self.folder, "no"), []), "")

    def test_the_track_is_renumbered_from_the_start_of_the_trimmed_clip(self):
        # cut.gd counts the game's own frames; the .avi holds only the trimmed ones. Without
        # the shift every reading would describe the wrong picture.
        whole = self._track([{"frame": i, "fov": 40.0, "position": [float(i), 0.0, 0.0],
                              "rotation_degrees": [0.0, 0.0, 0.0]} for i in range(100)])
        kept = cut.read_track(whole, 40, 50, 10)
        self.assertEqual([one["frame"] for one in kept], list(range(10)))
        self.assertEqual(kept[0]["position"], [40.0, 0.0, 0.0])
        self.assertAlmostEqual(kept[3]["seconds"], 0.3, places=4)

    def test_readings_outside_the_trim_are_dropped(self):
        whole = self._track([{"frame": i, "fov": 40.0, "position": [0.0, 0.0, 0.0],
                              "rotation_degrees": [0.0, 0.0, 0.0]} for i in range(100)])
        self.assertEqual(len(cut.read_track(whole, 10, 20, 30)), 10)

    def test_a_missing_track_file_is_not_an_error(self):
        self.assertEqual(cut.read_track(os.path.join(self.folder, "gone"), 0, 10, 30), [])


class AskingForACloserLook(unittest.TestCase):

    def test_a_request_for_more_frames_is_understood(self):
        asked = visual_review.wants_closer_look("Looks good.\nMORE FRAMES: 3.2-4.1 @ 10")
        self.assertEqual(asked, {"from": 3.2, "to": 4.1, "rate": 10.0})

    def test_a_request_without_a_rate_gets_a_sensible_one(self):
        self.assertEqual(visual_review.wants_closer_look("MORE FRAMES: 1-2")["rate"], 8)

    def test_a_backwards_request_is_ignored(self):
        self.assertEqual(visual_review.wants_closer_look("MORE FRAMES: 5-2 @ 10"), {})

    def test_an_ordinary_critique_asks_for_nothing(self):
        self.assertEqual(visual_review.wants_closer_look("The framing is lovely."), {})

    def test_a_request_dressed_in_markdown_is_still_understood(self):
        # Astra writes in markdown, so the line often arrives bold or as a bullet.
        for dressed in ("**MORE FRAMES: 3-4 @ 8**", "- MORE FRAMES: 3-4 @ 8",
                        "more frames: 3 - 4 @ 8", "> **MORE FRAMES:** 3-4 @ 8"):
            with self.subTest(dressed=dressed):
                asked = visual_review.wants_closer_look(dressed)
                self.assertEqual((asked.get("from"), asked.get("to")), (3.0, 4.0), dressed)

    def test_the_request_is_only_surfaced_never_obeyed(self):
        # Nothing in the module may sample more frames off the back of a reply.
        source = io.open(visual_review.__file__, encoding="utf-8").read()
        after = source.split("def wants_closer_look")[0]
        self.assertNotIn("sequence(args", after.split("def sequence")[0].split("closer")[-1])


class TheSequenceBrief(unittest.TestCase):
    """What `sequence` actually sends. Codex is never called: consult is stood in for."""

    def setUp(self):
        self.folder = tempfile.mkdtemp()
        self.avi = make_avi(os.path.join(self.folder, "take.avi"),
                            [jpeg(c) for c in COLOURS], fps=10)

    def _run(self, **over):
        import argparse

        args = argparse.Namespace(footage=self.avi, ask="Does the stand read?", start=None,
                                  end=None, rate=5.0, track="", authored="", session="",
                                  image=[], label="bench", model=visual_review.MODEL,
                                  effort="medium", timeout=60)
        for key, value in over.items():
            setattr(args, key, value)
        seen = {}

        def stand_in(passed, resume=""):
            with io.open(passed.brief, encoding="utf-8") as handle:
                seen["brief"] = handle.read()
            seen["images"] = list(passed.image)
            seen["resume"] = resume
            seen["frames"] = getattr(passed, "frames_on_sheet", 0)
            return visual_review.OK

        with mock.patch.object(visual_review, "consult", stand_in), \
                mock.patch.object(visual_review, "FOOTAGE", self.folder):
            code = visual_review.sequence(args)
        return code, seen

    def test_the_brief_always_carries_the_caveat_about_stills(self):
        # The one thing a sheet of tidy pictures makes easy to forget.
        _, seen = self._run()
        self.assertIn(footage.CAVEAT, seen["brief"])
        self.assertIn("CANNOT establish smooth motion", seen["brief"])

    def test_the_brief_says_how_many_frames_and_over_what_time(self):
        _, seen = self._run(start=0.2, end=0.8, rate=10)
        self.assertIn("6 frames", seen["brief"])
        self.assertIn("0.20s to 0.70s", seen["brief"])

    def test_one_sheet_is_sent_and_the_frame_count_is_the_frames_not_the_sheet(self):
        _, seen = self._run(rate=10)
        self.assertEqual(len(seen["images"]), 1)
        self.assertEqual(seen["frames"], 10)

    def test_adams_question_reaches_astra_unaltered(self):
        _, seen = self._run(ask="Review the camera movement, not the lighting.")
        self.assertIn("Review the camera movement, not the lighting.", seen["brief"])

    def test_the_brief_explains_how_to_ask_for_a_closer_look(self):
        _, seen = self._run()
        self.assertIn("MORE FRAMES:", seen["brief"])
        self.assertIn("nothing is sampled automatically", seen["brief"])

    def test_a_session_id_continues_the_same_conversation(self):
        _, seen = self._run(session="01a2-abc")
        self.assertEqual(seen["resume"], "01a2-abc")

    def test_authored_values_are_labelled_apart_from_measured_ones(self):
        said = os.path.join(self.folder, "authored.txt")
        with io.open(said, "w", encoding="utf-8") as handle:
            handle.write('{"shot": "twin_seat_wide", "fov": 32.0}')
        _, seen = self._run(authored=said)
        self.assertIn("AUTHORED CAMERA (what was asked for, not what was measured)",
                      seen["brief"])
        self.assertIn("twin_seat_wide", seen["brief"])

    def test_footage_that_cannot_be_read_stops_before_codex_is_called(self):
        code, seen = self._run(footage=os.path.join(self.folder, "missing.avi"))
        self.assertEqual(code, visual_review.NO_REPLY)
        self.assertEqual(seen, {})

    def test_an_empty_time_range_stops_before_codex_is_called(self):
        code, seen = self._run(start=5.0, end=9.0)
        self.assertEqual(code, visual_review.NO_REPLY)
        self.assertEqual(seen, {})


if __name__ == "__main__":
    unittest.main(verbosity=2)
