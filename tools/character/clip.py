"""The animation artist (#426): a new body clip for an approved character, judged before it counts.

    python tools/character/clip.py add NAME CLIP SOURCE [--take=ANIM] [--kind=KIND] [--travels]
                                                  [--jump-ok=REASON] [--still-ok=REASON]
    python tools/character/clip.py list NAME
    python tools/character/clip.py watch NAME NNN
    python tools/character/clip.py approve NAME NNN [--expect=REVISION] [--replace]

`add` makes a numbered candidate under assets/third_party/characters/NAME/clips/candidates/NNN/:
the clip as a GLB retargeted onto the game's skeleton, a parts file (the approved character
with the clip added, for watching), checks.json (does it play on this skeleton, does it move,
how long, does its last pose match its first for a loop, do planted feet slide) and
evidence/sheet.png, the character in the clip across its length. SOURCE is the GLB that
tools/kimodo/moves.py made for this person (--kind=motion_bvh), or one of the older kinds: a Meshy
text-to-motion file (.fbx prime, .bvh swift: Blender turns it into a GLB) or a GLB already on
a Meshy rig (a bought library clip; --kind=meshy, the default for a GLB) or on another
skeleton (--kind=meshy_fingers|motion_smpl|motion_bvh|ual). CLIP is the name the game asks for ("Pull_Rope").
A file with several clips needs --take=ANIM, the clip in it to use. --travels says the clip
carries the character somewhere (a walk), so planted feet may move.

`watch` opens the character in the Cast inspector with the candidate's clip in the Move row.
`approve` copies the clip to clips/approved/CLIP.glb and lists it in the character's cast file
(whole_clips, whole_clip_names). It never touches the approved model, refuses a candidate that
failed its checks or whose character has since been replaced, and replaces an existing clip of
that name only with --replace (the user's say-so). On failure the cast file and the clips are
as they were.

Every joint is also read on every frame (tools/anim/motion.py, #1006): one that jumps in a single
frame fails the candidate. --jump-ok says why a jump is meant (a mechanical doll, say); the
reason is kept in source.json and shown with the checks. --still-ok does the same for a clip
that only breathes (somebody sitting with their hands in their lap). One that does not move at
all still fails: that is a file that never reached the skeleton.

The numbers and what they mean are in docs/characters.md ("Animating a character") and the
animation-artist skill. The checks themselves are scripts/art/clip_check.gd.
"""

import datetime
import json
import os
import re
import shutil
import sys

sys.path.insert(0, os.path.dirname(__file__))
import character as C  # noqa: E402  (its helpers, and its ROOT, which the tests move)

KINDS = ("meshy", "meshy_fingers", "motion_smpl", "motion_bvh", "ual")
NEEDED = ("clip.glb", "clip.glb.import", "source.json", "checks.json", "parts.tres")
CLIP_NAME = re.compile(r"^[A-Za-z][A-Za-z0-9_]*$")
MEASURE = "res://scenes/tools/clip_measure.tscn"
COMPARE = "res://scenes/tools/character_compare.tscn"
FRAMES = 8
# The least a body that is only breathing moves, in metres.
BREATHES = 0.003
_BLOCK = r"(?ms)^%s = Dictionary\[StringName, String\]\(\{\s*(.*?)\s*\}\)$"


def clips_of(name):
    return "%s/%s/clips" % (C.STORE, name)


def candidates_of(name):
    folder = C.at(clips_of(name) + "/candidates")
    if not os.path.isdir(folder):
        return []
    return sorted(entry for entry in os.listdir(folder) if re.fullmatch(r"\d{3}", entry))


def res(path):
    return "res://" + path.replace("\\", "/")


# ------------------------------------------------------ the cast file's clip lists
def read_block(text, field):
    """The entries of a dictionary field in a cast file, in order, or None if it has none."""
    found = re.search(_BLOCK % field, text)
    if not found:
        return None
    entries = {}
    for line in found.group(1).splitlines():
        match = re.fullmatch(r'\s*&"([^"]+)": "([^"]*)",?\s*', line)
        if match:
            entries[match.group(1)] = match.group(2)
        elif line.strip():
            raise C.Stop("cast file line not understood in %s: %s" % (field, line.strip()))
    return entries


def write_block(text, field, entries):
    """[text] with the dictionary field set to [entries]; made after whole_clips if it is new."""
    lines = ",\n".join('&"%s": "%s"' % pair for pair in entries.items())
    block = "%s = Dictionary[StringName, String]({\n%s\n})" % (field, lines)
    if re.search(_BLOCK % field, text):
        return re.sub(_BLOCK % field, lambda _: block, text, count=1)
    after = re.search(_BLOCK % "whole_clips", text)
    if not after:
        raise C.Stop("the cast file has no whole_clips to add to")
    return text[:after.end()] + "\n" + block + text[after.end():]


