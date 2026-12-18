"""Tests of the director tools, against made-up files and a stand-in Codex: no Godot, no
game, and never the real Codex.

    python tools/director/test_director.py

What matters here is the rules, not the words of anybody's screenplay: that a consultation is
always read-only and always the model we asked for, that it cannot call itself, that a failure is
told apart from an answer, and that a scene is quoted exactly as its author wrote it.
"""
import io
import json
import os
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(__file__))
import director  # noqa: E402
import visual_review  # noqa: E402


SCREENPLAY = """\
  A TEST SCREENPLAY

Some front matter nobody parses.
                                                                      1.

SCENE 1 -- THE FIRST ONE

EXT. A PLACE -- SUNSET

Something happens at the margin.

                                       SOMEBODY
                      A line of dialogue.
                                                                      2.

SCENE 2 -- SALT & EMBER

INT. ELSEWHERE -- NIGHT

It ends.

DEVELOPMENT NOTES -- NOT PART OF THE PLAYABLE SCRIPT

Do not resolve the lore.
"""


class Answer:
    """What subprocess.run gives back, as far as these tools care."""

    def __init__(self, returncode=0, stdout="", stderr=""):
        self.returncode, self.stdout, self.stderr = returncode, stdout, stderr


HEADER = "OpenAI Codex v0\nmodel: gpt-6.3-astra\nsandbox: read-only\nsession id: abc-123\n"


class StandInCodex:
    """Stands in for `codex exec`: records the command, writes the reply it was told to."""

    def __init__(self, reply="It reads well.", header=HEADER, returncode=0):
        self.reply, self.header, self.returncode = reply, header, returncode
        self.command, self.stdin, self.env, self.kept = None, None, None, {}

    def __call__(self, command, **kept):
        self.command, self.stdin, self.env = command, kept.get("input"), kept.get("env")
        self.kept = kept
        if self.reply is not None:
            where = command[command.index("-o") + 1]
            with open(where, "w", encoding="utf-8") as handle:
                handle.write(self.reply)
        return Answer(self.returncode, self.header)


def ask(stand_in, extra=None, job="ask", tmp=None):
    """Run one consultation against a stand-in, returning (exit code, what it printed)."""
    brief = os.path.join(tmp, "brief.md")
    with open(brief, "w", encoding="utf-8") as handle:
        handle.write("Look at this.")
    argv = [job] + (["abc-123"] if job == "followup" else []) + ["--brief", brief]
    said = io.StringIO()
    with mock.patch.object(visual_review, "REVIEWS", os.path.join(tmp, "reviews")), \
            mock.patch.object(visual_review, "find_codex", return_value="codex.exe"), \
            mock.patch.object(subprocess, "run", stand_in), \
            mock.patch.dict(os.environ, {visual_review.GUARD: ""}, clear=False), \
            mock.patch.object(sys, "stdout", said), mock.patch.object(sys, "stderr", said):
        code = visual_review.main(argv + (extra or []))
    return code, said.getvalue()


