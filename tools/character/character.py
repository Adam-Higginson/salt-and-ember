"""Builds a game character from its recipe: one command, no flags to compose.

    python tools/character/character.py check NAME
    python tools/character/character.py build NAME [--force] [--no-shots]
    python tools/character/character.py shots NAME [CANDIDATE]
    python tools/character/character.py list [NAME]
    python tools/character/character.py approve NAME CANDIDATE [--replace]

A recipe is `data/characters/recipes/NAME.json` (see `docs/characters.md`). A
build never touches the approved character: it makes a numbered candidate in
`assets/third_party/characters/NAME/candidates/`, with the recipe it was made
from, its checks, its Blender source and its comparison sheets. `approve` is
the only thing that changes the approved copy, and it refuses to replace one
unless told `--replace`, which needs the user's explicit say-so.

VRoid Studio is never run: the face is an exported `.vrm` file.

Needs Blender 4.4 (`BLENDER`), Godot 4.7 (`GODOT`), Pillow, and the art cloned
into `assets/third_party/`.
"""
import datetime
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BLENDER = os.environ.get("BLENDER", "C:/Program Files/Blender Foundation/Blender 4.4/blender.exe")
GODOT = os.environ.get("GODOT", "C:/Godot/godot_console.exe")
RECIPES = "data/characters/recipes"
STORE = "assets/third_party/characters"
CAST = "data/characters/cast"
TUCK = "tools/vroid/head_on_body.py"
PARTS_FROM = "data/characters/vroid/boy_tucked.tres"
FACE_SHAPES = 57

# Every build option: how many numbers it takes, and the least and most each may be.
# The first number of "brow" may also be the word "auto".
OPTIONS = {
    "fit": (1, 0.6, 1.6),
    "move": (3, -0.05, 0.05),
    "neck": (1, 0.0, 0.15),
    "reach": (1, 1.0, 3.0),
    "round": (2, -0.5, 0.5),
    "brow": (3, -0.05, 1.0),
    "blush": (1, 0.0, 1.0),
    "tone": (1, 0.0, 1.0),
    "eyes": (2, -3.0, 3.0),
    "chin": (1, 0.0, 1.5),
    "nose": (2, 0.0, 0.02),
    "lines": (1, 0.0, 2.0),
    "brows": (1, 0.0, 2.0),
    "iris": (2, 0.0, 1.6),
}
FIELDS = {"name", "brief", "reference", "person", "technique", "body", "face", "options", "notes"}


class Stop(Exception):
    """Something the user has to put right; the message says what."""


def at(path):
    return os.path.join(ROOT, path)


def run(command, quiet=True):
    done = subprocess.run(command, cwd=ROOT, capture_output=True, text=True, errors="replace")
    return done.returncode, (done.stdout or "") + (done.stderr or "")


