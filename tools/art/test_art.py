"""Tests of art.py (#616): the rules that decide whether art may be deleted.

    python tools/art/test_art.py

The `unlink` rules matter more than the rest: getting one wrong once cost a
whole clone of the private art repository.
"""
import argparse
import contextlib
import hashlib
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
                    mock.patch.object(art, "main_checkout", return_value=""), \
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


class StartCacheTest(unittest.TestCase):
    """A new worktree starts on the main checkout's import cache."""

    BIG = b"x" * art.WORTH_SHARING

    def _main(self, folder):
        godot = os.path.join(folder, "main", ".godot")
        os.makedirs(os.path.join(godot, "imported"))
        os.makedirs(os.path.join(godot, "editor"))
        for name, data in (("imported/a.ctex", self.BIG), ("imported/a.md5", b"md5"),
                           ("uid_cache.bin", b"uids"), ("export_credentials.cfg", b"secret"),
                           ("editor/filesystem_cache10", b"scan"),
                           ("editor/editor_layout.cfg", b"layout")):
            with open(os.path.join(godot, name), "wb") as wrote:
                wrote.write(data)
        os.makedirs(os.path.join(folder, "worktree"))
        return godot, os.path.join(folder, "worktree", ".godot")

    def _run(self, folder, why="", project="worktree"):
        with mock.patch.object(art, "PROJECT", os.path.join(folder, project)), \
                mock.patch.object(art, "main_checkout",
                                  return_value=os.path.join(folder, "main")), \
                mock.patch.object(art, "_open_in_godot", return_value=why), \
                contextlib.redirect_stdout(io.StringIO()):
            return art.start_cache()

    def test_big_files_are_shared_and_godots_small_notes_are_its_own(self):
        with tempfile.TemporaryDirectory() as folder:
            theirs, mine = self._main(folder)
            self.assertTrue(self._run(folder))
            for name, shared in (("imported/a.ctex", True), ("imported/a.md5", False),
                                 ("uid_cache.bin", False),
                                 ("editor/filesystem_cache10", False)):
                self.assertEqual(os.path.samefile(os.path.join(mine, name),
                                                  os.path.join(theirs, name)), shared, name)

    def test_credentials_and_editor_layouts_stay_behind(self):
        with tempfile.TemporaryDirectory() as folder:
            _, mine = self._main(folder)
            self._run(folder)
            self.assertFalse(os.path.exists(os.path.join(mine, "export_credentials.cfg")))
            self.assertEqual(os.listdir(os.path.join(mine, "editor")), ["filesystem_cache10"])

    def test_a_worktree_with_a_cache_of_its_own_keeps_it(self):
        with tempfile.TemporaryDirectory() as folder:
            _, mine = self._main(folder)
            os.makedirs(mine)
            self.assertFalse(self._run(folder))
            self.assertEqual(os.listdir(mine), [])

    def test_nothing_is_taken_while_godot_has_the_main_checkout_open(self):
        with tempfile.TemporaryDirectory() as folder:
            _, mine = self._main(folder)
            self.assertFalse(self._run(folder, "Godot has it open (process 1)"))
            self.assertFalse(os.path.exists(mine))

    def test_files_the_main_checkout_never_imported_are_counted(self):
        with tempfile.TemporaryDirectory() as folder:
            theirs, _ = self._main(folder)
            here = os.path.join(folder, "worktree")
            for name in ("a", "b"):
                with open(os.path.join(here, name + ".png"), "w") as wrote:
                    wrote.write("picture")
                with open(os.path.join(here, name + ".png.import"), "w") as wrote:
                    wrote.write('path="res://.godot/imported/%s.ctex"\n' % name)
            with mock.patch.object(art, "PROJECT", here):
                self.assertEqual(art._never_imported(os.path.join(theirs, "imported")), 1)

    def test_the_main_checkout_is_never_its_own_source(self):
        with tempfile.TemporaryDirectory() as folder:
            self._main(folder)
            self.assertFalse(self._run(folder, project="main"))


