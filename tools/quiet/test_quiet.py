"""Tests of the hidden launcher (#1178). No Godot: a small Python program stands in for the game.

    python tools/quiet/test_quiet.py

CI runs this on Linux, where only the choices are tested: the window station is Windows' own.
"""
import contextlib
import io
import os
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import godot as quiet  # noqa: E402

TOOL = os.path.abspath(quiet.__file__)


def on(system, **around):
    """As if on that system, with only these of our variables set."""
    kept = {name: value for name, value in os.environ.items() if name != "QUIET"}
    return mock.patch.multiple(quiet.os, name=system, environ={**kept, **around})


class ChoiceTest(unittest.TestCase):
    GAME = ["godot", "--path", ".", "scene.tscn"]

    def test_a_game_is_hidden_unless_it_is_asked_for(self):
        with on("nt"):
            self.assertTrue(quiet.hides())
            self.assertFalse(quiet.hides(show=True))
            self.assertEqual(self.GAME, quiet.command(self.GAME)[2:])
            self.assertEqual(self.GAME, quiet.command(self.GAME, show=True))
        with on("nt", QUIET="0"):
            self.assertEqual(self.GAME, quiet.command(self.GAME))

    def test_only_a_speed_measurement_waits_for_the_graphics_card(self):
        self.assertTrue(quiet.measures(["godot", "--path", ".", "res://tools/perf/tour.tscn", "--", "--seconds", "9"]))
        self.assertFalse(quiet.measures(["godot", "--path", ".", "res://scenes/main.tscn"]))
        self.assertFalse(quiet.measures(["godot", "res://tools/live/live.tscn", "--", "res://tools/perf/tour.tscn"]))

    def test_other_systems_start_godot_as_they_did(self):
        with on("posix"):
            self.assertEqual(self.GAME, quiet.command(self.GAME))

    def test_a_headless_run_has_nothing_to_hide(self):
        headless = ["godot", "--headless", "--path", "."]
        with on("nt"):
            self.assertEqual(headless, quiet.command(headless))
            # After the "--" it is the script's word, not Godot's.
            self.assertNotEqual(self.GAME + ["--", "--headless"],
                                quiet.command(self.GAME + ["--", "--headless"]))

    def test_a_game_that_cannot_be_hidden_is_not_shown_instead(self):
        with on("nt"), mock.patch.object(quiet, "Hidden", side_effect=OSError("no station")), \
                mock.patch.object(quiet.subprocess, "Popen") as shown:
            with self.assertRaises(SystemExit) as stopped:
                quiet.start(self.GAME)
            shown.assert_not_called()
            self.assertIn("QUIET=0", str(stopped.exception))
            quiet.start(self.GAME, show=True)
            shown.assert_called_once()

    def test_it_is_silent_with_vsync_off_and_only_a_game_on_the_real_clock_rests(self):
        self.assertEqual([quiet.NO_VSYNC] + quiet.REST + quiet.SILENT, quiet.flags_for(self.GAME))
        self.assertEqual([quiet.NO_VSYNC] + quiet.SILENT, quiet.flags_for(self.GAME + ["--write-movie", "a.avi"]))
        self.assertEqual([quiet.NO_VSYNC] + quiet.SILENT, quiet.flags_for(self.GAME + ["--fixed-fps", "30"]))
        self.assertEqual([], quiet.flags_for(["godot", "--headless"]))