def sha(path):
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for block in iter(lambda: handle.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


# ---------------------------------------------------------------- the recipe
def numbers_of(value):
    return list(value) if isinstance(value, list) else [value]


def recipe_problems(recipe, name, files=True):
    """Everything wrong with a recipe, in words; empty when it is fit to build."""
    problems = []
    if not isinstance(recipe, dict):
        return ["the recipe must be one JSON object"]
    for key in sorted(set(recipe) - FIELDS):
        problems.append("unknown field '%s' (known: %s)" % (key, ", ".join(sorted(FIELDS))))
    if not re.fullmatch(r"[a-z][a-z0-9_]*", name):
        problems.append("the name '%s' must be lower-case letters, digits and underscores" % name)
    if recipe.get("name") != name:
        problems.append("\"name\" must be \"%s\", the file's own name" % name)
    if not str(recipe.get("brief", "")).strip():
        problems.append("\"brief\" is empty: say who this is and what they should look like")
    if recipe.get("technique") != "tucked_head":
        problems.append("\"technique\" must be \"tucked_head\" (the only one so far)")
    for key, ending in (("body", ".glb"), ("face", ".vrm")):
        path = recipe.get(key, "")
        if not isinstance(path, str) or not path.endswith(ending):
            problems.append("\"%s\" must be the path of a %s file" % (key, ending))
        elif files and not os.path.isfile(at(path)):
            problems.append("\"%s\": no file at %s (is the art cloned?)" % (key, path))
    if recipe.get("reference") and files and not os.path.isfile(at(recipe["reference"])):
        problems.append("\"reference\": no file at %s" % recipe["reference"])
    if recipe.get("person") and not os.path.isfile(at("data/people/%s.tres" % recipe["person"])):
        problems.append("\"person\": there is no data/people/%s.tres" % recipe["person"])
    options = recipe.get("options", {})
    if not isinstance(options, dict):
        return problems + ["\"options\" must be an object"]
    for key, value in options.items():
        if key not in OPTIONS:
            problems.append("unknown option '%s' (known: %s)" % (key, ", ".join(sorted(OPTIONS))))
            continue
        count, least, most = OPTIONS[key]
        given = numbers_of(value)
        if key == "brow" and given and given[0] == "auto":
            given = [0.0] + given[1:]
        if key == "brow" and len(given) == 2:
            given = given + [0.0]
        if len(given) != count:
            problems.append("option '%s' takes %d number%s" % (key, count, "" if count == 1 else "s"))
            continue
        for number in given:
            if isinstance(number, bool) or not isinstance(number, (int, float)):
                problems.append("option '%s': %r is not a number" % (key, number))
            elif not least <= number <= most:
                problems.append("option '%s': %s is outside %s to %s" % (key, number, least, most))
    return problems


def load_recipe(name):
    path = at("%s/%s.json" % (RECIPES, name))
    if not os.path.isfile(path):
        raise Stop("no recipe at %s/%s.json" % (RECIPES, name))
    try:
        with open(path, encoding="utf-8") as handle:
            recipe = json.load(handle)
    except json.JSONDecodeError as wrong:
        raise Stop("%s/%s.json is not valid JSON: %s" % (RECIPES, name, wrong))
    problems = recipe_problems(recipe, name)
    if problems:
        raise Stop("the recipe has problems:\n  - " + "\n  - ".join(problems))
    return recipe


def flags_of(options):
    flags = []
    for key in sorted(options):
        flags += ["--" + key, ",".join(str(number) for number in numbers_of(options[key]))]
    return flags


def tool_problems():
    problems = []
    for label, command, wanted in (("Blender", [BLENDER, "--version"], "Blender 4.4"),
                                   ("Godot", [GODOT, "--version"], "4.7")):
        try:
            _code, said = run(command)
        except OSError:
            problems.append("%s not found at %s (set %s)" % (label, command[0], label.upper()))
            continue
        first = said.strip().splitlines()[0] if said.strip() else ""
        if wanted not in first:
            problems.append("%s is '%s'; this pipeline is proven on %s" % (label, first, wanted))
    try:
        import PIL  # noqa: F401
    except ImportError:
        problems.append("Pillow is missing (pip install pillow): the sheets need it")
    if not os.path.isdir(at("assets/third_party")):
        problems.append("assets/third_party/ is missing: clone the art (see the art-assets skill)")
    return problems


# ---------------------------------------------------------------- candidates
def candidates_of(name):
    folder = at("%s/%s/candidates" % (STORE, name))
    if not os.path.isdir(folder):
        return []
    return sorted(entry for entry in os.listdir(folder) if re.fullmatch(r"\d{3}", entry))


def fingerprint(recipe):
    """What a build is made from: the same fingerprint means the same character."""
    parts = [json.dumps(recipe.get("options", {}), sort_keys=True), sha(at(recipe["body"])),
             sha(at(recipe["face"])), sha(at(TUCK))]
    return hashlib.sha256("|".join(parts).encode()).hexdigest()[:16]


def read_json(path, otherwise=None):
    if not os.path.isfile(path):
        return otherwise
    with open(path, encoding="utf-8") as handle:
        return json.load(handle)


def write_json(path, value):
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        json.dump(value, handle, indent=1)
        handle.write("\n")


def write_parts(model, out):
    """A CharacterParts resource whose whole body is [model], with the usual moves."""
    with open(at(PARTS_FROM), encoding="utf-8") as handle:
        text = handle.read()
    text, changed = re.subn(r'(?m)^whole = ".*"$', 'whole = "res://%s"' % model.replace("\\", "/"), text)
    if changed != 1:
        raise Stop("%s has no 'whole' line to copy from" % PARTS_FROM)
    with open(out, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)


def bring_into_godot(model):
    """Imports a model, hangs it on the game's skeleton names, and imports it again."""
    run([GODOT, "--headless", "--path", ".", "--import"])
    code, said = run([sys.executable, "tools/meshy/retarget_import.py", "meshy_graft", model])
    if code != 0:
        raise Stop("retargeting %s failed:\n%s" % (model, said[-800:]))
    run([GODOT, "--headless", "--path", ".", "--import"])
    if not os.path.isfile(at(model + ".import")):
        raise Stop("Godot did not import %s" % model)


def original_of(name, recipe):
    """The untouched body, as a character of its own, to stand beside every candidate."""
    folder = "%s/%s/original" % (STORE, name)
    mark = at(folder + "/body.sha")
    wanted = sha(at(recipe["body"]))
    if not os.path.isfile(mark) or open(mark).read().strip() != wanted:
        os.makedirs(at(folder), exist_ok=True)
        shutil.copyfile(at(recipe["body"]), at(folder + "/model.glb"))
        bring_into_godot(folder + "/model.glb")
        write_parts(folder + "/model.glb", at(folder + "/original.tres"))
        with open(mark, "w") as handle:
            handle.write(wanted)
    return folder + "/original.tres"


# ---------------------------------------------------------------- checks
def checks_of(report, recipe, game):
    """The technical checks: (level, what, how to fix). Levels are ok, warn and fail."""
    options = recipe.get("options", {})
    found = []

    def note(good, level, what, fix=""):
        found.append({"level": "ok" if good else level, "what": what, "fix": "" if good else fix})

    shapes = report.get("blend_shapes", 0)
    note(shapes == FACE_SHAPES, "fail", "face blend shapes: %d (wanted %d)" % (shapes, FACE_SHAPES),
         "the face file is not a VRoid export with its Fcl_* shapes; export it again as VRM")
    scale = report.get("scale", 0.0)
    note(0.55 <= scale <= 2.2, "fail", "head scaled by %.2f" % scale,
         "the eyes or the face's width were measured wrongly; give the eyes with \"eyes\": [x, z]")
    hair = report.get("hair_faces", 0)
    note(hair >= 400, "fail", "hair kept: %d triangles" % hair,
         "the hair was taken for skin; check the body's paint, or this body has no hair to keep")
    skin = report.get("meshy_skin_taken", 0)
    note(skin >= 150, "fail", "old face removed: %d triangles" % skin,
         "the old face was not found, so two faces will show; check the eyes were found")
    neck_foot, head_bone = report.get("neck_bottom"), report.get("meshy_head_bone")
    if neck_foot is not None and head_bone is not None:
        note(neck_foot < head_bone - 0.02, "warn",
             "neck reaches %.0f mm below the head bone" % ((head_bone - neck_foot) * 1000.0),
             "the neck's foot may show above the collar; raise \"neck\" (default 0.05)")
    gap = report.get("chin_gap")
    if gap is not None:
        stretched = float(numbers_of(options.get("chin", 0))[0]) > 0.0
        what = "chin %.0f mm short of the body's own, %s" % (gap * 1000.0, "closed by \"chin\"" if stretched else "left as it is")
        note(stretched or gap < 0.015, "warn", what, "the neck will look long; set \"chin\": 1")
    longer = report.get("longer", 1.0)
    note(0.75 <= longer <= 1.6, "warn", "lower face stretched by %.2f" % longer,
         "that is a lot; the body's chin may have been measured wrongly. Try \"chin\": 0.6")
    if game is not None:
        note(game.get("shapes", 0) == FACE_SHAPES, "fail",
             "blend shapes in the game: %d" % game.get("shapes", 0),
             "the import lost them; delete the candidate's .import files and build again with --force")
        note(game.get("moves", 0) >= 4, "fail", "moves photographed: %d of 4" % game.get("moves", 0),
             "the skeleton did not take the game's clips; the retarget step failed")
    return found


def print_checks(found):
    for check in found:
        mark = {"ok": "  ok  ", "warn": " WARN ", "fail": " FAIL "}[check["level"]]
        print("%s %s%s" % (mark, check["what"], ("  ->  " + check["fix"]) if check["fix"] else ""))


# ---------------------------------------------------------------- pictures
def take_shots(name, number, recipe):
    """Photographs the candidate beside the original in the game and lays out the sheets."""
    folder = "%s/%s/candidates/%s" % (STORE, name, number)
    original = original_of(name, recipe)
    faces = ("joy:Fcl_ALL_Joy=1,fun:Fcl_ALL_Fun=1,sorrow:Fcl_ALL_Sorrow=1,angry:Fcl_ALL_Angry=1,"
             "surprised:Fcl_ALL_Surprised=1,blink:Fcl_EYE_Close=1,aa:Fcl_MTH_A=1,oh:Fcl_MTH_O=1,ee:Fcl_MTH_I=1")
    game = {"shapes": 0, "moves": 0}
    with tempfile.TemporaryDirectory() as shots:
        code, said = run([GODOT, "--path", ".", "--quit-after", "6000", "res://scenes/tools/character_compare.tscn",
                          "--", "--parts=res://%s,res://%s/%s.tres" % (original, folder, name),
                          "--shots=" + shots.replace("\\", "/"), "--faces=" + faces, "--clips=Idle,Walk",
                          "--looks=left:20:0,right:-20:0,up:0:10,down:0:-10", "--turn=40"])
        for line in said.splitlines():
            match = re.search(r"COMPARE %s: face at [\d.]+ m, blend shapes (\d+)" % re.escape(name), line)
            if match:
                game["shapes"] = int(match.group(1))
        game["moves"] = sum(1 for clip in ("Idle_20", "Idle_60", "Walk_20", "Walk_60")
                            if os.path.isfile(os.path.join(shots, "%s_move_%s.png" % (name, clip))))
        evidence = at(folder + "/evidence")
        os.makedirs(evidence, exist_ok=True)
        open(os.path.join(evidence, ".gdignore"), "w").close()
        sheets = {
            "look": (["original_close_front_neutral,{n}_close_front_neutral,original_close_angle_neutral,"
                      "{n}_close_angle_neutral",
                      "original_talk_angle_neutral,{n}_talk_angle_neutral,original_play_front_neutral,"
                      "{n}_play_front_neutral"], "0.6"),
            "join": (["original_join_profile,{n}_join_profile,original_join_chin,{n}_join_chin",
                      "{n}_join_behind,{n}_turn_front,{n}_turn_angle,original_turn_angle"], "0.6"),
            "faces": (["{n}_close_front_neutral,{n}_close_front_joy,{n}_close_front_fun,{n}_close_front_sorrow,"
                       "{n}_close_front_angry",
                       "{n}_close_front_surprised,{n}_close_front_blink,{n}_close_front_aa,{n}_close_front_oh,"
                       "{n}_close_front_ee"], "0.5"),
            "motion": (["{n}_move_Idle_20,{n}_move_Idle_60,{n}_move_Walk_20,{n}_move_Walk_60",
                        "{n}_look_left,{n}_look_right,{n}_look_up,{n}_look_down"], "0.5"),
        }
        for called, (rows, scale) in sheets.items():
            run([sys.executable, "tools/vroid/sheet.py", shots, os.path.join(evidence, called + ".png")]
                + [row.format(n=name) for row in rows] + ["--scale", scale])
    return game


# ---------------------------------------------------------------- commands
def check(name):
    problems = tool_problems()
    try:
        load_recipe(name)
    except Stop as wrong:
        problems.append(str(wrong))
    if problems:
        raise Stop("\n".join(problems))
    print("%s: the recipe and the tools are fit to build" % name)


def build(name, force=False, shots=True):
    problems = tool_problems()
    if problems:
        raise Stop("\n".join(problems))
    recipe = load_recipe(name)
    made_from = fingerprint(recipe)
    for number in candidates_of(name):
        earlier = read_json(at("%s/%s/candidates/%s/build.json" % (STORE, name, number)), {})
        if earlier.get("fingerprint") == made_from and not force:
            print("%s: candidate %s was already built from exactly this recipe, body, face and tool." % (name, number))
            earlier_checks = read_json(at("%s/%s/candidates/%s/checks.json" % (STORE, name, number)), [])
            if any(c["level"] == "fail" for c in earlier_checks):
                print_checks(earlier_checks)
                raise Stop("candidate %s failed its checks when it was built, and nothing has changed since. "
                           "Change the recipe as the checks say, then build again." % number)
            print("Nothing rebuilt. Use --force to build it again, or `shots %s %s` for new pictures." % (name, number))
            return number
    numbers = candidates_of(name)
    number = "%03d" % (int(numbers[-1]) + 1 if numbers else 1)
    folder = "%s/%s/candidates/%s" % (STORE, name, number)
    os.makedirs(at(folder))
    print("%s: building candidate %s" % (name, number))
    code, said = run([BLENDER, "-b", "-P", TUCK, "--", recipe["body"], recipe["face"], folder]
                     + flags_of(recipe.get("options", {})))
    report = read_json(at(folder + "/head.json"))
    if report is None or not os.path.isfile(at(folder + "/model.glb")):
        shutil.rmtree(at(folder), ignore_errors=True)
        tail = [line for line in said.splitlines() if line.strip()][-12:]
        hint = ""
        if "no eye" in said.lower():
            hint = "\nThe body's eyes were not found. Give them with \"eyes\": [x, z] (metres from the middle, height)."
        raise Stop("Blender did not make the head:\n  " + "\n  ".join(tail) + hint)
    shutil.copyfile(at("%s/%s.json" % (RECIPES, name)), at(folder + "/recipe.json"))
    bring_into_godot(folder + "/model.glb")
    write_parts(folder + "/model.glb", at("%s/%s.tres" % (folder, name)))
    game = take_shots(name, number, recipe) if shots else None
    found = checks_of(report, recipe, game)
    write_json(at(folder + "/checks.json"), found)
    write_json(at(folder + "/build.json"), {
        "fingerprint": made_from, "built": datetime.datetime.now().isoformat(timespec="seconds"),
        "tool": sha(at(TUCK))[:16], "body": recipe["body"], "face": recipe["face"]})
    print_checks(found)
    worst = "fail" if any(c["level"] == "fail" for c in found) else "warn" if any(c["level"] == "warn" for c in found) else "ok"
    print("%s candidate %s: %s. Pictures: %s/evidence/" % (name, number, {"ok": "all checks pass", "warn": "built, with warnings", "fail": "FAILED its checks"}[worst], folder))
    if worst == "fail":
        raise Stop("candidate %s failed its checks; it is kept for looking at but should not be approved" % number)
    return number


def shots(name, number=None):
    recipe = load_recipe(name)
    numbers = candidates_of(name)
    if not numbers:
        raise Stop("%s has no candidates; build one first" % name)
    number = number or numbers[-1]
    if number not in numbers:
        raise Stop("%s has no candidate %s (it has %s)" % (name, number, ", ".join(numbers)))
    folder = "%s/%s/candidates/%s" % (STORE, name, number)
    # The recipe the candidate was built from, not today's: its own body stands beside it.
    as_built = read_json(at(folder + "/recipe.json"), recipe)
    game = take_shots(name, number, as_built)
    found = checks_of(read_json(at(folder + "/head.json"), {}), as_built, game)
    write_json(at(folder + "/checks.json"), found)
    print_checks(found)
    print("Pictures: %s/evidence/" % folder)


def listing(name=None):
    names = [name] if name else sorted(entry[:-5] for entry in os.listdir(at(RECIPES)) if entry.endswith(".json"))
    for each in names:
        approved = read_json(at("%s/%s/approved/approved.json" % (STORE, each)), {})
        print("%s: approved %s; candidates %s" % (each, approved.get("candidate", "none"),
                                                  ", ".join(candidates_of(each)) or "none"))


def approve(name, number, replace=False):
    if number not in candidates_of(name):
        raise Stop("%s has no candidate %s" % (name, number))
    source = "%s/%s/candidates/%s" % (STORE, name, number)
    needed = ("model.glb", "model.glb.import", "head.json", "recipe.json", "checks.json", "build.json")
    missing = [entry for entry in needed if not os.path.isfile(at(source + "/" + entry))]
    if missing:
        raise Stop("candidate %s is incomplete (no %s): its build did not finish. Build again."
                   % (number, ", ".join(missing)))
    found = read_json(at(source + "/checks.json"), [])
    if not found or any(c["level"] == "fail" for c in found):
        raise Stop("candidate %s failed its checks and cannot be approved" % number)
    target = "%s/%s/approved" % (STORE, name)
    already = read_json(at(target + "/approved.json"))
    if (already or os.path.isdir(at(target))) and not replace:
        raise Stop("%s already has an approved character (candidate %s). Replacing it needs the user's explicit "
                   "say-so; then run this again with --replace." % (name, (already or {}).get("candidate", "unknown")))
    # The approved copy is set aside, not deleted, until the new one is whole and imported.
    aside = target + "_before"
    if os.path.isdir(at(aside)):
        shutil.rmtree(at(aside))
    if os.path.isdir(at(target)):
        os.rename(at(target), at(aside))
    try:
        os.makedirs(at(target))
        for entry in ("model.glb", "head.json", "recipe.json", "checks.json", "build.json"):
            shutil.copyfile(at(source + "/" + entry), at(target + "/" + entry))
        for entry in ("work", "evidence"):
            if os.path.isdir(at(source + "/" + entry)):
                shutil.copytree(at(source + "/" + entry), at(target + "/" + entry))
        bring_into_godot(target + "/model.glb")
        write_json(at(target + "/approved.json"), {
            "candidate": number, "approved": datetime.datetime.now().isoformat(timespec="seconds"),
            "replaced": already.get("candidate") if already else None})
    except (Stop, OSError) as wrong:
        shutil.rmtree(at(target), ignore_errors=True)
        if os.path.isdir(at(aside)):
            os.rename(at(aside), at(target))
        raise Stop("approving failed and the approved character is as it was: %s" % wrong)
    if os.path.isdir(at(aside)):
        shutil.rmtree(at(aside))
    os.makedirs(at(CAST), exist_ok=True)
    cast = "%s/%s.tres" % (CAST, name)
    if not os.path.isfile(at(cast)):
        write_parts(target + "/model.glb", at(cast))
        print("wrote %s: commit it, so the game can name this character" % cast)
    print("%s: candidate %s is now the approved character (%s)" % (name, number, target))
    print("The art changed: back up %s/%s to the private art repo." % (STORE, name))


def main(words):
    if not words or words[0] in ("-h", "--help", "help"):
        print(__doc__)
        return 0
    command, rest = words[0], [word for word in words[1:] if not word.startswith("--")]
    flags = {word for word in words[1:] if word.startswith("--")}
    try:
        if command == "check" and len(rest) == 1:
            check(rest[0])
        elif command == "build" and len(rest) == 1:
            build(rest[0], force="--force" in flags, shots="--no-shots" not in flags)
        elif command == "shots" and len(rest) in (1, 2):
            shots(*rest)
        elif command == "list" and len(rest) <= 1:
            listing(*rest)
        elif command == "approve" and len(rest) == 2:
            approve(rest[0], rest[1], replace="--replace" in flags)
        else:
            print(__doc__)
            return 2
    except Stop as wrong:
        print("STOPPED: %s" % wrong)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
