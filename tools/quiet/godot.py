"""Runs Godot where nobody sees or hears it (#1178, #1202): its window never shows, comes to the front or
takes the mouse, and its sound never reaches the speakers.

    py tools/quiet/godot.py --path . -s res://tools/capture/capture.gd -- --scene ... --out ...
    py tools/quiet/godot.py --show --path . res://scenes/prototype/galley.tscn

Everything after our own options is Godot's. The other one is for a Godot that is left open, like
godot-ai's editor (tools/godot_ai/open_editor.sh): --while FILE writes its process id in FILE, and
asks it to close once somebody deletes FILE. A first word that isn't an option names another Godot
(GODOT does too). What Godot prints and its exit code come straight through. QUIET=0 shows the window
for every tool that starts Godot this way.

How: on Windows the game gets a window station of its own, which is a desktop with no screen, mouse
or keyboard. The graphics card draws as usual, so pictures and films come out the same. A hidden
desktop on the user's own station is not enough: a game that captures the mouse still traps theirs.
With no screen there is no refresh to wait for, so vsync has to be off (with it on, a game drew two
frames a second). So don't time frames in here: measure speed with --show.

Its sound goes to Godot's Dummy driver, which mixes it all and plays none of it, so a film (--write-movie)
or a recording made in the game still has it. To hear a hidden game, pass Godot --audio-driver WASAPI.

The game is stopped when whatever started it stops, however that ends, so none is left running unseen.
Other systems start Godot as they always did.
"""
import os
import subprocess
import sys
import time

GODOT = "C:/Godot/godot_console.exe"
# A game that starts another one (live.gd) reads what to pass on from here.
FLAGS_VARIABLE = "QUIET_GODOT_FLAGS"
NO_VSYNC = "--disable-vsync"
# Milliseconds rested each frame, so a game nobody sees doesn't draw flat out. Not --max-fps: the
# saved settings replace that as the game starts, and saving them would keep ours as the player's.
REST = ["--frame-delay", "10"]
# Not a volume or a mute: those would silence recordings too, and could be saved as the player's.
SILENT = ["--audio-driver", "Dummy"]
# Seconds a Godot asked to close has to do it: nobody can see it to answer a question it asks.
PATIENCE = 30.0
# For the games a closing editor was playing.
GAME_PATIENCE = 10.0


def hides(show=False):
    return os.name == "nt" and not show and os.environ.get("QUIET", "1") != "0"


def engine_words(command):
    """Godot's own arguments: the ones before a lone "--"."""
    return command[1:command.index("--")] if "--" in command else command[1:]


def flags_for(command):
    """What a hidden Godot needs besides its own arguments. They go first, so its own win."""
    words = engine_words(command)
    if "--headless" in words:
        return []
    # These step their own clock, as fast as they can draw.
    if "--fixed-fps" in words or "--write-movie" in words:
        return [NO_VSYNC] + SILENT
    return [NO_VSYNC] + REST + SILENT


def command(words, show=False):
    """The command that runs these words (Godot first) hidden, for subprocess.run and the like."""
    if not hides(show) or "--headless" in engine_words(words):
        return list(words)
    return [sys.executable, os.path.abspath(__file__)] + list(words)


def start(words, show=False, **options):
    """Popen for a Godot, hidden. The options are Popen's cwd, stdout and stderr."""
    if hides(show):
        try:
            return Hidden(words, **options)
        except FileNotFoundError:
            raise
        except OSError as why:
            # Never shown instead: a window in the user's way is theirs to choose.
            sys.exit("quiet: can't hide the game, so it wasn't started (%s). QUIET=0 shows its window." % why)
    return subprocess.Popen(words, **options)