class ConsultationIsSafe(unittest.TestCase):
    """The rules that keep a critic a critic."""

    def test_it_never_runs_with_adams_own_codex_config(self):
        # That config is danger-full-access and loads a paid MCP server.
        stand_in = StandInCodex()
        with tempfile.TemporaryDirectory() as tmp:
            self.assertEqual(ask(stand_in, tmp=tmp)[0], visual_review.OK)
        self.assertIn("--ignore-user-config", stand_in.command)

    def test_it_is_always_read_only(self):
        stand_in = StandInCodex()
        with tempfile.TemporaryDirectory() as tmp:
            ask(stand_in, tmp=tmp)
        where = stand_in.command.index("-s")
        self.assertEqual(stand_in.command[where + 1], "read-only")

    def test_it_asks_for_the_model_we_pinned(self):
        stand_in = StandInCodex()
        with tempfile.TemporaryDirectory() as tmp:
            ask(stand_in, tmp=tmp)
        where = stand_in.command.index("-m")
        self.assertEqual(stand_in.command[where + 1], visual_review.MODEL)

    def test_an_answer_from_another_model_is_refused(self):
        # A quietly substituted model is a quietly different critic.
        stand_in = StandInCodex(header="model: gpt-6-luna\nsession id: x\n")
        with tempfile.TemporaryDirectory() as tmp:
            code, said = ask(stand_in, tmp=tmp)
        self.assertEqual(code, visual_review.WRONG_MODEL)
        self.assertIn("gpt-6-luna", said)

    def test_the_pipes_are_read_as_utf_8_whatever_the_machine_prefers(self):
        # text=True alone decodes with the system encoding. On CP1252 a critique's curly
        # quotes and em dashes come back mangled, or raise and lose a consultation that
        # actually worked.
        stand_in = StandInCodex()
        with tempfile.TemporaryDirectory() as tmp:
            ask(stand_in, tmp=tmp)
        self.assertEqual(stand_in.kept.get("encoding"), "utf-8")

    def test_a_sandbox_that_is_not_read_only_is_refused(self):
        stand_in = StandInCodex(header="model: gpt-6.3-astra\nsandbox: danger-full-access\n")
        with tempfile.TemporaryDirectory() as tmp:
            code, said = ask(stand_in, tmp=tmp)
        self.assertEqual(code, visual_review.WRONG_MODEL)
        self.assertIn("not read-only", said)

    def test_a_header_we_could_not_read_is_not_recorded_as_confirmed(self):
        # A missing header is not a header that said yes.
        stand_in = StandInCodex(header="no header at all\n")
        with tempfile.TemporaryDirectory() as tmp:
            code, said = ask(stand_in, tmp=tmp)
            reviews = os.path.join(tmp, "reviews")
            with open(os.path.join(reviews, os.listdir(reviews)[0], "review.json"),
                      encoding="utf-8") as handle:
                record = json.load(handle)
        self.assertEqual(code, visual_review.OK)
        self.assertFalse(record["model_confirmed"])
        self.assertIn("UNCONFIRMED", said)

    def test_a_review_cannot_start_a_review(self):
        with tempfile.TemporaryDirectory() as tmp:
            brief = os.path.join(tmp, "b.md")
            open(brief, "w").close()
            said = io.StringIO()
            with mock.patch.dict(os.environ, {visual_review.GUARD: "1"}), \
                    mock.patch.object(sys, "stderr", said):
                code = visual_review.main(["ask", "--brief", brief])
        self.assertEqual(code, visual_review.RECURSION)

    def test_the_guard_is_set_for_the_child(self):
        stand_in = StandInCodex()
        with tempfile.TemporaryDirectory() as tmp:
            ask(stand_in, tmp=tmp)
        self.assertEqual(stand_in.env[visual_review.GUARD], "1")


