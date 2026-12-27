"""Tests of face_shapes.py (#1006) on a made-up face: no Godot, no Blender, no art.

    python tools/character/test_face_shapes.py
"""
import io
import os
import sys
import tempfile
import unittest
from unittest import mock

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
import face_shapes as F  # noqa: E402

EYES = [[-36.0, 0.0, 36.0, 0.0], [16.0, 6.0, 0.0, 0.0]]
BROW = (20, 25)


def surface(x):
    """How far forward the front of the made-up face is, in mm."""
    return 60.0 - 0.002 * x * x


def head(drag=True, short=0, thrown=False):
    """A curved face and a back to it: skin, a lash at the lid and a brow above, painted on."""
    xs, ys = np.meshgrid(np.arange(-70, 71, 2.0), np.arange(-60, 41, 1.0))
    x, y = np.tile(xs.ravel(), 2), np.tile(ys.ravel(), 2)
    front = np.arange(len(x)) < xs.size
    face = np.stack([x, y, np.where(front, surface(x), -60.0)], 1) / 1000
    paint = np.full((101, 71), 200, np.uint8)
    paint[(ys >= 4) & (ys <= 6)] = 40
    paint[(ys >= BROW[0]) & (ys <= BROW[1])] = 40
    uv = np.stack([(x + 71) / 142, (y + 60.5) / 101], 1)
    pull = np.clip((y + 6) / 12, 0, 1) * np.clip(((34 if drag else 17) - y) / 11, 0, 1) * 0.012
    blink = np.stack([np.zeros(len(x)), -pull, np.zeros(len(x))], 1)
    speak = np.zeros_like(face)
    along = np.linspace(-20, 20, 41)
    lips = np.stack([along, np.full(41, -40.0), surface(along) - 4.0], 1) / 1000
    gape = np.tile([0.0, -0.004, F.FORWARD], (41, 1))
    if thrown:
        lips[20:26, 2] -= 0.05
        gape[20:26, 2] += 0.05
    glb = F.Glb.__new__(F.Glb)
    glb.bytes, glb.json = bytearray(), {"bufferViews": [], "accessors": [], "buffers": [{}], "meshes": []}
    picture = io.BytesIO()
    Image.fromarray(paint).save(picture, "PNG")
    glb.bytes += picture.getvalue()
    glb.json["bufferViews"].append({"buffer": 0, "byteOffset": 0, "byteLength": len(glb.bytes)})
    glb.json.update(images=[{"bufferView": 0}], textures=[{"source": 0}],
                    materials=[{"pbrMetallicRoughness": {"baseColorTexture": {"index": 0}}}])
    glb.bytes += b"\0" * (-len(glb.bytes) % 4)
    glb.json["bufferViews"].append({"buffer": 0, "byteOffset": len(glb.bytes), "byteLength": len(uv) * 8})
    glb.bytes += uv.astype(np.float32).tobytes()
    glb.json["accessors"].append({"bufferView": 1, "componentType": 5126, "type": "VEC2", "count": len(uv)})
    keep = len(face) - short
    for points, shut, said in ((face, blink[:keep], speak[:keep]), (lips, np.zeros_like(lips), gape)):
        glb.json["meshes"].append({"extras": {"targetNames": [F.BLINK, "Fcl_MTH_A", "Fcl_MTH_O"]}, "primitives": [{
            "attributes": {"POSITION": glb.add(points), "TEXCOORD_0": 0}, "material": 0,
            "targets": [{"POSITION": glb.add(shut)}, {"POSITION": glb.add(said)},
                        {"POSITION": glb.add(said * [1.0, 0.5, 1.0])}]}]})
    return glb


