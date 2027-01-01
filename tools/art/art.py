"""The private art, in a worktree, without copying gigabytes of it.

    py tools/art/art.py check     # can this session judge how the game looks?
    py tools/art/art.py link      # bring the art and import cache in from main
    py tools/art/art.py import    # then have Godot import it, in its turn
    py tools/art/art.py import --main   # keep the main checkout's cache up to date
    py tools/art/art.py unlink    # take this worktree's linked art away again
    py tools/art/art.py unshare <path>   # before CHANGING a linked file
    py tools/art/art.py share-cache      # an older worktree: share its cache too

`check` is the preflight. Run it before you judge anything a player sees: a
worktree with no art renders every character as a coloured block, and nothing
in Godot or the live tools says so. It exits 0 when this session is fit for
visual work and 1 when it is not.

`link` hardlinks each file instead of copying it, so a second worktree costs
kilobytes rather than 4.7 GB. Hardlinks are also why this is safe: every link
is an equal name for the same data, so deleting a worktree only removes that
worktree's names. The canonical copy keeps its own, and the data stays. A
junction is not safe that way -- a recursive delete follows it and empties the
original, which is how the art was lost once before.

**Writing to a linked file writes to the original.** A hardlink is not a copy:
the two names share one piece of data, so an ordinary in-place write in a
worktree reaches the main checkout and the private art repo with it. Measured
here: `open(path, "wb")`, `r+b`, append and `shutil.copy2` over an existing
file all change the original; only an atomic rename over it (`os.replace`) and
delete-then-create do not, because those make a new file. So before changing
any file under the art, run `unshare` on it (or on its folder): it gives this
worktree its own copy of each shared file and leaves the original alone. Making
a NEW file is always safe -- nothing is sharing it yet.

`.import` files are copied, not linked: Godot rewrites them to match each
project's own import cache, and a shared one would let a worktree's import
reach into the canonical copy. `.git` is skipped, because a worktree wants the
files, not the art repo's history. Generating new art still wants a real clone
(see the `art-assets` skill).

`link` also starts a worktree that has never been imported on the main
checkout's import cache. Without it Godot converts every picture, sound and
model again. You still import afterwards: Godot checks each file against the
cache and converts only what this branch changed. Unlike the art, the cache
needs no `unshare`: measured on pictures, sounds, models and scenes, a reimport
makes a new file and leaves the one it was linked to alone.

`import` waits for any other import or big test run to finish first
(tools/turn/turn.py). `import --main` imports the main checkout, and only if it
has something to import, so it is cheap to run after every merge.

`share-cache` is for a worktree that was imported without that start, and so
keeps its own 3.5 to 4.4 GB of cache (#1159). Only files whose whole contents
match the main checkout's are linked.
"""

import argparse
import concurrent.futures
import csv
import filecmp
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile


HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "turn"))
import turn  # noqa: E402

GODOT = os.environ.get("GODOT", "C:/Godot/godot_console.exe")
INSIDE = os.path.join("assets", "third_party")
COPY_NOT_LINK = (".import",)
SKIP = (".git",)
CACHE = os.path.join(".godot", "imported")
# The settings each file had when `import --main` last imported it.
SETTINGS = os.path.join(".godot", "salt_ember_import_settings.json")
# Smaller files save next to nothing, and Godot's .md5 notes are among them.
WORTH_SHARING = 16 * 1024
# The kinds of file in the art that Godot always imports.
IMPORTED = (".glb", ".gltf", ".fbx", ".png", ".jpg", ".jpeg", ".webp", ".svg", ".exr", ".hdr",
            ".ogg", ".wav", ".mp3", ".ttf", ".otf")
# Godot's notes on what it has already imported. Everything else in .godot stays
# behind: editor layouts, and export_credentials.cfg above all.
CACHE_NOTES = ("uid_cache.bin", "global_script_class_cache.cfg",
               "scene_groups_cache.cfg", "extension_list.cfg", ".gdignore")


def main_checkout():
    """The folder of the main checkout this worktree belongs to. "" if not found."""
    try:
        common = subprocess.run(["git", "rev-parse", "--git-common-dir"], cwd=PROJECT,
                                capture_output=True, text=True, check=True).stdout.strip()
    except (OSError, subprocess.CalledProcessError):
        return ""
    return os.path.dirname(os.path.abspath(os.path.join(PROJECT, common)))