class Hidden:
    """A process on a window station of its own. Has Popen's pid, poll, wait, kill and returncode."""

    def __init__(self, words, cwd=None, stdout=None, stderr=None, plain=False):
        import _winapi
        import msvcrt
        self.returncode = None
        self._api = api = _Windows()
        self._desktop, self._place = api.desktop()
        self._job = api.job()
        if not plain:
            words = [words[0]] + flags_for(words) + list(words[1:])
        mine = _winapi.GetCurrentProcess()

        def lent(stream, fallback):
            """A copy of the stream's handle that the game may inherit."""
            if stream == subprocess.DEVNULL:
                stream = fallback = None
            try:
                at = stream if isinstance(stream, int) else (stream or fallback).fileno()
                handle = msvcrt.get_osfhandle(at)
            except (AttributeError, OSError, ValueError):
                with open(os.devnull, "r+b") as nowhere:
                    return copy(msvcrt.get_osfhandle(nowhere.fileno()))
            return copy(handle)

        def copy(handle):
            return _winapi.DuplicateHandle(mine, handle, mine, 0, True, _winapi.DUPLICATE_SAME_ACCESS)

        for stream in (sys.stdout, sys.stderr):
            if stream:
                stream.flush()
        handles = []
        try:
            with open(os.devnull, "rb") as nothing:
                handles.append(lent(nothing, None))
            handles.append(lent(stdout, sys.__stdout__))
            handles.append(lent(stdout if stderr == subprocess.STDOUT else stderr,
                                sys.__stdout__ if stderr == subprocess.STDOUT else sys.__stderr__))
            around = dict(os.environ)
            # Without SILENT: live.gd chooses that itself, for its --sound.
            around[FLAGS_VARIABLE] = " ".join([NO_VSYNC] + REST)
            self._process, self.pid = api.create(words, cwd, around, self._place, handles, self._job)
        finally:
            for handle in handles:
                _winapi.CloseHandle(handle)

    def poll(self):
        if self.returncode is None:
            self.returncode = self._api.ended(self._process, 0)
        return self.returncode

    def wait(self, timeout=None):
        until = None if timeout is None else time.monotonic() + timeout
        while self.returncode is None:
            # Short waits, so Ctrl+C is heard.
            self.returncode = self._api.ended(self._process, 100)
            if self.returncode is None and until is not None and time.monotonic() > until:
                raise subprocess.TimeoutExpired("godot", timeout)
        return self.returncode

    def ask_to_close(self):
        """As its close button would, once any game it is playing has closed: an editor asks about that first."""
        asked = [pid for pid in self._api.members(self._job) if pid != self.pid and self._ask(pid)]
        until = time.monotonic() + GAME_PATIENCE
        while asked and time.monotonic() < until:
            time.sleep(0.25)
            left = self._api.members(self._job)
            asked = [pid for pid in asked if pid in left]
        # The editor needs a moment to notice.
        time.sleep(1.0)
        self._ask(self.pid)

    def _ask(self, pid):
        """Whether it had a window to ask. Windows only passes this on from a hidden station."""
        nowhere = {"stdout": subprocess.DEVNULL, "stderr": subprocess.DEVNULL}
        return Hidden(["taskkill", "/PID", str(pid)], plain=True, **nowhere).wait() == 0

    def let_go(self):
        """Leaves running what the game started, now that it has closed by itself."""
        self._api.limit(self._job, 0)

    def kill(self):
        """Stops the game, and any it started."""
        self._api.stop(self._job)