class FailureIsNotAnAnswer(unittest.TestCase):
    """Each way of not getting a critique is told apart from getting one."""

    def test_a_failing_codex_is_not_a_reply(self):
        stand_in = StandInCodex(returncode=1)
        with tempfile.TemporaryDirectory() as tmp:
            code, _ = ask(stand_in, tmp=tmp)
        self.assertEqual(code, visual_review.FAILED)

    def test_exiting_well_but_writing_nothing_is_not_a_reply(self):
        stand_in = StandInCodex(reply=None)
        with tempfile.TemporaryDirectory() as tmp:
            code, said = ask(stand_in, tmp=tmp)
        self.assertEqual(code, visual_review.NO_REPLY)
        self.assertIn("wrote no reply", said)

    def test_a_second_consultation_cannot_print_the_first_ones_critique(self):
        # Two consultations in the same second, under the same label, once shared a packet
        # folder: the second found the first's reply.txt and printed it as its own answer.
        frozen = "20261218-221023"
        with tempfile.TemporaryDirectory() as tmp:
            stamp = mock.Mock()
            stamp.strftime.return_value = frozen
            stamp.isoformat.return_value = "2026-12-18T22:10:23"
            with mock.patch.object(visual_review.datetime, "datetime") as clock:
                clock.now.return_value = stamp
                first = StandInCodex(reply="The first critique.")
                code, _ = ask(first, tmp=tmp)
                self.assertEqual(code, visual_review.OK)
                second = StandInCodex(reply=None)       # answers, but writes nothing
                code, said = ask(second, tmp=tmp)
        self.assertEqual(code, visual_review.NO_REPLY)
        self.assertNotIn("The first critique.", said)

    def test_each_consultation_gets_a_folder_of_its_own(self):
        with tempfile.TemporaryDirectory() as tmp:
            with mock.patch.object(visual_review, "REVIEWS", tmp):
                self.assertNotEqual(visual_review.packet("same"), visual_review.packet("same"))

    def test_a_timeout_says_so_and_keeps_nothing(self):
        def times_out(command, **kept):
            raise subprocess.TimeoutExpired(command, 1)

        with tempfile.TemporaryDirectory() as tmp:
            code, said = ask(times_out, tmp=tmp)
        self.assertEqual(code, visual_review.TIMED_OUT)
        self.assertIn("did not answer", said)

    def test_a_missing_image_is_refused_before_codex_is_called(self):
        stand_in = StandInCodex()
        with tempfile.TemporaryDirectory() as tmp:
            code, _ = ask(stand_in, extra=["--image", os.path.join(tmp, "gone.png")], tmp=tmp)
        self.assertEqual(code, visual_review.NO_REPLY)
        self.assertIsNone(stand_in.command)


class TheConversationContinues(unittest.TestCase):

    def test_a_followup_resumes_the_same_session(self):
        stand_in = StandInCodex()
        with tempfile.TemporaryDirectory() as tmp:
            code, _ = ask(stand_in, job="followup", tmp=tmp)
        self.assertEqual(code, visual_review.OK)
        self.assertEqual(stand_in.command[-2:], ["resume", "abc-123"])

    def test_a_followup_leaves_out_the_flag_codex_refuses_on_a_resume(self):
        # Codex: "--subagents and --no-subagents require a fresh local exec prompt".
        stand_in = StandInCodex()
        with tempfile.TemporaryDirectory() as tmp:
            ask(stand_in, job="followup", tmp=tmp)
        self.assertNotIn("--no-subagents", stand_in.command)

    def test_a_fresh_ask_still_turns_subagents_off(self):
        stand_in = StandInCodex()
        with tempfile.TemporaryDirectory() as tmp:
            ask(stand_in, tmp=tmp)
        self.assertIn("--no-subagents", stand_in.command)

    def test_an_image_on_a_followup_cannot_swallow_the_session_id(self):
        # `-i` takes a list: anything positional after it is read as another filename, so the
        # images must never be the last option before `resume <id>`.
        stand_in = StandInCodex()
        with tempfile.TemporaryDirectory() as tmp:
            frame = os.path.join(tmp, "after.png")
            open(frame, "w").close()
            code, _ = ask(stand_in, extra=["--image", frame], job="followup", tmp=tmp)
        self.assertEqual(code, visual_review.OK)
        after_image = stand_in.command[stand_in.command.index("-i") + 2]
        self.assertTrue(after_image.startswith("-"), f"{after_image} would be read as an image")
        self.assertEqual(stand_in.command[-2:], ["resume", "abc-123"])

    def test_an_ask_does_not_resume_anything(self):
        stand_in = StandInCodex()
        with tempfile.TemporaryDirectory() as tmp:
            ask(stand_in, tmp=tmp)
        self.assertNotIn("resume", stand_in.command)

    def test_the_session_is_recorded_so_it_can_be_continued_later(self):
        stand_in = StandInCodex()
        with tempfile.TemporaryDirectory() as tmp:
            ask(stand_in, tmp=tmp)
            reviews = os.path.join(tmp, "reviews")
            kept = os.listdir(reviews)[0]
            with open(os.path.join(reviews, kept, "review.json"), encoding="utf-8") as handle:
                record = json.load(handle)
        self.assertEqual(record["session"], "abc-123")
        self.assertEqual(record["model"], visual_review.MODEL)


