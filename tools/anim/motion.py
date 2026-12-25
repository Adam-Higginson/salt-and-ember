"""Does a movement flow like a living body, or does it glitch and go through the motions? (#1006)

    py tools/anim/motion.py check NAME [CLIP ...] [--out=FOLDER]     # numbers, joint by joint
    py tools/anim/motion.py film NAME [CLIP ...] --out=FOLDER        # pictures to judge by eye
    py tools/anim/motion.py strip NAME CLIP SECONDS --out=FOLDER     # every frame round one moment
    py tools/anim/motion.py video NAME CLIP --out=FILE.mp4 [--was=PARTS.tres] [--at=SECONDS]
    py tools/anim/motion.py audit [NAME ...] --out=FOLDER            # check and film a whole cast

NAME is a cast file (data/characters/cast/NAME.tres) or a path to a parts .tres. Every bone is
read on every frame, from the character as the game fits it (scripts/art/motion_sampler.gd).

`video` is a phone-shaped film, front beside side: twice at full speed, then a quarter speed
round --at. --was is the character with the clip as it was: BEFORE goes above AFTER.

`check` exits 1 if a clip FAILS. A fail is a glitch: a joint jumps in a single frame. A warning
is a sign of stiff or careless movement, for your eye: no number can say a move is believable.
What each one means, and what to do, is in the animation-artist skill.
"""

import json
import os
import subprocess
import sys
import tempfile

import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
GODOT = os.environ.get("GODOT", "C:/Godot/godot_console.exe")
BLENDER = os.environ.get("BLENDER", "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe")
SAMPLE = "res://scenes/tools/motion_sample.tscn"
FILM = "res://scenes/tools/motion_film.tscn"

# A joint turning this many degrees in one frame, and this many times faster than in the frame
# before and the frame after, has jumped: a real joint speeds up and slows down.
JUMP, JUMP_TIMES = 15.0, 2.2
# The same over two frames together.
SNAP, SNAP_TIMES = 30.0, 3.0
# Below this (degrees a frame) a joint is stock still: even a held pose breathes.
STILL = 0.02
# How long (seconds) the whole body may be stock still.
FROZEN = 0.4
# A joint that goes from rest to most of its top speed in a frame starts like a machine.
MOVING, REST = 6.0, 0.5
# Left and right this alike, frame for frame, are copies.
TWINNED = 0.985
# How far (degrees) a wrist bends from the line of the forearm before it looks broken.
WRIST = 80.0
# Planted feet: how near the clip's lowest (metres), and how far from where they were put down.
PLANTED, SLIDE = 0.03, 0.05
LOOP = 10.0

SIDES = ("Left", "Right")
LIMBS = ("UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot")
MIDDLE = ("Hips", "Spine", "Chest", "UpperChest", "Neck", "Head")
BODY = tuple(s + l for s in SIDES for l in LIMBS) + MIDDLE
FINGERS = ("Thumb", "Index", "Middle", "Ring", "Little")


class Stop(Exception):
    pass


class Clip:
    """One clip on one character: `at` is frames x bones x 3, `turn` frames x bones x 4."""

    def __init__(self, name, bones, at, turn, fps=30.0, loops=False):
        self.name, self.bones, self.fps, self.loops = name, bones, fps, loops
        self.at, self.turn = np.asarray(at, float), np.asarray(turn, float)
        self.index = {b: i for i, b in enumerate(bones)}
        dots = np.abs(np.sum(self.turn[1:] * self.turn[:-1], axis=2)).clip(0, 1)
        # Degrees each joint turns between a frame and the next: frames - 1 x bones.
        self.speed = np.degrees(2 * np.arccos(dots))
        self.speed[self.speed < 0.01] = 0.0

    def of(self, bone):
        return self.speed[:, self.index[bone]] if bone in self.index else np.zeros(len(self.speed))

    def seconds(self, frame):
        return round(frame / self.fps, 2)


def note(level, kind, what, fix, at=None, bone=""):
    return {"level": level, "kind": kind, "what": what, "fix": fix, "at": at, "bone": bone}


