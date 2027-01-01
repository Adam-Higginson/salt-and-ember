"""Two kids at the rail. Run py tools/anim/balcony.py from the project root.

Clem can already picture the crossing. The other twin would like to know if
their boat actually floats. Cal/Idle input as for lamp_witness.py. After the bake, run
Godot --headless --import and py tools/anim/motion.py check
reports/lift/balcony_boy/parts.tres hero_boy clem_boy (repeat for girl).
Editable Blender scenes stay under reports/lift. Only the bone clips go into the game.

Metres in opening_clips space (+X actor's left, +Z ahead). Feet stay planted,
staggered to take the load. Clem is on our right, .45 across and .22 behind
at the scope, then .46 across at the rail. Both lean on the near inside edges
of the post caps from about 5s. The inside hands rest over the low rope.
"""
import json
import math
from pathlib import Path
import struct
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
BASE = Path("reports/lift")
DEST = Path("assets/placeholder/anims/balcony")
ROLES = ("clem", "hero")


def action(clem, girl):
    s = 1 if clem else -1  # towards the sibling
    h = .775 if girl else .768
    if clem:
        say = dict(
            x=[(0,0),(.32,-.014),(.87,.052),(1.43,.016),(2.17,.024),(2.72,.002),(3.3,-.047),
               (4.2,-.042),(4.82,-.017),(5.36,.022),(6.25,.011),(7.2,.025),(9.2,-.003),(13,.006),
               (16.4,.015),(17.5,.026),(19.1,.013),(21.4,.019),(22.16,-.019),(22.52,.115),
               (22.95,.075),(23.5,.113),(24.17,.073),(24.79,.017),(25.66,-.036),(26.5,-.019)],
            z=[(0,0),(.9,.079),(1.6,.043),(2.97,.013),(3.7,-.008),(4.96,.061),(5.57,.097),
               (6.7,.079),(8.3,.087),(10,.073),(14.5,.08),(16.9,.103),(17.58,.092),(19.14,.077),
               (21.5,.079),(22.18,.059),(22.57,.093),(23.3,.066),(24.2,.087),(25.3,.06),(26.5,.029)],
            tip=[(0,0),(.92,11),(1.53,6),(3.3,0),(4.9,10),(5.48,18),(7.06,14),(9.3,16),
                 (16,15),(16.8,19),(17.8,16),(19.4,13),(21.8,14),(22.32,10),(22.6,13),
                 (22.98,9),(23.44,16),(24.25,12),(25.1,9),(26.5,1)],
            bend=[(0,3),(1.02,11),(1.53,5),(3.41,0),(4.86,10),(5.76,16),(6.9,9),(7.86,13),
                  (9.6,10),(13.2,11),(16.4,12),(17,18),(18.1,12),(19,10),(21.8,12),
                  (22.2,8),(22.6,13),(22.88,7),(23.3,16),(23.65,10),(23.97,14),(25,8),(26.5,2)],
            twist=[(0,20),(.86,12),(1.36,16),(2.26,22),(3.42,-15),(4.28,-7),(5.34,2),(6.46,-5),
                   (8.12,3),(10,0),(16.3,-2),(17.8,4),(19.3,1),(21.87,3),(22.23,9),
                   (22.57,-7),(23.3,-2),(24.7,5),(25.41,-4),(26.5,-23)],
            lean=[(0,-3),(.97,10),(1.62,2),(2.51,4),(3.31,-7),(4.5,1),(5.74,5),(6.8,-2),
                  (8.3,3),(10,1),(16.83,-2),(17.7,5),(19.6,1),(21.74,3),(22.18,-8),
                  (22.56,19),(22.99,17),(23.6,19),(24.58,6),(25.5,-5),(26.5,-2)],
            nod=[(0,2),(.35,12),(.89,9),(1.42,-4),(1.78,3),(2.5,-2),(3.16,15),(3.48,11),
                 (4.17,13),(5.28,32),(5.8,26),(6.45,29),(7.34,21),(8.46,30),(9.74,27),(14,25),
                 (16.14,29),(16.8,34),(17.27,30),(17.91,33),(18.48,27),(18.82,31),
                 (19.4,26),(20.3,28),(21.52,26),(22,13),(22.35,7),(22.6,15),(22.96,-3),
                 (23.37,16),(23.59,9),(23.89,14),(24.48,4),(25.16,9),(25.66,17),(26.5,12)],
            look=[(0,24),(.7,14),(1.32,35),(1.89,40),(2.36,37),(3.04,-40),(3.78,-31),
                  (4.74,4),(5.51,-1),(6.17,8),(7.05,14),(7.92,0),(9.1,-6),(10,1),
                  (16.16,2),(16.74,-4),(17.47,2),(18.8,-3),(20,0),(21.77,1),(22.06,35),
                  (22.33,31),(22.71,13),(23.46,2),(24.51,32),(24.98,30),(25.68,-34),(26.5,-33)],
            tilt=[(0,-5),(.7,-1),(1.51,-9),(2.26,-4),(3.5,6),(4.49,2),(5.7,-3),
                  (7.31,5),(8.76,0),(10,-4),(16,-2),(17.18,7),(19.3,3),(21.7,4),
                  (22.15,-6),(22.58,1),(23.03,7),(23.52,-1),(24.1,4),(24.6,-3),(26.32,-6)],
            shrug_L=[(0,0),(.94,6),(1.6,1),(4.63,0),(5.71,4),(6.1,1),(21.87,1),
                     (22.51,19),(22.95,4),(23.45,15),(23.61,2),(23.87,6),(24.47,0)])
    else:
        say = dict(
            x=[(0,0),(.96,.003),(1.59,-.024),(2.6,-.028),(3.67,.015),(4.73,.035),(5.66,.004),
               (6.23,-.019),(7.24,-.011),(8.4,.004),(10,-.017),(16,.005),(17.7,-.018),(19.32,.013),
               (21.1,.004),(22.1,-.025),(22.53,-.065),(22.88,.018),(23.52,-.069),(24.93,-.008),(26.5,-.023)],
            z=[(0,0),(1.04,.002),(1.58,-.036),(2.26,-.032),(3.3,-.052),(4.36,-.044),(4.93,.036),(5.7,.089),
               (6.55,.071),(8.15,.094),(9.5,.081),(16.37,.083),(18.35,.089),(19.34,.054),(21,.061),
               (22.27,.077),(22.92,.042),(23.57,.066),(24.12,.055),(25.45,.077),(26.5,.044)],
            tip=[(0,11),(1.02,11),(1.6,-3),(2.3,-6),(3.6,-7),(4.38,-6),(5.04,8),(5.68,17),(6.36,13),
                 (8.14,18),(10,15),(16.5,16),(18.5,17),(19.29,9),(21.47,11),(22.54,14),
                 (22.9,6),(23.52,13),(24.16,10),(25.2,14),(26.5,7)],
            bend=[(0,4),(.94,4),(1.66,-1),(2.09,2),(3.6,-2),(4.44,-2),(5.03,6),(5.83,14),(6.66,9),
                  (7.98,16),(9.9,10),(16.5,12),(18.48,15),(19.38,8),(21.68,10),(22.3,12),
                  (22.89,4),(23.6,14),(24.18,9),(24.81,12),(25.3,10),(26.5,4)],
            twist=[(0,2),(.94,2),(1.58,-7),(2.29,-16),(3.8,-5),(4.6,5),(5.82,-2),
                   (6.93,3),(8.1,-3),(10,-1),(16.7,3),(18.64,0),(19.41,-7),(21.74,-5),
                   (22.39,-4),(22.85,6),(23.67,-3),(25.21,-6),(26.5,-14)],
            lean=[(0,0),(.92,0),(1.36,-5),(1.86,-1),(2.6,2),(3.43,1),(4.57,4),(5.62,-3),
                  (6.37,-6),(7.8,2),(9.97,-3),(16.86,2),(18.51,-4),(19.43,4),(21.5,0),
                  (22.43,-5),(22.89,6),(23.6,-3),(24.39,-3),(25.31,1),(26.5,-4)],
            nod=[(0,0),(.93,-1),(1.33,6),(1.64,-5),(2.21,1),(2.81,6),(3.48,11),(4.69,16),
                 (5.81,31),(6.27,26),(7.14,29),(8.04,34),(9.2,25),(10,27),(16.5,30),
                 (17.37,26),(18.53,31),(19.21,-4),(19.71,1),(21.22,-2),(21.94,3),
                 (22.5,8),(22.9,-4),(23.49,13),(24.16,5),(24.79,10),(25.53,19),(26.5,9)],
            look=[(0,-2),(.94,-2),(1.26,-8),(1.98,-48),(2.52,-45),(3.36,-44),(4.32,-39),
                  (5.64,2),(6.23,-9),(7.8,0),(8.51,7),(9.93,-4),(16.4,-1),(17.4,-7),
                  (18.54,-3),(19.24,-32),(20.45,-30),(21.78,-33),(22.55,-22),(23.11,4),
                  (23.57,-8),(24.49,-30),(25.19,-27),(25.66,-12),(26.5,-38)],
            tilt=[(0,-3),(.98,-3),(1.61,6),(2.29,3),(3.76,-1),(5.7,5),(6.61,-5),
                  (8.6,4),(10,1),(16.44,-3),(18.56,1),(19.26,8),(20.45,5),(21.76,8),
                  (22.51,12),(22.93,10),(23.59,12),(24.5,-4),(25.42,4),(26.5,-2)],
            shrug_R=[(0,5),(.95,5),(1.36,2),(1.99,0),(22.39,0),(22.53,14),(23.04,1),(23.5,11),(24.14,0)])
    say["y"] = [(t,h + dy) for t,dy in (
        [(0,0),(.31,-.009),(.95,-.013),(1.54,.003),(2.87,-.012),(3.87,.003),(5.5,-.019),
         (6.34,-.006),(7.97,-.012),(10,-.005),(16,-.009),(17.3,-.02),(19,-.011),(21.8,-.009),
         (22.22,-.023),(22.55,-.015),(22.95,.001),(23.31,-.012),(23.66,-.001),(24.21,-.01),
         (25.29,-.016),(26.14,.002),(26.5,-.003)] if clem else
        [(0,.01),(.93,.01),(1.55,.004),(2.53,-.005),(3.72,0),(4.75,-.007),(5.73,-.018),
         (6.51,-.011),(7.89,-.018),(10,-.009),(16.28,-.012),(18.5,-.017),(19.25,-.003),
         (21.62,-.006),(22.46,-.01),(22.93,-.018),(23.65,-.01),(24.77,-.004),(26.5,-.01)])]
    say["swell"] = [(i*.43,1.1*math.sin(i*.83 + s)) for i in range(63)]
    spec = {"length":26.5, "from":[("Idle",None,1)], "say":say}
    for side, sign in (("Left",1), ("Right",-1)):
        y = .115 if girl and sign == -1 else .121
        spec[side+"Foot"] = [(0,.113*sign,y,.097 if sign == s else -.038,sign*(5 if sign==s else 16),0)]
    return spec


