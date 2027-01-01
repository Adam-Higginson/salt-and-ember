#!/usr/bin/env python3
"""Whether a change could affect the game's own tests, for the Tests workflow.

    git diff --name-only --no-renames main... | python3 tools/ci/game_tests_needed.py

Prints game=no when every changed file is one the game and its tests never
read, and game=yes for anything else, so a file nobody thought of runs the lot.
It goes by kind of file, not by folder: some tests look through every script,
scene and resource in the project, the ones under tools/ included.
"""
import re
import sys

# No game test reads or runs the Python tools: the Tools job tests those.
# tools/ci is left out, because it decides how the game's tests are run.
UNREAD = re.compile(r"""
    docs/.*
    | .*\.md
    | \.claude/.*
    | tools/(?!ci/).*\.py
    """, re.VERBOSE)


def needed(files):
    """True unless there are files and the game reads none of them."""
    files = [name.strip() for name in files if name.strip()]
    return not files or not all(UNREAD.fullmatch(name) for name in files)


if __name__ == "__main__":
    print("game=" + ("yes" if needed(sys.stdin) else "no"))