def with_clip(text, clip, path, take):
    """The cast file's text with [clip] listed: its file, and its name in the file if that is
    not the clip's own."""
    clips = read_block(text, "whole_clips")
    if clips is None:
        raise C.Stop("the cast file has no whole_clips to add to")
    names = read_block(text, "whole_clip_names") or {}
    clips[clip] = path
    if take and take != clip:
        names[clip] = take
    else:
        names.pop(clip, None)
    text = without_pack(write_block(text, "whole_clips", clips), clip)
    if names or "whole_clip_names" in text:
        text = write_block(text, "whole_clip_names", names)
    return text


def without_pack(text, clip):
    """[text] with [clip] no longer borrowed from a pack: a pack clip is played by a slice of its
    file (CharacterModel.act), which a clip of our own is not."""
    found = re.search(r'(?m)^whole_from_packs = PackedStringArray\((.*)\)$', text)
    if not found:
        return text
    kept = [name for name in re.findall(r'"([^"]*)"', found.group(1)) if name != clip]
    line = "whole_from_packs = PackedStringArray(%s)" % ", ".join('"%s"' % name for name in kept)
    return text[:found.start()] + line + text[found.end():]


def read_text(path):
    with open(path, encoding="utf-8") as handle:
        return handle.read()


def write_text(path, text):
    with open(path + ".tmp", "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)
    os.replace(path + ".tmp", path)


# ------------------------------------------------------------- steps with tools
def bring_in(glb, kind):
    """Imports a clip file, gives it the humanoid retargeting for its skeleton, imports again."""
    code, said = C.run([C.GODOT, "--headless", "--path", ".", "--import"])
    if code != 0 or not os.path.isfile(C.at(glb + ".import")):
        raise C.Stop("Godot did not import %s:\n%s" % (glb, said[-800:]))
    code, said = C.run([sys.executable, "tools/meshy/retarget_import.py", kind, "--moves-only", glb])
    if code != 0:
        raise C.Stop("retargeting %s failed:\n%s" % (glb, said[-800:]))
    code, said = C.run([C.GODOT, "--headless", "--path", ".", "--import"])
    if code != 0:
        raise C.Stop("Godot did not import %s again after retargeting:\n%s" % (glb, said[-800:]))
    # The sidecar has the retargeting in it and points at an imported file that is there.
    text = read_text(C.at(glb + ".import"))
    made = re.search(r'(?m)^path="(res://[^"]+)"', text)
    if "retarget/bone_map" not in text or not made or not os.path.isfile(C.at(made.group(1)[6:])):
        raise C.Stop("Godot did not finish importing %s with its retargeting" % glb)


def to_glb(source, out):
    """A motion file as a GLB: copied if it already is one, else through Blender."""
    if source.lower().endswith(".glb"):
        shutil.copyfile(source, C.at(out))
        return
    if not os.path.isfile(C.BLENDER):
        raise C.Stop("Blender is not at %s (set BLENDER)" % C.BLENDER)
    code, said = C.run([C.BLENDER, "--background", "--python", "tools/meshy/motion_to_glb.py", "--",
                        source, C.at(out)])
    if code != 0 or not os.path.isfile(C.at(out)):
        tail = [line for line in said.splitlines() if line.strip()][-6:]
        raise C.Stop("Blender could not turn %s into a GLB:\n  %s" % (source, "\n  ".join(tail)))


def run_timed(command, seconds):
    """C.run with a limit: a Godot script that fails to compile never quits on its own."""
    import subprocess
    try:
        done = subprocess.run(command, cwd=C.ROOT, capture_output=True, text=True, errors="replace",
                              timeout=seconds)
    except subprocess.TimeoutExpired:
        raise C.Stop("Godot did not finish in %d s: %s" % (seconds, " ".join(command[:6])))
    return done.returncode, (done.stdout or "") + (done.stderr or "")


def measure_clip(parts, clip, travels):
    """Plays the clip on the character in Godot (headless) and returns its report dict."""
    out = C.at(os.path.dirname(parts) + "/measure.json")
    if os.path.isfile(out):
        os.remove(out)
    run_timed([C.GODOT, "--headless", "--path", ".", MEASURE, "--", res(parts), clip, out]
               + (["--travels"] if travels else []), 240)
    found = C.read_json(out)
    if found is None:
        raise C.Stop("Godot could not measure the clip (see its output: run clip_measure.gd by hand)")
    os.remove(out)
    return found


def flow_of(parts, clip):
    """What tools/anim/motion.py says of the clip on every frame: a list of its notes."""
    folder = os.path.join(C.ROOT, "tools", "anim")
    if folder not in sys.path:
        sys.path.insert(0, folder)
    import motion
    try:
        clips, _missing = motion.sample(C.at(parts), [clip])
    except motion.Stop as wrong:
        raise C.Stop(str(wrong))
    return motion.judge(clips[0])


def flow_checks(notes, jump_ok=None):
    """Those notes as checks. A jump with a reason is a warning that carries the reason."""
    out = []
    for each in notes:
        meant = each["level"] == "fail" and each.get("kind") == "jump" and jump_ok
        out.append({"level": "warn" if meant else each["level"],
                    "what": each["what"] + (" (meant: %s)" % jump_ok if meant else ""), "fix": each["fix"]})
    return out or [{"level": "ok", "what": "No joint jumps, freezes or skates", "fix": ""}]


def excuse_stillness(checks, travel, still_ok=None):
    """The body checks, with one that barely moves let through for a reason, if it moves at all."""
    return [dict(each, level="warn", what="%s (meant: %s)" % (each["what"], still_ok))
            if still_ok and each["level"] == "fail" and each["what"].startswith("It moves the body")
            and travel >= BREATHES else each for each in checks]


def take_sheet(parts, clip, evidence):
    """The character in the clip at FRAMES moments, laid out as one sheet. Not headless."""
    import tempfile
    os.makedirs(C.at(evidence), exist_ok=True)
    open(C.at(evidence + "/.gdignore"), "w").close()
    with tempfile.TemporaryDirectory() as shots:
        run_timed(C.quiet.command([C.GODOT, "--path", ".", "--quit-after", "3000", COMPARE, "--", "--parts=" + res(parts),
                   "--strip=%s:%d" % (clip, FRAMES), "--shots=" + shots.replace("\\", "/")]), 300)
        names = ["strip_%02d" % at for at in range(FRAMES)]
        if not os.path.isfile(os.path.join(shots, names[0] + ".png")):
            raise C.Stop("Godot took no pictures of the clip")
        rows = [",".join(names[:FRAMES // 2]), ",".join(names[FRAMES // 2:])]
        code, said = C.run([sys.executable, "tools/vroid/sheet.py", shots, C.at(evidence + "/sheet.png")]
                           + rows + ["--scale", "0.5"])
        if code != 0 or not os.path.isfile(C.at(evidence + "/sheet.png")):
            raise C.Stop("the sheet could not be made: %s" % said[-400:])


# ---------------------------------------------------------------------- commands
def approved_ready(name):
    approved = "%s/%s/approved" % (C.STORE, name)
    if not os.path.isfile(C.at(approved + "/model.glb")):
        raise C.Stop("%s has no approved character yet: clips are made for an approved one" % name)
    cast = "%s/%s.tres" % (C.CAST, name)
    if not os.path.isfile(C.at(cast)):
        raise C.Stop("%s has no cast file (%s)" % (name, cast))
    return cast, C.revision_of(approved)


def add(name, clip, source, take=None, kind=None, travels=False, jump_ok=None, still_ok=None):
    if not CLIP_NAME.match(clip):
        raise C.Stop("a clip's name is letters, digits and underscores, starting with a letter: %r" % clip)
    if not os.path.isfile(source):
        raise C.Stop("no such file: %s" % source)
    ext = os.path.splitext(source)[1].lower()
    kind = kind or {".fbx": "motion_smpl", ".bvh": "motion_bvh", ".glb": "meshy"}.get(ext)
    if kind not in KINDS:
        raise C.Stop("don't know how to read %s: give a .fbx, .bvh or .glb, or --kind=%s" % (source, "|".join(KINDS)))
    cast, character = approved_ready(name)
    numbers = candidates_of(name)
    number = "%03d" % (int(numbers[-1]) + 1 if numbers else 1)
    folder = "%s/candidates/%s" % (clips_of(name), number)
    os.makedirs(C.at(folder))
    # From here the folder is kept whatever happens: a failed candidate is for looking at, and
    # `approve` refuses it (no checks.json) until it is built again.
    C.write_json(C.at(folder + "/source.json"), {
        "clip": clip, "take": take or "", "kind": kind, "travels": travels, "jump_ok": jump_ok or "",
        "still_ok": still_ok or "", "source": os.path.abspath(source),
        "source_sha": C.sha(source)[:16], "character": character,
        "built": datetime.datetime.now().isoformat(timespec="seconds")})
    to_glb(source, folder + "/clip.glb")
    bring_in(folder + "/clip.glb", kind)
    parts = folder + "/parts.tres"
    write_text(C.at(parts), with_clip(read_text(C.at(cast)), clip, res(folder + "/clip.glb"), take))
    found = measure_clip(parts, clip, travels)
    checks = excuse_stillness(list(found.get("checks", [])), found.get("travel", 0.0), still_ok)
    animations = found.get("animations", [])
    # The clip's name inside its file, written down so it still plays if the file gains another.
    if not take and len(animations) == 1:
        take = animations[0]
        write_text(C.at(parts), with_clip(read_text(C.at(cast)), clip, res(folder + "/clip.glb"), take))
        source_info = C.read_json(C.at(folder + "/source.json"))
        C.write_json(C.at(folder + "/source.json"), dict(source_info, take=take))
    if not animations:
        checks.insert(0, {"level": "fail", "what": "The file has no clip in it", "fix": "Use the file the motion made."})
    elif len(animations) > 1 and not take and clip not in animations:
        checks.insert(0, {"level": "fail", "what": "The file has several clips (%s) and the wrong one may have played" % ", ".join(animations),
                          "fix": "Run again with --take=NAME for the one you mean."})
    elif take and take not in animations:
        checks.insert(0, {"level": "fail", "what": "The file has no clip called %s (it has %s)" % (take, ", ".join(animations)),
                          "fix": "Use one of those names with --take."})
    if found.get("found", True):
        checks += flow_checks(flow_of(parts, clip), jump_ok)
    try:
        take_sheet(parts, clip, folder + "/evidence")
    except C.Stop as wrong:
        checks.append({"level": "warn", "what": "No contact sheet: %s" % wrong, "fix": "Look at it with `watch` instead."})
    C.write_json(C.at(folder + "/checks.json"), checks)
    C.write_json(C.at(folder + "/build.json"), {"built": datetime.datetime.now().isoformat(timespec="seconds")})
    C.print_checks(checks)
    worst = "fail" if any(c["level"] == "fail" for c in checks) else "warn" if any(c["level"] == "warn" for c in checks) else "ok"
    print("%s clip %s (%s): %s. Sheet: %s/evidence/sheet.png" % (name, number, clip, worst, folder))
    if worst == "fail":
        raise C.Stop("candidate %s failed its checks; it is kept for looking at but cannot be approved" % number)
    return number


def worst_of(checks):
    return ("none" if not checks else "fail" if any(c["level"] == "fail" for c in checks)
            else "warn" if any(c["level"] == "warn" for c in checks) else "ok")


def listing(name):
    approved = [entry for entry in sorted(os.listdir(C.at(clips_of(name) + "/approved")))
                if entry.endswith(".glb")] if os.path.isdir(C.at(clips_of(name) + "/approved")) else []
    print("%s: approved clips here: %s" % (name, ", ".join(approved) or "none"))
    for number in candidates_of(name):
        folder = "%s/candidates/%s" % (clips_of(name), number)
        source = C.read_json(C.at(folder + "/source.json"), {})
        checks = C.read_json(C.at(folder + "/checks.json"), [])
        revision = C.sha(C.at(folder + "/clip.glb"))[:16] if os.path.isfile(C.at(folder + "/clip.glb")) else ""
        print("  %s  %-20s %-4s revision %s  %s" % (number, source.get("clip", "?"), worst_of(checks), revision,
                                                 blocked(name, number) or "can be approved"))


def blocked(name, number):
    """Why a candidate clip cannot be approved, or "" if nothing stops it."""
    if number not in candidates_of(name):
        return "%s has no clip candidate %s" % (name, number)
    source = "%s/candidates/%s" % (clips_of(name), number)
    missing = [entry for entry in NEEDED if not os.path.isfile(C.at(source + "/" + entry))]
    if missing:
        return "candidate %s is incomplete (no %s): its build did not finish. Add it again." % (number, ", ".join(missing))
    checks = C.read_json(C.at(source + "/checks.json"), [])
    if not checks or any(c["level"] == "fail" for c in checks):
        return "candidate %s failed its checks and cannot be approved" % number
    return ""


def watch(name, number):
    reason = blocked(name, number) if number in candidates_of(name) else "%s has no clip candidate %s" % (name, number)
    folder = "%s/candidates/%s" % (clips_of(name), number)
    source = C.read_json(C.at(folder + "/source.json"), {})
    if not os.path.isfile(C.at(folder + "/parts.tres")) or not source.get("clip"):
        raise C.Stop(reason)
    code, said = C.run([C.GODOT, "--path", ".", COMPARE, "--", "--parts=" + res(folder + "/parts.tres"), "--watch",
                        "--clips=" + source["clip"]])
    print("Watched %s clip %s (%s). Close it with the Close button." % (name, number, source["clip"]))


def history_path(name):
    return C.at(clips_of(name) + "/history.json")


def approve(name, number, replace=False, expect=None):
    reason = blocked(name, number)
    if reason:
        raise C.Stop(reason)
    cast, character = approved_ready(name)
    folder = "%s/candidates/%s" % (clips_of(name), number)
    source = C.read_json(C.at(folder + "/source.json"), {})
    clip = source.get("clip", "")
    if not CLIP_NAME.match(clip):
        raise C.Stop("candidate %s does not say which clip it is (source.json)" % number)
    if source.get("character") != character:
        raise C.Stop("the approved character has changed since candidate %s was checked on it: add the clip again" % number)
    revision = C.sha(C.at(folder + "/clip.glb"))[:16]
    if expect and expect != revision:
        raise C.Stop("candidate %s is not the revision that was reviewed (reviewed %s, it is now %s): "
                     "look at it again before approving." % (number, expect, revision))
    before_cast = read_text(C.at(cast))
    existing = (read_block(before_cast, "whole_clips") or {}).get(clip)
    if existing and not replace:
        raise C.Stop("%s already has a clip called %s (%s). Replacing it needs the user's explicit say-so; "
                     "then run this again with --replace." % (name, clip, existing))
    target = "%s/approved/%s.glb" % (clips_of(name), clip)
    aside = {path: path + ".before" for path in (target, target + ".import")}
    # A killed approval can leave a file nothing lists: it is in nobody's way.
    for path in aside:
        if os.path.exists(C.at(path)) and not existing:
            os.remove(C.at(path))
    entry = {"clip": clip, "candidate": number, "revision": revision,
             "approved": datetime.datetime.now().isoformat(timespec="seconds"), "replaced": existing}
    history = C.read_json(history_path(name), [])
    cast_written = False
    backed_up = []
    try:
        os.makedirs(C.at(clips_of(name) + "/approved"), exist_ok=True)
        for path, away in aside.items():
            if os.path.exists(C.at(path)):
                os.replace(C.at(path), C.at(away))
                backed_up.append(path)
        shutil.copyfile(C.at(folder + "/clip.glb"), C.at(target))
        if C.sha(C.at(target))[:16] != revision:
            raise C.Stop("the copy is not the clip that was reviewed")
        bring_in(target, source["kind"])
        write_text(C.at(cast), with_clip(before_cast, clip, res(target), source.get("take", "")))
        cast_written = True
        C.write_json(history_path(name) + ".tmp", history + [entry])
        os.replace(history_path(name) + ".tmp", history_path(name))
    except Exception as wrong:
        # Only what was moved aside is put back, and the files removed are only the replacements
        # (or, with nothing replaced, the copy just made).
        for path in aside:
            if (path in backed_up or not existing) and os.path.exists(C.at(path)):
                os.remove(C.at(path))
        for path in backed_up:
            os.replace(C.at(aside[path]), C.at(path))
        if cast_written:
            write_text(C.at(cast), before_cast)
        raise C.Stop("approving failed and %s is as it was: %s" % (name, wrong))
    for away in aside.values():
        if os.path.exists(C.at(away)):
            os.remove(C.at(away))
    print("%s: clip %s (candidate %s) is now in %s and listed in %s" % (name, clip, number, target, cast))
    print("The art changed: back up %s/%s to the private art repo. Commit %s." % (C.STORE, name, cast))


def main(words):
    if not words or words[0] in ("-h", "--help", "help"):
        print(__doc__)
        return 0
    command, rest = words[0], [word for word in words[1:] if not word.startswith("--")]
    flags = {word for word in words[1:] if word.startswith("--")}
    valued = {word.split("=", 1)[0]: word.split("=", 1)[1] for word in flags if "=" in word}
    try:
        if command == "add" and len(rest) == 3:
            add(*rest, take=valued.get("--take"), kind=valued.get("--kind"), travels="--travels" in flags,
                jump_ok=valued.get("--jump-ok"), still_ok=valued.get("--still-ok"))
        elif command == "list" and len(rest) == 1:
            listing(rest[0])
        elif command == "watch" and len(rest) == 2:
            watch(*rest)
        elif command == "approve" and len(rest) == 2:
            approve(rest[0], rest[1], replace="--replace" in flags, expect=valued.get("--expect"))
        else:
            print(__doc__)
            return 2
    except C.Stop as wrong:
        print("STOPPED: %s" % wrong)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
