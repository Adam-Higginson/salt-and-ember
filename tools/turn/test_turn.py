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
with turn.take("an import", where=sys.argv[2], queue=sys.argv[4]):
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

    def _other(self, seconds, queue=turn.NAME):
        job = subprocess.Popen([sys.executable, "-c", JOB, HERE, self.where, str(seconds), queue],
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

    def test_the_graphics_card_has_a_turn_of_its_own(self):
        self._other(60.0, turn.CARD)
        self.assertEqual(self._take(patience=0.0), "")
        self.assertIn("an import", turn.status(self.where, turn.CARD))
        with turn.take("a test run", where=self.where):
            self.assertTrue(turn.waits(turn.CARD))

    def test_a_job_that_needs_its_turn_stops_rather_than_go_without(self):
        self._other(60.0, turn.CARD)
        said = io.StringIO()
        with self.assertRaises(turn.Late) as late, contextlib.redirect_stderr(said):
            with turn.take("Kimodo takes", patience=0.2, where=self.where, queue=turn.CARD, firm=True):
                self.fail("it went ahead")
        self.assertIn("graphics card, which is with an import", str(late.exception))
        self.assertTrue(turn.waits(turn.CARD))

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


    def test_what_it_runs_never_asks_for_another_turn(self):
        # run_tests.sh starts itself again through here: without this, and with
        # TURN=0, it would go round for ever.
        ask = "import os; raise SystemExit(0 if os.environ.get('TURN_HELD') else 1)"
        with mock.patch.dict(os.environ, {"TURN": "0"}):
            self.assertEqual(turn.main(["--", sys.executable, "-c", ask]), 0)

    @unittest.skipUnless(os.name == "nt", "the grouping is Windows only")
    def test_stopping_it_stops_the_job_too(self):
        beat = os.path.join(self.where, "beat")
        job = ("import sys, time\nwhile True:\n    open(sys.argv[1], 'a').write('.')\n"
               "    time.sleep(0.05)")
        wrapper = subprocess.Popen([sys.executable, os.path.join(HERE, "turn.py"), "--",
                                    sys.executable, "-c", job, beat],
                                   env=dict(os.environ, TURN="0"))
        self.addCleanup(wrapper.wait)
        self.addCleanup(wrapper.kill)
        until = time.monotonic() + 20
        while not os.path.exists(beat) and time.monotonic() < until:
            time.sleep(0.05)
        wrapper.kill()
        wrapper.wait()
        time.sleep(0.5)
        size = os.path.getsize(beat)
        time.sleep(0.5)
        self.assertEqual(os.path.getsize(beat), size)


    @unittest.skipIf(os.name == "nt", "on Windows the job is stopped instead")
    def test_a_job_left_running_keeps_the_turn(self):
        script = ("import sys; sys.path.insert(0, sys.argv[1]); import turn\n"
                  "with turn.take('an import', where=sys.argv[2]):\n"
                  "    turn.run([sys.executable, '-c',"
                  " 'import time; print(1, flush=True); time.sleep(3)'])")
        wrapper = subprocess.Popen([sys.executable, "-c", script, HERE, self.where],
                                   stdout=subprocess.PIPE, text=True)
        self.addCleanup(wrapper.stdout.close)
        wrapper.stdout.readline()
        wrapper.kill()
        wrapper.wait()
        self.assertIn("the turn is with", turn.status(self.where))


if __name__ == "__main__":
    unittest.main()