def canonical():
    """The main checkout's art, which every worktree shares. "" if not found."""
    main = main_checkout()
    if not main:
        return ""
    art = os.path.join(main, INSIDE)
    return art if os.path.isdir(art) else ""


def survey(art):
    """What is in an art folder: its packs, its files, and how it got there."""
    if not os.path.isdir(art):
        return {"there": False, "packs": [], "files": 0, "kind": "missing"}
    packs = sorted(name for name in os.listdir(art)
                   if os.path.isdir(os.path.join(art, name)) and not name.startswith("."))
    files = sum(len(names) for _, _, names in os.walk(art))
    counts = {pack: sum(len(names) for _, _, names in os.walk(os.path.join(art, pack)))
              for pack in packs}
    empty = sorted(pack for pack, count in counts.items() if count == 0)
    if os.path.islink(art) or _is_junction(art):
        kind = "a junction"
    elif os.path.exists(os.path.join(art, ".git")):
        # A worktree or submodule has `.git` as a FILE, not a folder. Missing
        # that once meant `unlink` would delete a real repository's art (#616).
        kind = "a clone"
    elif _shares_data(art):
        kind = "hardlinked"
    else:
        kind = "a copy"
    return {"there": True, "packs": packs, "files": files, "kind": kind,
            "counts": counts, "empty": empty}


def _is_junction(path):
    """Windows calls a directory junction a reparse point, not a symlink."""
    if os.name != "nt":
        return False
    try:
        return bool(os.lstat(path).st_file_attributes & 0x400)  # REPARSE_POINT
    except (OSError, AttributeError):
        return False


def _shares_data(art):
    """True if files here are hardlinks, i.e. something else names the same data."""
    for folder, _, names in os.walk(art):
        for name in names:
            if name.endswith(COPY_NOT_LINK):
                continue
            try:
                if os.stat(os.path.join(folder, name)).st_nlink > 1:
                    return True
            except OSError:
                pass
            return False
    return False


def check(args):
    art = os.path.join(PROJECT, INSIDE)
    here = survey(art)
    source = canonical()
    if not here["there"]:
        print("VISUAL WORK: NOT READY -- there is no %s here." % INSIDE)
        print("  Every character renders as a coloured block and no picture shows the real")
        print("  art. Composition you can still judge; a face, a pose or a material you")
        print("  cannot, and nothing else will warn you.")
        print("  Fix: py tools/art/art.py link" if source else
              "  The main checkout has no art either: see the `art-assets` skill.")
        return 1
    if here["files"] == 0:
        print("VISUAL WORK: NOT READY -- %s is there but empty." % INSIDE)
        print("  A folder with no art in it is the same as no art: every character is a")
        print("  coloured block. Fix: py tools/art/art.py link")
        return 1
    missing: list[str] = []
    short: list[str] = []
    expected: dict[str, int] = {}
    if source and os.path.abspath(source) != os.path.abspath(art):
        theirs = survey(source)
        expected = theirs["counts"]
        missing = sorted(set(theirs["packs"]) - set(here["packs"]))
        # A pack can be present and still be missing its models.
        short = sorted(pack for pack, count in expected.items()
                       if pack in here["counts"] and here["counts"][pack] < count)
    if missing or short or here["empty"]:
        print("VISUAL WORK: PARTLY READY -- %d packs, %s." % (len(here["packs"]), here["kind"]))
        if missing:
            print("  Missing: %s" % ", ".join(missing))
        if here["empty"]:
            print("  Empty: %s" % ", ".join(here["empty"]))
        if short:
            print("  Short of files: %s" % ", ".join("%s (%d of %d)"
                  % (pack, here["counts"][pack], expected[pack]) for pack in short))
        print("  Anything drawn from those is a placeholder, and the game will not say so.")
        print("  Fix: py tools/art/art.py link")
        return 1
    print("VISUAL WORK: ready -- %d files in %d packs, %s."
          % (here["files"], len(here["packs"]), here["kind"]))
    if here["kind"] == "a junction":
        print("  Careful: a junction. Deleting this worktree can empty the original.")
        print("  Prefer hardlinks: py tools/art/art.py unlink, then link.")
    return 0


