"""One command for a builder-and-look loop (#632): run a builder, import, check
the sightlines, render named views, and write ONE labelled PNG sheet.

    py tools/render_loop/render_loop.py --scene res://scenes/prototype/intro/home_waters.tscn \
        --out C:/somewhere/outside/the/repo [--builder build_wood.py [--builder-arg X ...]] \
        [--views views.json] [--camera-views HeroView,Camera] [--no-viewpoint-views]

What it does, in order (it stops at the first step that fails, saying which):
  1. runs the builder (a Python script, run unchanged from the repo root),
  2. imports the project headless (so new files are known to Godot),
  3. runs the sightline check (tools/sightline/sightline.gd) for the scene,
  4. renders the views: the --views file (capture's format: a list of
     {"name", "position", "look_at", "fov"}), the --camera-views (names of
     cameras/markers in the scene) and one view from each SightViewpoint's eyes
     towards the SightTarget, named from_<viewpoint>,
  5. writes <out>/sheet.png (every picture labelled, each viewpoint's picture
     captioned with its verdict, and the sightline table at the foot) and
     <out>/sightline.json.

The out folder must be outside the repo. Exit code: 0 all went well, 1 a step
failed or a viewpoint's expectation was not met (the sheet is still written
when pictures exist), 2 the command line was wrong.
"""
import argparse
import json
import os
import re
import subprocess
import sys

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "quiet"))
import godot as quiet  # noqa: E402
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "turn"))
import turn  # noqa: E402

GODOT = os.environ.get("GODOT", "C:/Godot/godot.exe")
GODOT_CONSOLE = os.environ.get("GODOT_CONSOLE", "C:/Godot/godot_console.exe")


def slug(text):
    """The way the capture tool names a view in a file (CaptureNaming.slug)."""
    out = re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")
    return out or "x"


def inside(path, folder):
    p = os.path.abspath(path).replace("\\", "/").lower().rstrip("/")
    f = os.path.abspath(folder).replace("\\", "/").lower().rstrip("/")
    return p == f or p.startswith(f + "/")


def viewpoint_views(results, fov=60.0):
    """One view per viewpoint and target: from its eyes towards the target's middle.
    Returns (views, which result each view shows, by view name)."""
    views = []
    shown = {}
    for one in results:
        name = "from_" + one["viewpoint"]
        if name in shown:
            name += "_" + one["target"]
        shown[name] = one
        views.append({"name": name, "position": one["eye"], "look_at": one["target_at"],
                      "fov": fov})
    return views, shown


def caption_for(result):
    """The line under a viewpoint's picture."""
    text = "%s %d%%" % (result["verdict"].upper(), round(result["share"] * 100))
    if result["blocked_by"]:
        text += " - " + ", ".join(result["blocked_by"][:2])
    if result["expect"] != "any":
        text += "  [expected %s: %s]" % (result["expect"], "ok" if result["ok"] else "FAILED")
    return text


def table_lines(results):
    lines = []
    for one in results:
        lines.append("%s -> %s: %s, %d of %d points (%d%%)%s%s" % (
            one["viewpoint"], one["target"], one["verdict"].upper(), one["seen"], one["of"],
            round(one["share"] * 100),
            ("; blocked by " + ", ".join(one["blocked_by"])) if one["blocked_by"] else "",
            "" if one["expect"] == "any" else "  [expected %s: %s]" % (
                one["expect"], "ok" if one["ok"] else "FAILED")))
    return lines


def pictures_from(output):
    """The PNG paths the capture tool printed."""
    return [m.group(1).strip() for m in re.finditer(r"^CAPTURE: (.+\.png)\s*$", output,
                                                   re.MULTILINE)]


def find_picture(paths, view_name):
    """Which printed file is the picture of a view."""
    tail = "_" + slug(view_name) + ".png"
    for path in paths:
        if path.replace("\\", "/").endswith(tail):
            return path
    return None


