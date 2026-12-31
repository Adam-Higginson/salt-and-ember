"""Bake the two sides of the village landing. Run py tools/anim/mooring.py
after generating the witness calibration as described in lamp_witness.py.
Coordinates in metres from each actor's starting seat, deck at +0.46.
"""
from pathlib import Path
import json
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
BASE = Path("reports/lift")
DEST = "assets/placeholder/anims/homecoming"


def action(clem):
    spec = {"crossing": clem, "length": 7, "from": [("Idle", "loop", 1.0)]}
    if clem:
        # Coil on the thwart, drive up off the gunwale, absorb into a crouch.
        spec["say"] = dict(
            face=[(0,6),(.64,72),(1.16,86),(1.67,13),(2.24,-56),(3,-61)],
            twist=[(0,15),(.68,10),(1.23,-17),(1.9,-25),(2.7,-8),(4,-4)],
            x=[(0,0),(.72,.18),(1.04,.35),(1.27,.77),(1.47,1.2),(1.82,1.56),(2.15,1.63),(2.91,1.56),(5,1.54),(7,1.57)],
            y=[(0,.105),(.34,.16),(.73,.48),(.94,.41),(1.18,.81),(1.35,1.02),(1.55,.96),(1.88,.745),(2.58,.822),(3.3,.787),(4.3,.804),(5,.78),(7,.824)],
            z=[(0,0),(.8,.08),(1.5,.42),(1.96,.59),(2.65,.56),(7,.57)],
            bend=[(0,9),(.44,35),(.94,28),(1.34,12),(1.94,43),(2.8,34),(4.4,36),(6,41),(7,33)],
            nod=[(0,16),(.91,28),(1.56,39),(2.17,45),(2.84,22),(3.7,26),(4.7,21),(6.5,18),(7,14)],
            look=[(0,35),(.7,4),(1.39,-19),(2.24,-9),(2.95,1),(4.2,3),(6.3,-4)],
            tilt=[(0,0),(1,4),(2,-6),(3,5),(5,-3),(7,3)])
        spec["LeftFoot"] = [(0,.1,-.29,.39,12,0),(.08,.14),(.69,.22,.085,.19,81,0),
                            (1.09,.28),(1.61,1.44,.55,.86,-32,0)]
        spec["RightFoot"] = [(0,-.1,-.29,.39,0,0),(.27,.16),(.88,.42,.1,-.018,83,0),
                             (1.07,.29),(1.89,1.81,.665,.39,-66,73)]
        spec["RightHand"] = dict(held=1, carried=True, grip=.85,
            wrist=(-.318,[(0,-.22),(.89,-.10),(1.42,.08),(2.11,-.26),(2.8,-.198),(4.6,-.22),(7,-.205)],.21),
            elbow=(-1,-1,-.3), fingers=(0,-.58,1), palm=(1,0,0))
        spec["LeftHand"] = dict(held=1, grip=.05,
            wrist=([(0,.3),(.55,.45),(1,.75),(1.51,1.41),(1.89,1.35),(2.31,1.33),(3,1.34)],
                   [(0,.21),(.56,.47),(1,.64),(1.41,1.22),(1.92,.7),(2.31,.73),(3,.752),(5,.737),(7,.75)],
                   [(0,.28),(.56,.24),(1.56,.90),(1.9,.89),(2.31,.90),(3,.86)]),
            elbow=(1,-.4,1), fingers=(-.8,-.6,.07))
    else:
        spec["say"] = dict(face=178, twist=[(0,0),(1.57,-10),(2.4,2),(5,4),(6.6,10)],
            x=[(0,0),(1.4,.054),(2.63,.135),(5,.139),(6.6,.101)], y=.105, bend=[(0,9),(1.3,18),(2.3,6),(3.6,10),(5.1,7),(6.5,2)],
            look=[(0,-9),(1.45,-16),(2.1,-13),(4,-13),(5,-9),(6.25,21),(7,24)],
            nod=[(0,18),(1.55,-18),(2.28,-7),(3,-16),(4.5,-13),(5.24,22),(6.57,-10)],
            tilt=[(0,0),(1.64,-6),(2.9,3),(4,1),(5.47,6),(6.65,0)])
        for side, sign in (("Right",1),("Left",-1)):
            spec[side+"Foot"] = [(0,sign*.14,-.295,-.39,165-sign*12,0)]
            spec[side+"Hand"] = dict(held=1, wrist=([(0,sign*.19),(2.6,sign*.14+.038),(6.6,sign*.14+.03)],.17,-.29),
                fingers=(0,-.4,-1), elbow=(sign,-1,1), grip=.17)
    return spec


