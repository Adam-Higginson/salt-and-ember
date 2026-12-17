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


class UnshareTest(unittest.TestCase):
    """Writing to a linked file writes to the original. These prove it, and
    prove that `unshare` stops it."""

    def _linked(self, folder):
        source = os.path.join(folder, "source")
        _pack(source, "meshy", ("model.glb",))
        here = os.path.join(folder, *art.INSIDE.split("/"))
        os.makedirs(here)
        os.makedirs(os.path.join(here, "meshy"))
        theirs = os.path.join(source, "meshy", "model.glb")
        mine = os.path.join(here, "meshy", "model.glb")
        os.link(theirs, mine)
        return theirs, mine

    def test_a_junction_to_the_original_is_refused_not_quietly_copied(self):
        # Codex reproduced this: with the art a directory link to the canonical
        # tree, unshare reported success, isolated nothing, and the next edit
        # changed the original. Nothing here is shared -- these ARE its files.
        with tempfile.TemporaryDirectory() as folder:
            source = os.path.join(folder, "source")
            _pack(source, "meshy", ("model.glb",))
            here = os.path.join(folder, *art.INSIDE.split("/"))
            os.makedirs(os.path.dirname(here), exist_ok=True)
            try:
                os.symlink(source, here, target_is_directory=True)
            except (OSError, NotImplementedError):
                self.skipTest("this machine will not make a directory link")
            args = argparse.Namespace(paths=[os.path.join(here, "meshy")])
            with mock.patch.object(art, "PROJECT", folder), \
                    contextlib.redirect_stdout(io.StringIO()):
                with self.assertRaises(SystemExit) as went:
                    art.unshare(args)
            self.assertIn("junction", str(went.exception))

    def test_a_redirected_tree_is_refused_whatever_the_machine_allows(self):
        # The same guard, without needing a machine that will make a link:
        # Windows will not without privileges, and this must hold everywhere.
        with tempfile.TemporaryDirectory() as folder:
            here = os.path.join(folder, *art.INSIDE.split("/"))
            _pack(here, "meshy", ("model.glb",))
            args = argparse.Namespace(paths=[os.path.join(here, "meshy")])
            with mock.patch.object(art, "PROJECT", folder), \
                    mock.patch.object(art, "_is_junction", return_value=True), \
                    contextlib.redirect_stdout(io.StringIO()):
                with self.assertRaises(SystemExit) as went:
                    art.unshare(args)
            self.assertIn("junction", str(went.exception))

    def test_a_sibling_named_like_the_scratch_file_is_not_written_through(self):
        # Codex reproduced this: model.glb and model.glb.unshare both linked to
        # the backup, unsharing only model.glb, and the backup's own
        # model.glb.unshare came back holding model.glb's bytes. The command
        # meant to protect the art was the thing changing it.
        with tempfile.TemporaryDirectory() as folder:
            source = os.path.join(folder, "source")
            _pack(source, "meshy", ("model.glb", "model.glb.unshare"))
            here = os.path.join(folder, *art.INSIDE.split("/"))
            os.makedirs(os.path.join(here, "meshy"))
            for name in ("model.glb", "model.glb.unshare"):
                os.link(os.path.join(source, "meshy", name),
                        os.path.join(here, "meshy", name))
            decoy = os.path.join(source, "meshy", "model.glb.unshare")
            with open(decoy, "w") as wrote:
                wrote.write("BACKUP")
            with open(os.path.join(source, "meshy", "model.glb"), "w") as wrote:
                wrote.write("MODEL")
            args = argparse.Namespace(paths=[os.path.join(here, "meshy", "model.glb")])
            with mock.patch.object(art, "PROJECT", folder), \
                    mock.patch.object(art, "canonical", return_value=source), \
                    contextlib.redirect_stdout(io.StringIO()):
                art.unshare(args)
            self.assertEqual(open(decoy).read(), "BACKUP")

    def test_writing_to_a_linked_file_reaches_the_original(self):
        # Not a rule we want, but the one that holds: if this ever stops being
        # true, `unshare` is no longer needed and this test should be deleted.
        with tempfile.TemporaryDirectory() as folder:
            theirs, mine = self._linked(folder)
            with open(mine, "w") as wrote:
                wrote.write("EDITED")
            self.assertEqual(open(theirs).read(), "EDITED")

    def test_after_unsharing_a_write_leaves_the_original_alone(self):
        with tempfile.TemporaryDirectory() as folder:
            theirs, mine = self._linked(folder)
            with mock.patch.object(art, "PROJECT", folder), \
                    mock.patch.object(art, "canonical", return_value=""), \
                    contextlib.redirect_stdout(io.StringIO()):
                art.unshare(argparse.Namespace(paths=[mine]))
            with open(mine, "w") as wrote:
                wrote.write("EDITED")
            self.assertEqual(open(theirs).read(), "art")
            self.assertEqual(os.stat(theirs).st_nlink, 1)

    def test_a_whole_folder_can_be_unshared(self):
        with tempfile.TemporaryDirectory() as folder:
            theirs, mine = self._linked(folder)
            with mock.patch.object(art, "PROJECT", folder), \
                    mock.patch.object(art, "canonical", return_value=""), \
                    contextlib.redirect_stdout(io.StringIO()):
                art.unshare(argparse.Namespace(paths=[os.path.dirname(mine)]))
            self.assertEqual(os.stat(mine).st_nlink, 1)
            self.assertEqual(open(theirs).read(), "art")

    def test_nothing_outside_the_art_is_touched(self):
        with tempfile.TemporaryDirectory() as folder:
            self._linked(folder)
            outside = os.path.join(folder, "elsewhere.txt")
            with open(outside, "w") as wrote:
                wrote.write("mine")
            with mock.patch.object(art, "PROJECT", folder), \
                    mock.patch.object(art, "canonical", return_value=""), \
                    contextlib.redirect_stdout(io.StringIO()):
                with self.assertRaises(SystemExit) as refused:
                    art.unshare(argparse.Namespace(paths=[outside]))
            self.assertIn("not under", str(refused.exception))

    def test_the_main_checkouts_own_art_is_refused(self):
        # Unsharing there would give the original a new copy and leave every
        # worktree pointing at the old one.
        with tempfile.TemporaryDirectory() as folder:
            _, mine = self._linked(folder)
            art_dir = os.path.join(folder, *art.INSIDE.split("/"))
            with mock.patch.object(art, "PROJECT", folder), \
                    mock.patch.object(art, "canonical", return_value=art_dir), \
                    contextlib.redirect_stdout(io.StringIO()):
                with self.assertRaises(SystemExit) as refused:
                    art.unshare(argparse.Namespace(paths=[mine]))
            self.assertIn("main checkout", str(refused.exception))


if __name__ == "__main__":
    unittest.main()