def link(args):
    art = os.path.join(PROJECT, INSIDE)
    source = args.source or canonical()
    if not source or not os.path.isdir(source):
        sys.exit("no art to link from. Give --source, or clone it (see the `art-assets` skill)")
    if os.path.abspath(source) == os.path.abspath(art):
        sys.exit("that is this worktree's own art: nothing to do")
    if _is_junction(art) or os.path.islink(art):
        sys.exit("%s is a junction. Remove the junction itself first (never its contents, "
                 "which are the original art), then link again" % INSIDE)
    if os.path.isdir(art) and os.listdir(art):
        sys.exit("%s already has art here (%s). Leaving it alone: `unlink` first if you "
                 "meant to replace it" % (INSIDE, survey(art)["kind"]))
    linked = copied = 0
    for folder, folders, names in os.walk(source):
        folders[:] = [name for name in folders if name not in SKIP]
        under = os.path.relpath(folder, source)
        mine = os.path.join(art, under) if under != "." else art
        os.makedirs(mine, exist_ok=True)
        for name in names:
            # A worktree or submodule keeps `.git` as a FILE, so skipping it
            # among the folders is not enough: linked in, it would make this
            # tree survey as a clone, and `unlink` would then refuse it.
            if name in SKIP:
                continue
            there, here = os.path.join(folder, name), os.path.join(mine, name)
            if os.path.exists(here):
                continue
            if name.endswith(COPY_NOT_LINK):
                shutil.copy2(there, here)
                copied += 1
            else:
                try:
                    os.link(there, here)
                    linked += 1
                except OSError:
                    # Another drive, or a filesystem with no hardlinks.
                    shutil.copy2(there, here)
                    copied += 1
    print("linked %d files and copied %d from %s" % (linked, copied, source))
    print("the art costs this worktree almost no disk: the data is the same data")
    start_cache()
    return check(args)


def _all(rule, things):
    """[rule] of each thing, in order, several at once: opening thousands of small
    files is mostly waiting for the antivirus to look at each."""
    with concurrent.futures.ThreadPoolExecutor(16) as pool:
        return list(pool.map(rule, things))


def _made_from(source):
    """The cache files Godot makes from [source], and a mark of its settings."""
    with open(source + ".import", encoding="utf-8", errors="replace") as told:
        record = told.read()
    return (set(re.findall(r'res://\.godot/imported/([^"]+)"', record)),
            hashlib.md5(record.encode("utf-8")).hexdigest())


def _imports(project):
    """Every file Godot imports in [project], with what _made_from says of it."""
    sources = []
    for folder, folders, names in os.walk(project):
        folders[:] = [name for name in folders if not name.startswith(".")]
        if ".gdignore" in names:
            folders[:] = []
            continue
        here = set(names)
        # A record whose file has gone is nothing to import.
        sources += [os.path.join(folder, name) for name in names if name + ".import" in here]
    return [(source, made, mark)
            for source, (made, mark) in zip(sources, _all(_made_from, sources)) if made]


def _never_imported(theirs):
    """How many files here the cache in [theirs] has nothing for."""
    had = set(os.listdir(theirs))
    return sum(not made <= had for _, made, _ in _imports(PROJECT))


def _changed_since(source, project, had):
    """Whether [source] has changed since [project]'s cache was made from it.

    Only a file newer than Godot's note on it is read: a checkout makes files
    newer without changing them, so the date alone is not enough.
    """
    inside = os.path.relpath(source, project).replace(os.sep, "/")
    note = "%s-%s.md5" % (os.path.basename(source),
                          hashlib.md5(("res://" + inside).encode("utf-8")).hexdigest())
    if note not in had:
        return True
    note = os.path.join(project, CACHE, note)
    if os.path.getmtime(source) <= os.path.getmtime(note):
        return False
    with open(note, encoding="utf-8") as told:
        then = re.search(r'source_md5="(\w+)"', told.read())
    with open(source, "rb") as now:
        return then is None or then.group(1) != hashlib.md5(now.read()).hexdigest()