class FindingCodex(unittest.TestCase):

    def test_the_override_wins(self):
        with tempfile.NamedTemporaryFile(suffix=".exe", delete=False) as handle:
            pretend = handle.name
        try:
            with mock.patch.dict(os.environ, {"SALT_EMBER_CODEX_EXE": pretend}):
                self.assertEqual(visual_review.find_codex(), pretend)
        finally:
            os.unlink(pretend)

    def test_an_override_that_is_not_there_says_so_rather_than_falling_back(self):
        with mock.patch.dict(os.environ, {"SALT_EMBER_CODEX_EXE": "/nowhere/codex.exe"}):
            with self.assertRaises(visual_review.Unavailable) as caught:
                visual_review.find_codex()
        self.assertIn("isn't there", str(caught.exception))

    def test_it_reads_the_path_codex_records_for_itself(self):
        # The Store app's folder carries its version, and that version changes.
        with tempfile.TemporaryDirectory() as tmp:
            binary = os.path.join(tmp, "codex.exe")
            open(binary, "w").close()
            with open(os.path.join(tmp, "config.toml"), "w", encoding="utf-8") as handle:
                handle.write(f"[a.b.env]\nCODEX_CLI_PATH = '{binary}'\n")
            with mock.patch.dict(os.environ, {"CODEX_HOME": tmp}, clear=False), \
                    mock.patch.dict(os.environ, {"SALT_EMBER_CODEX_EXE": ""}):
                os.environ.pop("SALT_EMBER_CODEX_EXE", None)
                self.assertEqual(visual_review.find_codex(), binary)

    def test_a_stale_recorded_path_names_the_cure(self):
        with tempfile.TemporaryDirectory() as tmp:
            with open(os.path.join(tmp, "config.toml"), "w", encoding="utf-8") as handle:
                handle.write("CODEX_CLI_PATH = '/gone/codex.exe'\n")
            with mock.patch.dict(os.environ, {"CODEX_HOME": tmp}, clear=False):
                os.environ.pop("SALT_EMBER_CODEX_EXE", None)
                with self.assertRaises(visual_review.Unavailable) as caught:
                    visual_review.find_codex()
        self.assertIn("Open the Codex app", str(caught.exception))

    def test_models_are_read_from_the_slug_codex_writes(self):
        with tempfile.TemporaryDirectory() as tmp:
            with open(os.path.join(tmp, "models_cache.json"), "w", encoding="utf-8") as handle:
                json.dump({"models": [{"slug": "gpt-6.3-astra"}, {"slug": "other"}]}, handle)
            with mock.patch.dict(os.environ, {"CODEX_HOME": tmp}):
                self.assertEqual(visual_review.known_models(), ["gpt-6.3-astra"])


class ReadingTheScreenplay(unittest.TestCase):

    def setUp(self):
        self.lines = SCREENPLAY.splitlines()

    def test_every_scene_is_found_with_a_usable_id(self):
        found = director.scenes_in(self.lines)
        self.assertEqual([scene["number"] for scene in found], [1, 2])
        self.assertEqual(found[0]["id"], "scene-01-the-first-one")

    def test_a_title_with_punctuation_still_makes_an_id(self):
        self.assertEqual(director.scenes_in(self.lines)[1]["id"], "scene-02-salt-ember")

    def test_the_development_notes_are_not_part_of_a_scene(self):
        # The author says so on the page, and a director reading scene 2 should not get them.
        last = director.scenes_in(self.lines)[-1]
        quoted = "\n".join(self.lines[last["start"]:last["end"]])
        self.assertNotIn("Do not resolve the lore", quoted)

    def test_page_numbers_left_by_the_page_breaks_are_dropped(self):
        self.assertNotIn("1.", [line.strip() for line in director.tidy(self.lines)])

    def test_a_scene_is_quoted_exactly_as_written(self):
        # Screenplay layout carries meaning: who speaks, and what is action.
        first = director.scenes_in(self.lines)[0]
        quoted = director.tidy(self.lines[first["start"]:first["end"]])
        self.assertIn("                                       SOMEBODY", quoted)
        self.assertIn("Something happens at the margin.", quoted)

    def test_a_screenplay_with_no_scenes_is_not_a_crash(self):
        self.assertEqual(director.scenes_in(["nothing here"]), [])