class _Windows:
    """The Windows calls, which subprocess has no way to ask for."""

    def __init__(self):
        import ctypes
        from ctypes import wintypes as w
        self.c, self.w = ctypes, w
        self.user = ctypes.WinDLL("user32", use_last_error=True)
        self.kernel = ctypes.WinDLL("kernel32", use_last_error=True)
        pointer = ctypes.c_void_p

        class Startup(ctypes.Structure):
            _fields_ = [("cb", w.DWORD), ("reserved", w.LPWSTR), ("desktop", w.LPWSTR), ("title", w.LPWSTR),
                        ("x", w.DWORD), ("y", w.DWORD), ("width", w.DWORD), ("height", w.DWORD),
                        ("columns", w.DWORD), ("rows", w.DWORD), ("fill", w.DWORD), ("flags", w.DWORD),
                        ("show", w.WORD), ("extra", w.WORD), ("extra_at", pointer),
                        ("stdin", w.HANDLE), ("stdout", w.HANDLE), ("stderr", w.HANDLE)]

        class Started(ctypes.Structure):
            _fields_ = [("process", w.HANDLE), ("thread", w.HANDLE), ("pid", w.DWORD), ("tid", w.DWORD)]

        class Limits(ctypes.Structure):
            _fields_ = [("process_time", w.LARGE_INTEGER), ("job_time", w.LARGE_INTEGER), ("flags", w.DWORD),
                        ("least", ctypes.c_size_t), ("most", ctypes.c_size_t), ("processes", w.DWORD),
                        ("affinity", ctypes.c_size_t), ("priority", w.DWORD), ("scheduling", w.DWORD),
                        ("io", ctypes.c_ulonglong * 6), ("process_memory", ctypes.c_size_t),
                        ("job_memory", ctypes.c_size_t), ("process_peak", ctypes.c_size_t),
                        ("job_peak", ctypes.c_size_t)]

        self.Startup, self.Started, self.Limits = Startup, Started, Limits
        for call, gives, takes in [
                (self.user.GetProcessWindowStation, w.HANDLE, []),
                (self.user.SetProcessWindowStation, w.BOOL, [w.HANDLE]),
                (self.user.CreateWindowStationW, w.HANDLE, [w.LPCWSTR, w.DWORD, w.DWORD, pointer]),
                (self.user.CreateDesktopW, w.HANDLE, [w.LPCWSTR, w.LPCWSTR, pointer, w.DWORD, w.DWORD, pointer]),
                (self.user.GetUserObjectInformationW, w.BOOL, [w.HANDLE, ctypes.c_int, pointer, w.DWORD, pointer]),
                (self.kernel.CreateJobObjectW, w.HANDLE, [pointer, w.LPCWSTR]),
                (self.kernel.SetInformationJobObject, w.BOOL, [w.HANDLE, ctypes.c_int, pointer, w.DWORD]),
                (self.kernel.QueryInformationJobObject, w.BOOL, [w.HANDLE, ctypes.c_int, pointer, w.DWORD, pointer]),
                (self.kernel.AssignProcessToJobObject, w.BOOL, [w.HANDLE, w.HANDLE]),
                (self.kernel.TerminateJobObject, w.BOOL, [w.HANDLE, w.UINT]),
                (self.kernel.TerminateProcess, w.BOOL, [w.HANDLE, w.UINT]),
                (self.kernel.CreateProcessW, w.BOOL, [w.LPCWSTR, w.LPWSTR, pointer, pointer, w.BOOL, w.DWORD,
                                                     pointer, w.LPCWSTR, pointer, pointer]),
                (self.kernel.ResumeThread, w.DWORD, [w.HANDLE]),
                (self.kernel.CloseHandle, w.BOOL, [w.HANDLE]),
                (self.kernel.WaitForSingleObject, w.DWORD, [w.HANDLE, w.DWORD]),
                (self.kernel.GetExitCodeProcess, w.BOOL, [w.HANDLE, pointer])]:
            call.restype, call.argtypes = gives, takes

    def _need(self, worked):
        if not worked:
            raise self.c.WinError(self.c.get_last_error())
        return worked

    def desktop(self):
        """A new desktop on a station of our own, and its name as CreateProcess wants it."""
        everything = 0x10000000  # GENERIC_ALL
        home = self.user.GetProcessWindowStation()
        # With no name, Windows gives every caller in this login the same one, never the user's.
        station = self._need(self.user.CreateWindowStationW(None, 0, everything, None))
        named = self.c.create_unicode_buffer(256)
        self._need(self.user.GetUserObjectInformationW(station, 2, named, self.c.sizeof(named), None))
        name = "SaltAndEmber-%d-%d" % (os.getpid(), id(self))
        # A desktop is made on the station this process is on, so step over and back.
        self._need(self.user.SetProcessWindowStation(station))
        try:
            desktop = self._need(self.user.CreateDesktopW(name, None, None, 0, everything, None))
        finally:
            self.user.SetProcessWindowStation(home)
        return desktop, "%s\\%s" % (named.value, name)

    def job(self):
        """A group that Windows stops, all of it, once this process is gone."""
        job = self._need(self.kernel.CreateJobObjectW(None, None))
        self.limit(job, 0x2000)  # JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE
        return job

    def limit(self, job, flags):
        limits = self.Limits()
        limits.flags = flags
        self._need(self.kernel.SetInformationJobObject(job, 9, self.c.byref(limits), self.c.sizeof(limits)))

    def members(self, job):
        """The process ids in the group."""
        room = 1024

        class Listed(self.c.Structure):
            _fields_ = [("assigned", self.w.DWORD), ("count", self.w.DWORD), ("ids", self.c.c_size_t * room)]

        listed = Listed()
        self._need(self.kernel.QueryInformationJobObject(job, 3, self.c.byref(listed), self.c.sizeof(listed), None))
        return list(listed.ids[:listed.count])

    def create(self, words, cwd, around, place, handles, job):
        startup, started = self.Startup(), self.Started()
        startup.cb = self.c.sizeof(startup)
        startup.desktop = place
        startup.flags = 0x100  # STARTF_USESTDHANDLES
        startup.stdin, startup.stdout, startup.stderr = handles
        line = self.c.create_unicode_buffer(subprocess.list2cmdline(words))
        block = self.c.create_unicode_buffer(
            "".join("%s=%s\0" % each for each in sorted(around.items(), key=lambda each: each[0].upper())) + "\0")
        # CREATE_SUSPENDED (so it is in the job before it can start anything), CREATE_UNICODE_ENVIRONMENT
        self._need(self.kernel.CreateProcessW(None, line, None, None, True, 0x4 | 0x400, block, cwd,
                                              self.c.byref(startup), self.c.byref(started)))
        try:
            self._need(self.kernel.AssignProcessToJobObject(job, started.process))
        except OSError:
            self.kernel.TerminateProcess(started.process, 1)
            raise
        self.kernel.ResumeThread(started.thread)
        self.kernel.CloseHandle(started.thread)
        return started.process, started.pid

    def ended(self, process, milliseconds):
        """The exit code, or None while it runs."""
        if self.kernel.WaitForSingleObject(process, milliseconds) != 0:
            return None
        code = self.w.DWORD()
        self._need(self.kernel.GetExitCodeProcess(process, self.c.byref(code)))
        return code.value

    def stop(self, job):
        self.kernel.TerminateJobObject(job, 1)