def _to_import(project):
    """How many files in [project] Godot has to import, or 0 when it has none to.

    Files that changed are only looked for when none is missing, as it is slower.
    """
    cache = os.path.join(project, CACHE)
    had = set(os.listdir(cache)) if os.path.isdir(cache) else set()
    # A new file has no .import record until Godot first sees it.
    new = 0
    for folder, folders, names in os.walk(os.path.join(project, INSIDE)):
        folders[:] = [name for name in folders if not name.startswith(".")]
        if ".gdignore" in names:
            folders[:] = []
            continue
        new += sum(name.lower().endswith(IMPORTED) and name + ".import" not in names
                   for name in names)
    found = _imports(project)
    lacking = sum(not made <= had for _, made, _ in found)
    if new or lacking:
        return new + lacking
    # Changed settings leave the source and the old cache files as they were.
    then = _settings_then(project)
    other = sum(then.get(os.path.relpath(source, project)) != mark for source, _, mark in found)
    if other:
        return other
    return sum(_all(lambda one: _changed_since(one[0], project, had), found))


def _settings_then(project):
    try:
        with open(os.path.join(project, SETTINGS), encoding="utf-8") as told:
            return json.load(told)
    except (OSError, ValueError):
        return {}


def _note_settings(project):
    """Remembers the settings everything has now, as just imported."""
    now = {os.path.relpath(source, project): mark for source, _, mark in _imports(project)}
    with open(os.path.join(project, SETTINGS), "w", encoding="utf-8") as tell:
        json.dump(now, tell)


def import_art(args):
    project = PROJECT
    if args.main:
        project = main_checkout()
        if not project:
            sys.exit("there is no main checkout to import")
        if not _to_import(project):
            print("the main checkout's import cache is up to date")
            return 0
    with turn.take("an import"):
        # Another session may have done it while this one waited.
        if args.main:
            if not _to_import(project):
                print("the main checkout's import cache is up to date")
                return 0
            why = _open_in_godot(project)
            if why:
                print("NOT IMPORTED: in the main checkout, %s. Close it and try again" % why)
                return 1
        code = turn.run([GODOT, "--headless", "--path", project, "--import"])
        if args.main and code == 0:
            _note_settings(project)
    if args.main and code == 0:
        # Godot can end happily without having imported everything.
        left = _to_import(project)
        print("the main checkout is imported" + (
            ", but %d files still have nothing in its cache" % left if left else ""))
    return code


def start_cache():
    """Start a never-imported worktree on the main checkout's import cache.

    Gives back whether it did. Not doing it is never an error: the first import
    is only slower.
    """
    main = main_checkout()
    theirs = os.path.join(main, CACHE) if main else ""
    mine = os.path.join(PROJECT, CACHE)
    if not theirs or not os.path.isdir(theirs) \
            or os.path.abspath(main) == os.path.abspath(PROJECT):
        print("import cache: none to start from, so the first import does all of it")
        return False
    if os.path.lexists(os.path.dirname(mine)):
        print("import cache: this worktree already has a .godot, left alone "
              "(`share-cache` can still save its disk space)")
        return False
    # An import there could be halfway through a file.
    why = _open_in_godot(main)
    if why:
        print("import cache: NOT shared, because in the main checkout %s. The first "
              "import here will convert everything, which is slow. To avoid that, "
              "close it, then `unlink` and `link` again" % why)
        return False
    os.makedirs(mine)
    linked = copied = 0
    for entry in os.scandir(theirs):
        if not entry.is_file(follow_symlinks=False):
            continue
        here = os.path.join(mine, entry.name)
        if entry.stat().st_size >= WORTH_SHARING:
            try:
                os.link(entry.path, here)
                linked += 1
                continue
            except OSError:
                pass  # Another drive, or a filesystem with no hardlinks.
        shutil.copy2(entry.path, here)
        copied += 1
    # The notes go last: stopped halfway, Godot finds files missing and makes
    # them, rather than finding notes that say they are all there.
    for name in CACHE_NOTES:
        if os.path.isfile(os.path.join(main, ".godot", name)):
            shutil.copy2(os.path.join(main, ".godot", name), os.path.join(PROJECT, ".godot"))
    scans = os.path.join(main, ".godot", "editor")
    for name in os.listdir(scans) if os.path.isdir(scans) else []:
        if name.startswith("filesystem_cache"):
            os.makedirs(os.path.join(PROJECT, ".godot", "editor"), exist_ok=True)
            shutil.copy2(os.path.join(scans, name), os.path.join(PROJECT, ".godot", "editor"))
    print("import cache: linked %d files and copied %d. Next, py tools/art/art.py import: "
          "only what differs from the main checkout is converted" % (linked, copied))
    behind = _never_imported(theirs)
    if behind:
        print("import cache: the main checkout lacks %d of the converted files needed here, so "
              "this import makes them. Every new worktree starts from that cache: to bring "
              "it up to date, py tools/art/art.py import --main" % behind)
    return True


