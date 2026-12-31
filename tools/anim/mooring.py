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
    spec = {"crossing": clem, "length": 7, "from": [("Idle", None, 1.0)]}
    if clem:
        # Turn on the seat, tuck the feet in one at a time, then lean out
        # across the gunwale. Keep the body low underneath the planted hand.
        spec["say"] = dict(
            face=[(0,6),(.52,48),(.94,71),(1.48,65),(1.92,48),(2.32,5),(2.85,-56),(3.3,-61)],
            twist=[(0,15),(.44,16),(1,-5),(1.64,-8),(2.12,-18),(2.45,-25),(3,-8),(4,-4)],
            x=[(0,0),(.3,.025),(.68,.18),(.95,.29),(1.32,.47),(1.58,.54),(1.92,.68),
               (2.19,.91),(2.52,1.17),(2.89,1.35),(3.24,1.31),(5,1.29),(7,1.32)],
            y=[(0,.105),(.29,.09),(.72,.24),(1,.35),(1.26,.315),(1.54,.36),(1.88,.445),
               (2.18,.755),(2.43,.81),(2.91,.72),(3.13,.736),(4.3,.741),(5,.732),(7,.742)],
            z=[(0,0),(.58,.07),(1.2,.11),(1.89,.23),(2.21,.26),(2.44,.433),(2.94,.59),(3.2,.56),(7,.57)],
            tip=[(0,0),(.46,15),(.91,9),(1.38,27),(1.85,34),(2.26,21),(2.57,14),(2.92,47),(3.3,44),(4.5,46),(6,44),(7,46)],
            lean=[(0,0),(.65,-4),(1.33,8),(2.08,13),(2.46,4),(2.95,14),(5,16),(7,14)],
            bend=[(0,9),(.44,31),(.86,17),(1.34,32),(1.92,25),(2.4,21),(2.83,29),(3.28,23),(6,26),(7,24)],
            nod=[(0,16),(.65,33),(1.23,19),(1.79,39),(2.55,28),(2.9,37),(3.45,20),(4.7,21),(6.5,18),(7,14)],
            look=[(0,35),(.7,4),(1.39,-19),(2.24,-9),(2.95,-9),(4.2,-10),(6.3,-5)],
            tilt=[(0,0),(1,4),(2,-6),(3,5),(5,-3),(7,3)])
        spec["LeftFoot"] = [(0,.1,-.29,.39,12,0),(.08,.095),(.62,.32,-.01,.235,66,0),
                            (1.35,.21),(1.91,1.04,.567,.515,54,0),
                            (2.70,.123),(3.09,1.26,.55,1.01,6,0)]
        spec["RightFoot"] = [(0,-.1,-.29,.39,0,0),(.47,.125),(.96,.4,-.075,.094,83,0),
                             (1.925,.362),(2.67,1.64,.623,.39,-66,73)]
        spec["LeftKnee"] = ([(0,.2),(.63,.92),(1.42,1),(2.25,.83),(2.88,-.32)],
                            [(0,0),(1.18,0),(1.67,1.45),(2.18,1),(2.58,.14),(2.93,0)],
                            [(0,1),(.74,.3),(1.78,.28),(2.53,1)])
        spec["RightKnee"] = ([(0,0),(.96,1),(1.82,.85),(2.13,.29),(2.38,-.26),(2.89,-.91)],
                             [(0,0),(1.92,0),(2.24,.55),(2.44,.42),(2.72,0)],
                             [(0,1),(.96,.03),(1.86,.28),(2.14,1.45),(2.83,.44)])
        spec["RightHand"] = dict(held=1, carried=True, grip=.85,
            wrist=(-.30,[(0,-.21),(.89,-.10),(1.42,-.09),(2.11,-.18),(2.8,-.19),(3.35,-.22),(4.6,-.21),(7,-.205)],
                   [(0,.18),(1.59,.18),(2.33,.09),(2.97,-.092),(3.57,-.054),(5.2,-.096),(7,-.045)]),
            elbow=(-.65,-.25,-1), fingers=(0,-.85,1), palm=(1,0,0))
        spec["LeftHand"] = dict(held=1, grip=.05,
            wrist=([(0,.25),(.55,.44),(.92,.64),(1.34,.94),(1.96,.94),(2.54,1.16),(2.89,1.099)],
                   [(0,.21),(.56,.37),(1.08,.59),(1.34,.505),(1.96,.505),(2.36,.84),(2.56,.79),(2.89,.537)],
                   [(0,.21),(.56,.11),(1.34,.10),(1.96,.10),(2.32,.373),(2.58,.63),(2.89,.735)]),
            elbow=([(0,.3),(1.3,-.6),(2.08,-.6),(2.85,1)],-.4,[(0,-1),(2.1,-1),(2.85,1)]),
            fingers=([(0,.95),(2.08,.95),(2.45,0),(2.85,-.95)],-.22,[(0,.1),(2.08,.1),(2.45,1),(2.85,.07)]))
    else:
        spec["say"] = dict(face=178, twist=[(0,0),(1.57,-10),(2.4,2),(5,4),(6.6,10)],
            x=[(0,0),(1.4,.054),(2.63,.135),(5,.139),(6.6,.101)], y=.105, bend=[(0,9),(1.3,18),(2.3,6),(3.6,10),(5.1,7),(6.5,2)],
            look=[(0,-9),(1.45,-32),(2.1,-52),(2.83,-55),(4.25,-52),(5.12,-24),(6.25,21),(7,24)],
            nod=[(0,18),(1.55,-18),(2.28,-17),(3,-16),(3.94,-13),(4.5,-15),(5.24,22),(6.57,-10)],
            tilt=[(0,0),(1.64,-6),(2.9,3),(4,1),(5.47,6),(6.65,0)])
        for side, sign in (("Right",1),("Left",-1)):
            spec[side+"Foot"] = [(0,sign*.14,-.295,-.39,165-sign*12,0)]
            spec[side+"Hand"] = dict(held=1, wrist=([(0,sign*.19),(2.6,sign*.14+.038),(6.6,sign*.14+.03)],.084,-.214),
                fingers=(0,-.4,-1), elbow=(sign,-1,1), grip=.17)
        # Draw the right heel up onto the exposed end of the thwart and rest
        # the forearm across the knee as Clem settles on the pier.
        spec["RightFoot"] += [(.68,.06),(1.86,.377,-.131,-.073,119,0)]
        spec["RightHand"].update(
            wrist=([(0,.19),(.68,.21),(1.39,.285),(2.43,.17),(5,.17),(7,.155)],
                   [(0,.084),(.65,.127),(1.4,.274),(2.41,.184),(5,.18),(7,.178)],
                   [(0,-.214),(1.52,-.265),(2.53,-.27),(7,-.26)]),
            fingers=([(0,0),(1.78,-.63)],-1,[(0,-1),(2.29,-.16)]),
            elbow=(1,-.41,-.2), grip=.23)
        spec["LeftHand"].update(
            wrist=([(0,-.19),(1.3,-.18),(2.29,-.136)],[(0,.084),(1.63,.13),(2.44,.049)],
                   [(0,-.214),(1.48,-.125),(2.44,.008)]),
            fingers=(-.9,-.46,-.38), grip=.06)
    return spec


