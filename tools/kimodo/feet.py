"""When a foot is down, how far it slides while it is, and where a walk comes round again. No Blender,
no Kimodo: both use it."""
import numpy as np

# Where each side's contacts start in a take: heel, ball, toe end.
SIDES = {"Left": 0, "Right": 3}


def runs(down):
    """The stretches of at least three frames where [down] holds, as (first, last)."""
    out, i = [], 0
    while i < len(down):
        if down[i]:
            j = i
            while j + 1 < len(down) and down[j + 1]:
                j += 1
            if j - i >= 2:
                out.append((i, j))
            i = j
        i += 1
    return out


def slides(said, clip, contacts, go=None):
    """How far, in cm, each foot's ball travels along the floor while the take says it is down, and how
    far off the floor it is then: {side: (slide, height)}. [go] is the way a clip that goes round on
    the spot would have carried them, in the skeleton's units: a walker's foot does go back by it."""
    size, out = said["scale"], {}
    stand = said["clips"]["Idle"][0]
    frames = said["clips"][clip]
    for side, at in SIDES.items():
        ball = np.array([f[side + "Toes"][:3] for f in frames], float)
        if go is not None:
            ball = ball + np.asarray(go, float) * np.arange(len(ball))[:, None] / max(len(ball) - 1, 1)
        down = runs(np.asarray(contacts)[:len(ball), at + 1] > .5)
        slide = max([float(np.linalg.norm(np.ptp(ball[a:b + 1][:, [0, 2]], axis=0))) for a, b in down] or [0.0])
        high = max([float(np.abs(ball[a:b + 1, 1] - stand[side + "Toes"][1]).max()) for a, b in down] or [0.0])
        out[side] = (slide * size * 100, high * size * 100)
    return out


def rounds(joints, contacts, shortest=15, longest=60, most=3):
    """Where a take could go round: [(first, last, how far off in cm)], the best first. Both are frames
    where the left heel lands, in nearly the same pose. [joints] is posed_joints, hips first."""
    pose, heel = joints - joints[:, :1], np.asarray(contacts)[:, 0] > .5
    lands = [t for t in range(1, len(heel)) if heel[t] and not heel[t - 1]]
    found = [(a, b, float(np.linalg.norm(pose[a] - pose[b], axis=1).mean() * 100))
             for a in lands for b in lands if shortest <= b - a <= longest]
    return sorted(found, key=lambda r: r[2])[:most]
