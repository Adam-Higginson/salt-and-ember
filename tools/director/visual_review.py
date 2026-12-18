"""Asks Codex (Astra) to look at real game frames and say what it thinks.

    py tools/director/visual_review.py check
    py tools/director/visual_review.py ask --brief brief.md --image before.png --label our_protagonist
    py tools/director/visual_review.py followup <session-id> --brief question.md --image after.png
    py tools/director/visual_review.py sessions

`check` costs nothing: it resolves the Codex binary, reports the login and says whether the model
is one this machine knows about. `ask` starts a consultation and prints Astra's reply; `followup`
continues that same conversation, so it still remembers the frames it has already seen.

Astra runs READ-ONLY and without Adam's own Codex config, which otherwise grants full disk access
and loads the Meshy MCP server (real money). Nothing here can write to the repo.

Exit codes: 0 said something, 3 Codex unavailable, 4 no reply written, 5 timed out,
6 answered as the wrong model, 7 called from inside a review, 8 Codex failed.
"""
import argparse
import contextlib
import datetime
import json
import math
import os
import re
import shutil
import subprocess
import tempfile
import time
import sys

PROJECT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
REVIEWS = os.path.join(PROJECT, "reports", "director", "reviews")
# Sheets and the briefs around them. Gitignored, and it dies with the worktree, which is
# what we want: most takes are rubbish by lunchtime. Keeping one is footage.py keep.
FOOTAGE = os.path.join(PROJECT, "reports", "director", "footage")

# Astra. Pinned on purpose: a quietly substituted model is a quietly different critic.
MODEL = "gpt-6.3-astra"
EFFORT = "medium"
TIMEOUT = 300

# Set in the child's environment, so a review cannot start a review.
GUARD = "SALT_EMBER_VISUAL_REVIEW"

OK, NO_CODEX, NO_REPLY, TIMED_OUT, WRONG_MODEL, RECURSION, FAILED = 0, 3, 4, 5, 6, 7, 8


class Unavailable(Exception):
    """Codex cannot be reached, with a line saying what to do about it."""


def codex_home() -> str:
    return os.environ.get("CODEX_HOME", os.path.join(os.path.expanduser("~"), ".codex"))


def find_codex() -> str:
    """The Codex binary: the override, then the path its own config records, then the PATH.

    The Store app's folder carries its version (it moved in a day), and WindowsApps cannot be
    listed, so the config is the only reliable record of where it is.
    """
    override = os.environ.get("SALT_EMBER_CODEX_EXE")
    if override:
        if os.path.exists(override):
            return override
        raise Unavailable(f"SALT_EMBER_CODEX_EXE points at {override}, which isn't there.")

    config = os.path.join(codex_home(), "config.toml")
    if os.path.exists(config):
        with open(config, encoding="utf-8", errors="replace") as handle:
            found = re.search(r"""CODEX_CLI_PATH\s*=\s*['"](.+?)['"]""", handle.read())
        if found:
            recorded = found.group(1)
            if os.path.exists(recorded):
                return recorded
            raise Unavailable(
                f"{config} records Codex at {recorded}, which isn't there any more -- its version "
                "folder changes when it updates. Open the Codex app once to rewrite the config, "
                "or set SALT_EMBER_CODEX_EXE.")

    on_path = shutil.which("codex")
    if on_path:
        return on_path
    raise Unavailable(
        "No Codex binary. Looked at SALT_EMBER_CODEX_EXE, CODEX_CLI_PATH in "
        f"{config}, and the PATH.")


def known_models() -> list:
    """The models this machine last heard about. Free: it reads Codex's own cache."""
    cache = os.path.join(codex_home(), "models_cache.json")
    if not os.path.exists(cache):
        return []
    try:
        with open(cache, encoding="utf-8", errors="replace") as handle:
            blob = json.load(handle)
    except (OSError, ValueError):
        return []
    found = []

    def walk(node: object) -> None:
        if isinstance(node, dict):
            for key, value in node.items():
                # Codex records a model's name under `slug`.
                if key in ("slug", "id") and isinstance(value, str) and value.startswith("gpt-"):
                    found.append(value)
                else:
                    walk(value)
        elif isinstance(node, list):
            for item in node:
                walk(item)

    walk(blob)
    return sorted(set(found))