class FaceShapes(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.addCleanup(self.folder.cleanup)
        self.path = os.path.join(self.folder.name, "face.glb")
        self.out = os.path.join(self.folder.name, "mended.glb")

    def faults(self, path):
        with mock.patch.object(F, "person", lambda name: (path, EYES)):
            return F.faults("somebody")

    def mended(self, glb, given=None):
        if not os.path.exists(self.path):
            glb.save(self.path)
        with mock.patch.object(F, "person", lambda name: (self.path, EYES)):
            F.mend("somebody", self.out, given)
        return F.Glb(self.out)

    def moved(self, glb, low, high):
        primitive = glb.shaped()[0][0]
        points = glb.read(primitive["attributes"]["POSITION"]) * 1000
        blink = glb.read(primitive["targets"][0]["POSITION"]) * 1000
        near = (abs(points[:, 0] - 36) < 10) & (points[:, 1] >= low) & (points[:, 1] <= high)
        return -blink[near][:, 1]

    def test_a_sound_face_is_left_as_it_was(self):
        glb = head(drag=False)
        glb.save(self.path)
        self.assertEqual(self.faults(self.path), [])
        before = self.moved(glb, -60, 40)
        np.testing.assert_allclose(self.moved(self.mended(glb), -60, 40), before, atol=1e-4)

    def test_a_blink_keeps_its_lid_and_leaves_the_brow(self):
        glb = head()
        glb.save(self.path)
        self.assertIn("eyebrows", " ".join(self.faults(self.path)))
        mended = self.mended(glb)
        self.assertEqual(self.faults(self.out), [])
        np.testing.assert_allclose(self.moved(mended, -10, 6), self.moved(glb, -10, 6), atol=1e-3)
        self.assertLess(self.moved(mended, *BROW).max(), 0.5)

    def test_the_lid_never_folds_over_itself(self):
        mended = self.mended(head())
        primitive = mended.shaped()[0][0]
        points = mended.read(primitive["attributes"]["POSITION"]) * 1000
        blink = mended.read(primitive["targets"][0]["POSITION"]) * 1000
        column = points[:, 0] == 36
        shut = (points + blink)[column][:, 1]
        self.assertTrue((np.diff(shut[np.argsort(points[column][:, 1])]) > -1e-3).all())

    def test_a_shape_with_points_missing_moves_them_all(self):
        glb = head(short=30)
        glb.save(self.path)
        self.assertIn("ignores", " ".join(self.faults(self.path)))
        mended = self.mended(glb)
        self.assertEqual(self.faults(self.out), [])
        for primitive, _ in mended.shaped():
            count = mended.json["accessors"][primitive["attributes"]["POSITION"]]["count"]
            for target in primitive["targets"]:
                self.assertEqual(mended.json["accessors"][target["POSITION"]]["count"], count)

    def test_a_mouth_thrown_forward_is_laid_behind_the_lips(self):
        glb = head(thrown=True)
        glb.save(self.path)
        self.assertIn("throws", " ".join(self.faults(self.path)))
        inside = self.mended(glb).shaped()[1][0]
        mended = F.Glb(self.out)
        rest = mended.read(inside["attributes"]["POSITION"]) * 1000
        behind = surface(rest[:, 0]) - rest[:, 2]
        self.assertGreater(behind.min(), 0.0)
        self.assertLess(behind.max(), 6.0)
        # Every speaking shape, not only the one the game talks with.
        for target in inside["targets"]:
            self.assertLessEqual(mended.read(target["POSITION"])[:, 2].max(), F.FORWARD + 1e-6)
        self.assertEqual(self.faults(self.out), [])

    def test_heights_given_by_hand_are_used(self):
        mended = self.mended(head(), (6.0, 14.0))
        self.assertLess(self.moved(mended, 14, 40).max(), 0.5)

    def test_it_will_not_write_over_the_model_it_read(self):
        head().save(self.path)
        with mock.patch.object(F, "person", lambda name: (self.path, EYES)):
            with self.assertRaises(SystemExit):
                F.mend("somebody", self.path)

    def test_it_will_not_write_over_the_model_by_another_name(self):
        head().save(self.path)
        with open(self.path, "rb") as f:
            before = f.read()
        os.link(self.path, self.out)
        with mock.patch.object(F, "person", lambda name: (self.path, EYES)):
            with self.assertRaises(SystemExit):
                F.mend("somebody", self.out)
        with open(self.path, "rb") as f:
            self.assertEqual(f.read(), before)


if __name__ == "__main__":
    unittest.main()