# ------------------------------------------------------------------ the checks
def jumps(clip):
    found = []
    for bone in clip.bones:
        v = clip.of(bone)
        n = len(v)
        for i in np.nonzero(v > JUMP)[0]:
            beside = max(v[i - 1] if i else 0.0, v[i + 1] if i + 1 < n else 0.0)
            # The first and last steps have one neighbour: a clip may start or end in motion.
            if (i == 0 or i == n - 1) and beside > 0:
                continue
            if v[i] > JUMP_TIMES * max(beside, 1.0):
                found.append((v[i], i, bone))
        for i in range(1, n - 2):
            pair, beside = v[i:i + 2], max(v[i - 1], v[i + 2])
            if pair.min() > SNAP and pair.min() > SNAP_TIMES * max(beside, 1.0):
                found.append((pair.sum(), i, bone))
    found.sort(reverse=True)
    # One fault moves a chain of joints: say each moment once, by its worst joint.
    said, out = [], []
    for size, i, bone in found:
        if any(abs(i - j) <= 1 for j in said):
            continue
        said.append(i)
        others = sorted({b for s, j, b in found if abs(i - j) <= 1 and b != bone})
        out.append(note("fail", "jump", "%s jumps %.0f degrees at %.2f s (frame %d)%s" % (
            bone, size, clip.seconds(i), i, ", with " + ", ".join(others[:3]) if others else ""),
            "Usually an IK knee or elbow flipping, a key too few, or a pose taken from another clip. "
            "Look at the frames: motion.py strip.", clip.seconds(i), bone))
    return out


def jitter(clip):
    out = []
    for bone in ("LeftHand", "RightHand", "LeftFoot", "RightFoot", "Head", "Hips"):
        if bone not in clip.index or len(clip.at) < 6:
            continue
        step = np.diff(clip.at[:, clip.index[bone]], axis=0)
        far = np.linalg.norm(step, axis=1)
        back = (np.sum(step[1:] * step[:-1], axis=1) < 0) & (np.minimum(far[1:], far[:-1]) > 0.004)
        runs = [i for i in range(len(back) - 1) if back[i] and back[i + 1]]
        if runs:
            out.append(note("warn", "jitter", "%s shakes back and forth, frame by frame, at %.2f s" % (
                bone, clip.seconds(runs[0])), "Smooth its curve, or steady what it follows.",
                clip.seconds(runs[0]), bone))
    return out


def stretches(still):
    """(start, length) of each run of True."""
    out, start = [], None
    for i, each in enumerate(list(still) + [False]):
        if each and start is None:
            start = i
        elif not each and start is not None:
            out.append((start, i - start))
            start = None
    return out


def frozen(clip):
    bones = [b for b in BODY if b in clip.index]
    if not bones or len(clip.speed) < 3:
        return []
    all_of_it = np.max([clip.of(b) for b in bones], axis=0)
    out = []
    long = [r for r in stretches(all_of_it < STILL) if r[1] / clip.fps >= FROZEN]
    if long and all_of_it.max() < STILL:
        return [note("warn", "frozen", "Nothing moves in the whole clip", "A held pose still needs breath and weight.", 0.0)]
    if long:
        start, size = max(long, key=lambda r: r[1])
        out.append(note("warn", "frozen", "The whole body is stock still for %.1f s from %.2f s" % (
            size / clip.fps, clip.seconds(start)), "Keep breath, weight and the head alive through a hold.",
            clip.seconds(start)))
    dead = []
    for part, names in (("the back", ("Spine", "Chest", "UpperChest")), ("the head", ("Neck", "Head")),
                        ("the left arm", ("LeftUpperArm", "LeftLowerArm", "LeftHand")),
                        ("the right arm", ("RightUpperArm", "RightLowerArm", "RightHand"))):
        if sum(clip.of(b).sum() for b in names) < 0.5 and all_of_it.max() > 2.0:
            dead.append(part)
    if dead:
        out.append(note("warn", "dead part", "%s never move%s, while the rest does" % (
            " and ".join(dead).capitalize(), "s" if len(dead) == 1 else ""),
            "An arm doesn't move alone: let the back, head and free hand answer."))
    return out


