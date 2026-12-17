"""Keeps one game running and asks it things, a command at a time (#602): the client of live.gd.

    py tools/live/live.py run --moment new_game_film     # leave it running (in the background)
    py tools/live/live.py ready
    py tools/live/live.py send 'jump_shot {"section": "together"}' 'transport {"paused": true}'
    py tools/live/live.py send quit

The commands are live.gd's own. `send` prints what the game answered and waits for it, so the next
command can follow straight away. It exits 0, or 1 if the game refused or failed, or 2 if no answer
came (or no game is running), and stops at the first command that isn't 0. After a 2, a late answer
may still arrive: `restart` if the next one looks wrong.
"""
import argparse
import json
import os
import re
import subprocess
import sys
import time

PROJECT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
GODOT = os.environ.get("GODOT", r"C:\Godot\godot_console.exe")
FOLDER = os.path.join(PROJECT, "reports", "live")

# The message each of the game's commands is answered with.
ANSWERS = {
    "start": "started", "restart": "restart", "replay": "talk", "talk": "talk",
    "replay_shot": "shot", "jump_shot": "shot", "transport": "transport",
    "camera": "camera", "prop": "prop", "picture": "picture",
}
# Those live.gd acts on itself.
OWN = ("save", "reload_scripts", "relaunch")
# live.gd's warnings, which say an answer isn't all it seems.
SHOUTS = ("THE REAL STORY CHANGED", "THE SCRIPT HAS MISTAKES", "RESTART NOT CLEAN",
          "  NOT in objects")
GONE = ("the game has gone", "the game closed before connecting")


class Reply:
    """What live.gd prints after one command, until the command has been answered."""

    def __init__(self, command):
        self.command = command
        self.word = command.split(" ", 1)[0]
        rest = command[len(self.word):].strip()
        self.values = json.loads(rest) if rest else None
        self.said = []
        # None until answered; then the exit code.
        self.code = None
        # The game said no, but an answer may still follow.
        self.refused = False
        self._sent = False
        self._left = 0
        self._ack = ""

    def hear(self, line):
        """Takes one line of live.gd's, without its time stamp."""
        if line.startswith(SHOUTS):
            self.said.append(line)
        elif self.code is not None:
            return
        elif line in GONE or line.startswith("gave up waiting"):
            self._end(2, line)
        elif line.startswith("can't ") or line.startswith("live.gd:"):
            self._end(2, line)
        elif self.word in ANSWERS:
            self._hear_game(line)
        elif self.word == "save":
            self._hear_save(line)
        elif self.word == "reload_scripts":
            self._hear_reload(line)
        elif self.word == "relaunch" and line.startswith("ready "):
            self._end(0, "relaunched")

    def _hear_game(self, line):
        # Anything before "sent" answers an earlier command.
        if not self._sent:
            if line == "sent " + self.command:
                self._sent = True
            elif line.startswith("not sent"):
                self._end(1, line)
            return
        answer = ANSWERS[self.word]
        if line.startswith(answer + " "):
            values = _values(line)
            # A looping shot answers each time round, maybe for the one it is leaving.
            if self.word == "jump_shot" \
                    and values.get("section") != (self.values or {}).get("section", ""):
                return
            # A refusal may be followed by an answer that only says how things stand.
            self._end(1 if values.get("error") or self.refused else 0, line)
        elif line.startswith("error ") and _values(line).get("kind") == "workspace":
            self.said.append(line)
            self.refused = True

    def _hear_save(self, line):
        if self._left:
            if line.startswith(self._ack):
                self._left -= 1
                if not self._left:
                    self.code = 0
        elif line.startswith("saved "):
            self.said.append(line)
            # The answer the save was worked out from, then the game's to being told it was.
            self._ack = "prop " if "node" in (self.values or {}) else "camera "
            self._left = 2
        elif line.startswith("not saved"):
            self._end(1, line)

    def _hear_reload(self, line):
        if line.startswith("swapped "):
            self.said.append(line)
            self._left += 1
            if self._left >= len(self.values or []):
                self.code = 0
        elif line.startswith("not swapped") or line.startswith("not sent"):
            self._end(1, line)

    def give_up(self, why):
        """Ends a reply that has no answer coming."""
        if self.code is None:
            if self.refused:
                self.code = 1
            else:
                self._end(2, why)

    def _end(self, code, line):
        self.said.append(line)
        self.code = code


