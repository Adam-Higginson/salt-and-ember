"""Tests of tidy.py (#1159): the rules that decide what may be deleted.

    python tools/live/test_tidy.py
"""
import contextlib
import io
import os
import subprocess
import sys
import tempfile
import time
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tidy  # noqa: E402

DAY = 86400


def _file(*parts, days=10, data=b"x"):
    path = os.path.join(*parts)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as wrote:
        wrote.write(data)
    when = time.time() - days * DAY
    os.utime(path, (when, when))
    return path


class TidyCase(unittest.TestCase):
    def setUp(self):
        holder = tempfile.TemporaryDirectory()
        self.addCleanup(holder.cleanup)
        self.folder = os.path.realpath(holder.name)
        self.before = time.time() - 3 * DAY

    def frames(self):
        return [path for path, _ in tidy.old_frames(self.folder, self.before)]

    def recordings(self):
        return [path for path, _ in tidy.old_recordings([self.folder], self.before)]


class FindingTest(TidyCase):
    def test_only_pictures_are_taken_from_a_quiet_session(self):
        png = _file(self.folder, "one", "a.png")
        jpg = _file(self.folder, "one", "deep", "b.JPG")
        _file(self.folder, "one", "notes.md")
        _file(self.folder, "one", "model.blend")
        self.assertEqual(sorted(self.frames()), sorted([png, jpg]))

    def test_one_recent_file_of_any_kind_keeps_the_whole_session(self):
        _file(self.folder, "one", "a.png")
        _file(self.folder, "one", "deep", "log.txt", days=1)
        self.assertEqual(self.frames(), [])

    def test_nothing_in_a_git_repo_is_touched(self):
        # A worktree's `.git` is a file, a clone's a folder.
        _file(self.folder, "one", "clone", ".git", "HEAD")
        _file(self.folder, "one", "clone", "deep", "a.png")
        _file(self.folder, "one", "tree", ".git")
        _file(self.folder, "one", "tree", "b.png")
        _file(self.folder, "one", "tree", "b.avi")
        self.assertEqual(self.frames(), [])
        self.assertEqual(self.recordings(), [])

    def test_a_folder_inside_a_repo_is_recognised_from_above(self):
        _file(self.folder, ".git", "HEAD")
        _file(self.folder, "one", "a.png")
        self.assertEqual(self.frames(), [])

    def test_filed_footage_in_the_notes_is_left_alone(self):
        _file(self.folder, tidy.NOTES, "director", "a.avi")
        self.assertEqual(self.recordings(), [])

    def test_a_session_that_cannot_all_be_read_is_left_alone(self):
        _file(self.folder, "one", "a.png")
        with mock.patch.object(tidy, "files_under", side_effect=PermissionError("no")), \
                contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(self.frames(), [])

    def test_a_link_is_not_followed(self):
        with tempfile.TemporaryDirectory() as elsewhere:
            _file(elsewhere, "original.png")
            os.makedirs(os.path.join(self.folder, "one"))
            try:
                os.symlink(elsewhere, os.path.join(self.folder, "one", "art"),
                           target_is_directory=True)
            except (OSError, NotImplementedError):
                self.skipTest("this machine will not make a directory link")
            self.assertEqual(self.frames(), [])

    def test_a_sessions_folder_reached_through_a_link_is_left_alone(self):
        # Codex reproduced this: the sessions folder a link into a repo, whose
        # old pictures were then offered up for deletion.
        frame = _file(self.folder, "claude", "s", "one", "a.png")
        recording = _file(self.folder, "claude", "s", "one", "a.avi")
        sessions = os.path.join(self.folder, "claude", "s")
        really = tidy._is_link
        self.assertEqual([p for p, _ in tidy.old_frames(sessions, self.before)], [frame])
        for linked in (sessions, os.path.dirname(sessions)):
            with self.subTest(linked=linked), mock.patch.object(
                    tidy, "_is_link", side_effect=lambda p, at=linked: p == at or really(p)):
                self.assertEqual(tidy.old_frames(sessions, self.before), [])
                self.assertEqual(tidy.old_recordings([sessions], self.before), [])
        self.assertTrue(os.path.exists(recording))

    @unittest.skipUnless(os.name == "nt", "junctions are a Windows thing")
    def test_a_real_junction_is_not_followed(self):
        _file(self.folder, "original", "one", "a.png")
        link = os.path.join(self.folder, "sessions")
        subprocess.run(["cmd", "/c", "mklink", "/J", link,
                        os.path.join(self.folder, "original")], check=True, capture_output=True)
        self.addCleanup(lambda: os.path.lexists(link) and os.rmdir(link))
        self.assertEqual(tidy.old_frames(link, self.before), [])

    def test_a_recent_recording_waits(self):
        _file(self.folder, "one", "new.avi", days=1)
        old = _file(self.folder, "one", "old.avi")
        self.assertEqual(self.recordings(), [old])


