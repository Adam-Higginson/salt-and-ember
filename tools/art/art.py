"""The private art, in a worktree, without copying gigabytes of it.

    py tools/art/art.py check     # can this session judge how the game looks?
    py tools/art/art.py link      # bring the art in from the main checkout
    py tools/art/art.py unlink    # take this worktree's linked art away again
    py tools/art/art.py unshare <path>   # before CHANGING a linked file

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
"""

import argparse
import os
import shutil
import subprocess
import sys
import tempfile


HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.dirname(os.path.dirname(HERE))
INSIDE = os.path.join("assets", "third_party")
COPY_NOT_LINK = (".import",)
SKIP = (".git",)


def canonical():
    """The main checkout's art, which every worktree shares. "" if not found."""
    try:
        common = subprocess.run(["git", "rev-parse", "--git-common-dir"], cwd=PROJECT,
                                capture_output=True, text=True, check=True).stdout.strip()
    except (OSError, subprocess.CalledProcessError):
        return ""
    main = os.path.dirname(os.path.abspath(os.path.join(PROJECT, common)))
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
    return check(args)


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


def main():
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    verbs = parser.add_subparsers(dest="verb", required=True)
    asking = verbs.add_parser("check", help="say whether this session can judge the look")
    asking.set_defaults(do=check)
    making = verbs.add_parser("link", help="hardlink the art in from the main checkout")
    making.add_argument("--source", default="", help="art to link from, if not the main checkout")
    making.set_defaults(do=link)
    losing = verbs.add_parser("unlink", help="remove this worktree's linked art")
    losing.set_defaults(do=unlink)
    freeing = verbs.add_parser("unshare",
                               help="give this worktree its own copy, before changing a file")
    freeing.add_argument("paths", nargs="+", help="file or folder under the art")
    freeing.set_defaults(do=unshare)
    args = parser.parse_args()
    sys.exit(args.do(args))


if __name__ == "__main__":
    main()
