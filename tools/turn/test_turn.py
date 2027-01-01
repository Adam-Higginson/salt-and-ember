"""Tests of turn.py: one heavy job at a time, and never stuck.

    python tools/turn/test_turn.py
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

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import turn  # noqa: E402

# A job in a process of its own, as another session's would be.
JOB = """
import sys, time
sys.path.insert(0, sys.argv[1])
import turn
with turn.take("an import", where=sys.argv[2]):
    print("started", flush=True)
    time.sleep(float(sys.argv[3]))
"""


class TurnTest(unittest.TestCase):
    def setUp(self):
        # CI and a run inside a turn both skip waiting, which is what is tested.
        calm = {name: value for name, value in os.environ.items()
                if name not in ("CI", "TURN", turn.HELD)}
        patched = mock.patch.dict(os.environ, calm, clear=True)
        patched.start()
        self.addCleanup(patched.stop)
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.where = folder.name
        quick = mock.patch.object(turn, "TRY_EVERY", 0.05)
        quick.start()
        self.addCleanup(quick.stop)

    def _other(self, seconds):
        job = subprocess.Popen([sys.executable, "-c", JOB, HERE, self.where, str(seconds)],
                               stdout=subprocess.PIPE, text=True)
        self.addCleanup(job.stdout.close)
        self.addCleanup(job.wait)
        self.addCleanup(job.kill)
        self.assertEqual(job.stdout.readline().strip(), "started")
        return job

    def _take(self, patience=20.0):
        said = io.StringIO()
        with contextlib.redirect_stderr(said), \
                turn.take("a test run", patience=patience, where=self.where):
            pass
        return said.getvalue()

    def test_a_job_waits_for_the_one_before_it_and_says_for_what(self):
        other = self._other(1.0)
        said = self._take()
        self.assertIn("waiting for an import", said)
        self.assertNotIn("anyway", said)
        other.wait(5)

    def test_a_job_that_is_killed_gives_its_turn_up(self):
        other = self._other(60.0)
        self.assertIn("an import", turn.status(self.where))
        other.kill()
        other.wait()
        began = time.monotonic()
        self._take()
        self.assertLess(time.monotonic() - began, 10.0)

    def test_it_never_waits_for_ever(self):
        self._other(60.0)
        self.assertIn("anyway", self._take(patience=0.2))

    def test_a_job_inside_a_turn_does_not_wait_for_itself(self):
        with turn.take("a test run", where=self.where):
            self.assertFalse(turn.waits())
            self.assertEqual(self._take(patience=0.0), "")
        self.assertTrue(turn.waits())
        self.assertEqual(turn.status(self.where), "nobody has the turn")

    def test_it_can_be_told_not_to_wait(self):
        self._other(60.0)
        with mock.patch.dict(os.environ, {"TURN": "0"}):
            self.assertEqual(self._take(patience=0.0), "")

    def test_a_place_it_cannot_write_does_not_stop_the_job(self):
        said = io.StringIO()
        with contextlib.redirect_stderr(said), \
                turn.take("an import", where=os.path.join(self.where, "nowhere")):
            pass
        self.assertIn("going ahead", said.getvalue())

    def test_the_commands_own_exit_code_comes_back(self):
        with mock.patch.object(turn, "place", return_value=self.where):
            self.assertEqual(turn.main(["--", sys.executable, "-c", "raise SystemExit(7)"]), 7)


if __name__ == "__main__":
    unittest.main()