def stage(clem, girl):
    spec = action(clem,girl)
    spec["length"] = 32
    spec["girl"] = girl
    if clem:
        end = dict(
            x=[(26.8,-.044),(27.54,.029),(28.3,.017),(29.3,-.028),(30.51,-.016),(31.58,.009),(32,.006)],
            z=[(27,.011),(28.14,-.019),(29.54,-.003),(30.2,.01),(31.6,-.004),(32,.004)],
            y=[(27,.756),(27.84,.774),(28.4,.764),(29.38,.768),(30.6,.76),(31.7,.767),(32,.765)],
            tip=[(27.38,2),(28.32,-2),(29.1,4),(29.7,1),(32,3)],
            bend=[(27,4),(27.98,-1),(28.32,4),(29,1),(30,3),(32,0)],
            twist=[(26.92,-17),(27.82,-32),(28.56,-29),(29.38,-24),(30.9,-30),(32,-27)],
            lean=[(27.2,-6),(27.88,1),(28.6,-4),(29.25,-8),(30.43,-4),(31.7,-6),(32,-4)],
            nod=[(26.93,14),(27.6,-3),(28.11,1),(28.44,8),(28.8,-4),(29.64,3),(30.35,-4),(31.4,2),(32,0)],
            look=[(26.99,-21),(27.67,-53),(28.31,-49),(29.7,-54),(30.65,-52),(31.5,-54),(32,-51)],
            tilt=[(27.56,4),(28.4,1),(28.95,9),(29.45,5),(30.8,1),(31.71,5),(32,4)])
    else:
        end = dict(x=[(27,.007),(29,.025),(31,-.017),(32,-.013)],z=[(27,.002),(29,.016),(32,.001)],
                   y=[(27,.768),(29,.763),(31,.769),(32,.765)],tip=[(27,1),(30,2),(32,0)],
                   bend=[(27,1),(29,3),(32,0)],twist=[(27.16,-3),(29,4),(32,0)],
                   lean=[(27,-2),(29.4,4),(32,1)],nod=[(27.2,3),(28.6,6),(29.4,1),(31,9),(32,3)],
                   look=[(27.13,2),(28.52,-3),(30.2,1),(32,3)],tilt=[(27,0),(28.5,5),(30.5,2),(32,4)])
    for k, points in end.items():
        spec["say"][k] += points

    # Hands meet the rope after the outer hands have taken some weight. The
    # fingers uncurl on the way there, then wrap from the little finger up.
    for name, sign in (("Right",-1),("Left",1)):
        outer = (sign == -1) == clem
        t = (5.04 if clem else 5.39) + (0 if outer else .32)
        last = (25.23 if clem else 25.8) + (0 if outer else .16)
        if outer:
            # Unweight the high hand while we look away at the boat.
            # Clem lets go later, on the intake of breath before the joke.
            last = 21.48 if clem else 12.3
        arm = dict(
            wrist=(sign*(.287 if outer else .133),
                   (.976 if clem else 1.062) if outer else .72,
                   .289 if outer else .272),
            fingers=(sign*.52 if outer else -sign*.17, .018 if outer else -.23, 1),
            palm=(0,-1,0), elbow=(sign*.21 if outer else -sign*.08,-.24 if outer else -.67,-1),
            grip=[(t-.51,.22),(t-.12,.045),(t+.3,.032 if outer else .237),
                  (7.14,.021 if outer else .195),(8.34,.041 if outer else .23),
                  (18.41,.03 if outer else .175),(19.42,.012 if outer else .17),
                  (22.64,.045 if outer else .264),(24,.02 if outer else .22),
                  (25.11,.04),(25.59,.24)],
            held=[(t-.82,0),(t,1),(last,1),(last+.74,0)])
        spec[name+"Hand"] = arm
    if clem and not girl:
        # His forearm is shorter. Leave slack at the elbow as the shoulder
        # draws back for the nudge, keeping the heel of the hand on the line.
        x,y,z = spec["LeftHand"]["wrist"]
        spec["LeftHand"]["wrist"] = (x,[(21.65,y),(22.17,y+.014),(22.56,y)],z)

    return spec


