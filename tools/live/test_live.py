"""Tests of live.py (the client of live.gd, #602), against made-up log lines: no Godot, no game.

    python tools/live/test_live.py

CI runs this beside the character tool's tests. What matters is knowing when a command has been
answered, and whether the answer was a yes.
"""
import argparse
import contextlib
import io
import os
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(__file__))
import live  # noqa: E402


def heard(command, *lines):
    reply = live.Reply(command)
    for line in lines:
        reply.hear(line)
    return reply


class ReplyTest(unittest.TestCase):
    def test_the_answer_is_the_one_after_the_command_was_sent(self):
        command = 'camera {"shot": "b"}'
        reply = heard(command, 'camera {"shot": "a"}')
        self.assertIsNone(reply.code)
        reply.hear("sent " + command)
        reply.hear("now one two paused=true music=-")
        self.assertIsNone(reply.code)
        reply.hear('camera {"shot": "b"}')
        self.assertEqual(0, reply.code)
        self.assertEqual(['camera {"shot": "b"}'], reply.said)

    def test_a_replay_is_answered_as_a_talk(self):
        self.assertEqual(0, heard("replay", "sent replay", 'talk {"done": false}').code)

    def test_an_error_in_the_answer_is_a_failure_and_an_empty_one_is_not(self):
        sent = "sent picture"
        self.assertEqual(0, heard("picture", sent, 'picture {"error": ""}').code)
        self.assertEqual(1, heard("picture", sent, 'picture {"error": "no"}').code)

    def test_a_refusal_with_no_answer_is_a_failure(self):
        reply = heard("camera", "sent camera", 'error {"kind": "workspace", "text": "no"}')
        self.assertIsNone(reply.code)
        self.assertTrue(reply.refused)
        reply.give_up("refused")
        self.assertEqual(1, reply.code)

    def test_an_answer_after_a_refusal_is_still_a_failure(self):
        reply = heard("restart", "sent restart", 'error {"kind": "workspace"}',
                      'restart {"restarted": false}')
        self.assertEqual(1, reply.code)
        self.assertEqual(2, len(reply.said))

    def test_a_looping_shot_does_not_answer_for_another_jump(self):
        command = 'jump_shot {"section": "b"}'
        reply = heard(command, "sent " + command, 'shot {"section": "a"}')
        self.assertIsNone(reply.code)
        reply.hear('shot {"section": "b", "error": "no"}')
        self.assertEqual(1, reply.code)

    def test_a_warning_from_the_engine_is_not_a_refusal(self):
        reply = heard("camera", "sent camera", 'error {"kind": "warning", "text": "x"}')
        self.assertFalse(reply.refused)
        self.assertEqual([], reply.said)

    def test_a_save_takes_both_the_answers_that_follow_it(self):
        reply = heard('save {"shot": "a"}', "saved a to res://a.tscn", "camera {}")
        self.assertIsNone(reply.code, "the game has yet to answer being told it was saved")
        reply.hear("camera {}")
        self.assertEqual(0, reply.code)

    def test_a_prop_save_waits_on_prop_answers(self):
        reply = heard('save {"node": "a"}', "saved a to res://a.tscn", "prop {}", "camera {}")
        self.assertIsNone(reply.code)
        reply.hear("prop {}")
        self.assertEqual(0, reply.code)

    def test_a_save_that_wrote_nothing_is_a_failure(self):
        self.assertEqual(1, heard('save {"shot": "a"}', "not saved: it changed").code)

    def test_a_reload_waits_for_every_script_and_keeps_what_was_missed(self):
        reply = heard('reload_scripts ["a", "b"]', "swapped a", "  NOT in objects already made: x")
        self.assertIsNone(reply.code)
        reply.hear("swapped b")
        self.assertEqual(0, reply.code)
        self.assertEqual(3, len(reply.said))

    def test_no_answer_coming(self):
        self.assertEqual(2, heard("restart", "sent restart", "gave up waiting for restart").code)
        self.assertEqual(2, heard("camera", "the game has gone").code)


class CommandTest(unittest.TestCase):
    def test_what_the_game_would_ignore_or_misread_is_not_sent(self):
        for wrong in ("jumpshot", "wait 2", "until shot", "camera {shot: a}", "camera\nquit"):
            self.assertTrue(live.check(wrong), wrong)
        for right in ('camera {"shot": "a"}', "replay_shot", "quit", 'reload_scripts ["a"]'):
            self.assertEqual("", live.check(right), right)


class LogTest(unittest.TestCase):
    def test_only_whole_lines_are_read_and_their_stamps_taken_off(self):
        with tempfile.TemporaryDirectory() as folder:
            path = os.path.join(folder, "log.txt")
            with open(path, "wb") as log:
                log.write(b"Godot Engine\r\n   1.20 sent came")
            lines = live.Lines(path, 0)
            self.assertEqual([], lines.new())
            with open(path, "ab") as log:
                log.write(b"ra\r\n")
            self.assertEqual(["sent camera"], lines.new())

    def test_a_game_is_running_only_while_its_lock_is_held(self):
        with tempfile.TemporaryDirectory() as folder:
            self.assertFalse(live.running(folder))
            held = live._lock(folder)
            self.assertTrue(live.running(folder))
            held.close()
            self.assertFalse(live.running(folder))


class RunTest(unittest.TestCase):
    def test_the_game_is_given_the_same_command_file_wherever_it_was_started(self):
        here = os.getcwd()
        with tempfile.TemporaryDirectory() as folder:
            os.chdir(folder)
            try:
                args = argparse.Namespace(dir="session", port=1, idle=1.0, moment="",
                                          sound=False, headless_game=True)
                with mock.patch.object(live.subprocess, "run") as ran, \
                        contextlib.redirect_stdout(io.StringIO()):
                    ran.return_value.returncode = 0
                    live.run(args)
                command = ran.call_args.args[0]
                named = command[command.index("--commands") + 1]
                self.assertTrue(os.path.isabs(named), named)
                self.assertTrue(os.path.samefile(
                    named, os.path.join("session", "commands.txt")))
            finally:
                os.chdir(here)


if __name__ == "__main__":
    unittest.main()
