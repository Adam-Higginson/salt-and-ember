"""Closes the twins' hands round the swinging rope (#1204), by the method of ring_grip.py.

    blender -b --python tools/anim/rope_grip.py -- TWIN.glb OUT_FOLDER [PICTURE]

Writes Rope_Grip.glb, both hands closed round a bar as thick as the rope, and prints how
far out from each palm the rope lies, for RopePose.HELD_OUT. Copy each twin's file over
assets/placeholder/anims/rope/Rope_Grip_boy.glb or Rope_Grip_girl.glb.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ring_grip as R  # noqa: E402

R.NAME = "Rope_Grip"
# The rope's radius as RopeSwing draws it.
R.ROUND = 0.018

if __name__ == "__main__":
    R.main()