@unittest.skipUnless(os.name == "nt", "window stations are Windows' own")
class HiddenTest(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.addCleanup(self.folder.cleanup)
        self.around = {name: value for name, value in os.environ.items() if name != "QUIET"}

    def game(self, code):
        """A stand-in game's command. It sees Godot's flags as words it can ignore."""
        path = os.path.join(self.folder.name, "game.py")
        with open(path, "w") as out:
            out.write("import ctypes, os, subprocess, sys, time\n" + code)
        # The launcher puts its flags straight after the program, where Python would refuse them, so
        # a batch file takes them.
        batch = os.path.join(self.folder.name, "game.bat")
        with open(batch, "w") as out:
            out.write('@"%s" "%s" %%*\n' % (sys.executable, path))
        return [batch, "a word", "--", "--mine"]

    def run_tool(self, code, **options):
        return subprocess.run([sys.executable, TOOL] + self.game(code), capture_output=True, text=True,
                              timeout=30, env=self.around, **options)

    def test_words_output_and_exit_code_come_through(self):
        done = self.run_tool("print(sys.argv[1:]); print('oh no', file=sys.stderr); sys.exit(7)")
        self.assertEqual(7, done.returncode)
        self.assertIn("'a word', '--', '--mine'", done.stdout)
        self.assertIn(quiet.NO_VSYNC, done.stdout)
        # Ours come first: Godot goes by the last, so a caller can name another sound driver.
        self.assertLess(done.stdout.index("'Dummy'"), done.stdout.index("'a word'"))
        self.assertIn("oh no", done.stderr)

    def test_it_is_on_another_station_and_cannot_hold_the_users_mouse(self):
        user = quiet._Windows()
        held = user.w.RECT()
        user.user.GetClipCursor(user.c.byref(held))
        before = (held.left, held.top, held.right, held.bottom)
        station = ("u = ctypes.WinDLL('user32'); u.GetProcessWindowStation.restype = ctypes.c_void_p\n"
                   "n = ctypes.create_unicode_buffer(256)\n"
                   "u.GetUserObjectInformationW(ctypes.c_void_p(u.GetProcessWindowStation()), 2, n, 512, None)\n"
                   "box = (ctypes.c_long * 4)(10, 10, 20, 20); u.ClipCursor(box)\n"
                   "print(n.value, flush=True); time.sleep(1)\n")
        game = subprocess.Popen([sys.executable, TOOL] + self.game(station), stdout=subprocess.PIPE,
                                text=True, env=self.around)
        name = game.stdout.readline().strip()
        user.user.GetClipCursor(user.c.byref(held))
        during = (held.left, held.top, held.right, held.bottom)
        game.communicate(timeout=30)
        self.assertTrue(name)
        self.assertNotEqual("WinSta0", name)
        self.assertNotEqual((10, 10, 20, 20), during)
        self.assertEqual(before[2:], during[2:])

    def test_the_game_and_any_it_started_stop_with_the_launcher(self):
        mark = os.path.join(self.folder.name, "alive.txt")
        ticking = ("inner = %r\n"
                   "subprocess.Popen([sys.executable, '-c', inner])\n"
                   "time.sleep(60)\n"
                   % ("import time\nwhile True:\n    open(%r, 'a').write('.')\n    time.sleep(0.05)" % mark))
        launcher = subprocess.Popen([sys.executable, TOOL] + self.game(ticking), env=self.around)
        until = time.time() + 20
        while not os.path.exists(mark) and time.time() < until:
            time.sleep(0.05)
        self.assertTrue(os.path.exists(mark), "the inner program never started")
        launcher.kill()
        launcher.wait()
        time.sleep(0.5)
        size = os.path.getsize(mark)
        time.sleep(0.5)
        self.assertEqual(size, os.path.getsize(mark))

    def left_open(self, code):
        '''A stand-in left open with --while, once it is up: (launcher, the file, what the game wrote).'''
        flag, wrote = (os.path.join(self.folder.name, name) for name in ("open.txt", "wrote.txt"))
        words = self.game("wrote = %r\n" % wrote + code)
        launcher = subprocess.Popen([sys.executable, TOOL, "--while", flag] + words, env=self.around,
                                    stdout=subprocess.PIPE, text=True)
        until = time.time() + 20
        while not (os.path.exists(flag) and os.path.exists(wrote)) and time.time() < until:
            time.sleep(0.05)
        self.assertTrue(os.path.exists(wrote), "the stand-in never started")
        return launcher, flag, wrote

    def test_one_left_open_that_closes_by_itself_leaves_what_it_started(self):
        # godot-ai's server may be serving other editors.
        inner = "import time\nfor _ in range(60):\n    open(%r, 'a').write('.')\n    time.sleep(0.05)"
        launcher, flag, wrote = self.left_open(
            "subprocess.Popen([sys.executable, '-c', %r %% wrote], stdin=subprocess.DEVNULL,\n"
            "                 stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)\ntime.sleep(1)\n" % inner)
        self.assertEqual(0, launcher.wait(timeout=30))
        self.assertFalse(os.path.exists(flag))
        size = os.path.getsize(wrote)
        time.sleep(0.5)
        self.assertGreater(os.path.getsize(wrote), size)
        launcher.communicate()

    def test_one_left_open_that_will_not_close_is_stopped(self):
        # A program with no window can't be asked, like an editor stuck on a question.
        with mock.patch.object(quiet, "PATIENCE", 0.5):
            flag = os.path.join(self.folder.name, "open.txt")
            game = quiet.Hidden(self.game("time.sleep(60)"), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            threading.Timer(1.0, lambda: os.remove(flag)).start()
            began = time.time()
            with contextlib.redirect_stdout(io.StringIO()) as said:
                quiet.stay_while(game, flag)
        self.assertLess(time.time() - began, 20)
        self.assertIn("was stopped", said.getvalue())

    def test_an_editor_is_asked_to_close_after_the_game_it_plays(self):
        # Like Godot's, this one won't close while its game is open.
        flag, up = (os.path.join(self.folder.name, name) for name in ("open.txt", "up.txt"))
        game = "import tkinter\nwindow = tkinter.Tk()\nwindow.update()\nopen(%r, 'w').close()\nwindow.mainloop()" % up
        editor = ("import subprocess, sys, tkinter\nwindow = tkinter.Tk()\n"
                  "game = subprocess.Popen([sys.executable, '-c', %r])\n"
                  "window.protocol('WM_DELETE_WINDOW', lambda: None if game.poll() is None else window.destroy())\n"
                  "window.mainloop()\nsys.exit(7)\n" % game)

        def close_once_up():
            until = time.time() + 20
            while not os.path.exists(up) and time.time() < until:
                time.sleep(0.05)
            os.remove(flag)

        with mock.patch.object(quiet, "PATIENCE", 5.0):
            hidden = quiet.Hidden([sys.executable, "-c", editor], plain=True,
                                  stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            threading.Thread(target=close_once_up).start()
            with contextlib.redirect_stdout(io.StringIO()) as said:
                self.assertEqual(7, quiet.stay_while(hidden, flag))
        self.assertTrue(os.path.exists(up), "the game never opened")
        self.assertEqual("", said.getvalue())

    def test_a_missing_godot_is_said_plainly(self):
        done = subprocess.run([sys.executable, TOOL, "C:/nowhere/godot.exe"], capture_output=True, text=True,
                              env=self.around)
        self.assertEqual(127, done.returncode)
        self.assertIn("no Godot at", done.stderr)


if __name__ == "__main__":
    unittest.main()
