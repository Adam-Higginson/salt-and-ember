"""Makes body movement from words, with NVIDIA's Kimodo, and puts it on our people. Free: it runs here.

    py tools/kimodo/moves.py check
    py tools/kimodo/moves.py takes FOLDER [MOVE ...] [--takes=6] [--seed=7]
    py tools/kimodo/moves.py rounds TAKE [TAKE ...]
    py tools/kimodo/moves.py fit TAKE CLIP NAME [NAME ...] --from=FRAME --to=FRAME [--loop]
                                  [--was=CLIP] [--no-pin] [--no-film]

`check` says whether Kimodo is installed and there is room on the graphics card to run it.

`takes` reads FOLDER/moves.json, {"move": ["what the person does", seconds]}, and makes several takes
of each move there, MOVE_00 on, with MOVE.png showing them as stick figures. Keep FOLDER outside the
repo. It makes only the moves that have no takes yet, or the ones named. One run at a time: it
fills the graphics card, so it waits for the card's turn (tools/turn), and then for enough of it to be free.

`rounds` says which frames of a walk would go round best, to give to fit --loop.

`fit` puts frames --from to --to of TAKE (FOLDER/MOVE_03) on each NAME (data/characters/cast) as
CLIP, keeps their feet where they land, checks it and films it. --loop is for a clip that goes
round, such as a walk: --to is the frame that matches --from. --was films it under another of their
clips, as BEFORE and AFTER; a clip they already have by that name is used anyway. --no-pin leaves
the feet alone, for anybody lying, sitting or swimming. What it makes is a trial, in
assets/third_party/kimodo/trials/CLIP/; nothing in the game plays it, and no cast file changes.

Run both in the background: they can wait for a turn. The guide is docs/kimodo.md.
"""
import concurrent.futures
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
for folder in (HERE, os.path.join(HERE, "..", "character"), os.path.join(HERE, "..", "meshy"),
               os.path.join(HERE, "..", "turn"), os.path.join(HERE, "..", "anim")):
    sys.path.insert(0, folder)
import character as C  # noqa: E402  (its helpers, and its ROOT, which the tests move)
import clip as clips  # noqa: E402
import retarget_import  # noqa: E402
import turn  # noqa: E402

# Kimodo itself and its 25 GB stay outside the repo.
HOME = os.environ.get("KIMODO", "C:/Tools/kimodo")
PYTHON = HOME + "/venv/Scripts/python.exe"
TRIALS = "assets/third_party/kimodo/trials"
SAMPLE = "res://tools/anim/sample_poses.tscn"
LONGEST = 10.0
# GB of graphics memory it waits for: the 19 it fills, and a little to start up in. And for how long, in seconds.
ROOM = 20
ROOM_PATIENCE = 15 * 60.0
ROOM_EVERY = 5.0
# How many copies of Godot or Blender at once.
TOGETHER = 3
IMPORT = """[remap]

importer="scene"
importer_version=1
type="PackedScene"

[deps]

source_file="res://%s"

[params]

%s
gltf/embedded_image_handling=0
"""


def moves_of(folder, wanted=()):
    """The moves to make: {name: (words, seconds)}. Those with no takes yet, or the ones named."""
    path = os.path.join(folder, "moves.json")
    if not os.path.isfile(path):
        raise C.Stop("no %s: write {\"move\": [\"what the person does\", seconds]} there first" % path)
    with open(path, encoding="utf-8") as handle:
        try:
            said = json.load(handle)
        except ValueError as wrong:
            raise C.Stop("%s is not JSON: %s" % (path, wrong))
    if not isinstance(said, dict):
        raise C.Stop("%s should be {\"move\": [\"what the person does\", seconds]}" % path)
    for name, move in said.items():
        if not clips.CLIP_NAME.match(name):
            raise C.Stop("a move's name is letters, digits and underscores: %r" % name)
        if not (isinstance(move, list) and len(move) == 2 and isinstance(move[0], str) and move[0].strip()
                and isinstance(move[1], (int, float)) and 0 < move[1] <= LONGEST):
            raise C.Stop("%s should be [\"what the person does\", seconds], up to %d seconds" % (name, LONGEST))
    missing = [name for name in wanted if name not in said]
    if missing:
        raise C.Stop("not in moves.json: %s" % ", ".join(missing))
    return {name: tuple(move) for name, move in said.items()
            if (name in wanted if wanted else not os.path.isfile(os.path.join(folder, name + "_00.npz")))}


def free_memory():
    """Free graphics memory in GB, or None if that can't be read."""
    try:
        said = subprocess.run(["nvidia-smi", "--query-gpu=memory.free", "--format=csv,noheader,nounits"],
                              capture_output=True, text=True, check=True).stdout
        return float(said.splitlines()[0]) * 1.048576 / 1000
    except (OSError, subprocess.CalledProcessError, ValueError, IndexError):
        return None