def gesture(o, body, spec, t, clem, other, solve):
    pose, err = solve(body, spec, t)
    if t >= 4.3 and t <= 26.45:
        return pose, err
    def reach(side, amount, point, pole, fingers, palm, curl):
        if amount <= 0:
            return
        hand = side+"Hand"
        err[hand] = pose.limb(side+"UpperArm",side+"LowerArm",hand,
                             o.Vector(point),o.Vector(pole),amount)
        target = o.hand_turn(body,side,o.Vector(fingers),o.Vector(palm))
        pose.set_turn(hand,pose.at[hand][1].slerp(target,amount))
        o.close(body,pose,side,curl,amount)
    def k(*keys):
        return o.curve(keys,t)
    if t < 4.3:
        if clem:
            if t < 2.34:
                # Follow the moving sleeve itself, not a marker in mid-air.
                mate = other(t)
                sleeve = mate["RightUpperArm"][0].lerp(mate["RightLowerArm"][0],.62)
                reach("Left",k((0,.05),(.655,1),(1.46,1),(2.33,0)),
                      sleeve + o.Vector((.363,-.033,.147)),(.26,-1,-.4),
                      (.36,.50,1),(1,.05,-.38),k((0,.19),(.64,.054),(1.07,.279),(1.4,.263),(1.65,.12),(2.33,.21)))
        else:
            hold = k((0,1),(.98,1),(1.91,0))
            # The wide end ring stands out from the tube. Drape the pads
            # around it, with the thumb outside the brass. Preserve the
            # original elbow marker for the sibling's separately baked tug.
            if other is None:
                reach("Right",hold,(-.124,1.175,.21),(-.8,-.96,-.48),(.12,.44,1),(1,-.15,-.05),.135)
            else:
                long_thumb = spec["girl"]
                reach("Right",hold,(-.142 if long_thumb else -.139,1.175,.21),
                      (-.8,-.96,-.48),(.12,.44,1),(1,-.15,-.05),.113)
                pose.turn("RightThumbMetacarpal",o.turned(o.AHEAD,(20 if long_thumb else 15)*hold))
    elif clem:
        # The invitation fits beside the shoulder. Lift from a hanging
        # elbow, curl the fingers inward once, then let the wrist settle.
        reach("Right",k((26.48,0),(27.36,.28),(28.05,1),(29.18,1),(30.12,0)),
              (k((27,-.19),(28.08,-.268),(28.61,-.229),(29.05,-.247),(29.63,-.20)),
               k((27,.74),(28.12,.972),(28.56,1.034),(28.95,1.006),(29.6,.84)),
               k((27,.04),(28.12,.067),(28.58,.103),(29.14,.078),(29.74,.055))),
              (-.23,-1,-.13),
              (k((27,-.85),(28.12,-.42),(28.58,.13),(29.1,-.15),(29.74,-.75)),
               k((27,.17),(28.21,.89),(28.63,1),(29.11,.91),(29.69,.26)),.26),
              (.95,.18,.29),k((27,.18),(28.14,.06),(28.56,.40),(29.04,.14),(30,.23)))
    return pose,err


