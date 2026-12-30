"""Offline fixtures for the model dictionary. Run py tools/art/test_models.py."""
import io
import json
from contextlib import redirect_stdout
from unittest.mock import patch
from pathlib import Path
import tempfile
import unittest

import models


class ModelSearch(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.main = self.root / "library"
        self.project = self.root / "project"

    def add(self, name, content="", main=False):
        root = self.main if main else self.project
        path = root / "assets/third_party" / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding="utf8")
        return path

    def test_synonyms_and_formats_remain_separate(self):
        self.add("pack/BlueJug.GLB")
        self.add("pack/unity/BlueJug.fbx")
        self.add("pack/red_jug.gltf")
        self.add("pack/RedOnion.glb")
        rows = models.scan(self.project)
        found = models.search(rows, "BLUE pitcher")
        self.assertEqual([r["format"] for r in found], ["glb", "fbx"])
        self.assertEqual(found[0]["other_formats"], ["fbx"])
        self.assertEqual(len(models.search(rows, "jug")), 3)
        self.assertFalse(models.search(rows, "carrot"))

    def test_refresh_tracks_source_references_and_removals(self):
        scripts = self.project / "scripts"
        scripts.mkdir(parents=True)
        (scripts / "demo.gd").write_text(
            '"res://assets/third_party/test/torch.glb" "res://assets/reef/%s.glb"')
        self.assertEqual([r["location"] for r in models.refresh(self.project, self.main)], ["missing"])
        path = self.add("test/torch.glb", main=True)
        row, = models.refresh(self.project, self.main)
        self.assertEqual(row["location"], "main")
        self.assertEqual(row["used_by"], ["scripts/demo.gd"])
        self.add("test/torch.glb")
        self.assertEqual(models.refresh(self.project, self.main)[0]["location"], "here")
        self.assertEqual(json.loads((self.project / models.INDEX).read_text())[0]["location"], "here")
        path.unlink()
        (scripts / "demo.gd").unlink()
        (self.project / "assets/third_party/test/torch.glb").unlink()
        self.assertEqual(models.refresh(self.project, self.main), [])

    def test_private_metadata_and_image(self):
        self.add("pack/thing.glb")
        self.add("pack/thing.png")
        self.add("pack/thing.model.json", json.dumps(dict(
            tags=["jug"], description="Cobalt glaze", ignored="private")))
        rows = models.scan(self.project)
        row, = models.search(rows, "cobalt pitcher")
        self.assertEqual(row["preview"], "thing.png")
        self.assertNotIn("private", json.dumps(row))
        self.add("pack/thing.model.json", '{"tags":"jug"}')
        with self.assertRaisesRegex(ValueError, "thing.model.json"):
            models.scan(self.project)

    def test_new_note_follows_a_hardlink_but_not_a_local_replacement(self):
        original = self.add("pack/token.glb", main=True)
        local = self.project / "assets/third_party/pack/token.glb"
        local.parent.mkdir(parents=True)
        local.hardlink_to(original)
        self.add("pack/token.model.json", '{"tags":["jug"]}', main=True)
        rows = models.scan(self.project, self.main)
        self.assertEqual(models.search(rows, "pitchers")[0]["location"], "here")
        local.unlink()
        self.add("pack/token.glb")
        self.assertFalse(models.search(models.scan(self.project, self.main), "pitcher"))

    def test_cached_json_is_an_explicit_snapshot(self):
        self.add("pack/jug.glb")
        models.refresh(self.project, self.main)
        self.add("pack/jug_2.glb")
        with patch.object(models, "PROJECT", self.project), patch.object(
                models.art, "main_checkout", return_value=self.main):
            for args, expected in [(["--cached"], 1), ([], 2)]:
                output = io.StringIO()
                with patch("sys.argv", ["models.py", "pitcher", "--json"] + args):
                    with redirect_stdout(output):
                        models.main()
                self.assertEqual(len(json.loads(output.getvalue())), expected)

    def test_variants_and_animation_filter(self):
        self.add("actors/nell/clips/chop.glb")
        self.add("actors/nell/candidates/001/model.glb")
        self.add("actors/nell/rig/model.glb")
        rows = models.scan(self.project)
        self.assertEqual({r["kind"] for r in models.search(rows, "nell")}, {"candidate", "variant"})
        self.assertEqual(len(models.search(rows, "nell", include_clips=True)), 3)


if __name__ == "__main__":
    unittest.main()
