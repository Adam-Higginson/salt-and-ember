"""Local model dictionary. Run python tools/art/models.py --help from a checkout."""
import argparse
import json
import os
from pathlib import Path
import re
import sys
import tempfile
from collections import defaultdict

import art

PROJECT = Path(art.PROJECT)
INDEX = Path("reports/model_dictionary.json")
FORMATS = {".glb", ".gltf", ".fbx"}
# Space-separated synonyms expand both ways. Comma-separated groups only
# share the tags after the bar. Never expand inferred terms a second time.
VOCABULARY = """
jug pitcher ewer carafe | water pouring pottery ceramic
pot cauldron stockpot saucepan | soup broth cooking kitchen vessel
kettle | water boiling tea kitchen vessel
cup mug | drink crockery kitchen
bowl | dishes dish soup crockery food serving kitchen
plate | dishes dish crockery food kitchen
pan skillet | frying kitchen cooking cookware
knife knives | cutlery chopping cutting cooking kitchen chef blade
ladle spoon | scoop serving stirring utensil kitchen
spatula | utensil cooking kitchen
cuttingboard choppingboard | board chopping cutting prep kitchen
cutting chopping | prep kitchen
stove, range, oven, cooker | hearth cooking kitchen galley
campfire firepit fire bonfire | campsite hearth cooking
firewood logs woodpile | fuel timber
wood wooden timber | plank
driftwood | wood wooden timber plank
bench | seat seating furniture
table, workbench, desk, counter | furniture
chair, armchair, stool | seat seating furniture
sofa couch | seat seating furniture
bed bunk | sleeping bedroom furniture
cupboard, cabinet, dresser, drawers, pantry | furniture storage
shelf shelves, bookshelf bookcase, rack | storage furniture
basket | container storage
chest, trunk, box, crate | container storage
candle chamberstick | light lighting lamp
lantern lamp | light lighting
boat rowboat skiff dinghy | vessel rowing
ship | sailing hull vessel
jetty dock pier quay | harbour port seaside
oar paddle | rowing boat
mooring, buoy | nautical
fish | seafood fishing
herring | fish seafood
fillet | fish seafood food ingredient
carrot carrots | vegetable food ingredient
leek leeks | vegetable food ingredient
onion onions | vegetable food ingredient
tomato tomatoes | vegetable food ingredient
potato potatoes | vegetable food ingredient
lettuce | vegetable food ingredient
thyme, sage, basil, sprig | herb herbs garnish seasoning ingredient plant
herb herbs | garnish seasoning ingredient plant
chilli chili pepper | spice ingredient food
bread, bun buns | food bakery
palm, pine | tree woodland forest vegetation
tree | woodland forest vegetation
bush shrub | plant foliage vegetation
flower flowers | blossom bloom plant vegetation
grass, clover, fern | foliage plant vegetation
rock stone boulder pebble | terrain
beehive hive | bees honey
crab | shellfish crustacean
gull, heron | bird seabird
boy, girl | kid child character
kid child | character
rug carpet mat | textile floor
painting portrait | artwork picture wall
cod, trout, salmon, sardine, mackerel | seafood fish ingredient
bucket pail | water container
barrel cask keg | storage container
book books | reading library
rope cord | nautical rigging
axe hatchet | tool woodcutting
path trail road | terrain
door doorway entrance | building
house, cottage, hut | home building
fence railing | boundary
sword sabre | blade weapon
bow, arrow | archery weapon
garlic | vegetable seasoning food ingredient
lavender | herb flower plant
spyglass telescope | navigation nautical
stair stairs | step staircase
cloth blanket | textile fabric
cushion pillow | textile fabric bedding
workbench | bench prep table
hearth | fireplace fire
log logs | wood timber
veg | vegetable produce
grey gray | colour
"""
ALIASES = defaultdict(set)
for line in VOCABULARY.strip().splitlines():
    names, related = line.split("|")
    for group in names.split(","):
        for word in group.split():
            ALIASES[word].update(group.split() + related.split())

REFERENCE = re.compile(r"""res://(assets/[^"'\n\r]+?\.(?:glb|gltf|fbx))(?=["'\s])""", re.I)


def words(text):
    spaced = re.sub(r"([a-z])([A-Z])", r"\1 \2", text)
    return re.findall(r"[^\W_]+", spaced.casefold())


def files(root, endings):
    for base, folders, names in os.walk(root):
        folders[:] = [f for f in folders if not f.startswith(".")]
        for name in names:
            if Path(name).suffix.lower() in endings:
                yield Path(base) / name


def references(project):
    uses = defaultdict(set)
    for folder in ("scripts", "scenes", "ui", "data", "addons/salt_ember"):
        for source in files(project / folder, {".gd", ".tscn", ".tres", ".json", ".dlg"}):
            text = source.read_text(encoding="utf-8", errors="replace")
            for match in REFERENCE.finditer(text):
                if "%" not in match[1] and "{" not in match[1]:
                    uses[match[1]].add(source.relative_to(project).as_posix())
    return uses


def preview(path):
    # Never substitute an unrelated sibling's image or a diffuse/normal map.
    options = [path.with_suffix(ext) for ext in (".png", ".jpg", ".webp")]
    if path.stem == "model" or path.stem == path.parent.name:
        options += [path.parent / name for name in ("thumbnail.png", "preview.png", "reference.png")]
    return next((p.name for p in options if p.is_file()), None)