class RunningTest(TidyCase):
    def run_tidy(self, *words):
        with mock.patch.object(tidy, "sessions_folder", return_value=self.folder), \
                mock.patch.object(tidy, "recordings_folders", return_value=[self.folder]), \
                contextlib.redirect_stdout(io.StringIO()):
            return tidy.main(list(words))

    def test_nothing_changes_unless_told_to(self):
        frame = _file(self.folder, "one", "a.png")
        self.assertEqual(self.run_tidy(), 0)
        self.assertTrue(os.path.exists(frame))
        self.assertEqual(self.run_tidy("--apply"), 0)
        self.assertFalse(os.path.exists(frame))

    def test_less_than_a_day_is_refused(self):
        with contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
            self.run_tidy("--days", "0")


class ConvertTest(TidyCase):
    """What must hold before an original goes, with ffmpeg stood in for."""

    def convert(self, source, copy, data=b"small"):
        path = _file(self.folder, "take.avi", data=b"x" * 100)

        def encode(_ffmpeg, *words):
            with open(words[-1], "wb") as wrote:
                wrote.write(data)
            return mock.Mock(returncode=0, stderr="")

        with mock.patch.object(tidy, "_ffmpeg", side_effect=encode), \
                mock.patch.object(tidy, "measure", side_effect=[source, copy]):
            _, why = tidy.convert("ffmpeg", path, os.stat(path))
        return why, sorted(os.listdir(self.folder))

    def test_a_matching_copy_replaces_the_original(self):
        self.assertEqual(self.convert((90, 3.0), (90, 3.02)), ("", ["take.mp4"]))

    def test_the_original_stays_if_the_copy_is_wrong(self):
        for copy in ((89, 3.0), (90, 2.0), (90, None), ValueError("damaged")):
            with self.subTest(copy=copy):
                why, left = self.convert((90, 3.0), copy)
                self.assertTrue(why)
                self.assertEqual(left, ["take.avi"])

    def test_the_original_stays_if_the_copy_is_no_smaller(self):
        why, left = self.convert((90, None), (90, None), data=b"x" * 100)
        self.assertTrue(why)
        self.assertEqual(left, ["take.avi"])

    def test_an_mp4_already_there_is_never_written_over(self):
        there = _file(self.folder, "take.mp4", data=b"mine")
        path = _file(self.folder, "take.avi")
        self.assertTrue(tidy.convert("ffmpeg", path, os.stat(path))[1])
        with open(there, "rb") as kept:
            self.assertEqual(kept.read(), b"mine")
        self.assertTrue(os.path.exists(path))


@unittest.skipUnless(tidy.find_ffmpeg(), "no ffmpeg here")
class RealFfmpegTest(TidyCase):
    def test_a_real_recording_keeps_its_pictures_and_sound(self):
        ffmpeg = tidy.find_ffmpeg()
        path = os.path.join(self.folder, "take.avi")
        made = tidy._ffmpeg(ffmpeg, "-v", "error", "-f", "lavfi", "-i",
                            "testsrc=size=321x181:rate=30:duration=2", "-f", "lavfi", "-i",
                            "sine=duration=2", "-c:v", "mjpeg", "-q:v", "1", "-c:a",
                            "pcm_s16le", path)
        self.assertEqual(made.returncode, 0, made.stderr)
        before = tidy.measure(ffmpeg, path)
        freed, why = tidy.convert(ffmpeg, path, os.stat(path))
        self.assertEqual(why, "")
        self.assertGreater(freed, 0)
        self.assertEqual(before[0], 60)
        self.assertTrue(tidy.same_length(
            before, tidy.measure(ffmpeg, os.path.join(self.folder, "take.mp4"))))


if __name__ == "__main__":
    unittest.main()
