"""Closes the twins' hands round the landing net's pole (#987), by the method of ring_grip.py.

    blender -b --factory-startup --python tools/anim/net_grip.py -- TWIN.glb OUT_FOLDER [PICTURE]

TWIN.glb is the twin's approved model, whose skin says where each finger meets the pole.
Writes Net_Grip.glb, which holds both hands and isn't a movement but two shapes a third of
a second apart: 0 easy, for carrying it, and 10 firm, for scooping. Prints how far out from
each palm the pole lies, for NetPose.HELD_OUT (right, then left); ALONG is its HELD_ALONG.
Copy each twin's file over assets/placeholder/anims/fish/Net_Grip_boy.glb or
Net_Grip_girl.glb.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ring_grip as R  # noqa: E402

R.NAME = "Net_Grip"
# The pole where it's held, in metres, as tools/props/net.py makes it.
R.ROUND = 0.0175
# Past the middle knuckle: something this thick sits back in the palm.
R.ALONG = -0.004
R.EASY = (1, 5, 6)


class Hand(R.Hand):
    """One hand on the pole, which is too thick for the thumb to meet the fingers."""

    def thumb_start(self):
        """Already swung round the pole: from straight, the search can stop short of that."""
        side = 1 if self.side == "Left" else -1
        return [-25, 40, 25, 35 * side, 65 * side]

    def thumb_goals(self, easy):
        """Round the far side of the pole, beside the first finger."""
        across = (self.head(self.side + "IndexProximal") - self.middle).dot(self.across)
        way = (self.palm + self.along * 0.25).normalized()
        return [self.place.translation + self.across * (across + 0.006) + way * (R.ROUND + gap)
                for gap in (0.007, 0.005)]


R.Hand = Hand

if __name__ == "__main__":
    R.main()