def machine_starts(clip):
    found = []
    for bone in BODY:
        v = clip.of(bone)
        if not len(v) or v.max() < MOVING:
            continue
        for i in range(2, len(v) - 1):
            if v[i - 2:i].max() < REST and v[i] > MOVING and v[i] > 0.6 * v[i:i + 6].max():
                found.append((i, bone, "starts"))
            if v[i - 1] > MOVING and v[i:i + 2].max() < REST and v[i - 1] > 0.6 * v[max(0, i - 6):i].max():
                found.append((i, bone, "stops"))
    if not found:
        return []
    i, bone, how = found[0]
    return [note("warn", "no ease", "%s %s dead at %.2f s, with no ease (%d such in the clip)" % (
        bone, how, clip.seconds(i), len(found)),
        "Anticipate before, settle after: 3 to 6 frames each way.", clip.seconds(i), bone)]


def together(clip):
    """Limbs that all set off on the same frame."""
    offs = {}
    for part in ("LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightUpperLeg", "Spine", "Head", "Hips"):
        v = clip.of(part)
        if len(v) > 6 and v.max() > 2.0:
            offs[part] = [i for i in range(3, len(v)) if v[i - 3:i].max() < 0.15 * v.max() and v[i] >= 0.15 * v.max()]
    marks = [i for starts in offs.values() for i in starts]
    for i in sorted(set(marks)):
        who = [p for p, starts in offs.items() if i in starts]
        if len(who) >= 4:
            return [note("warn", "together", "%s all set off on one frame, at %.2f s" % (", ".join(who), clip.seconds(i)),
                         "Lead with the hips or the eyes and let the rest follow 2 to 4 frames apart.", clip.seconds(i))]
    return []


def twinned(clip):
    out = []
    for limb, parts in (("arms", ("UpperArm", "LowerArm")), ("legs", ("UpperLeg", "LowerLeg"))):
        a, b = (np.concatenate([clip.of(s + p) for p in parts]) for s in SIDES)
        if len(a) < 10 or min(a.max(), b.max()) < 1.5 or a.std() < 1e-6 or b.std() < 1e-6:
            continue
        if np.corrcoef(a, b)[0, 1] > TWINNED and abs(a.sum() - b.sum()) < 0.1 * a.sum():
            out.append(note("warn", "twinned", "The %s move as mirror copies, on the same frames" % limb,
                            "Offset one by 2 to 4 frames and make it a little smaller."))
    return out


def slides(clip):
    out = []
    for side in SIDES:
        if side + "Foot" not in clip.index:
            continue
        at = clip.at[:, clip.index[side + "Foot"]]
        down = at[:, 1] - at[:, 1].min() <= PLANTED
        # How far from where it was put down, not every small stir added up.
        total = max((float(np.linalg.norm(at[a:a + n][:, [0, 2]] - at[a, [0, 2]], axis=1).max())
                     for a, n in stretches(down)), default=0.0)
        if total > SLIDE:
            out.append(note("warn", "slide", "The %s foot travels %.0f cm while it is down" % (side.lower(), total * 100),
                            "Right for a walk on the spot, wrong for a stance. Pin it with IK in Blender."))
    return out


def wrists(clip):
    out = []
    for side in SIDES:
        names = (side + "LowerArm", side + "Hand", side + "MiddleProximal")
        if not all(n in clip.index for n in names):
            continue
        elbow, wrist, knuckle = (clip.at[:, clip.index[n]] for n in names)
        fore, hand = wrist - elbow, knuckle - wrist
        size = np.linalg.norm(fore, axis=1) * np.linalg.norm(hand, axis=1)
        bend = np.degrees(np.arccos((np.sum(fore * hand, axis=1) / np.maximum(size, 1e-9)).clip(-1, 1)))
        i = int(bend.argmax())
        if bend[i] > WRIST:
            out.append(note("warn", "wrist", "The %s wrist bends %.0f degrees at %.2f s" % (side.lower(), bend[i], clip.seconds(i)),
                            "Past what a wrist does. Turn the forearm and raise the elbow instead.", clip.seconds(i), side + "Hand"))
    return out