def bake(actor, folder):
    import bpy
    import opening_clips as o
    def save(name, spec, scene, length, directory):
        scene.frame_set(92)
        for frame, label in [(27,"Gather"), (48,"Contact"), (84,"Eyes meet"), (186,"Look out")]:
            scene.timeline_markers.new(label, frame=frame)
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(folder/(name+".blend")), compress=True)
    # Smooth the IK at push-off where a leg approaches full extension.
    original = o.solve
    def solve(body, spec, t):
        pose, errors = original(body, spec, t)
        # Carry the palm with the forearm as it swings past the gunwale.
        if spec["crossing"]:
            # Use the curl from the lantern handle around the painter.
            for n in body.order:
                if n.startswith("RightThumb"):
                    joint = body.local(body.clips["Ring_Grip"][-1], n)[1]
                    pose.set_turn(n, pose.at[body.parent[n]][1] @ joint)
            # Keep the toe pointed through the jump, without over-flexing
            # at push-off or when the back knee comes down.
            for side in ("Left", "Right"):
                foot = pose.at[side+"Foot"][0]
                shin = foot - pose.at[side+"LowerLeg"][0]
                toe = pose.at[side+"Toes"][0] - foot
                bend = toe.angle(shin) * 57.29578
                if not 36 < bend < 104:
                    pose.turn(side+"Foot", o.turned(toe.cross(shin).normalized(),
                              bend - max(36, min(104, bend))))
            hand = pose.at["LeftHand"][0]
            arm = hand - pose.at["LeftLowerArm"][0]
            fingers = pose.at["LeftMiddleProximal"][0] - hand
            angle = fingers.angle(arm)
            if angle > .63:
                pose.turn("LeftHand", o.turned(fingers.cross(arm).normalized(),
                          (angle-.63)*57.29578))
        return pose, errors

    cache = {}
    def eased(body, spec, t):
        frame = round(t * o.FPS)
        if not spec.get("crossing") or t > 2.5:
            return solve(body, spec, t)
        for n in range(frame-3, frame+4):
            if n not in cache:
                cache[n] = solve(body, spec, max(0,n)/o.FPS)[0].at
        pose, errors = solve(body, spec, t)
        for key, (p, q) in pose.at.items():
            for offset, weight in [(1,.43),(2,.26),(3,.09)]:
                a, b = (cache[frame+i][key][1] for i in (-offset, offset))
                q = q.slerp(a.slerp(b,.5), weight)
            pose.at[key] = p, q
        return pose, errors
    o.solve = eased
    o.draw = save
    data = json.loads((BASE/("witness_"+actor)/"poses.json").read_text())
    model = Path("assets/third_party/characters")/("twin_"+actor)/"approved/model.glb"
    for name in ("Moor", "Lookout"):
        o.CLIPS[name] = lambda _: action(name == "Moor")
        o.make(name, o.Body(data), str(model.resolve()), str(folder), True)


if __name__ == "__main__":
    if "--" in sys.argv:
        who = sys.argv[-1]
        bake(who, (BASE/("mooring_"+who)).resolve())
    else:
        import shutil
        import reef_build as b
        Path(DEST).mkdir(exist_ok=True)
        for who in ("boy", "girl"):
            work = BASE/("mooring_"+who)
            work.mkdir(parents=True, exist_ok=True)
            (work/".gdignore").touch()
            if b.run([b.BLENDER, "-b", "--factory-startup", "--python-exit-code", "1",
                      "-P", __file__, "--", who], "CLIP|Error|missed"):
                raise RuntimeError(who)
            for stem in ("Moor", "Lookout"):
                clip = stem.lower()+"_"+who
                shutil.copyfile(work/(stem+".glb"), Path(DEST)/(clip+".glb"))
                b.bring_in("twin_"+who, DEST, [clip])