def login(codex: str) -> str:
    try:
        done = subprocess.run([codex, "login", "status"], capture_output=True, text=True,
                              encoding="utf-8", errors="replace",
                              timeout=60, stdin=subprocess.DEVNULL)
    except (OSError, subprocess.TimeoutExpired) as problem:
        return f"could not ask ({problem})"
    return (done.stdout or done.stderr).strip().splitlines()[0] if (done.stdout or done.stderr) \
        else "no answer"


def answered_as(output: str) -> str:
    """The model Codex says it used, from its own header."""
    found = re.search(r"^model:\s*(\S+)", output, re.M)
    return found.group(1) if found else ""


def session_of(output: str) -> str:
    found = re.search(r"^session id:\s*(\S+)", output, re.M)
    return found.group(1) if found else ""


def packet(label: str) -> str:
    """A folder of this consultation's own, created atomically.

    Never reuse one. Two consultations a second apart under the same label would otherwise
    share a folder, and the second could find the first's `reply.txt` still sitting there and
    print last time's critique as if it were this time's answer.
    """
    stamp = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
    safe = re.sub(r"[^a-z0-9_-]+", "-", label.lower()).strip("-") or "review"
    os.makedirs(REVIEWS, exist_ok=True)
    return tempfile.mkdtemp(prefix=f"{stamp}-{safe}-", dir=REVIEWS)


def brief_text(path: str) -> str:
    if path == "-":
        return sys.stdin.read()
    with open(path, encoding="utf-8") as handle:
        return handle.read()