def bake(actor, directory, roles, stage=stage, gesture=gesture, marks=None):
    import bpy
    import opening_clips as o
    def save(name,spec,scene,length,folder):
        scene.frame_set(680 if marks is None else 105)
        for frame,mark in marks or [(26,"Tug"),(135,"Rail"),(300,"Bay"),(480,"Squint"),(645,"Reply"),(676,"Nudge"),(795,"Stairs")]:
            scene.timeline_markers.new(mark, frame=frame)
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(directory/(name+".blend")),compress=True)

    def person(who):
        return o.Body(json.loads((BASE/("witness_"+who)/"poses.json").read_text()))
    model = Path("assets/third_party/characters")/("twin_"+actor)/"approved/model.glb"
    # Curl into the sleeve and the rope in succession. The little finger
    # closes first. Keep the index freer to feel the edge of the timber.
    def close(body, pose, side, grip, share, point=0):
        delta = pose.at[side+'Hand'][1] @ body.cal[side+'Hand'][1].inverted()
        along = body.cal[side+'MiddleProximal'][0] - body.cal[side+'Hand'][0]
        across = body.cal[side+'IndexProximal'][0] - body.cal[side+'LittleProximal'][0]
        axis = (delta @ along.cross(along.cross(across))).normalized()
        if side == 'Right':
            axis = -axis
        trail = history[side]
        trail.append(grip)
        for delay, finger in enumerate(reversed(o.FINGERS)):
            bend = trail[max(0,len(trail)-1-delay)] * (1.08-delay*.083)
            for part, angle in [('Proximal',62),('Intermediate',150),('Distal',200)]:
                n = side + finger + part
                goal = o.turned(axis,angle*bend) @ delta @ body.cal[n][1]
                pose.set_turn(n,pose.at[n][1].slerp(goal,share))
    o.close = close
    solve = o.solve
    second = person("girl" if actor=="boy" else "boy")
    hero = stage(False,actor=="boy")
    def other(t):
        return gesture(o,second,hero,t,False,None,solve)[0].at

    o.draw = save
    for role in roles:
        name = role+"_"+actor
        clem = role == "clem"
        history = {"Left":[], "Right":[]}
        def perform(body,spec,t):
            pose,err = gesture(o,body,spec,t,clem,other,solve)
            if round(t*30) in (0,33,169,566,676,684,846):
                print("KEY",name,t," ".join(n+str(tuple(round(x,3) for x in pose.at[n][0]))
                       for n in ["RightEye","Head","LeftUpperArm","RightUpperArm","LeftHand","RightHand"]))
            return pose,err
        o.solve = perform
        o.CLIPS[name] = lambda _: stage(clem,actor=="girl")
        o.make(name,person(actor),str(model.resolve()),str(directory),True)