def unlink(args):
    art = os.path.join(PROJECT, INSIDE)
    here = survey(art)
    if not here["there"]:
        print("no art here already")
        return 0
    if here["kind"] == "a junction":
        sys.exit("%s is a junction, not a linked tree. Remove the junction itself "
                 "(`cmd /c rmdir \"%s\"`), which leaves the original alone" % (INSIDE, art))
    if here["kind"] == "a clone":
        sys.exit("%s is a real clone with its own history, and may hold art that is "
                 "nowhere else. Not touching it" % INSIDE)
    if os.path.abspath(art) == os.path.abspath(canonical()):
        sys.exit("that is the main checkout's own art, which every worktree links to. "
                 "Not touching it")
    shutil.rmtree(art)
    print("took away this worktree's linked art; the original is untouched")
    return 0


def _shared_under(where):
    """Every file at or under [where] that more than one name points at."""
    if os.path.isfile(where):
        found = [where]
    else:
        found = [os.path.join(folder, name)
                 for folder, _, names in os.walk(where) for name in names]
    return [one for one in found if _links_to(one) > 1]


def _links_to(path):
    try:
        return os.stat(path).st_nlink
    except OSError:
        return 0


def unshare(args):
    """Give this worktree its own copy of files it shares, so they can be changed."""
    art = os.path.abspath(os.path.join(PROJECT, INSIDE))
    if not os.path.isdir(art):
        sys.exit("there is no art here to unshare")
    # A junction is not a copy of the original, it IS the original under another
    # name: there is no link to break, and unsharing would walk away reporting
    # success while every write still lands on the canonical art.
    if _is_junction(art) or os.path.islink(art):
        sys.exit("%s is a junction to the original art, not a tree of its own. Nothing "
                 "here is shared -- these ARE the original's files, and no amount of "
                 "copying changes that. Remove the junction itself (never its "
                 "contents), link the art in, then unshare" % INSIDE)
    source = canonical()
    if source and os.path.realpath(source) == os.path.realpath(art):
        sys.exit("that is the main checkout's own art, which is the original every "
                 "worktree links to. Unsharing here would hand it a new copy and leave "
                 "every worktree on the old one. Change it where it belongs instead")
    freed = []
    for path in args.paths:
        whole = os.path.abspath(path if os.path.isabs(path) else os.path.join(PROJECT, path))
        if not os.path.exists(whole):
            sys.exit("%s is not here" % path)
        if os.path.commonpath([whole, art]) != art:
            sys.exit("%s is not under %s, so nothing is sharing it" % (path, INSIDE))
        for one in _shared_under(whole):
            # Never a predictable name beside it. `<file>.unshare` can already
            # exist, and if that sibling is itself linked to the canonical art,
            # writing it writes there -- the one command whose whole job is to
            # stop that would be the thing corrupting the original.
            spare = None
            try:
                handle, spare = tempfile.mkstemp(dir=os.path.dirname(one),
                                                 prefix=".unshare-")
                os.close(handle)
                shutil.copyfile(one, spare)
                shutil.copystat(one, spare)
                os.replace(spare, one)
                spare = None
            finally:
                if spare is not None and os.path.exists(spare):
                    os.remove(spare)
            freed.append(one)
    if not freed:
        print("nothing there is shared: those files are this worktree's own already, "
              "and safe to change")
        return 0
    print("unshared %d file%s: they are this worktree's own now, and changing them "
          "cannot reach the original" % (len(freed), "" if len(freed) == 1 else "s"))
    for one in freed[:5]:
        print("  %s" % os.path.relpath(one, PROJECT))
    if len(freed) > 5:
        print("  ... and %d more" % (len(freed) - 5))
    return 0