def bake(actor, folder):
    import bpy
    import opening_clips as o
    def save(name, spec, scene, length, directory):
        scene.frame_set(92)
        for frame, label in [(15,"Gather"), (40,"Brace"), (58,"Step"), (86,"Kneel"), (103,"Eyes meet"), (186,"Look out")]:
            scene.timeline_markers.new(label, frame=frame)
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(folder/(name+".blend")), compress=True)
    # Ease the joints through push-off and filter sub-frame idle noise in both takes.
    original = o.solve
    def solve(body, spec, t):
        pose, errors = original(body, spec, t)
        # Keep the knee hinge in the bend plane. A shortest-arc rotation
        # from standing can roll the shin over when the heel folds back.
        if spec["crossing"] and .88 < t < 2.38:
            share = o.curve([(.88,0),(1.29,1),(1.96,1),(2.38,0)], t)
            thigh, shin = "LeftUpperLeg", "LeftLowerLeg"
            a, b, c = (pose.at[n][0] for n in (thigh, shin, "LeftFoot"))
            hinge = (b-a).cross(c-b).normalized()
            for n, axis in ((thigh,b-a),(shin,c-b)):
                q = pose.at[n][1]
                lateral = (q @ body.cal[n][1].inverted()) @ o.LEFT
                lateral -= lateral.project(axis)
                pose.at[n] = pose.at[n][0], o.Quaternion().slerp(
                    lateral.rotation_difference(hinge), share) @ q
        # Keep the ankle mobile during the climb and the step onto the thwart.
        for side in ("Left", "Right"):
            foot = pose.at[side+"Foot"][0]
            shin = foot - pose.at[side+"LowerLeg"][0]
            toe = pose.at[side+"Toes"][0] - foot
            bend = toe.angle(shin) * 57.29578
            if not 36 < bend < 104:
                pose.turn(side+"Foot", o.turned(toe.cross(shin).normalized(),
                          bend - max(36, min(104, bend))))
        # Carry the palm with the forearm as it swings past the gunwale.
        if spec["crossing"]:
            # Use the curl from the lantern handle around the painter.
            for n in body.order:
                if n.startswith("RightThumb"):
                    joint = body.local(body.clips["Ring_Grip"][-1], n)[1]
                    pose.set_turn(n, pose.at[body.parent[n]][1] @ joint)
            # Roll the outer thumb across the index finger, clear of the rope.
            for thumb, end, amount in (("RightThumbMetacarpal", "RightThumbProximal", .22),
                                       ("RightThumbProximal", "RightThumbDistal", .86)):
                before = pose.at[thumb][0]
                along = pose.at[end][0] - before
                knuckle = pose.at["RightMiddleProximal"][0]
                across = pose.at["RightMiddleIntermediate"][0] - before
                if thumb.endswith("Proximal"):
                    across -= .84 * (knuckle - pose.at["RightHand"][0])
                turn = along.rotation_difference(across)
                pose.turn(thumb, o.Quaternion().slerp(turn, amount))
            pose.turn("RightThumbDistal", o.Quaternion().slerp(turn, .52))
            hand = pose.at["LeftHand"][0]
            arm = hand - pose.at["LeftLowerArm"][0]
            fingers = pose.at["LeftMiddleProximal"][0] - hand
            angle = fingers.angle(arm)
            limit = o.curve([(0,.63),(1.08,.63),(1.34,1.23),(1.96,1.23),(2.3,.63),(2.89,1.23)], t)
            if angle > limit:
                pose.turn("LeftHand", o.turned(fingers.cross(arm).normalized(),
                          (angle-limit)*57.29578))
        return pose, errors

    cache = {}
    def eased(body, spec, t):
        frame = round(t * o.FPS)
        if frame == 0:
            cache.clear()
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
                # Swap only a finished clip while the landing is open for rehearsal.
                staged = work/(clip+".tmp")
                shutil.copyfile(work/(stem+".glb"), staged)
                staged.replace(Path(DEST)/(clip+".glb"))
                b.bring_in("twin_"+who, DEST, [clip])