class ReadingTheFilm(unittest.TestCase):

    def film(self, text):
        handle = tempfile.NamedTemporaryFile("w", suffix=".dlg", delete=False, encoding="utf-8")
        handle.write(text)
        handle.close()
        return handle.name

    def test_each_section_is_paired_with_its_own_camera(self):
        path = self.film("~ one\n@shot alpha cut\n~ two\n@shot beta cut\n")
        said = io.StringIO()
        try:
            with mock.patch.object(sys, "stdout", said):
                director.show_shots(mock.Mock(dlg=path))
        finally:
            os.unlink(path)
        self.assertIn("one", said.getvalue())
        self.assertRegex(said.getvalue(), r"one\s+alpha")
        self.assertRegex(said.getvalue(), r"two\s+beta")

    def test_a_section_that_keeps_the_shot_before_it_is_said_to(self):
        path = self.film("~ one\n@shot alpha cut\n~ two\n@gaze player ahead 0.5\n")
        said = io.StringIO()
        try:
            with mock.patch.object(sys, "stdout", said):
                director.show_shots(mock.Mock(dlg=path))
        finally:
            os.unlink(path)
        self.assertRegex(said.getvalue(), r"two\s+\(keeps the shot before it\)")


class KeepingAlternatives(unittest.TestCase):
    """An experiment you can come back to, told apart from a change to the game."""

    def test_an_alternative_can_be_kept_and_read_back(self):
        with tempfile.TemporaryDirectory() as tmp:
            with mock.patch.dict(os.environ, {"SALT_EMBER_DIRECTOR_DIR": tmp}):
                director.alt_save(mock.Mock(shot="twin_seat_wide", note="fov 36",
                                            values='{"fov": 36}'))
                said = io.StringIO()
                with mock.patch.object(sys, "stdout", said):
                    director.alt_list(mock.Mock(shot="twin_seat_wide"))
        self.assertIn("fov 36", said.getvalue())

    def test_restoring_one_names_the_shot_it_belongs_to(self):
        with tempfile.TemporaryDirectory() as tmp:
            with mock.patch.dict(os.environ, {"SALT_EMBER_DIRECTOR_DIR": tmp}):
                director.alt_save(mock.Mock(shot="twin_seat_wide", note="", values='{"fov": 36}'))
                said = io.StringIO()
                with mock.patch.object(sys, "stdout", said):
                    director.alt_show(mock.Mock(shot="twin_seat_wide", index=1))
        printed = said.getvalue()
        self.assertTrue(printed.startswith("camera "))
        self.assertEqual(json.loads(printed[len("camera "):]),
                         {"fov": 36, "shot": "twin_seat_wide"})

    def test_asking_for_an_alternative_that_was_never_kept_is_refused(self):
        with tempfile.TemporaryDirectory() as tmp:
            with mock.patch.dict(os.environ, {"SALT_EMBER_DIRECTOR_DIR": tmp}):
                director.alt_save(mock.Mock(shot="a", note="", values="{}"))
                with mock.patch.object(sys, "stderr", io.StringIO()):
                    self.assertEqual(director.alt_show(mock.Mock(shot="a", index=4)), 1)


if __name__ == "__main__":
    unittest.main(verbosity=2)
