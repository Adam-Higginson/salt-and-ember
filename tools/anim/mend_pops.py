"""Takes the one-frame pops out of a clip, and leaves the rest of it alone (#1006).

    blender -b --factory-startup --python tools/anim/mend_pops.py -- IN_GLB OUT_GLB CLIP [--loops] [--take=NAME]
        [--calm=RightHand,...]

A pop is what motion.py calls a jump: a joint that turns far further in one frame than in the frames
beside it (an IK knee straightening, a wrist flipping over, a key too few). The turn itself is kept.
It is shared out over the frames around it, a little wider each time until the joint no longer pops,
so the pose before and the pose after are the ones the clip had. --calm joints are smoothed all
through, for one that is never still.

Then give OUT_GLB to `clip.py add`, and look at it: a blow that should be fast can end up soft.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
FPS = 30
# As motion.py judges them, a little stricter, so that what comes out passes with room to spare.
JUMP, TIMES = 13.0, 2.0
SNAP, SNAP_TIMES = 10.0, 2.6
WIDEST = 6
PASSES = 60


def pops(v, loops=False):
    """The steps of a joint's speed (degrees a frame) that are pops."""
    n, out = len(v), set()

    def near(i):
        return v[i % n] if loops or 0 <= i < n else 0.0
    for i in range(n):
        if v[i] > JUMP and v[i] > TIMES * max(near(i - 1), near(i + 1), 1.0):
            out.add(i)
        if (loops or i + 1 < n) and min(v[i], near(i + 1)) > SNAP \
                and min(v[i], near(i + 1)) > SNAP_TIMES * max(near(i - 1), near(i + 2), 1.0):
            out.update((i, (i + 1) % n))
    return sorted(out)


def speeds(track):
    """Degrees between one frame and the next."""
    import numpy as np
    dots = np.clip(np.abs(np.sum(track[1:] * track[:-1], axis=1)), 0, 1)
    return np.degrees(2 * np.arccos(dots))


def evened(tracks, loops=False):
    """The turns of one limb's joints (joints, frames, 4), each pop shared out over all of them at once:
    a knee mended without its hip leaves the foot shaking. For a loop the last frame is the first."""
    import numpy as np
    tracks = [alike(t) for t in tracks]
    n = len(tracks[0])

    def bad():
        return sorted({i for t in tracks for i in pops(speeds(t), loops)})
    for wide in range(1, WIDEST + 1):
        steps = bad()
        if not steps:
            break
        # How much each frame gives way: all of it at the pop, less at the edges, so nothing new starts there.
        free = np.zeros(n)
        for i in steps:
            for f in range(i - wide, i + wide + 2):
                much = 1 - (max(i - f, f - i - 1, 0) / (wide + 1)) ** 2
                if loops:
                    free[f % (n - 1)] = max(free[f % (n - 1)], much)
                elif 0 < f < n - 1:
                    free[f] = max(free[f], much)
        for _ in range(PASSES):
            for k, track in enumerate(tracks):
                body = track[:-1] if loops else track
                before, after = np.roll(body, 1, axis=0), np.roll(body, -1, axis=0)
                if loops:
                    sign = np.sign(np.dot(body[-1], body[0])) or 1
                    before[0] *= sign
                    after[-1] *= sign
                else:
                    before[0], after[-1] = body[0], body[-1]
                share = .5 * free[:len(body), None]
                body = (1 - share) * body + share * unit(before + after)
                tracks[k] = unit(np.vstack([body, body[:1]]) if loops else body)
            if not bad():
                break
    return tracks


def unit(track):
    import numpy as np
    return track / np.linalg.norm(track, axis=1, keepdims=True)


def alike(track):
    """The same turns, each said the way round nearest the one before it."""
    import numpy as np
    track = np.array(track, float)
    for i in range(1, len(track)):
        if np.dot(track[i], track[i - 1]) < 0:
            track[i] = -track[i]
    return track


