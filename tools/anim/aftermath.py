"""Run py tools/anim/aftermath.py using the balcony Cal/Idle samples.

Clem tries to reassure the twin, then notices the damage. Weight comes over
the knees before the push. Right hands meet from 2.5 to 5.2 seconds, on
opposing marks 1.007 apart. Open palm from 8 to 11, then find the hoop.
On the downhill mark the eyes lead the turn back to the player.
"""
import json
import math
from pathlib import Path
import struct
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import balcony
BASE = balcony.BASE
DEST = Path("assets/placeholder/anims/aftermath")
ROLES = balcony.ROLES
MARKS = [(0,"Shoulder"), (75,"Clasp"), (130,"Stand"), (258,"Bark"),
         (423,"Hoop"), (525,"Boat"), (600,"Thanks")]


def stage(clem, girl):
    high = .765 if girl else .757
    y = .204 if clem else .434
    say = dict(
        y=[(0,y),(.62,y+.008),(1.8,y),(2.6,y+.018),(2.98,y+.001),
           (3.47,.446 if clem else .599),(4.23,high),(4.53,high-.012),
           (5.32,high),(6.4,high-.006),(7.3,high-.046),(8.27,high),
           (10.7,high-.006),(12.4,high),(13.61,high-.018),(15.2,high-.01),
           (16.7,high),(18.71,high-.013),(20.46,high),(22,high-.01)],
        z=[(0,-.142 if clem else -.076),(1.25,-.13 if clem else -.098),
           (2.57,-.063 if clem else -.051),(3.26,.048 if clem else .053),
           (4.35,.014),(5.3,.008),(7.23,.048),(8.4,.012),(11.52,.005),
           (13.6,.034),(15.59,.021),(17.5,0),(19.46,-.024),(22,0)],
        tip=[(0,-7 if clem else 18),(1.15,1 if clem else 21),(2.58,14 if clem else 21),
             (3.23,21 if clem else 23),(4.28,2),(4.72,6),(5.69,2),(7.29,16),
             (8.42,6),(11.3,3),(13.44,12),(14.71,8),(16.07,1),(18.42,5),(20,0),(22,4)],
        nod=[(0,16 if clem else 28),(.94,-14 if clem else 25),(1.68,1 if clem else 34),
             (2.66,-8 if clem else 23),(3.23,12),(4.36,0),(4.9,-5),(5.42,5),(5.93,0),
             (6.57,24),(7.42,43),(8.9,29),(10.14,24),(10.68,1),(11.5,3),
             (12.12,19),(13.55,34),(14.91,24),(15.5,1),(16.7,4),(17.45,9),
             (18.59,14),(19.39,0),(20.44,9),(21.13,1),(22,4)],
        tilt=[(0,-6),(1.1,5),(2.7,1),(3.3,-6),(4.6,3),(5.6,-6),(8,6),
              (10.8,-2),(14,6),(15.4,-3),(17,4),(19.69,-7),(21,3),(22,0)],
        swell=[(i*.42,1.3*math.sin(i*.89+int(clem))) for i in range(54)])
    say['look'] = [(0,11),(.96,0),(2,-4),(4.3,1),(6,0),(7,-14),(9,-9),(11,4),
                   (12,22),(13,0),(14.7,-6),(15.6,32),(16.66,13),(17.6,3),
                   (18.59,-6),(19.26,55),(21.06,55),(22,6)]
    say['twist'] = [(0,-5),(2,6),(4.29,0),(6.4,-3),(9,-8),(11,0),(13.8,-3),
                    (15.65,16),(17.7,0),(18.8,-4),(19.54,38),(21.15,38),(22,4)]
    if not clem:
        say['look'] = [(0,3),(2.5,0),(4.5,-5),(6,0),(8,12),(11,0),(13,27),(16,12),(22,0)]
        say['twist'] = [(0,3),(4,0),(7,9),(11,0),(13.5,14),(16,9),(22,0)]
    spec = dict(length=22, say=say)
    spec["from"] = [("Idle", None, 1)]
    for s,i in (("Left",1),("Right",-1)):
        z = .125 if i==1 else -.064
        if not clem:
            spec[s+'Foot'] = [(0,.132*i,.125,z,i*16,0)]
            continue
        # At sitting height the ankle and hip are nearly level. Keep the
        # knee above that line until the weight comes forward over the boot.
        spec[s+"Knee"] = (.17*i, [(0,.84),(2.64,.72),(3.64,0)], 1)
        spec[s+"Foot"] = [(0,.132*i,.125,.415 if i==1 else .248, i*19,0),
                          (1.92+.12*i,.062),
                          (2.85,.13*i,.125, .072*i+.047,i*13,0)]
    return spec