def consult(args: argparse.Namespace, resume: str = "") -> int:
    """One turn with Astra. `resume` continues an existing conversation."""
    if os.environ.get(GUARD):
        print("Refusing: a visual review cannot start another visual review.", file=sys.stderr)
        return RECURSION

    try:
        codex = find_codex()
    except Unavailable as problem:
        print(f"Codex unavailable: {problem}", file=sys.stderr)
        return NO_CODEX

    for image in args.image:
        if not os.path.exists(image):
            print(f"No such image: {image}", file=sys.stderr)
            return NO_REPLY

    folder = packet(args.label)
    reply_at = os.path.join(folder, "reply.txt")
    brief = brief_text(args.brief)
    with open(os.path.join(folder, "brief.md"), "w", encoding="utf-8") as handle:
        handle.write(brief)

    command = [codex, "exec",
               # Adam's own config grants full disk access and loads the Meshy MCP server, which
               # spends real money. A critic needs none of it.
               "--ignore-user-config",
               "-s", "read-only",
               "-m", args.model,
               "-c", f"model_reasoning_effort={args.effort}",
               "--skip-git-repo-check",
               "-C", folder]
    # The images go before `-o`, never last: `-i` takes a list, so anything positional after it
    # (`resume`, the session id) would be swallowed as another filename.
    for image in args.image:
        command += ["-i", os.path.abspath(image)]
    command += ["-o", reply_at]
    if args.schema:
        command += ["--output-schema", os.path.abspath(args.schema)]
    if resume:
        command += ["resume", resume]
    else:
        # Codex refuses this one on a resumed thread: "require a fresh local exec prompt".
        command.insert(command.index("-s"), "--no-subagents")

    child = dict(os.environ, **{GUARD: "1"})
    began = time.monotonic()
    try:
        # Say UTF-8 outright. `text=True` alone decodes these pipes with the system encoding,
        # which on this machine is CP1252: a critique full of curly quotes and em dashes then
        # comes back mangled, or raises and throws away a consultation that actually worked.
        done = subprocess.run(command, input=brief, capture_output=True, text=True,
                              encoding="utf-8", errors="replace",
                              timeout=args.timeout, env=child)
    except subprocess.TimeoutExpired:
        print(f"Astra did not answer within {args.timeout}s. Nothing was written.", file=sys.stderr)
        return TIMED_OUT
    except OSError as problem:
        print(f"Could not run Codex: {problem}", file=sys.stderr)
        return NO_CODEX

    waited = round(time.monotonic() - began, 1)
    output = (done.stdout or "") + (done.stderr or "")
    with open(os.path.join(folder, "codex.log"), "w", encoding="utf-8") as handle:
        handle.write(output)

    used, session = answered_as(output), session_of(output)
    if used and used != args.model:
        print(f"Asked for {args.model} but Codex answered as {used}. Not using this.",
              file=sys.stderr)
        return WRONG_MODEL
    # A header we could not read is not a header that said yes. Say which checks actually ran,
    # rather than recording an unverified answer as a confirmed one.
    confirmed = bool(used)
    sandbox = re.search(r"^sandbox:\s*(\S+)", output, re.M)
    if sandbox and sandbox.group(1) != "read-only":
        print(f"Codex ran {sandbox.group(1)}, not read-only. Not using this.", file=sys.stderr)
        return WRONG_MODEL

    if done.returncode != 0:
        print(f"Codex failed (exit {done.returncode}). Its output is in "
              f"{os.path.join(folder, 'codex.log')}", file=sys.stderr)
        tail = "\n".join(output.strip().splitlines()[-6:])
        if tail:
            print(tail, file=sys.stderr)
        return FAILED

    if not os.path.exists(reply_at):
        print(f"Codex exited 0 but wrote no reply. See {os.path.join(folder, 'codex.log')}",
              file=sys.stderr)
        return NO_REPLY

    with open(reply_at, encoding="utf-8") as handle:
        reply = handle.read()

    # Astra writes em dashes and curly quotes; this console is not UTF-8 by default, and a
    # critique full of replacement characters is harder to read than it needs to be.
    with contextlib.suppress(AttributeError, OSError):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")

    spent = re.search(r"^tokens used\s*\n\s*([\d,]+)", output, re.M)
    tokens = int(spent.group(1).replace(",", "")) if spent else None
    closer = wants_closer_look(reply)

    with open(os.path.join(folder, "review.json"), "w", encoding="utf-8") as handle:
        json.dump({"label": args.label, "model": used or args.model,
                   "model_confirmed": confirmed, "effort": args.effort,
                   "session": session, "resumed": resume or None,
                   "images": [os.path.abspath(i) for i in args.image],
                   "images_sent": len(args.image),
                   "frames_sent": getattr(args, "frames_on_sheet", 0) or len(args.image),
                   "seconds_waited": waited,
                   "tokens_used": tokens, "asked_for_frames": closer,
                   "when": datetime.datetime.now().isoformat(timespec="seconds")},
                  handle, indent=1)

    print(reply.strip())
    said_by = used if confirmed else f"{args.model} (ASKED FOR, UNCONFIRMED: no model header)"
    print(f"\n-- {said_by}, session {session or 'unknown'}, packet {folder}")
    frames = getattr(args, "frames_on_sheet", 0)
    sent = (f"{frames} frames on {len(args.image)} image(s)" if frames
            else f"{len(args.image)} image(s)")
    print(f"-- {sent} sent, {waited}s" + (f", {tokens:,} tokens" if tokens else ""))
    if closer:
        # Surfaced, never acted on. Adam decides whether a closer look is worth the usage:
        # a tool that kept densifying until Astra was content would be exactly the runaway
        # loop the standing direction forbids.
        print(f"-- Astra would like a closer look at {closer['from']}-{closer['to']}s "
              f"at {closer['rate']}/s. It is YOUR call whether to send it:\n"
              f"   py tools/director/visual_review.py sequence --footage <avi> "
              f"--from {closer['from']} --to {closer['to']} --rate {closer['rate']:g} "
              f"--session {session or '<session>'} --ask \"...\"")
    return OK