def _worktrees():
    """Every worktree of this repo that is still on disk, the main checkout too."""
    told = subprocess.run(["git", "worktree", "list", "--porcelain"], cwd=PROJECT,
                          capture_output=True, text=True, encoding="utf-8", check=True).stdout
    found = [line[len("worktree "):] for line in told.splitlines()
             if line.startswith("worktree ")]
    return [os.path.abspath(one) for one in found if os.path.isdir(one)]


def _godot_ids():
    """The process ids of every Godot that is running."""
    if os.name != "nt":
        ids = []
        for one in os.listdir("/proc") if os.path.isdir("/proc") else []:
            try:
                with open("/proc/%s/comm" % one, encoding="utf-8") as told:
                    if one.isdigit() and told.read().lower().startswith("godot"):
                        ids.append(int(one))
            except OSError:
                pass
        return ids
    told = subprocess.run(["tasklist", "/FI", "IMAGENAME eq godot*", "/NH", "/FO", "CSV"],
                          capture_output=True, text=True, errors="replace", check=True).stdout
    # godot-ai.exe is the editor connection's own server, not a Godot.
    return [int(row[1]) for row in csv.reader(told.splitlines())
            if len(row) > 1 and row[1].isdigit() and row[0].lower() != "godot-ai.exe"]


def _working_folder(pid):
    """The folder a process is working in, or "" if it can't be told.

    Godot moves into its project's folder as it starts, however it was given the
    path, so this says which project it has open even for `--path .`.
    """
    if os.name != "nt":
        try:
            return os.readlink("/proc/%d/cwd" % pid)
        except OSError:
            return ""
    import ctypes
    from ctypes import wintypes
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    kernel.OpenProcess.restype = wintypes.HANDLE
    kernel.OpenProcess.argtypes = [wintypes.DWORD, wintypes.BOOL, wintypes.DWORD]
    kernel.CloseHandle.argtypes = [wintypes.HANDLE]
    kernel.ReadProcessMemory.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.c_void_p,
                                         ctypes.c_size_t, ctypes.c_void_p]
    query = ctypes.WinDLL("ntdll").NtQueryInformationProcess
    query.argtypes = [wintypes.HANDLE, ctypes.c_int, ctypes.c_void_p, wintypes.ULONG,
                      ctypes.c_void_p]
    process = kernel.OpenProcess(0x0410, False, pid)  # QUERY_INFORMATION | VM_READ
    if not process:
        return ""

    def read(at, size):
        into = ctypes.create_string_buffer(size)
        if not at or not kernel.ReadProcessMemory(process, at, into, size, None):
            raise OSError("unreadable")
        return into.raw

    try:
        basic = (ctypes.c_uint64 * 6)()
        if query(process, 0, basic, ctypes.sizeof(basic), None) != 0:
            return ""
        # 64-bit Windows: the process block, its parameters, the current folder.
        parameters = int.from_bytes(read(basic[1] + 0x20, 8), "little")
        text = read(parameters + 0x38, 16)
        length = int.from_bytes(text[:2], "little")
        return read(int.from_bytes(text[8:], "little"), length).decode("utf-16-le")
    except (OSError, UnicodeDecodeError):
        return ""
    finally:
        kernel.CloseHandle(process)


def _open_in_godot(project):
    """Why Godot may be using [project], or "" when it certainly is not."""
    try:
        running = _godot_ids()
    except (OSError, subprocess.CalledProcessError):
        return "couldn't tell whether Godot is running"
    want = os.path.normcase(os.path.realpath(project))
    for pid in running:
        folder = _working_folder(pid)
        if not folder:
            # It may simply have closed since it was listed.
            try:
                if pid not in _godot_ids():
                    continue
            except (OSError, subprocess.CalledProcessError):
                pass
            return "couldn't tell what Godot (process %d) has open" % pid
        if os.path.normcase(os.path.realpath(folder)) == want:
            return "Godot has it open (process %d)" % pid
    return ""


