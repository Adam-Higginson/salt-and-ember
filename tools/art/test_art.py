"""Tests of art.py (#616): the rules that decide whether art may be deleted.

    python tools/art/test_art.py

The `unlink` rules matter more than the rest: getting one wrong once cost a
whole clone of the private art repository.
"""
import argparse
import contextlib
import io
import os
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import art  # noqa: E402


def _pack(folder, pack, names=("a.glb",)):
    where = os.path.join(folder, pack)
    os.makedirs(where, exist_ok=True)
    for name in names:
        with open(os.path.join(where, name), "w") as wrote:
            wrote.write("art")
    return where


class SurveyTest(unittest.TestCase):
    def test_a_worktree_or_submodule_is_a_clone_even_though_its_git_is_a_file(self):
        # A worktree's `.git` is a FILE. Reading it as a folder once meant
        # `unlink` would delete a real repository's uncommitted art.
        with tempfile.TemporaryDirectory() as folder:
            _pack(folder, "meshy")
            with open(os.path.join(folder, ".git"), "w") as wrote:
                wrote.write("gitdir: ../.git/worktrees/art")
            self.assertEqual(art.survey(folder)["kind"], "a clone")

    def test_a_folder_with_a_git_directory_is_a_clone(self):
        with tempfile.TemporaryDirectory() as folder:
            _pack(folder, "meshy")
            os.makedirs(os.path.join(folder, ".git"))
            self.assertEqual(art.survey(folder)["kind"], "a clone")

    def test_an_empty_pack_is_counted_as_empty(self):
        with tempfile.TemporaryDirectory() as folder:
            _pack(folder, "meshy")
            os.makedirs(os.path.join(folder, "kenney"))
            read = art.survey(folder)
            self.assertEqual(read["empty"], ["kenney"])
            self.assertEqual(read["counts"]["meshy"], 1)


class UnlinkTest(unittest.TestCase):
    """The command itself, path and all: this is the one that deletes files."""

    def _art(self, folder):
        where = os.path.join(folder, *art.INSIDE.split("/"))
        os.makedirs(where)
        return where

    def test_a_worktree_clone_is_never_deleted(self):
        with tempfile.TemporaryDirectory() as folder:
            where = self._art(folder)
            _pack(where, "meshy")
            with open(os.path.join(where, ".git"), "w") as wrote:
                wrote.write("gitdir: ../.git/worktrees/art")
            with mock.patch.object(art, "PROJECT", folder), \
                    contextlib.redirect_stdout(io.StringIO()):
                with self.assertRaises(SystemExit) as refused:
                    art.unlink(argparse.Namespace())
            self.assertIn("real clone", str(refused.exception))
            self.assertTrue(os.path.exists(os.path.join(where, "meshy", "a.glb")))

    def test_linked_art_is_taken_away(self):
        with tempfile.TemporaryDirectory() as folder:
            where = self._art(folder)
            _pack(where, "meshy")
            with mock.patch.object(art, "PROJECT", folder), \
                    mock.patch.object(art, "canonical", return_value=""), \
                    contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(art.unlink(argparse.Namespace()), 0)
            self.assertFalse(os.path.exists(where))


class LinkTest(unittest.TestCase):
    def test_a_sources_git_metadata_is_not_linked_in(self):
        # The source may be a worktree, whose `.git` is a file. Linked in, the
        # new tree would survey as a clone and `unlink` would then refuse it.
        with tempfile.TemporaryDirectory() as folder:
            source = os.path.join(folder, "source")
            _pack(source, "meshy")
            with open(os.path.join(source, ".git"), "w") as wrote:
                wrote.write("gitdir: ../.git/worktrees/art")
            here = os.path.join(folder, "worktree")
            os.makedirs(os.path.join(here, *art.INSIDE.split("/")[:-1]))
            with mock.patch.object(art, "PROJECT", here), \
                    contextlib.redirect_stdout(io.StringIO()):
                art.link(argparse.Namespace(source=source))
            mine = os.path.join(here, *art.INSIDE.split("/"))
            self.assertFalse(os.path.exists(os.path.join(mine, ".git")))
            self.assertNotEqual(art.survey(mine)["kind"], "a clone")
            self.assertTrue(os.path.exists(os.path.join(mine, "meshy", "a.glb")))


if __name__ == "__main__":
    unittest.main()