def limb_of(bone):
    """What a joint is mended with: an arm's or a leg's three, a finger's own, or nothing else."""
    low = bone.lower()
    side = "l" if "left" in low or low.endswith("_l") else "r" if "right" in low or low.endswith("_r") else ""
    if side and any(w in low for w in ("thigh", "upleg", "calf", "foot")) or low in ("leftleg", "rightleg"):
        return side + " leg"
    if side and any(w in low for w in ("upperarm", "forearm", "lowerarm")) or low in ("leftarm", "rightarm"):
        return side + " arm"
    return bone


def calmed(track, times=6):
    """Smoothed all through, its ends kept."""
    import numpy as np
    track = alike(track)
    for _ in range(times):
        track[1:-1] = .5 * track[1:-1] + .25 * (track[:-2] + track[2:])
        track /= np.linalg.norm(track, axis=1, keepdims=True)
    return track


def main():
    import bpy
    import numpy as np
    from mathutils import Quaternion
    words = sys.argv[sys.argv.index("--") + 1:]
    source, out, clip = [w for w in words if not w.startswith("--")][:3]
    said = dict(w[2:].split("=", 1) for w in words if w.startswith("--") and "=" in w)
    loops = "--loops" in words
    if os.path.isfile(out) and os.stat(out).st_nlink > 1:
        raise SystemExit("mend_pops: %s is shared with other checkouts: py tools/art/art.py unshare it first" % out)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(source))
    rig = next(o for o in scene.objects if o.type == "ARMATURE")
    take = said.get("take")
    actions = [a for a in bpy.data.actions if not take or a.name == take or a.name.startswith(take + "_Armature")]
    if len(actions) != 1:
        raise SystemExit("mend_pops: say which with --take: " + ", ".join(sorted(a.name for a in bpy.data.actions)))
    rig.animation_data_create()
    for track in list(rig.animation_data.nla_tracks):
        rig.animation_data.nla_tracks.remove(track)
    rig.animation_data.action = actions[0]
    first, last = (int(round(f)) for f in actions[0].frame_range)
    turns = {b.name: [] for b in rig.pose.bones}
    places = {b.name: [] for b in rig.pose.bones}
    for frame in range(first, last + 1):
        scene.frame_set(frame)
        for b in rig.pose.bones:
            turns[b.name].append(tuple(b.matrix_basis.to_quaternion()))
            places[b.name].append(tuple(b.location))
    made = bpy.data.actions.new(clip)
    rig.animation_data.action = made
    calm = said.get("calm", "").split(",")
    limbs = {}
    for name, track in turns.items():
        limbs.setdefault(limb_of(name), []).append(name)
        turns[name] = np.array(track)
    done = {}
    for names in limbs.values():
        done.update(zip(names, evened([calmed(turns[n]) if n in calm else turns[n] for n in names], loops)))
    for b in rig.pose.bones:
        track, mended = turns[b.name], done[b.name]
        worst = np.degrees(2 * np.arccos(np.clip(np.abs(np.sum(mended * track, axis=1)), 0, 1)))
        if worst.max() > .5:
            print("MENDED %s: %d frames, %.0f degrees at most, at frame %d"
                  % (b.name, (worst > .5).sum(), worst.max(), worst.argmax()))
        b.rotation_mode = "QUATERNION"
        moves = np.ptp(np.array(places[b.name]), axis=0).max() > 1e-6
        for k, turn in enumerate(mended):
            b.rotation_quaternion = Quaternion(turn)
            b.keyframe_insert("rotation_quaternion", frame=k)
            if moves or k == 0:
                b.location = places[b.name][k]
                b.keyframe_insert("location", frame=k)
    for action in list(bpy.data.actions):
        if action != made:
            bpy.data.actions.remove(action)
    made.name = clip
    scene.frame_start, scene.frame_end = 0, last - first
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(out), export_format="GLB", export_animations=True,
                              export_frame_range=True, export_force_sampling=True,
                              export_animation_mode="ACTIVE_ACTIONS", export_yup=True)
    print("CLIP", clip, last - first + 1, "frames", out)


if __name__ == "__main__":
    main()