def wants_closer_look(reply: str) -> dict:
    """The frames Astra asked for, if it ended with a MORE FRAMES line. Never obeyed here."""
    # Astra answers in markdown, so the line arrives bold, bulleted or quoted as often as
    # bare. Anything that is plainly the request is taken; the decision stays Adam's either
    # way, so being generous here costs nothing.
    asked = re.search(r"^[\s>*_\u2022-]*MORE\s+FRAMES\b[\s:*_]*"
                      r"([\d.]+)\s*-\s*([\d.]+)\s*(?:@\s*\**\s*([\d.]+))?",
                      reply, re.M | re.I)
    if not asked:
        return {}
    start, end = float(asked.group(1)), float(asked.group(2))
    if end <= start:
        return {}
    return {"from": start, "to": end, "rate": float(asked.group(3) or 8)}


def _swing(before: float, after: float) -> float:
    """Degrees turned between two readings, the long way round discounted."""
    return abs((after - before + 180.0) % 360.0 - 180.0)


def camera_notes(track: str, frames: list) -> str:
    """What the camera really did, measured, beside whatever was authored for it.

    MEASURED comes from the recording run itself: cut.gd writes one reading a drawn frame,
    so a reading belongs to the picture above it and nothing is inferred. AUTHORED is only
    ever what somebody passed in. The two are never mixed, because a scene file records
    where a drifting camera ENDS, which reads as a still camera if you trust it.

    Only readings inside the stretch under review count. A summary taken over the whole
    recording would describe a cut that happens minutes after the last picture sent, and
    give endpoints nobody can see.

    `frames` are the frame numbers actually sent, and the match is on those numbers rather
    than on times. Seconds are a derived quantity on both sides and the two derivations
    need not agree to the microsecond; a frame on the very edge of the stretch would then
    fall outside it, and the summary would quietly describe fewer pictures than were sent.
    Frame numbers are integers that both sides got from the same recording.

    "Still" means the framing did not change, not that the tripod did not move: a camera
    panning or zooming in place keeps its position exactly, and calling that still is the
    kind of confident wrong answer this whole tool exists to avoid.
    """
    if not track or not os.path.exists(track):
        return ""
    readings = []
    with open(track, encoding="utf-8") as handle:
        for line in handle:
            if line.strip():
                readings.append(json.loads(line))
    if frames:
        first, last = min(frames), max(frames)
        inside = [r for r in readings if first <= r["frame"] <= last]
    else:
        inside = readings
    if not inside:
        return ""

    def spot(one: dict) -> tuple:
        return tuple(float(v) for v in one["position"])

    def aim(one: dict) -> tuple:
        return tuple(float(v) for v in one["rotation_degrees"])

    travel, turned = 0.0, [0.0, 0.0, 0.0]
    for before, after in zip(inside, inside[1:]):
        travel += math.dist(spot(before), spot(after))
        for axis in range(3):
            turned[axis] += _swing(aim(before)[axis], aim(after)[axis])
    begin, finish = spot(inside[0]), spot(inside[-1])
    first_aim, last_aim = aim(inside[0]), aim(inside[-1])
    moved = math.dist(begin, finish)
    swung = max(turned)
    net_swing = max(_swing(first_aim[axis], last_aim[axis]) for axis in range(3))
    widest, narrowest = max(r["fov"] for r in inside), min(r["fov"] for r in inside)
    zoomed = widest - narrowest

    covered = f"{inside[0]['seconds']:.2f}s to {inside[-1]['seconds']:.2f}s"
    lines = [f"MEASURED CAMERA over {covered} (from the recording itself, one reading a "
             f"frame):",
             f"  starts at [{begin[0]:.3f}, {begin[1]:.3f}, {begin[2]:.3f}] "
             f"facing [{first_aim[0]:.2f}, {first_aim[1]:.2f}, {first_aim[2]:.2f}]",
             f"  ends at   [{finish[0]:.3f}, {finish[1]:.3f}, {finish[2]:.3f}] "
             f"facing [{last_aim[0]:.2f}, {last_aim[1]:.2f}, {last_aim[2]:.2f}]",
             f"  net move {moved:.3f} m, path travelled {travel:.3f} m",
             f"  net turn {net_swing:.2f} deg, total turning {swung:.2f} deg",
             f"  fov {narrowest:.1f} to {widest:.1f}"]
    why = []
    if moved >= 0.01 or travel >= 0.05:
        why.append("it travels")
    if swung >= 0.5:
        why.append("it turns")
    if zoomed >= 0.1:
        why.append("the fov changes")
    if why:
        lines.append(f"  the camera MOVES across this stretch ({', and '.join(why)}), so "
                     f"judge any framing note against where it is at that moment, not one "
                     f"frame.")
    else:
        lines.append("  the camera is effectively STILL across this stretch: it does not "
                     "travel, turn or zoom.")
    wanted = set(frames or [])
    by_second = [r for r in inside if r["frame"] in wanted]
    if by_second:
        lines.append("  at the sampled moments:")
        for one in by_second:
            where, facing = spot(one), aim(one)
            lines.append(f"    {one['seconds']:6.2f}s  "
                         f"[{where[0]:.2f}, {where[1]:.2f}, {where[2]:.2f}]  "
                         f"yaw {facing[1]:7.2f}  pitch {facing[0]:6.2f}  fov {one['fov']:.1f}")
    return "\n".join(lines)