def seam(clip):
    if not clip.loops or len(clip.turn) < 3:
        return []
    ends = np.degrees(2 * np.arccos(np.abs(np.sum(clip.turn[0] * clip.turn[-1], axis=1)).clip(0, 1)))
    i = int(ends.argmax())
    # The last frame may be one step before the first: allow it the clip's own pace there.
    pace = max(clip.speed[0, i], clip.speed[-1, i])
    if ends[i] > LOOP and ends[i] > JUMP_TIMES * max(pace, 1.0):
        return [note("warn", "loop", "%s is %.0f degrees off where it goes round" % (clip.bones[i], ends[i]),
                     "Match the last pose to the first, or play it once.", clip.seconds(len(clip.turn) - 1), clip.bones[i])]
    return []


def judge(clip):
    out = []
    for check in (jumps, jitter, frozen, machine_starts, together, twinned, slides, wrists, seam):
        out += check(clip)
    return out


# --------------------------------------------------------------------- reading
def read(folder):
    """The clips MotionSampler wrote in `folder`, and the names it could not find."""
    with open(os.path.join(folder, "motion.json"), encoding="utf-8") as f:
        said = json.load(f)
    data = np.fromfile(os.path.join(folder, "motion.bin"), dtype="<f4")
    bones, clips, missing = [b["name"] for b in said["bones"]], [], []
    for each in said["clips"]:
        if not each["found"]:
            missing.append(each["clip"])
            continue
        size = each["frames"] * len(bones) * 7
        block = data[int(each["start"]):int(each["start"]) + size].reshape(-1, len(bones), 7)
        clips.append(Clip(each["clip"], bones, block[:, :, :3], block[:, :, 3:], said["fps"], each["loops"]))
    return clips, missing


def parts_of(name):
    if name.endswith(".tres"):
        return name if name.startswith("res://") else "res://" + os.path.relpath(name, ROOT).replace("\\", "/")
    if not os.path.isfile(os.path.join(ROOT, "data/characters/cast", name + ".tres")):
        raise Stop("nobody called %s in data/characters/cast" % name)
    return "res://data/characters/cast/%s.tres" % name


def godot(words, seconds):
    try:
        done = subprocess.run([GODOT, "--path", "."] + words, cwd=ROOT, capture_output=True, text=True,
                              errors="replace", timeout=seconds)
    except subprocess.TimeoutExpired:
        raise Stop("Godot did not finish in %d s" % seconds)
    if done.returncode != 0:
        lines = [l for l in (done.stdout + done.stderr).splitlines() if "ERROR" in l or "motion_" in l]
        raise Stop("Godot could not do it:\n  " + "\n  ".join(lines[:8]))


def sample(name, clips=(), folder=None):
    """Plays the clips on the character, headless, and returns (clips, missing)."""
    keep = folder or tempfile.mkdtemp(prefix="motion_")
    os.makedirs(keep, exist_ok=True)
    godot(["--headless", SAMPLE, "--", parts_of(name), keep.replace("\\", "/")] + ([",".join(clips)] if clips else []), 280)
    clips, missing = read(keep)
    if not clips:
        raise Stop("%s has no body to play on: is the art here (tools/art/art.py check) and imported?" % name)
    return clips, missing


def film(name, clips, folder, at=None):
    os.makedirs(folder, exist_ok=True)
    godot([FILM, "--", parts_of(name), os.path.abspath(folder).replace("\\", "/"), ",".join(clips)]
          + (["--at=%s" % at] if at is not None else []), 580)


def slowly(count, fps, at=None):
    """The frames a film shows, in order: the clip twice, then slowly (all of it, or round `at`)."""
    frames = list(range(count))
    slow = frames
    if at is not None:
        middle = int(round(at * fps))
        slow = [f for f in frames if abs(f - middle) <= 12] or frames
    hold = [frames[-1]] * int(fps / 3)
    return (frames + hold) * 2 + [f for f in slow for _ in range(4)] + hold


