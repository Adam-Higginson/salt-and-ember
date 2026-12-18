"""Reads the screenplay and the film, so a director session can find its place.

    py tools/director/director.py works                     # which screenplays are here
    py tools/director/director.py scenes --work chapter-one
    py tools/director/director.py scene 1 --work chapter-one
    py tools/director/director.py notes --work chapter-one  # the development notes
    py tools/director/director.py shots                     # what the film actually implements
    py tools/director/director.py alt save twin_seat_wide --note "fov 36" --values '{"fov": 36}'
    py tools/director/director.py alt list our_protagonist

The screenplay is Adam's, and unpublished: it lives in private storage, never in this repo. Set
SALT_EMBER_SCREENPLAY_DIR to say where, or keep it in `salt-and-ember-notes/director/screenplay`
beside the project, which is where this looks by default.

A screenplay is any `.txt` in that folder; its name is the work id, so `chapter-one.txt` is the
work `chapter-one`. Nothing here is specific to one chapter.

Scene text is printed exactly as written. This deliberately does not reformat the screenplay: the
layout carries meaning, and a director reading their own words should see their own words.
"""
import argparse
import datetime
import json
import os
import re
import sys

PROJECT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FILM = os.path.join(PROJECT, "data", "dialogue", "opening_cinematic.dlg")

# `SCENE 1 -- BEYOND THE HORIZON`, however the dash survived the conversion.
SCENE = re.compile(r"^SCENE\s+(\d+)\s*[-\u2010-\u2015]+\s*(.+?)\s*$")
NOTES = re.compile(r"^DEVELOPMENT NOTES\b", re.I)
PAGE = re.compile(r"^\s*\d+\.\s*$")


def store() -> str:
    """Where the screenplays are: the override, else beside the project, wherever that is.

    Walks up from the project so it finds the same folder from the main checkout and from a
    worktree several levels down.
    """
    told = os.environ.get("SALT_EMBER_SCREENPLAY_DIR")
    if told:
        return told
    here = PROJECT
    while True:
        guess = os.path.join(here, "salt-and-ember-notes", "director", "screenplay")
        if os.path.isdir(guess):
            return guess
        parent = os.path.dirname(here)
        if parent == here:
            return ""
        here = parent


def works() -> list:
    folder = store()
    if not folder or not os.path.isdir(folder):
        return []
    return sorted(os.path.splitext(name)[0] for name in os.listdir(folder)
                  if name.lower().endswith(".txt"))


def read(work: str) -> list:
    folder = store()
    if not folder:
        raise SystemExit(
            "No screenplay store. Set SALT_EMBER_SCREENPLAY_DIR, or put the screenplay in "
            "salt-and-ember-notes/director/screenplay beside the project.")
    path = os.path.join(folder, f"{work}.txt")
    if not os.path.exists(path):
        found = works()
        raise SystemExit(f"No screenplay called {work!r} in {folder}. "
                         + (f"There is: {', '.join(found)}" if found else "It is empty."))
    with open(path, encoding="utf-8", errors="replace") as handle:
        return handle.read().splitlines()


def scenes_in(lines: list) -> list:
    """Every scene: its number, title, id and the lines it covers.

    A scene runs to the next scene heading or to the development notes, which are explicitly not
    part of the playable script.
    """
    marks = []
    for number, line in enumerate(lines):
        found = SCENE.match(line.strip())
        if found:
            marks.append((number, int(found.group(1)), found.group(2)))
        elif NOTES.match(line.strip()) and marks:
            marks.append((number, 0, ""))
            break
    found = []
    for index, (start, number, title) in enumerate(marks):
        if not number:
            continue
        end = marks[index + 1][0] if index + 1 < len(marks) else len(lines)
        slug = re.sub(r"[^a-z0-9]+", "-", title.lower()).strip("-")
        found.append({"number": number, "title": title, "id": f"scene-{number:02d}-{slug}",
                      "start": start, "end": end})
    return found


def tidy(lines: list) -> list:
    """Drop the page numbers the page breaks left behind."""
    return [line for line in lines if not PAGE.match(line)]


def show_works(args: argparse.Namespace) -> int:
    folder = store()
    found = works()
    if not found:
        print(f"No screenplays in {folder or '(no store found)'}.")
        return 1
    print(f"Screenplays in {folder}:")
    for work in found:
        scenes = scenes_in(read(work))
        last = f", scenes 1 to {scenes[-1]['number']}" if scenes else ", no scenes found"
        print(f"  {work}{last}")
    return 0


def show_scenes(args: argparse.Namespace) -> int:
    lines = read(args.work)
    found = scenes_in(lines)
    if not found:
        print(f"No scene headings in {args.work}. Expected lines like 'SCENE 1 -- TITLE'.")
        return 1
    for scene in found:
        print(f"{scene['number']:>3}. {scene['title']:<28} {scene['id']}")
    print(f"\n{len(found)} scenes in {args.work}.")
    return 0


def show_scene(args: argparse.Namespace) -> int:
    lines = read(args.work)
    for scene in scenes_in(lines):
        if scene["number"] == args.number:
            body = tidy(lines[scene["start"]:scene["end"]])
            while body and not body[-1].strip():
                body.pop()
            print("\n".join(body))
            return 0
    print(f"{args.work} has no scene {args.number}.", file=sys.stderr)
    return 1


