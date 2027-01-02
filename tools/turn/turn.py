"""Heavy jobs take turns, so they don't all crawl at once.

    py tools/turn/turn.py -- C:/Godot/godot_console.exe --headless --path . --import
    py tools/turn/turn.py --card -- COMMAND     # the graphics card's turn instead
    py tools/turn/turn.py status                # whose turn it is, for each

An import, or a test run split over several Godots, uses most of the computer.
Three at once each took many times longer than one. So each waits here until
the one before it has finished, in any worktree of this repo. `art.py import`
and `run_tests.sh` do this by themselves. A quick run of one suite uses about
one core, and doesn't wait.

The graphics card has a turn of its own (CARD): Kimodo fills nearly all of it, and
filming or measuring beside another job is slow, or measures the wrong thing. Those tools
take it by themselves. It doesn't wait for an import, nor an import for it. A live game,
the editor and a screenshot take neither turn. Never ask for one turn while holding the
other: two jobs could then wait for each other.

Waiting can outlast the time limit on a command: run it in the background.

The turn is a lock the system drops when this process ends, however it ends,
so a crash never leaves the others waiting. On Windows the job stops with it;
elsewhere the job keeps the turn until it ends. TURN=0 goes straight ahead, and so
does CI, where each machine has one job. After PATIENCE it goes ahead anyway.
"""
import contextlib
import json
import os
import subprocess
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
NAME = "heavy-job"
CARD = "graphics-card"
# What says, to this process and all it starts, that it has the turn already.
HELD = "TURN_HELD"
HOLDS = {NAME: HELD, CARD: "CARD_TURN_HELD"}
PATIENCE = 45 * 60.0
# Seconds between tries, and between reminders that it is still waiting.
TRY_EVERY = 1.0
SAY_EVERY = 60.0
# The open lock file of each turn this process has.
_locks = {}


class Late(Exception):
    """The turn never came, for a job that is no use without it."""


def place():
    """Where every worktree of this repo looks for the lock."""
    try:
        common = subprocess.run(["git", "rev-parse", "--git-common-dir"], cwd=HERE,
                                capture_output=True, text=True, check=True).stdout.strip()
        return os.path.abspath(os.path.join(HERE, common))
    except (OSError, subprocess.CalledProcessError):
        return tempfile.gettempdir()


def waits(queue=NAME):
    """Whether jobs here take turns. Not inside one that already has its turn."""
    return not (os.environ.get(HOLDS[queue]) or os.environ.get("CI") or os.environ.get("TURN") == "0")


def _say(words):
    print("turn: " + words, file=sys.stderr, flush=True)


def _try(handle):
    try:
        if os.name == "nt":
            import msvcrt
            handle.seek(0)
            msvcrt.locking(handle.fileno(), msvcrt.LK_NBLCK, 1)
        else:
            import fcntl
            fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)
        return True
    except OSError:
        return False


def holder(where, queue=NAME):
    """Who has the turn, in words."""
    try:
        with open(os.path.join(where, queue + ".json"), encoding="utf-8") as told:
            who = json.load(told)
        return "%s in %s, for %d min" % (who["what"], who["folder"],
                                         (time.time() - who["since"]) / 60)
    except (OSError, ValueError, KeyError, TypeError):
        return "another job"


@contextlib.contextmanager
def take(what, patience=PATIENCE, where=None, queue=NAME, firm=False):
    """Waits for the turn, and keeps it for as long as the `with` lasts. After [patience] it goes
    ahead without, or raises Late if [firm]."""
    if not waits(queue):
        yield
        return
    where = where or place()
    try:
        handle = open(os.path.join(where, queue + ".lock"), "a+b")
    except OSError as why:
        _say("can't take turns here (%s), so going ahead" % why)
        yield
        return
    awaited = "the graphics card, which is with " if queue == CARD else ""
    with handle:
        began = said = time.monotonic()
        mine = _try(handle)
        if not mine:
            _say("waiting for %s%s" % (awaited, holder(where, queue)))
        while not mine and time.monotonic() - began < patience:
            time.sleep(TRY_EVERY)
            mine = _try(handle)
            if not mine and time.monotonic() - said > SAY_EVERY:
                said = time.monotonic()
                _say("still waiting for %s%s" % (awaited, holder(where, queue)))
        if mine:
            with contextlib.suppress(OSError):
                with open(os.path.join(where, queue + ".json"), "w", encoding="utf-8") as tell:
                    json.dump({"what": what, "folder": os.getcwd(), "since": time.time()}, tell)
        elif firm:
            raise Late("waited %d min for %s%s" % (patience / 60, awaited, holder(where, queue)))
        else:
            _say("waited %d min, so going ahead anyway" % (patience / 60))
        os.environ[HOLDS[queue]] = "1"
        _locks[queue] = handle
        try:
            # Closing the file gives the turn up.
            yield
        finally:
            del _locks[queue]
            del os.environ[HOLDS[queue]]


def run(command, queue=NAME):
    """Runs the command, and stops it if this process is stopped. Its exit code."""
    around = dict(os.environ)
    # Whatever it starts must not ask for a turn again, even when none was taken.
    around[HOLDS[queue]] = "1"
    if os.name != "nt":
        # There the job shares the lock, so the turn lasts as long as it does.
        kept = [lock.fileno() for lock in _locks.values()]
        return subprocess.run(command, env=around, pass_fds=kept).returncode
    sys.path.insert(0, os.path.join(os.path.dirname(HERE), "quiet"))
    import godot as quiet
    windows = quiet._Windows()
    # Windows stops everything in the group once nobody holds it: that is us.
    group = windows.job()
    job = subprocess.Popen(command, env=around)
    try:
        if not windows.kernel.AssignProcessToJobObject(group, int(job._handle)):
            _say("if this is stopped, the job may carry on without it")
        return job.wait()
    except BaseException:
        windows.stop(group)
        raise
    finally:
        windows.kernel.CloseHandle(group)


def words(command):
    """The command that runs this one in its turn, for subprocess.run."""
    return [sys.executable, os.path.abspath(__file__), "--"] + list(command)


def status(where=None, queue=NAME):
    where = where or place()
    try:
        with open(os.path.join(where, queue + ".lock"), "a+b") as handle:
            return "nobody has the turn" if _try(handle) else "the turn is with " + holder(where, queue)
    except OSError as why:
        return "can't tell: %s" % why


def _name(command):
    if "--import" in command:
        return "an import"
    return "a test run" if any("run_tests" in word for word in command) else "a job"


def main(asked):
    if asked == ["status"]:
        print("imports and big test runs: " + status())
        print("the graphics card: " + status(queue=CARD))
        return 0
    queue = CARD if asked[:1] == ["--card"] else NAME
    asked = asked[1:] if queue == CARD else asked
    if len(asked) < 2 or asked[0] != "--":
        print(__doc__)
        return 2
    command = asked[1:]
    with take(_name(command), queue=queue):
        try:
            return run(command, queue)
        except FileNotFoundError:
            _say("there is no %s" % command[0])
            return 127
        except KeyboardInterrupt:
            return 130


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