if __name__ == "__main__":
    if "--" in sys.argv:
        who,*roles = sys.argv[sys.argv.index("--")+1:]
        bake(who,(BASE/("balcony_"+who)).resolve(),roles)
    else:
        import shutil
        import re
        import reef_build as b
        DEST.mkdir(exist_ok=True)
        for who in ("boy","girl"):
            work = BASE/("balcony_"+who)
            work.mkdir(parents=True,exist_ok=True)
            (work/".gdignore").touch()
            roles = [role for role in ROLES if not sys.argv[1:] or role+"_"+who in sys.argv[1:]]
            if not roles:
                continue
            if b.run([b.BLENDER,"-b","--factory-startup","--python-exit-code","1",
                      "-P",__file__,"--",who,*roles],"KEY|CLIP|Error|missed|Traceback"):
                raise RuntimeError(who)
            parts = Path("data/characters/cast/twin_"+who+".tres").read_text(encoding="utf-8")
            parts = re.sub(r'(\[gd_resource [^\]]*?) uid="[^"]+"',r"\1",parts,count=1)
            for role in roles:
                clip = role+"_"+who
                staged = work/(clip+".tmp")
                # The working .blend contains the approved private actor.
                # Check that only motion can leave the scratch folder.
                source = work/(clip+".glb")
                blob = source.read_bytes()
                data = json.loads(blob[20:20 + struct.unpack_from("<I",blob,12)[0]])
                if not data.get("animations") or data.get("meshes") or data.get("images"):
                    raise RuntimeError(f"{source} is not a motion-only GLB")
                shutil.copyfile(source,staged)
                staged.replace(DEST/(clip+".glb"))
                b.bring_in("twin_"+who,DEST.as_posix(),[clip])
            for role in ROLES:
                clip = role+"_"+who
                path = DEST/(clip+".glb")
                if path.exists():
                    parts = b.K.with_clip(parts,clip,"res://"+path.as_posix(),None)
            (work/"parts.tres").write_text(parts,encoding="utf-8")
