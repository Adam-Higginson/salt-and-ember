#!/usr/bin/env python3
"""Finds and runs every tool's own tests, for the Tools job: tools/**/test_*.py and test_*.sh.

    python3 tools/ci/tool_tests.py          # run them all
    python3 tools/ci/tool_tests.py --list   # only name them

A new one is found by its name, so the workflow needs no line for it: a change to the workflow
runs the game's tests too. They need no Godot, Blender or art, and nothing but numpy and Pillow.
One at a time, because some measure how long things take.
"""
import os
import re
import subprocess
import sys
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
NAMED = re.compile(r"test_\w+\.(py|sh)")


def found(root):
    """Their paths from [root], in order."""
    paths = []
    for folder, inside, files in os.walk(os.path.join(root, "tools")):
        inside[:] = [name for name in inside if name != "__pycache__"]
        paths += [os.path.relpath(os.path.join(folder, name), root).replace(os.sep, "/")
                  for name in files if NAMED.fullmatch(name)]
    return sorted(paths)


def wrong(path, code, said):
    """What is wrong with how it went, or None."""
    if code != 0:
        return "failed (%d)" % code
    # A file that forgets to start its tests ends well, having tested nothing.
    if path.endswith(".py") and not re.search(r"^Ran [1-9]\d* test", said, re.M):
        return "ran no tests"
    return None


def main(asked, root=ROOT):
    paths = found(root)
    if "--list" in asked:
        print("\n".join(paths))
        return 0
    if not paths:
        print("there are no tool tests to run")
        return 1
    bad = []
    for path in paths:
        began = time.monotonic()
        ran = subprocess.run([sys.executable if path.endswith(".py") else "bash", path], cwd=root,
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
        why = wrong(path, ran.returncode, ran.stdout)
        print("%-4s %s (%.1f s)%s" % ("FAIL" if why else "ok", path, time.monotonic() - began,
                                      ": " + why if why else ""), flush=True)
        if why:
            bad.append(path)
            print(ran.stdout, flush=True)
    print("%d of %d passed" % (len(paths) - len(bad), len(paths)))
    if bad:
        print("failed: " + ", ".join(bad))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