def on_the_card():
    """The programs using the most graphics memory, in words. nvidia-smi can't say on Windows."""
    ask = ("(Get-Counter '\\GPU Process Memory(*)\\Dedicated Usage' -ErrorAction SilentlyContinue).CounterSamples | "
           "Where-Object CookedValue -gt 5e8 | Sort-Object CookedValue -Descending | Select-Object -First 3 | "
           "ForEach-Object { if ($_.InstanceName -match 'pid_(\\d+)') { $id = $Matches[1]; "
           "'{0} (process {1}) {2:0.0} GB' -f (Get-Process -Id $id -ErrorAction SilentlyContinue).Name, $id, "
           "($_.CookedValue / 1e9) } }")
    try:
        said = subprocess.run(["powershell", "-NoProfile", "-Command", ask], capture_output=True, text=True,
                              timeout=30).stdout
    except (OSError, subprocess.TimeoutExpired):
        return "nvidia-smi may say what has it"
    return "; ".join(line.strip() for line in said.splitlines() if line.strip()) or "nothing big that can be named"


def wait_for_room(patience=ROOM_PATIENCE):
    """Waits until the card has room for Kimodo. It closes nothing: what has it may be somebody's game."""
    began = told = time.monotonic()
    free = free_memory()
    if free is None or free >= ROOM:
        return
    print("waiting for %d GB of graphics memory: %.0f free. Using it: %s" % (ROOM, free, on_the_card()))
    while free is not None and free < ROOM:
        if time.monotonic() - began >= patience:
            raise C.Stop("only %.0f GB of graphics memory is free after %d min, and Kimodo needs %d. Using it: %s"
                         % (free, patience / 60, ROOM, on_the_card()))
        time.sleep(ROOM_EVERY)
        free = free_memory()
        if free is not None and time.monotonic() - told > 60:
            told = time.monotonic()
            print("still waiting: %.0f GB free" % free)


def check():
    if not os.path.isfile(PYTHON):
        print("NOT INSTALLED: no %s. docs/kimodo.md says how to put it there" % PYTHON)
        return 1
    free = free_memory()
    print("Kimodo is in %s" % HOME)
    if free is None:
        print("The graphics card can't be read (nvidia-smi)")
        return 1
    print("%.0f GB of graphics memory free%s" % (free, "" if free >= ROOM else
          ": it needs %d, and waits for that. Using it: %s" % (ROOM, on_the_card())))
    print("the card's turn: %s" % turn.status(queue=turn.CARD))
    return 0


def takes(folder, wanted=(), count=6, seed=7):
    folder = os.path.abspath(folder)
    if os.path.normcase(folder).startswith(os.path.normcase(C.ROOT + os.sep)):
        raise C.Stop("keep the takes outside the repo: %s" % folder)
    if not os.path.isfile(PYTHON):
        raise C.Stop("Kimodo is not at %s (docs/kimodo.md says how to install it)" % PYTHON)
    moves = moves_of(folder, wanted)
    if not moves:
        print("every move already has takes; name one to make it again")
        return 0
    os.environ.update(PYTHONIOENCODING="utf-8", PYTHONWARNINGS="ignore", TQDM_DISABLE="1")
    try:
        with turn.take("Kimodo takes", queue=turn.CARD, firm=True):
            wait_for_room()
            code = turn.run([PYTHON, os.path.join(HERE, "make_takes.py"), folder.replace("\\", "/"),
                             str(count), str(seed), *moves], turn.CARD)
    except turn.Late as late:
        raise C.Stop(str(late))
    if code != 0:
        raise C.Stop("Kimodo stopped (%d): what it said is above" % code)
    for name in moves:
        print("look at %s" % os.path.join(folder, name + ".png"))
    return 0


def rounds(stems):
    import numpy as np

    import feet
    for stem in stems:
        path = re.sub(r"\.(bvh|npz)$", "", stem) + ".npz"
        if not os.path.isfile(path):
            raise C.Stop("no such take: %s" % path)
        said = np.load(path)
        found = feet.rounds(said["posed_joints"], said["foot_contacts"])
        print("%s: %s" % (os.path.basename(stem), "; ".join("--from=%d --to=%d (%.1f cm apart)" % f for f in found)
                          or "the left foot doesn't land twice in a like pose"))
    return 0


def put(source, target):
    """Copies to a new file under that name, never into one the main checkout may share."""
    shutil.copyfile(source, target + ".tmp")
    os.replace(target + ".tmp", target)


def put_clip(source, target):
    """A Kimodo clip and the import settings that put it on the game's skeleton, ready for one import."""
    put(source, C.at(target))
    clips.write_text(C.at(target + ".import"), IMPORT % (target, retarget_import.subresources("motion_bvh", [])))