def gesture(o, body, spec, t, clem, other, solve):
    pose,err = solve(body,spec,t)
    def ease_bend(side, chain, limit, minimum=0):
        # Soften the last ten degrees of travel as the weight changes hands.
        a,b,c = [side + n for n in chain]
        upper = pose.at[b][0] - pose.at[a][0]
        lower = pose.at[c][0] - pose.at[b][0]
        bend = math.degrees(upper.angle(lower))
        if minimum and bend < minimum + 10:
            u = (minimum + 10 - bend) / 10
            pose.turn(b, o.turned(upper.cross(lower).normalized(), 10 * (u - math.tanh(u))))
        if bend > limit - 10:
            u = (bend - limit + 10) / 10
            amount = 10 * (u - math.tanh(u))
            pose.turn(b, o.turned(lower.cross(upper).normalized(), amount))
    for side in ("Left","Right"):
        ease_bend(side, ("LowerLeg","Foot","Toes"), 105, 35)
        # During the weight transfer lift the heel, keeping the toe planted.
        toes = pose.at[side+"Toes"][0]
        if toes.y < .049 and clem and 2.68 < t < 4:
            foot = side+"Foot"
            rot = pose.at[foot][1].copy()
            target = pose.at[foot][0] + o.Vector((0,.049-toes.y,0))
            pose.limb(side+"UpperLeg",side+"LowerLeg",foot,target,
                      o.Vector((.17 if side=="Left" else -.17,o.curve(spec[side+'Knee'][1],t),1)))
            pose.set_turn(foot,rot)
    def k(*points):
        return o.curve(points,t)
    def reach(side,amount,point,fingers,palm,grip,pole):
        if amount <= 0:
            return
        hand = side+"Hand"
        err[hand] = pose.limb(side+"UpperArm",side+"LowerArm",hand,
                              o.Vector(point),o.Vector(pole),amount)
        goal = o.hand_turn(body,side,o.Vector(fingers),o.Vector(palm))
        pose.set_turn(hand,pose.at[hand][1].slerp(goal,amount))
        ease_bend(side, ("LowerArm","Hand","MiddleProximal"), 36 if t < 6.4 and side == 'Right' else 73)
        o.close(body,pose,side,grip,amount,point=.13 if side=="Left" else .08)
        # Fold the thumb over the index as the fingers take the load.
        wrap = max(0, grip - .2) * amount
        if wrap:
            aim = pose.at[side+"IndexDistal"][0]
            for joint, child, share in (("Metacarpal","Proximal",.29),("Proximal","Distal",1.15)):
                bone = side+"Thumb"+joint
                root = pose.at[bone][0]
                direction = pose.at[side+"Thumb"+child][0] - root
                bend = direction.rotation_difference(aim-root)
                pose.turn(bone, o.turned(bend.axis, math.degrees(bend.angle)*share*wrap))
    if t < 6.4:
        u = k((0,0),(1.12,.08),(2.5,1))
        y = k((0,.47),(1.8,.456),(2.61,.51),(3.23,.557),(3.79,.884),(4.3,1.013),(4.93,.977),(6,.91))
        z = k((0,.34),(2.66,.365),(3.23,.35 if clem else .393),(3.72,.342 if clem else .39),(4.47,.367),(5.14,.379),(6,.31))
        # Match the opposed palms as the forearms steepen below them.
        y += (-1 if clem else 1)*k((2.46,0),(3.21,.018),(3.64,.012),(4.23,0))
        w = k((0,0 if clem else .57),(.86,0 if clem else 1),(2.42,1),(5.22,1),(6.27,0))
        reach("Right",w,(-.14+.11*u,y,z),(0,k((0,.32),(3.2,.4),(4.26,.59)),1),(1,.18,0),
              k((0,.04),(2.41,.05),(2.61,.84),(5.07,.79),(5.51,.08)),(-.63,-1.35,-.42))
        if clem:
            shoulder = pose.at['RightUpperArm'][0]
            reach("Left",k((0,1),(1.62,1),(2.92,0)),shoulder+o.Vector((.058,-.036,.103)),
                  (-1,.27,-.18),(-.15,0,-1),.14,(1,-1,.35))
    elif clem:
        reach("Right",k((6.54,0),(7.43,.77),(8.35,1),(10.87,1),(11.95,0)),
              (-.082,k((6,.67),(7.39,.748),(8.61,1.107),(9.67,1.078),(11,1.04),(12,.81)),.345),
              (.29,.08,1),(0,1,0),.095,(-1,-1,-.38))
        for side,sign in (("Left",1),("Right",-1)):
            reach(side,k((12.1+.23*sign,0),(13.14+.12*sign,1),(15.14,1),(16.31+.08*sign,0)),
                  (.146*sign,k((12,.87),(13.45,.945),(14.41,.95),(15.25,.924),(16,.83)),.366),
                  (-sign*.7,.68,.4),(-sign,0,-.39),k((12,.08),(13,.12),(13.37,.84),(15.06,.83),(15.49,.12)),(sign,-1,-.55))
    return pose,err


if __name__ == "__main__":
    if "--" in sys.argv:
        who,*roles = sys.argv[sys.argv.index("--")+1:]
        balcony.bake(who,(BASE/("aftermath_"+who)).resolve(),roles,stage,gesture,MARKS)
    else:
        import shutil
        import re
        import reef_build as b
        DEST.mkdir(exist_ok=True)
        for who in ("boy","girl"):
            work = BASE/("aftermath_"+who)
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