def sequence(args: argparse.Namespace) -> int:
    """Sample a stretch of recorded footage onto one labelled sheet and ask Astra about it."""
    here = os.path.dirname(os.path.abspath(__file__))
    if here not in sys.path:
        sys.path.insert(0, here)
    import footage as reel                               # noqa: PLC0415 (local tool)

    try:
        clip = reel.Footage(args.footage)
    except reel.Unreadable as trouble:
        print(f"No footage to review: {trouble}", file=sys.stderr)
        return NO_REPLY
    taken = clip.sample(args.start, args.end, args.rate)
    if not taken:
        print(f"Nothing between those times: the clip runs {clip.seconds:.2f}s.",
              file=sys.stderr)
        return NO_REPLY

    os.makedirs(FOOTAGE, exist_ok=True)
    folder = tempfile.mkdtemp(prefix="sequence-", dir=FOOTAGE)
    span = f"{taken[0][1]:.2f}s to {taken[-1][1]:.2f}s"
    sheet = os.path.join(folder, "sheet.png")
    reel.write_sheet(clip, taken, sheet, title=f"{args.label}: {span} at {args.rate}/s")

    parts = [reel.CAVEAT, "",
             f"This is a contact sheet of {len(taken)} frames sampled from "
             f"{os.path.basename(args.footage)}, covering {span} of a {clip.seconds:.2f}s "
             f"recording, at {args.rate} frames a second. Each frame is labelled with its own "
             f"timestamp; use those timestamps when you refer to a moment."]
    notes = camera_notes(args.track, [index for index, _, _ in taken])
    if notes:
        parts += ["", notes]
    if args.authored:
        parts += ["", "AUTHORED CAMERA (what was asked for, not what was measured):",
                  brief_text(args.authored).strip()]
    parts += ["", "WHAT ADAM WANTS YOUR EYE ON:", args.ask.strip(), "",
              "If a judgement needs a closer look in time, end your reply with one line:",
              "  MORE FRAMES: <from>-<to> @ <frames per second>",
              "Ask only where it would change what you say. Adam decides whether to send "
              "them; nothing is sampled automatically."]
    brief_at = os.path.join(folder, "brief.md")
    with open(brief_at, "w", encoding="utf-8") as handle:
        handle.write("\n".join(parts) + "\n")

    args.brief = brief_at
    args.image = [sheet] + list(args.image or [])
    args.schema = None
    args.frames_on_sheet = len(taken) + len(args.image) - 1
    print(f"Sending {len(taken)} frames ({span} at {args.rate}/s) on {len(args.image)} "
          f"image(s); sheet {sheet}")
    return consult(args, resume=args.session or "")