def blender(script, *words):
    code, said = C.run([C.BLENDER, "-b", "--factory-startup", "--python", os.path.join(HERE, script), "--",
                        *map(str, words)])
    last = [line for line in said.splitlines() if re.match(r"CUT |PINNED ", line)]
    if code != 0 or not last:
        raise C.Stop("%s failed:\n  %s" % (script, "\n  ".join([l for l in said.splitlines() if l.strip()][-8:])))
    return last[-1]


def sample(parts, out, clip):
    """What the person really plays: the clip, and how they stand."""
    if os.path.isfile(out):
        os.remove(out)
    code, said = clips.run_timed([C.GODOT, "--headless", "--path", ".", SAMPLE, "--", clips.res(parts), out, clip,
                                  "Idle:0.1"], 120)
    if code != 0 or not os.path.isfile(out):
        raise C.Stop("Godot could not play %s: %s" % (parts, [l for l in said.splitlines() if "ERROR" in l][:3]))
    with open(out, encoding="utf-8") as handle:
        return json.load(handle)


def bring_in():
    code, said = C.run([C.GODOT, "--headless", "--path", ".", "--import"])
    if code != 0:
        raise C.Stop("Godot could not import the clips:\n%s" % said[-800:])


def names_inside(path):
    """The names of the clips in a GLB, or none if it isn't one that can be read."""
    try:
        with open(path, "rb") as handle:
            size = struct.unpack("<5I", handle.read(20))[3]
            return [a.get("name", "") for a in json.loads(handle.read(size)).get("animations", [])]
    except (OSError, struct.error, ValueError):
        return []


def before(text, clip, was):
    """The cast file's text with [clip] being what it is now, or [was]; None if there is nothing to show."""
    listed = clips.read_block(text, "whole_clips") or {}
    if was and was not in listed:
        raise C.Stop("they have no clip called %s. They have: %s" % (was, ", ".join(sorted(listed))))
    old = was or (clip if clip in listed else None)
    if not old:
        return None
    # As the game finds it (CharacterModel.whole_clip): by the name listed, or its own, or the first there is.
    take = (clips.read_block(text, "whole_clip_names") or {}).get(old)
    if not take and old in names_inside(C.at(listed[old].replace("res://", "", 1))):
        take = old
    return clips.with_clip(text, clip, listed[old], take)


def everybody(names, work):
    """[work] for each name, a few at a time: what each gave back, in order. The first failure stops it."""
    with concurrent.futures.ThreadPoolExecutor(TOGETHER) as pool:
        return list(pool.map(work, names))