class ImportMainTest(unittest.TestCase):
    """`import --main` runs Godot only when the main checkout needs it."""

    def _main(self, folder):
        """An imported picture, dated before Godot's note on it."""
        picture = os.path.join(folder, art.INSIDE, "a.png")
        cache = os.path.join(folder, art.CACHE)
        os.makedirs(os.path.dirname(picture))
        os.makedirs(cache)
        name = "a.png-" + hashlib.md5(b"res://assets/third_party/a.png").hexdigest()
        for path, text in ((picture, "picture"),
                           (picture + ".import", 'path="res://.godot/imported/%s.ctex"' % name),
                           (os.path.join(cache, name + ".ctex"), "converted"),
                           (os.path.join(cache, name + ".md5"),
                            'source_md5="%s"' % hashlib.md5(b"picture").hexdigest())):
            with open(path, "w") as wrote:
                wrote.write(text)
        os.utime(picture, (1, 1))
        art._note_settings(folder)
        return picture, os.path.join(cache, name + ".ctex")

    def _run(self, folder, why=""):
        """The times Godot was run, and what was said."""
        said = io.StringIO()
        with mock.patch.object(art, "main_checkout", return_value=folder), \
                mock.patch.object(art, "_open_in_godot", return_value=why), \
                mock.patch.object(art.turn, "waits", return_value=False), \
                mock.patch.object(art.turn, "run", return_value=0) as ran, \
                contextlib.redirect_stdout(said):
            art.import_art(argparse.Namespace(main=True))
        return ran.call_count, said.getvalue()

    def test_an_up_to_date_cache_is_left_alone(self):
        with tempfile.TemporaryDirectory() as folder:
            picture, _ = self._main(folder)
            self.assertEqual(self._run(folder)[0], 0)
            # Newer, as a checkout leaves it, but the same picture.
            os.utime(picture)
            os.utime(picture, (2e9, 2e9))
            self.assertEqual(self._run(folder)[0], 0)

    def test_new_changed_and_lost_files_are_imported(self):
        with tempfile.TemporaryDirectory() as folder:
            picture, converted = self._main(folder)
            with open(os.path.join(os.path.dirname(picture), "new.glb"), "w") as wrote:
                wrote.write("model")
            self.assertEqual(self._run(folder)[0], 1)
        with tempfile.TemporaryDirectory() as folder:
            self._main(folder)
            # Our own art, outside the private folder.
            os.makedirs(os.path.join(folder, "assets", "placeholder"))
            with open(os.path.join(folder, "assets", "placeholder", "new.png"), "w") as wrote:
                wrote.write("picture")
            self.assertEqual(self._run(folder)[0], 1)
        with tempfile.TemporaryDirectory() as folder:
            picture, converted = self._main(folder)
            with open(picture, "w") as wrote:
                wrote.write("another")
            os.utime(picture, (2e9, 2e9))
            self.assertEqual(self._run(folder)[0], 1)
        with tempfile.TemporaryDirectory() as folder:
            picture, converted = self._main(folder)
            os.remove(converted)
            self.assertEqual(self._run(folder)[0], 1)

    def test_changed_settings_are_imported_once(self):
        with tempfile.TemporaryDirectory() as folder:
            picture, _ = self._main(folder)
            with open(picture + ".import", "a") as wrote:
                wrote.write("\n[params]\ncompress/mode=2\n")
            self.assertEqual(self._run(folder)[0], 1)
            self.assertEqual(self._run(folder)[0], 0)

    def test_it_is_not_imported_while_godot_has_it_open(self):
        with tempfile.TemporaryDirectory() as folder:
            os.remove(self._main(folder)[1])
            ran, said = self._run(folder, "Godot has it open (process 1)")
            self.assertEqual(ran, 0)
            self.assertIn("NOT IMPORTED", said)