def stay_while(game, path):
    """Keeps the game open while the file at path is there, then has it close. Returns its exit code."""
    with open(path, "w") as out:
        out.write(str(game.pid))
    while game.poll() is None and os.path.exists(path):
        time.sleep(0.25)
    if game.poll() is None:
        game.ask_to_close()
        try:
            game.wait(PATIENCE)
        except subprocess.TimeoutExpired:
            print("quiet: it didn't close when asked, so it was stopped", flush=True)
            game.kill()
            return game.wait()
    game.let_go()
    if os.path.exists(path):
        os.remove(path)
    return game.returncode


def measures(words):
    """Whether this times the game, which another job on the graphics card would spoil."""
    return any("tools/perf/" in word.replace("\\", "/") for word in engine_words(words))


def main(words):
    show = bool(words) and words[0] == "--show"
    if show:
        words = words[1:]
    path = None
    if words[:1] == ["--while"]:
        path, words = words[1], words[2:]
        if not hides(show):
            sys.exit("quiet: --while is for a hidden Godot; a visible one is closed by hand")
    if not words:
        print(__doc__)
        return 2
    if words[0].startswith("-") or words[0].startswith("res://"):
        words = [os.environ.get("GODOT", GODOT)] + words
    if not measures(words):
        return play(words, show, path)
    sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "turn"))
    import turn
    try:
        with turn.take("measuring the speed", queue=turn.CARD, firm=True):
            return play(words, show, path)
    except turn.Late as late:
        print("quiet: not measured: %s" % late, file=sys.stderr)
        return 1


def play(words, show, path):
    try:
        game = start(words, show)
    except FileNotFoundError:
        print("quiet: there is no Godot at %s" % words[0], file=sys.stderr)
        return 127
    try:
        return stay_while(game, path) if path else game.wait()
    except KeyboardInterrupt:
        game.kill()
        return 130


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