def video(name, clip, out, was=None, at=None):
    from PIL import Image, ImageDraw, ImageFont
    with tempfile.TemporaryDirectory() as work:
        rows = []
        for label, parts in ((("BEFORE", was),) if was else ()) + (("AFTER" if was else "", name),):
            folder = os.path.join(work, label or "clip")
            os.makedirs(folder)
            godot([FILM, "--", parts_of(parts), folder.replace("\\", "/"), clip, "--every"], 280)
            shots = sorted(os.listdir(os.path.join(folder, clip)))
            rows.append((label, [os.path.join(folder, clip, s) for s in shots]))
        count = max(len(shots) for _, shots in rows)
        reel, font = os.path.join(work, "reel"), ImageFont.load_default(56)
        os.makedirs(reel)
        made = {}
        for number, frame in enumerate(slowly(count, 30, at)):
            if frame not in made:
                pictures = [Image.open(shots[min(frame, len(shots) - 1)]) for _, shots in rows]
                whole = Image.new("RGB", (pictures[0].width, sum(p.height for p in pictures)))
                draw, top = ImageDraw.Draw(whole), 0
                for (label, _), picture in zip(rows, pictures):
                    whole.paste(picture, (0, top))
                    draw.text((28, top + 20), label, font=font, fill="white", stroke_width=4, stroke_fill="black")
                    top += picture.height
                made[frame] = whole
            made[frame].save(os.path.join(reel, "%05d.png" % number), compress_level=1)
        os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
        done = subprocess.run([BLENDER, "-b", "--factory-startup", "--python", os.path.join(ROOT, "tools/anim/encode_video.py"),
                               "--", reel, os.path.abspath(out), "30"], capture_output=True, text=True, errors="replace", timeout=280)
        if done.returncode != 0 or not os.path.isfile(out):
            raise Stop("Blender could not make the film: %s" % (done.stdout + done.stderr)[-500:])


def say(clip, notes):
    worst = "FAIL" if any(n["level"] == "fail" for n in notes) else "warn" if notes else "ok"
    print("%-5s %s (%.2f s)" % (worst, clip.name, (len(clip.turn) - 1) / clip.fps))
    for each in notes:
        print("      %s: %s\n            %s" % (each["level"], each["what"], each["fix"]))
    return worst


def main(words):
    options = dict(w[2:].split("=", 1) for w in words if w.startswith("--") and "=" in w)
    plain = [w for w in words if not w.startswith("--")]
    if not plain or plain[0] not in ("check", "film", "strip", "video", "audit") or (plain[0] != "audit" and len(plain) < 2):
        print(__doc__)
        return 2
    what, rest, out = plain[0], plain[1:], options.get("out")
    if what in ("film", "strip", "video", "audit") and not out:
        raise Stop("%s needs --out=FOLDER, outside the repo" % what)
    if what == "strip":
        film(rest[0], [rest[1]], out, float(rest[2]))
        print("pictures in %s" % out)
        return 0
    if what == "video":
        video(rest[0], rest[1], out, options.get("was"), float(options["at"]) if "at" in options else None)
        print("film: %s" % out)
        return 0
    failed = False
    names = rest[:1] if what != "audit" else rest or sorted(
        f[:-5] for f in os.listdir(os.path.join(ROOT, "data/characters/cast")) if f.endswith(".tres"))
    wanted = rest[1:] if what != "audit" else []
    report = {}
    for name in names:
        label = os.path.basename(name).replace(".tres", "")
        folder = os.path.join(out, label) if out else None
        clips, missing = sample(name, wanted, folder)
        print("== %s: %d clips%s" % (label, len(clips), ", no such: " + ", ".join(missing) if missing else ""))
        report[label] = {c.name: judge(c) for c in clips}
        for clip in clips:
            failed = say(clip, report[label][clip.name]) == "FAIL" or failed
        failed = failed or bool(missing and wanted)
        if what in ("film", "audit"):
            film(name, [c.name for c in clips], folder)
    if out:
        with open(os.path.join(out, "report.json"), "w", encoding="utf-8") as f:
            json.dump(report, f, indent=1)
    return 1 if failed else 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except Stop as wrong:
        print("motion: %s" % wrong)
        sys.exit(2)