class ShareCacheTest(unittest.TestCase):
    """Only identical files are shared, and never under a running Godot."""

    BIG = b"x" * art.WORTH_SHARING

    def _projects(self, folder, mine, theirs):
        made = []
        for name, contents in (("worktree", mine), ("main", theirs)):
            cache = os.path.join(folder, name, art.CACHE)
            os.makedirs(cache)
            for file, data in contents.items():
                with open(os.path.join(cache, file), "wb") as wrote:
                    wrote.write(data)
            made.append(cache)
        return made

    def _run(self, folder, why=""):
        said = io.StringIO()
        with mock.patch.object(art, "PROJECT", os.path.join(folder, "worktree")), \
                mock.patch.object(art, "main_checkout",
                                  return_value=os.path.join(folder, "main")), \
                mock.patch.object(art, "_open_in_godot", return_value=why), \
                contextlib.redirect_stdout(said):
            code = art.share_cache(argparse.Namespace(all=False))
        return code, said.getvalue()

    def test_an_identical_file_becomes_one_piece_of_data(self):
        with tempfile.TemporaryDirectory() as folder:
            mine, theirs = self._projects(folder, {"a.ctex": self.BIG}, {"a.ctex": self.BIG})
            self.assertEqual(self._run(folder)[0], 0)
            self.assertTrue(os.path.samefile(os.path.join(mine, "a.ctex"),
                                             os.path.join(theirs, "a.ctex")))
            self.assertEqual(os.listdir(mine), ["a.ctex"])

    def test_a_file_that_differs_is_kept_even_at_the_same_size(self):
        with tempfile.TemporaryDirectory() as folder:
            other = self.BIG[:-1] + b"y"
            mine, theirs = self._projects(folder, {"a.ctex": other}, {"a.ctex": self.BIG})
            self._run(folder)
            with open(os.path.join(mine, "a.ctex"), "rb") as kept:
                self.assertEqual(kept.read(), other)
            with open(os.path.join(theirs, "a.ctex"), "rb") as kept:
                self.assertEqual(kept.read(), self.BIG)
            self.assertEqual(os.listdir(mine), ["a.ctex"])

    def test_a_project_godot_has_open_is_left_alone(self):
        with tempfile.TemporaryDirectory() as folder:
            mine, theirs = self._projects(folder, {"a.ctex": self.BIG}, {"a.ctex": self.BIG})
            code, said = self._run(folder, "Godot has it open (process 1)")
            self.assertEqual(code, 1)
            self.assertIn("SKIPPED", said)
            self.assertFalse(os.path.samefile(os.path.join(mine, "a.ctex"),
                                              os.path.join(theirs, "a.ctex")))

    def test_godot_is_matched_to_the_project_it_works_in(self):
        with tempfile.TemporaryDirectory() as folder, \
                tempfile.TemporaryDirectory() as elsewhere, \
                mock.patch.object(art, "_godot_ids", return_value=[7]):
            with mock.patch.object(art, "_working_folder", return_value=folder):
                self.assertIn("open", art._open_in_godot(folder))
            with mock.patch.object(art, "_working_folder", return_value=elsewhere):
                self.assertEqual(art._open_in_godot(folder), "")

    def test_a_godot_that_cannot_be_read_counts_as_open(self):
        with tempfile.TemporaryDirectory() as folder, \
                mock.patch.object(art, "_godot_ids", return_value=[7]), \
                mock.patch.object(art, "_working_folder", return_value=""):
            self.assertIn("couldn't tell", art._open_in_godot(folder))

    def test_the_working_folder_of_a_real_process_can_be_read(self):
        self.assertEqual(
            os.path.normcase(os.path.realpath(art._working_folder(os.getpid()))),
            os.path.normcase(os.path.realpath(os.getcwd())))


if __name__ == "__main__":
    unittest.main()