def check(args: argparse.Namespace) -> int:
    try:
        codex = find_codex()
    except Unavailable as problem:
        print(f"VISUAL REVIEW: NOT READY -- {problem}")
        return NO_CODEX
    models = known_models()
    print(f"VISUAL REVIEW: ready")
    print(f"  binary   {codex}")
    print(f"  login    {login(codex)}")
    print(f"  model    {args.model}" + ("" if not models or args.model in models
                                        else "   <-- NOT in this machine's model list"))
    if models:
        print(f"  known    {', '.join(models)}")
    return OK


def sessions(args: argparse.Namespace) -> int:
    if not os.path.isdir(REVIEWS):
        print("No reviews yet.")
        return OK
    for name in sorted(os.listdir(REVIEWS), reverse=True)[:args.count]:
        record = os.path.join(REVIEWS, name, "review.json")
        if not os.path.exists(record):
            continue
        with open(record, encoding="utf-8") as handle:
            kept = json.load(handle)
        print(f"{kept['when']}  {kept['label']:<24} {kept['session']}  "
              f"{len(kept['images'])} image(s)")
    return OK


def main(argv: list = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    jobs = parser.add_subparsers(dest="job", required=True)

    def shared(sub: argparse.ArgumentParser) -> None:
        sub.add_argument("--brief", required=True, help="the file to send, or - for stdin")
        sub.add_argument("--image", action="append", default=[], help="a frame to look at")
        sub.add_argument("--schema", help="JSON Schema for a structured answer")
        sub.add_argument("--label", default="review", help="what this consultation is about")
        sub.add_argument("--model", default=MODEL)
        sub.add_argument("--effort", default=EFFORT,
                         choices=["none", "low", "medium", "high"])
        sub.add_argument("--timeout", type=int, default=TIMEOUT)

    told = jobs.add_parser("check", help="is Astra reachable? (free)")
    told.add_argument("--model", default=MODEL)

    shared(jobs.add_parser("ask", help="start a consultation"))

    carry = jobs.add_parser("followup", help="continue one")
    carry.add_argument("session", help="the session id a previous ask printed")
    shared(carry)

    moving = jobs.add_parser("sequence", help="review a stretch of recorded footage")
    moving.add_argument("--footage", required=True, help="the .avi to sample")
    moving.add_argument("--ask", required=True, help="what Adam wants Astra's eye on")
    moving.add_argument("--from", dest="start", type=float, default=None)
    moving.add_argument("--to", dest="end", type=float, default=None)
    moving.add_argument("--rate", type=float, default=2.0,
                        help="frames a second to sample (start sparse; 2 is plenty to begin)")
    moving.add_argument("--track", default="",
                        help="the camera readings cut.py --track wrote for this recording")
    moving.add_argument("--authored", default="",
                        help="a file of the camera values that were ASKED for, if any")
    moving.add_argument("--session", default="", help="continue an earlier consultation")
    moving.add_argument("--image", action="append", default=[],
                        help="a full-resolution frame to send beside the sheet")
    moving.add_argument("--label", default="sequence")
    moving.add_argument("--model", default=MODEL)
    moving.add_argument("--effort", default=EFFORT, choices=["none", "low", "medium", "high"])
    moving.add_argument("--timeout", type=int, default=TIMEOUT)

    listing = jobs.add_parser("sessions", help="recent consultations")
    listing.add_argument("--count", type=int, default=10)

    args = parser.parse_args(argv)
    if args.job == "check":
        return check(args)
    if args.job == "ask":
        return consult(args)
    if args.job == "followup":
        return consult(args, resume=args.session)
    if args.job == "sequence":
        return sequence(args)
    return sessions(args)


if __name__ == "__main__":
    sys.exit(main())