def _values(line):
    """The values after a line's first word, or nothing."""
    try:
        found = json.loads(line.split(" ", 1)[1])
    except (IndexError, ValueError):
        return {}
    return found if isinstance(found, dict) else {}


def check(command):
    """Why [command] can't be sent, or nothing."""
    word = command.split(" ", 1)[0]
    if "\n" in command:
        return "one command an argument, not several lines in one"
    if word not in ANSWERS and word not in OWN and word != "quit":
        return "there is no command '%s': %s" % (
            word, ", ".join(sorted(list(ANSWERS) + list(OWN) + ["quit"])))
    rest = command[len(word):].strip()
    if rest:
        try:
            json.loads(rest)
        except ValueError as why:
            return "%s's values aren't JSON (%s): %s" % (word, why, rest)
    return ""


class Lines:
    """The lines live.gd has added to its log since this was made, stamps taken off."""

    def __init__(self, path, start):
        self._path = path
        self._at = start
        self._part = b""

    def new(self):
        with open(self._path, "rb") as log:
            log.seek(self._at)
            fresh = log.read()
        self._at += len(fresh)
        *whole, self._part = (self._part + fresh).split(b"\n")
        found = []
        for raw in whole:
            stamped = re.match(r"\s*\d+\.\d+ (.*)$", raw.decode("utf-8", "replace").rstrip("\r"))
            if stamped:
                found.append(stamped.group(1))
            elif raw.startswith(b"live.gd:"):
                found.append(raw.decode("utf-8", "replace").rstrip("\r"))
        return found