def fit(take, clip, names, first, last, loop=False, was=None, pin=True, film=True):
    import numpy as np

    import feet
    import motion
    take = re.sub(r"\.(bvh|npz)$", "", os.path.abspath(take)).replace("\\", "/")
    if not clips.CLIP_NAME.match(clip):
        raise C.Stop("a clip's name is letters, digits and underscores, starting with a letter: %r" % clip)
    if clip == "Idle":
        # It is pinned from how they stand, which is their Idle, and the game restyles some people's Idle as it loads.
        raise C.Stop("fit it as Trial_Idle (--was=Idle to compare), then offer that file as Idle with clip.py add")
    for ending in (".bvh", ".npz"):
        if not os.path.isfile(take + ending):
            raise C.Stop("no such take: %s" % (take + ending))
    contacts = np.load(take + ".npz")["foot_contacts"]
    if not 0 <= first < last < len(contacts):
        raise C.Stop("the take has frames 0 to %d: give --from and --to inside that" % (len(contacts) - 1))
    casts = {}
    for name in names:
        path = C.at("%s/%s.tres" % (C.CAST, name))
        if not os.path.isfile(path):
            raise C.Stop("nobody called %s in %s" % (name, C.CAST))
        casts[name] = clips.read_text(path)
        before(casts[name], clip, was)
    work = "%s_%s" % (take, clip)
    trial = "%s/%s" % (TRIALS, clip)
    os.makedirs(work, exist_ok=True)
    os.makedirs(C.at(trial), exist_ok=True)
    raw = work + "/raw.glb"
    print(blender("cut_take.py", take + ".bvh", raw, first, last, *(["loop"] if loop else [])))

    def listed(name, glb, ending=""):
        parts = "%s/%s%s.tres" % (trial, name, ending)
        put_clip(glb, glb_of(name, ending))
        clips.write_text(C.at(parts), clips.with_clip(casts[name], clip, clips.res(glb_of(name, ending)), "Animation"))
        return parts

    def glb_of(name, ending=""):
        return "%s/%s%s.glb" % (trial, name, ending)

    unpinned = {name: listed(name, raw, "_raw") for name in names}
    bring_in()
    played = dict(zip(names, everybody(names, lambda n: sample(unpinned[n], "%s/raw_%s.json" % (work, n), clip))))
    ways = {name: None for name in names}
    if loop:
        for name, said in played.items():
            go = np.array(said["clips"][clip][-1]["Hips"][:3]) - np.array(said["clips"][clip][0]["Hips"][:3])
            ways[name] = go * (1, 0, 1)
    final = {}
    if pin:
        for line in everybody(names, lambda n: "%s: %s" % (n, blender(
                "pin_feet.py", "%s/raw_%s.json" % (work, n), raw, take + ".npz", "%s/%s.glb" % (work, n), clip,
                first, last, *(["loop"] if loop else [])))):
            print(line)
    for name in names:
        final[name] = listed(name, "%s/%s.glb" % (work, name) if pin else raw)
    bring_in()
    shown = dict(zip(names, everybody(names, lambda n: sample(final[n], "%s/%s.json" % (work, n), clip))))
    worst = "ok"
    for name in names:
        print("\n%s" % name)
        was_, now = (feet.slides(said[name], clip, contacts[first:last + 1], go) for said, go in
                     ((played, None), (shown, ways[name] if pin else None)))
        for side in feet.SIDES:
            print("  %s foot, while it is down: slides %.1f cm (%.1f in the take), at most %.1f cm off the floor"
                  % (side.lower(), now[side][0], was_[side][0], now[side][1]))
        try:
            found = motion.sample(C.at(final[name]), [clip])[0][0]
        except motion.Stop as wrong:
            raise C.Stop(str(wrong))
        said = motion.say(found, motion.judge(found))
        worst = max(worst, said, key=("ok", "warn", "FAIL").index)
    for name in names:
        for path in (glb_of(name, "_raw"), glb_of(name, "_raw") + ".import", "%s/%s_raw.tres" % (trial, name)):
            os.remove(C.at(path))
    if film:
        def filmed(name):
            old, text = None, before(casts[name], clip, was)
            if text:
                old = C.at("%s/%s_was.tres" % (trial, name))
                clips.write_text(old, text)
            try:
                motion.video(C.at(final[name]), clip, "%s/%s.mp4" % (work, name), old)
            except (motion.Stop, FileNotFoundError) as wrong:
                raise C.Stop("no film of %s, but the clip is made and checked: %s" % (name, wrong))
            return "film: %s/%s.mp4" % (work, name)
        print("")
        # One turn for all of them: they film side by side.
        with turn.take("filming %s" % clip, queue=turn.CARD):
            for line in everybody(names, filmed):
                print(line)
    print("\nThese are trials. To offer one for the game: python tools/character/clip.py add NAME %s "
          "%s/NAME.glb --kind=motion_bvh%s" % (clip, work if pin else "(the raw.glb in) " + work, " --travels" if loop else ""))
    return 1 if worst == "FAIL" else 0


def main(words):
    plain = [w for w in words if not w.startswith("--")]
    options = dict((w[2:].split("=", 1) + [""])[:2] for w in words if w.startswith("--"))
    known = {"check": (), "rounds": (), "takes": ("takes", "seed"), "fit": ("from", "to", "loop", "was", "no-pin", "no-film")}
    if not plain or plain[0] not in known:
        print(__doc__)
        return 2
    what, rest = plain[0], plain[1:]
    strange = [name for name in options if name not in known[what]]
    if strange:
        raise C.Stop("%s has no --%s" % (what, strange[0]))

    def number(name, otherwise=None):
        try:
            return int(options.get(name, otherwise))
        except (TypeError, ValueError):
            raise C.Stop("--%s needs a whole number" % name)

    if what == "check":
        return check()
    if what == "takes":
        if not rest:
            raise C.Stop("takes FOLDER: where moves.json is")
        count = number("takes", 6)
        if count < 1:
            raise C.Stop("--takes needs at least 1")
        return takes(rest[0], rest[1:], count, number("seed", 7))
    if what == "rounds":
        if not rest:
            raise C.Stop("rounds TAKE [TAKE ...]")
        return rounds(rest)
    if len(rest) < 3:
        raise C.Stop("fit TAKE CLIP NAME [NAME ...] --from=FRAME --to=FRAME")
    return fit(rest[0], rest[1], rest[2:], number("from"), number("to"), "loop" in options, options.get("was"),
               "no-pin" not in options, "no-film" not in options)


if __name__ == "__main__":
    sys.stdout.reconfigure(line_buffering=True)
    try:
        sys.exit(main(sys.argv[1:]))
    except C.Stop as wrong:
        print("STOP: %s" % wrong)
        sys.exit(1)