def compose(tiles, table, title, path, cell_width=640, columns=2):
    """Writes the sheet. tiles: [(label, caption or "", ok or None, PNG path or None)]."""
    from PIL import Image, ImageDraw, ImageFont
    font = ImageFont.load_default(size=18)
    small = ImageFont.load_default(size=15)
    pad, head, foot = 12, 30, 24
    images = []
    for label, caption, ok, picture in tiles:
        image = None
        if picture and os.path.exists(picture):
            image = Image.open(picture).convert("RGB")
            image = image.resize((cell_width, round(image.height * cell_width / image.width)))
        images.append(image)
    cell_height = max([i.height for i in images if i] + [int(cell_width * 9 / 16)])
    rows = max((len(tiles) + columns - 1) // columns, 1)
    row_height = head + cell_height + foot
    table_height = (len(table) + 1) * 22 + pad if table else 0
    width = columns * (cell_width + pad) + pad
    height = 40 + rows * (row_height + pad) + table_height + pad
    sheet = Image.new("RGB", (width, height), (28, 28, 34))
    draw = ImageDraw.Draw(sheet)
    draw.text((pad, 10), title, fill=(240, 240, 240), font=font)
    for n, (label, caption, ok, _picture) in enumerate(tiles):
        x = pad + (n % columns) * (cell_width + pad)
        y = 40 + (n // columns) * (row_height + pad)
        draw.text((x, y + 4), label, fill=(240, 240, 240), font=font)
        if images[n] is None:
            draw.rectangle([x, y + head, x + cell_width, y + head + cell_height],
                           outline=(180, 60, 60))
            draw.text((x + 10, y + head + 10), "no picture", fill=(180, 60, 60), font=font)
        else:
            sheet.paste(images[n], (x, y + head))
        colour = (230, 230, 230) if ok is None else ((120, 220, 120) if ok else (240, 100, 100))
        draw.text((x, y + head + cell_height + 3), caption, fill=colour, font=small)
    y = 40 + rows * (row_height + pad)
    if table:
        draw.text((pad, y), "Sightlines", fill=(240, 240, 240), font=font)
        for n, line in enumerate(table):
            draw.text((pad, y + 24 + n * 22), line, fill=(210, 210, 210), font=small)
    sheet.save(path)


def step(name, command, cwd=REPO):
    print("== %s" % name, flush=True)
    done = subprocess.run(command, cwd=cwd, capture_output=True, text=True,
                          encoding="utf-8", errors="replace")
    return done


def fail(message):
    print("FAILED: %s" % message, file=sys.stderr)
    return 1


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--scene", required=True, help="res:// path of the scene to look at")
    parser.add_argument("--out", required=True, help="folder for the sheet (outside the repo)")
    parser.add_argument("--show", action="store_true", help="show the window while it renders")
    parser.add_argument("--builder", help="Python script to run first, unchanged")
    parser.add_argument("--builder-arg", action="append", default=[],
                        help="an argument for the builder (repeat for more)")
    parser.add_argument("--views", help="a JSON file of views in capture's format")
    parser.add_argument("--camera-views", default="", help="names of cameras/markers in the scene")
    parser.add_argument("--no-viewpoint-views", action="store_true",
                        help="don't add a picture from each SightViewpoint")
    parser.add_argument("--settle", default="120", help="physics ticks to wait before shooting")
    parser.add_argument("--cell-width", type=int, default=640)
    parser.add_argument("--skip-import", action="store_true")
    args = parser.parse_args(argv)
    out = os.path.abspath(args.out)
    if inside(out, REPO):
        print("--out is inside the repo; use a folder outside it.", file=sys.stderr)
        return 2
    os.makedirs(out, exist_ok=True)
    failed = False

    if args.builder:
        done = step("builder", [sys.executable, args.builder] + args.builder_arg)
        sys.stdout.write(done.stdout)
        if done.returncode != 0:
            sys.stderr.write(done.stderr)
            return fail("the builder exited with %d" % done.returncode)
    if not args.skip_import:
        done = step("import", turn.words(
            [GODOT_CONSOLE, "--headless", "--path", REPO, "--import", "--quit"]))
        if done.returncode != 0:
            return fail("the import exited with %d\n%s" % (done.returncode, done.stderr[-800:]))

    json_path = os.path.join(out, "sightline.json")
    # An old answer must never stand in for this run's.
    if os.path.exists(json_path):
        os.remove(json_path)
    done = step("sightline", [GODOT_CONSOLE, "--headless", "--path", REPO, "-s",
                              "res://tools/sightline/sightline.gd", "--", "--scene", args.scene,
                              "--json", json_path, "--settle", args.settle])
    print(done.stdout.strip())
    results = []
    if os.path.exists(json_path):
        with open(json_path, encoding="utf-8") as handle:
            results = json.load(handle)["results"]
    if done.returncode == 1:
        failed = True
    elif done.returncode == 3:
        print("(no sightline results: the scene has no SightTarget and SightViewpoint)")
    elif done.returncode != 0:
        sys.stderr.write(done.stderr[-800:])
        return fail("the sightline check exited with %d" % done.returncode)

    views = []
    if args.views:
        with open(args.views, encoding="utf-8") as handle:
            data = json.load(handle)
        views += data["views"] if isinstance(data, dict) else data
    by_view = {}
    if not args.no_viewpoint_views:
        found, by_view = viewpoint_views(results)
        views += found
    # The capture tool names a picture by the node's own name, whatever path was given.
    names = [v.strip().split("/")[-1] for v in args.camera_views.split(",") if v.strip()]
    camera_paths = [v.strip() for v in args.camera_views.split(",") if v.strip()]
    if not views and not names:
        names = ["scene"]
        camera_paths = ["scene"]
    # Not views.json: that could be the very file the views were read from.
    views_path = os.path.join(out, "generated_views.json")
    with open(views_path, "w", encoding="utf-8") as handle:
        json.dump(views, handle, indent=2)
    command = [GODOT, "--path", REPO, "-s", "res://tools/capture/capture.gd", "--",
               "--scene", args.scene, "--out", out, "--settle", args.settle, "--freeze",
               "--hide-ui"]
    if views:
        command += ["--views-file", views_path]
    if names:
        command += ["--views", ",".join(camera_paths)]
    done = step("render", quiet.command(command, args.show))
    paths = pictures_from(done.stdout)
    if done.returncode != 0 or not paths:
        sys.stderr.write(done.stdout[-1500:] + done.stderr[-800:])
        return fail("the render exited with %d" % done.returncode)

    tiles = []
    for view_name in names + [v["name"] for v in views]:
        result = by_view.get(view_name)
        tiles.append((view_name, caption_for(result) if result else "",
                      None if not result or result["expect"] == "any" else result["ok"],
                      find_picture(paths, view_name)))
    sheet = os.path.join(out, "sheet.png")
    compose(tiles, table_lines(results), "%s  |  %d views" % (args.scene, len(tiles)), sheet,
            cell_width=args.cell_width)
    print("SHEET: %s" % sheet)
    print("SIGHTLINES: %s" % json_path)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