def show_notes(args: argparse.Namespace) -> int:
    lines = read(args.work)
    for number, line in enumerate(lines):
        if NOTES.match(line.strip()):
            print("\n".join(tidy(lines[number:])))
            return 0
    print(f"{args.work} has no development notes.")
    return 1


def show_shots(args: argparse.Namespace) -> int:
    """Section and camera, paired, from the film itself -- what is really built."""
    path = args.dlg or FILM
    if not os.path.exists(path):
        print(f"No such film: {path}", file=sys.stderr)
        return 1
    with open(path, encoding="utf-8") as handle:
        lines = handle.read().splitlines()
    found = []
    for line in lines:
        if line.startswith("~"):
            found.append([line[1:].strip(), ""])
        elif line.startswith("@shot") and found and not found[-1][1]:
            parts = line.split()
            found[-1][1] = parts[1] if len(parts) > 1 else "?"
    for section, camera in found:
        print(f"{section:<22}{camera or '(keeps the shot before it)'}")
    print(f"\n{len(found)} sections in {os.path.basename(path)}.")
    return 0


def alternatives() -> str:
    """Where kept arrangements live: beside the screenplay, so every worktree sees the same ones.

    A `reports/` folder dies with its worktree, and "restore the previous version" a week later
    is the whole point of keeping one. Falls back to this worktree when there is no store.
    """
    told = os.environ.get("SALT_EMBER_DIRECTOR_DIR")
    if told:
        return told
    folder = store()
    if folder:
        return os.path.join(os.path.dirname(folder), "alternatives")
    return os.path.join(PROJECT, "reports", "director", "alternatives")


def alt_path(shot: str) -> str:
    os.makedirs(alternatives(), exist_ok=True)
    safe = re.sub(r"[^a-z0-9_-]+", "-", shot.lower()).strip("-") or "shot"
    return os.path.join(alternatives(), f"{safe}.jsonl")


def alt_save(args: argparse.Namespace) -> int:
    """Keep a camera arrangement so it can be returned to. Experimental, never a source change."""
    if args.values:
        try:
            values = json.loads(args.values)
        except ValueError as problem:
            print(f"--values is not JSON: {problem}", file=sys.stderr)
            return 1
    else:
        values = json.loads(sys.stdin.read())
    record = {"shot": args.shot, "note": args.note,
              "when": datetime.datetime.now().isoformat(timespec="seconds"), "values": values}
    kept = alt_path(args.shot)
    with open(kept, "a", encoding="utf-8") as handle:
        handle.write(json.dumps(record) + "\n")
    with open(kept, encoding="utf-8") as handle:
        so_far = sum(1 for line in handle if line.strip())
    print(f"Kept as alternative {so_far} of {args.shot} in {kept}")
    return 0


def alt_list(args: argparse.Namespace) -> int:
    path = alt_path(args.shot)
    if not os.path.exists(path):
        print(f"No alternatives kept for {args.shot}.")
        return 1
    with open(path, encoding="utf-8") as handle:
        for index, line in enumerate(handle, 1):
            record = json.loads(line)
            print(f"{index}. {record['when']}  {record['note'] or '(no note)'}")
            print(f"   camera {json.dumps(record['values'])}")
    return 0


def alt_show(args: argparse.Namespace) -> int:
    """Print the live.py command that puts an alternative back."""
    path = alt_path(args.shot)
    if not os.path.exists(path):
        print(f"No alternatives kept for {args.shot}.", file=sys.stderr)
        return 1
    with open(path, encoding="utf-8") as handle:
        records = [json.loads(line) for line in handle if line.strip()]
    if not 1 <= args.index <= len(records):
        print(f"{args.shot} has {len(records)} alternatives, not {args.index}.", file=sys.stderr)
        return 1
    values = dict(records[args.index - 1]["values"])
    values.setdefault("shot", args.shot)
    print(f"camera {json.dumps(values)}")
    return 0


def main(argv: list = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    jobs = parser.add_subparsers(dest="job", required=True)

    jobs.add_parser("works", help="the screenplays in the store")

    listing = jobs.add_parser("scenes", help="the scenes of one screenplay")
    listing.add_argument("--work", required=True)

    one = jobs.add_parser("scene", help="one scene, exactly as written")
    one.add_argument("number", type=int)
    one.add_argument("--work", required=True)

    notes = jobs.add_parser("notes", help="the development notes")
    notes.add_argument("--work", required=True)

    shots = jobs.add_parser("shots", help="the sections and cameras the film implements")
    shots.add_argument("--dlg", help=f"default {os.path.relpath(FILM, PROJECT)}")

    alt = jobs.add_parser("alt", help="keep and recall camera arrangements")
    kinds = alt.add_subparsers(dest="kind", required=True)
    saving = kinds.add_parser("save")
    saving.add_argument("shot")
    saving.add_argument("--note", default="")
    saving.add_argument("--values", help="JSON of the camera values, or give them on stdin")
    for name in ("list",):
        sub = kinds.add_parser(name)
        sub.add_argument("shot")
    showing = kinds.add_parser("show", help="print the live.py camera command to restore one")
    showing.add_argument("shot")
    showing.add_argument("index", type=int)

    args = parser.parse_args(argv)
    jobs_by_name = {"works": show_works, "scenes": show_scenes, "scene": show_scene,
                    "notes": show_notes, "shots": show_shots}
    if args.job in jobs_by_name:
        return jobs_by_name[args.job](args)
    return {"save": alt_save, "list": alt_list, "show": alt_show}[args.kind](args)


if __name__ == "__main__":
    sys.exit(main())