def _share(mine, theirs):
    """Make every cache file in [mine] that matches one in [theirs] a link to it.

    Gives back the files linked, the bytes that freed, and the files left alone
    because they were in use.
    """
    linked = freed = busy = 0
    for entry in list(os.scandir(mine)):
        if not entry.is_file(follow_symlinks=False):
            continue
        original = os.path.join(theirs, entry.name)
        spare = os.path.join(mine, ".share-%d-%s" % (os.getpid(), entry.name))
        try:
            here, there = os.stat(entry.path), os.stat(original)
        except OSError:
            continue
        if here.st_size < WORTH_SHARING or here.st_size != there.st_size \
                or os.path.samestat(here, there):
            continue
        try:
            # Link first and compare the link: if the main checkout reimports in
            # the meantime, what was compared is still what gets used.
            os.link(original, spare)
            if filecmp.cmp(entry.path, spare, shallow=False):
                os.replace(spare, entry.path)
                linked += 1
                # A file something else still names frees nothing by going.
                freed += here.st_size if here.st_nlink == 1 else 0
        except OSError:
            busy += 1
        finally:
            if os.path.exists(spare):
                os.remove(spare)
    return linked, freed, busy


def share_cache(args):
    main = main_checkout()
    theirs = os.path.join(main, CACHE) if main else ""
    if not theirs or not os.path.isdir(theirs):
        sys.exit("the main checkout has no import cache to share: import it first")
    if args.all:
        projects = [one for one in _worktrees() if not os.path.samefile(one, main)]
    elif os.path.samefile(PROJECT, main):
        sys.exit("this is the main checkout, whose cache the worktrees share. Use --all "
                 "to share it with every worktree")
    else:
        projects = [PROJECT]
    total = skipped = 0
    for project in projects:
        mine = os.path.join(project, CACHE)
        name = os.path.basename(project)
        if not os.path.isdir(mine):
            print("%s: not imported, nothing to share" % name)
            continue
        if any(_is_junction(one) or os.path.islink(one)
               for one in (os.path.dirname(mine), mine)):
            print("%s: SKIPPED, its cache is a junction to somewhere else" % name)
            skipped += 1
            continue
        why = _open_in_godot(project)
        if why:
            print("%s: SKIPPED, %s" % (name, why))
            skipped += 1
            continue
        linked, freed, busy = _share(mine, theirs)
        total += freed
        print("%s: %d files shared, %.2f GB freed%s" % (
            name, linked, freed / 1e9, ", %d in use and left alone" % busy if busy else ""))
    if len(projects) > 1:
        print("%.2f GB freed in all" % (total / 1e9))
    return 1 if skipped and not args.all else 0


def main():
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    verbs = parser.add_subparsers(dest="verb", required=True)
    asking = verbs.add_parser("check", help="say whether this session can judge the look")
    asking.set_defaults(do=check)
    making = verbs.add_parser("link",
                              help="hardlink the art and import cache in from the main checkout")
    making.add_argument("--source", default="", help="art to link from, if not the main checkout")
    making.set_defaults(do=link)
    importing = verbs.add_parser("import", help="have Godot import the art, in its turn")
    importing.add_argument("--main", action="store_true",
                           help="import the main checkout instead, if it needs it")
    importing.set_defaults(do=import_art)
    losing = verbs.add_parser("unlink", help="remove this worktree's linked art")
    losing.set_defaults(do=unlink)
    freeing = verbs.add_parser("unshare",
                               help="give this worktree its own copy, before changing a file")
    freeing.add_argument("paths", nargs="+", help="file or folder under the art")
    freeing.set_defaults(do=unshare)
    sharing = verbs.add_parser("share-cache",
                               help="share Godot's import cache with the main checkout")
    sharing.add_argument("--all", action="store_true", help="every worktree, not just this one")
    sharing.set_defaults(do=share_cache)
    args = parser.parse_args()
    sys.exit(args.do(args))


if __name__ == "__main__":
    main()