def describe(key, path, local, uses, note=None):
    relative = Path(key)
    parts = relative.parts
    pack = parts[2] if parts[1] == "third_party" else parts[1]
    stem = relative.stem
    if stem in ("model", "source", "studio", "scene"):
        stem = " ".join(p for p in parts[3:-1] if p != "model") or relative.parent.name
    title = " ".join(words(stem))
    direct = set(words(str(relative.with_suffix(""))))
    tags = set(direct)
    kind = "model"
    if direct & {"clips", "anim", "anims", "animations", "ual1", "ual2"}:
        kind = "animation"
    elif "candidates" in parts:
        kind = "candidate"
    elif set(parts) & {"stages", "_kiln", "rig", "source_files", "source_face", "source_fingers"}:
        kind = "variant"
    if kind == "model" and relative.stem.lower().endswith("_light"):
        kind = "variant"
    tags.add(kind)
    description = title
    image = None
    if path:
        image = preview(path)
        sidecar = note or path.with_suffix(".model.json")
        if sidecar.is_file():
            meta = json.loads(sidecar.read_text(encoding="utf-8-sig"))
            if not isinstance(meta, dict):
                raise ValueError(f"Invalid metadata in {sidecar}")
            description = meta.get("description", title)
            extra = meta.get("tags", [])
            if not isinstance(description, str) or not isinstance(extra, list) or not all(
                    isinstance(tag, str) for tag in extra):
                raise ValueError(f"Invalid description or tags in {sidecar}")
            tags.update(words(" ".join(extra) + " " + description))
    for term in tags.copy():
        tags.update(ALIASES.get(term, ()))
    return dict(path="res://" + key, pack=pack, title=title, kind=kind,
                format=relative.suffix.lower()[1:], description=description,
                tags=sorted(tags), preview=image, used_by=sorted(uses),
                location="missing" if not path else ("here" if local else "main"))


def scan(project, main=None):
    paths = {}
    inherited = {}
    if main and main != project:
        for path in files(main / art.INSIDE, FORMATS):
            paths[path.relative_to(main).as_posix()] = (path, False)
    for path in files(project / "assets", FORMATS):
        key = path.relative_to(project).as_posix()
        # A worktree linked before a note was added may have the exact same
        # model but no note. Only inherit notes across verified hardlinks.
        if key in paths:
            original = paths[key][0]
            if (original.with_suffix(".model.json").is_file()
                    and not path.with_suffix(".model.json").exists()
                    and original.samefile(path)):
                inherited[key] = original.with_suffix(".model.json")
        paths[key] = (path, True)
    uses = references(project)
    rows = []
    for key in sorted(paths.keys() | uses.keys()):
        path, local = paths.get(key, (None, False))
        rows.append(describe(key, path, local, uses.get(key, ()), inherited.get(key)))
    # Same named exports in a pack can be alternatives. Never collapse paths.
    formats = defaultdict(set)
    for row in rows:
        if row["location"] != "missing":
            formats[row["pack"], row["title"]].add(row["format"])
    for row in rows:
        row["other_formats"] = sorted(formats[row["pack"], row["title"]] - {row["format"]})
    return rows


def search(rows, query, include_clips=False):
    wanted = set(words(query))
    matched = []
    for row in rows:
        if row["kind"] == "animation" and not include_clips:
            continue
        tags = set(row["tags"])
        if any(word not in tags and not (word.endswith("s") and word[:-1] in tags)
               for word in wanted):
            continue
        score = (row["location"] == "missing", -len(wanted & set(words(row["title"]))),
                 not row["used_by"], row["location"] != "here", row["kind"] != "model",
                 row["format"] == "fbx", row["format"] != "glb", row["path"])
        matched.append((score, row))
    return [row for _, row in sorted(matched, key=lambda pair: pair[0])]


def refresh(project, main):
    rows = scan(project, main)
    index = project / INDEX
    index.parent.mkdir(exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=index.parent, delete=False, mode="w",
                                     encoding="utf-8") as stream:
        json.dump(rows, stream, ensure_ascii=False, indent=2)
        stream.write("\n")
    os.replace(stream.name, index)
    return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("terms", nargs="*", help="Match all keywords, for example blue pitcher")
    parser.add_argument("--refresh", action="store_true", help="Rebuild the private local index")
    parser.add_argument("--clips", action="store_true", help="Include animation files")
    parser.add_argument("--json", action="store_true", help="Print full matching entries as JSON")
    parser.add_argument("--limit", type=int, default=12, help="Maximum results, 0 for all")
    parser.add_argument("--cached", action="store_true", help="Use last refresh, possibly stale")
    args = parser.parse_args()
    if args.limit < 0 or (args.cached and args.refresh):
        parser.error("Use a non-negative limit and choose either --cached or --refresh")
    home = art.main_checkout()
    root = Path(home) if home else PROJECT
    index = PROJECT / INDEX
    if args.cached:
        if not index.is_file():
            parser.error("No local dictionary yet. Run with --refresh first.")
        rows = json.loads(index.read_text(encoding="utf-8"))
    else:
        rows = refresh(PROJECT, root)
    if not any(r["location"] != "missing" and r["path"].startswith("res://assets/third_party/")
               for r in rows):
        print("Private models unavailable. Run py tools/art/art.py check before buying.",
              file=sys.stderr)
    found = search(rows, " ".join(args.terms), args.clips)
    shown = found[:args.limit or None]
    if args.json:
        print(json.dumps(shown, indent=2))
        return
    missing = sum(r["location"] == "missing" for r in rows)
    print(f"{len(found)} matches, showing {len(shown)}. "
          f"{len(rows) - missing} files and {missing} missing references indexed in {index}")
    for row in shown:
        print(f"[{row['location']}, {row['kind']}] {row['description']}  {row['path']}")
        if row["preview"]:
            base = root if row["location"] == "main" else PROJECT
            print("  image", (base / row["path"][6:]).with_name(row["preview"]))
        if row["used_by"]:
            print("  used by", ", ".join(row["used_by"][:3]))


if __name__ == "__main__":
    main()