def _lock(folder):
    """Takes the folder's lock, which `run` holds while its game is up. None if it is held."""
    held = open(os.path.join(folder, "lock"), "a+b")
    try:
        if os.name == "nt":
            import msvcrt
            held.seek(0)
            msvcrt.locking(held.fileno(), msvcrt.LK_NBLCK, 1)
        else:
            import fcntl
            fcntl.flock(held.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        held.close()
        return None
    return held


def running(folder):
    if not os.path.isdir(folder):
        return False
    held = _lock(folder)
    if held is None:
        return True
    held.close()
    return False


def run(args):
    os.makedirs(args.dir, exist_ok=True)
    held = None
    # Another call may be looking at the lock just now.
    for _ in range(10):
        held = _lock(args.dir)
        if held:
            break
        time.sleep(0.1)
    if not held:
        sys.exit("a game is already running from %s: send quit first" % args.dir)
    # Absolute: the game is run from the project, wherever this was called from.
    about, commands, log = (os.path.join(os.path.abspath(args.dir), name)
                            for name in ("run.json", "commands.txt", "log.txt"))
    if os.path.exists(about):
        os.remove(about)
    open(commands, "w").close()
    command = [GODOT, "--headless", "--path", PROJECT, "-s", "tools/live/live.gd", "--",
               "--commands", commands, "--port", str(args.port), "--idle", str(args.idle)]
    if args.moment:
        command += ["--moment", args.moment]
    if args.sound:
        command.append("--sound")
    if args.headless_game:
        command.append("--headless-game")
    with open(log, "wb") as out:
        with open(about, "w") as wrote:
            json.dump({"moment": args.moment}, wrote)
        print("a game is up until `live.py send quit`, or %g minutes with no command. Log: %s"
              % (args.idle, log), flush=True)
        code = subprocess.run(command, cwd=PROJECT, stdout=out,
                              stderr=subprocess.STDOUT).returncode
    held.close()
    print("the game is closed")
    return code


def _await_game(folder, patience=10.0):
    until = time.time() + patience
    while time.time() < until:
        if running(folder) and os.path.exists(os.path.join(folder, "run.json")):
            return True
        time.sleep(0.1)
    log = os.path.join(folder, "log.txt")
    if os.path.exists(log):
        # Why the last game ended, if it wasn't asked to.
        for line in Lines(log, 0).new():
            if line in GONE or line.startswith(("can't ", "live.gd:", "closing:")):
                print("last game: " + line)
    print("no game is running: start one with  py tools/live/live.py run --moment <id>"
          "  and leave it running")
    return False


def _settle(lines, seen, patience=3.0):
    """A film comes up a little after its moment does: waits for its first shot."""
    until = time.time() + patience
    while time.time() < until:
        for line in seen + lines.new():
            if re.match(r"now \S+ \S+ paused=", line):
                return line
        seen = []
        time.sleep(0.1)
    return ""


def ready(args):
    if not _await_game(args.dir):
        return 2
    with open(os.path.join(args.dir, "run.json")) as about:
        moment = json.load(about)["moment"]
    lines = Lines(os.path.join(args.dir, "log.txt"), 0)
    wanted = ["ready "] + (["started "] if moment else [])
    after = []
    until = time.time() + args.timeout
    while wanted:
        for line in lines.new():
            after.append(line)
            wanted = [start for start in wanted if not line.startswith(start)]
            if line in GONE or line.startswith("can't "):
                print(line)
                return 2
        if wanted and (time.time() > until or not running(args.dir)):
            print("the game didn't come up: see %s" % os.path.join(args.dir, "log.txt"))
            return 2
        time.sleep(0.1)
    print(_settle(lines, after) if moment else "ready")
    return 0


def ask(folder, command, patience):
    """Sends one command and returns its Reply, answered."""
    reply = Reply(command)
    log = os.path.join(folder, "log.txt")
    lines = Lines(log, os.path.getsize(log))
    with open(os.path.join(folder, "commands.txt"), "ab") as out:
        # In one write: live.gd leaves a line alone until its end is there.
        out.write((command + "\n").encode("utf-8"))
    until = time.time() + patience
    refused_at = 0.0
    heard = []
    while reply.code is None:
        for line in lines.new():
            heard.append(line)
            reply.hear(line)
        if reply.code is not None:
            break
        if reply.refused:
            refused_at = refused_at or time.time()
            if time.time() > refused_at + 1.0:
                reply.give_up("refused")
        if time.time() > until:
            reply.give_up("no answer in %g seconds" % patience)
        elif not running(folder):
            reply.give_up("the game closed")
        time.sleep(0.05)
    # What live.gd says about an answer comes just after it.
    time.sleep(0.2)
    for line in lines.new():
        heard.append(line)
        reply.hear(line)
    if reply.code == 0 and reply.word in ("start", "relaunch"):
        shot = _settle(lines, heard)
        if shot:
            reply.said.append(shot)
    return reply


def send(args):
    for command in args.command:
        wrong = check(command.strip())
        if wrong:
            print(wrong)
            return 1
    if not _await_game(args.dir):
        return 2
    for command in (each.strip() for each in args.command):
        if command == "quit":
            with open(os.path.join(args.dir, "commands.txt"), "ab") as out:
                out.write(b"quit\n")
            until = time.time() + 20
            while running(args.dir) and time.time() < until:
                time.sleep(0.1)
            print("the game is still up" if running(args.dir) else "closed")
            return 2 if running(args.dir) else 0
        reply = ask(args.dir, command, args.timeout)
        for line in reply.said:
            print(line)
        if reply.code:
            return reply.code
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--dir", default=FOLDER, help="where the running game's files are")
    verbs = parser.add_subparsers(dest="verb", required=True)
    keep = verbs.add_parser("run", help="start a game and stay with it")
    keep.add_argument("--moment", default="")
    keep.add_argument("--port", type=int, default=6077)
    keep.add_argument("--idle", type=float, default=30.0,
                      help="minutes with no command before the game closes")
    keep.add_argument("--sound", action="store_true")
    keep.add_argument("--headless-game", action="store_true", help="no window, and no pictures")
    keep.set_defaults(do=run)
    up = verbs.add_parser("ready", help="wait until the game is up")
    up.add_argument("--timeout", type=float, default=120.0)
    up.set_defaults(do=ready)
    asking = verbs.add_parser("send", help="send commands and print the answers")
    asking.add_argument("command", nargs="+")
    asking.add_argument("--timeout", type=float, default=90.0, help="seconds for each answer")
    asking.set_defaults(do=send)
    args = parser.parse_args()
    sys.exit(args.do(args))


if __name__ == "__main__":
    main()
