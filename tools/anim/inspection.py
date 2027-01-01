"""Blender performances for the pier inspection, from the approved twins' calibration
and Idle in reports/lift/witness_{boy,girl}/poses.json (see balcony.py).

Run py tools/anim/inspection.py then Godot --headless --import.
Inspect with py tools/anim/motion.py check reports/lift/inspection_boy/parts.tres
clem_boy hero_boy and repeat for girl. Editable .blend studies stay in reports.

Clem is sure they can take the boat out, indignant at the cold water and then
determined to find its source. The other twin nearly bursts, then helps.
Blender +X left, +Z ahead, metres. A one-second handle between setups keeps
the retargeter clear of camera cuts. 0–4 on deck, 5–23 in the boat, 24–30
ashore. On the rear thwart Clem lowers the right boot onto the sole at 7.1,
braces with the left hand and points the right index at the starboard leak.
The other twin braces against the rail then brings a fist to their mouth.
Back on the jetty Clem kneels beside the 48cm rope mark.
"""
import json
import math
from pathlib import Path
import struct
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
BASE = Path("reports/lift")
DEST = Path("assets/placeholder/anims/inspection")
ROLES = ("clem", "hero")


def beats(*rows):
    """One time column followed by channels, for the torso and contact marks."""
    return [[(r[0], r[j]) for r in rows] for j in range(1,len(rows[0]))]


def arm(marks, pole, fingers=(0,-1,.3), palm=(0,-.3,-1), grip=.19, point=0, held=1):
    return dict(wrist=beats(*marks), elbow=pole, fingers=fingers, palm=palm,
                grip=grip, point=point, held=held)


def base(*rows):
    data = dict(zip("x y z tip bend lean twist nod look tilt".split(), beats(*rows)))
    return {"say": data, "from": [("Idle", None, 1.0)]}


def pier(clem):
    if clem:
        a = base(
            (0,0,.765,0,4,3,0,1,8,4,0),
            (.41,.039,.734,.04,9,8,4,8,12,8,3),
            (1.05,-.056,.781,.062,-3,1,-6,12,-7,8,6),
            (1.46,-.022,.76,.042,1,3,-1,7,4,10,-3),
            (2.18,.058,.743,.056,6,6,5,14,3,14,-5),
            (2.81,.047,.766,.026,2,4,3,20,-3,22,-6),
            (3.36,-.034,.741,.006,5,5,-4,6,14,-23,4),
            (4,-.026,.755,.016,3,1,-4,-16,18,-27,2))
        a["LeftHand"] = arm([(0,.2,.64,.13),(.51,.26,.77,.20),(.98,.385,1.18,.19),
            (1.36,.31,1.23,.24),(1.72,.40,1.17,.14),(2.21,.37,.985,.24),
            (2.88,.31,.78,.23),(4,.29,.61,.1)],(.46,-1,-.34),
            fingers=(.45,1,.45),palm=(-.21,-.4,1),grip=.08,
            held=[(0,0),(.97,1),(1.86,1),(2.71,0)])
        a["say"].update(out_R=[(0,4),(.45,12),(1.26,50),(1.9,43),(2.7,8),(3.61,23),(4,12)],
                        swing_R=[(0,8),(1.39,47),(2.64,-6),(3.51,36),(4,21)],
                        shrug_L=[(0,0),(.95,11),(2.55,0)])
        a["LeftFoot"] = [(0,.118,.121,.075,12,0)]
        a["RightFoot"] = [(0,-.12,.121,-.032,-14,0)]
        return a
    # Six footfalls with shortening last stride. Ground travel baked in the hips.
    a = base((0,0,.742,0,10,4,0,0,6,2,1),
             (1.6,0,.736,2.0,9,6,1,-4,3,11,0),
             (2.28,.02,.746,2.45,5,3,0,7,5,19,-3),
             (2.79,-.04,.77,2.48,-3,0,-4,16,2,23,-7),
             (3.37,.024,.751,2.50,4,7,5,21,13,17,3),
             (4,.035,.76,2.49,5,2,2,13,21,10,1))
    a["say"]["z"] = [(0,0),(.14,.145),(.52,.60),(.90,1.06),(1.28,1.52),
                     (1.66,1.98),(2.06,2.36),(2.39,2.49),(2.82,2.46),(3.41,2.52),(4,2.49)]
    a["say"]["x"] = [(0,0)]+[(.12+i*.38,.04*(-1)**i) for i in range(6)]+[(2.39,.012),(2.88,-.041),(3.34,.024),(4,.028)]
    a["say"]["y"] = [(0,.72)]+[(.15+i*.19,.748 if not i%2 else .707) for i in range(12)]+[(2.41,.744),(2.84,.773),(3.4,.754),(4,.761)]
    for side,s in (("Left",1),("Right",-1)):
        a[side+"Foot"] = [(0,.096*s,.121,.18*s,6*s,0)]
        for j in range(3):
            t=.37+j*.76+(.38 if s==1 else 0)
            z=min(.64+j*.92+(.46 if s==1 else 0),2.57)
            a[side+"Foot"] += [(t-.35,.096-j*.015),(t,.097*s,.121,z,6*s,0)]
        a["say"]["swing_"+side[0]]=[(i*.38,-s*28*(-1)**i) for i in range(6)]+[(2.32,-s*7),(2.95,s*4),(4,0)]
        a["say"]["elbow_"+side[0]]=[(0,29),(1.76,31),(2.52,5),(3.51,13),(4,6)]
    return a


def on_thwart():
    a = base(
        (4,-.06,.48,.012,7,2,0,-8,9,15,-4),
        (4.66,-.112,.424,.026,13,7,-4,-14,14,16,-3),
        (5.34,-.104,.389,.028,11,3,-2,-9,-2,10,4),
        (6.29,-.076,.396,.012,0,1,5,1,-6,3,-2),
        (6.88,-.125,.381,.064,14,7,-8,-13,21,-13,-6),
        (7.24,-.155,.374,.08,19,8,-4,-18,29,-10,-2),
        (7.88,-.14,.382,.067,15,5,0,-14,21,12,3),
        (9.17,-.135,.378,.068,17,4,-1,-14,25,9,2),
        (10.83,-.145,.378,.054,15,7,-4,-13,24,1,0),
        (11.27,-.1,.394,.025,1,3,7,-4,37,-24,-7),
        (11.58,-.105,.385,.049,8,7,5,-17,48,-12,-3),
        (12.19,-.131,.376,.073,18,13,-4,-21,45,-10,3),
        (12.7,-.12,.381,.067,13,6,-4,-15,34,-8,2),
        (13.08,-.109,.38,.065,10,6,3,-3,9,12,-4),
        (13.5,-.087,.389,.05,4,2,5,3,3,9,-9),
        (14.21,-.095,.381,.051,7,4,4,5,7,12,-5),
        (15.42,-.113,.385,.049,4,4,2,0,4,12,-3),
        (16.12,-.146,.382,.069,12,8,-3,-17,37,-22,2),
        (16.86,-.171,.375,.081,22,13,-6,-32,49,-20,3),
        (17.61,-.187,.369,.091,29,19,-8,-41,57,-22,2),
        (18.53,-.185,.372,.094,28,17,-9,-39,53,-24,-1),
        (19.26,-.176,.373,.081,23,15,-6,-35,41,-6,1),
        (20.02,-.165,.38,.075,15,9,-4,-29,25,13,6),
        (20.87,-.14,.383,.059,10,10,1,-14,13,21,2),
        (21.47,-.122,.38,.052,7,6,4,2,4,12,-5),
        (22,-.105,.385,.044,4,5,2,4,2,12,-2))
    a["say"].update(face=[(4,-4),(7,-12),(14,-7),(17,-14),(19,-16),(22,-5)],
                    shrug_R=[(4,0),(7.2,4),(8.1,0),(11.25,16),(11.82,1),(13.41,6),(14.2,0),(17.36,-5),(21,1)])
    a["LeftKnee"]=(.36,1,.48)
    a["LeftFoot"] = [(4,.112,.121,.377,14,0)]
    a["RightKnee"] = (-.32,1,.48)
    a["RightFoot"] = [(4,-.355,.264,.34,-26,8),(5.7,.057),(7.1,-.279,.12,.402,-26,0),
                      (11.17,.077),(12.11,-.235,.122,.45,-17,2)]
    a["LeftHand"] = arm([(4,.209,.308,.074),(5.4,.169,.303,.099),(16.12,.169,.303,.099),
                        (17.34,.075,.303,.11),(19.3,.075,.303,.11),(21.27,.163,.303,.097)],
                        (1,-.28,-.69), fingers=(.47,-.05,1),palm=(0,-1,0),grip=.116)
    a["RightHand"] = arm([(4,-.399,.53,.171),(4.84,-.41,.426,.183),(5.65,-.43,.5,.258),
                         (6.47,-.46,.58,.224),(7.15,-.5,.381,.245),(10.96,-.50,.381,.245),
                         (11.35,-.424,.611,.232),(11.89,-.43,.49,.355),(12.6,-.431,.415,.32),
                         (13.4,-.408,.584,.325),(14.8,-.39,.474,.299),(16.05,-.419,.525,.313),
                         (16.93,-.436,.417,.31),(17.54,-.458,.309,.338),(18.27,-.458,.308,.331),
                         (18.97,-.45,.319,.345),(19.73,-.454,.395,.298),(20.74,-.42,.482,.239),
                         (21.88,-.36,.425,.288)],(-.94,-.6,-.53),
                         fingers=beats((4,-.2,-.5,1),(6.8,-.97,-.3,.23),(10.96,-.97,-.3,.23),
                                       (11.56,-.2,.2,1),(13.36,-.36,.34,1),(16,-.5,-.28,.92),
                                       (17.53,-.54,-.87,.31),(19.2,-.55,-.9,.38),(21,.05,-.55,.93)),
                         palm=beats((4,.32,-1,.04),(10.87,.15,-1,0),(11.49,1,.03,0),(13.54,.49,.95,0),
                                    (16.24,.72,-.45,0),(17.41,.85,-.36,.1),(19.26,.85,-.36,.1),(21,.92,-.3,.14)),
                         grip=[(4,.19),(7.11,.084),(10.8,.12),(11.43,.05),(13.9,.27),(16.12,.21),
                               (17.54,.73),(19.07,.69),(20.1,.15),(22,.3)],
                         point=[(16.36,0),(17.14,1),(19.22,1),(20.24,0)])
    return a


def bracing():
    a = base(
        (4,0,.607,.031,12,6,0,-9,13,-27,2),
        (4.77,.021,.48,.043,18,14,-2,-3,21,-15,-3),
        (5.56,.034,.403,.075,31,13,5,-8,31,-11,-3),
        (6.26,.026,.357,.12,39,18,-3,-12,18,-31,-5),
        (7.1,-.027,.362,.134,32,17,-4,-17,22,-37,-8),
        (7.9,-.019,.339,.148,38,17,-4,-14,28,-23,4),
        (9.63,.015,.345,.157,40,16,-5,-12,45,-21,2),
        (10.99,-.021,.351,.149,39,16,-6,-13,37,-28,0),
        (11.51,-.048,.367,.141,29,12,-4,-23,12,-41,4),
        (12.34,-.026,.376,.106,22,8,-3,-27,9,-37,5),
        (12.71,-.02,.369,.133,29,12,-5,-24,21,-32,8),
        (13.06,-.036,.39,.124,21,8,-8,-31,4,-38,3),
        (13.52,-.01,.364,.118,30,13,-3,-19,17,-29,-8),
        (13.91,-.02,.375,.127,23,9,-5,-25,5,-36,-3),
        (14.54,-.027,.367,.128,27,13,-8,-26,14,-38,-5),
        (15.39,-.047,.358,.131,31,14,-6,-27,6,-38,-3),
        (16.17,-.059,.346,.125,38,16,-8,-21,31,-29,4),
        (17.52,-.072,.337,.156,42,18,-11,-15,51,-11,3),
        (18.61,-.06,.35,.146,39,14,-9,-12,45,-18,-2),
        (19.75,-.063,.348,.157,41,17,-11,-17,49,-14,-4),
        (20.42,-.055,.366,.143,33,12,-6,-22,19,-35,1),
        (21.28,-.041,.372,.11,24,12,-7,-24,7,-44,3),
        (22,-.022,.381,.092,21,8,-6,-27,11,-38,-1))
    a["say"]["z"] = [(t,z+.038) for t,z in a["say"]["z"]]
    a["say"]["shrug_R"]=[(4,0),(6.1,4),(9,2),(12.2,2),(12.73,14),(13.1,2),(13.55,12),
                        (13.97,4),(14.34,7),(15,2),(17.4,-3),(22,1)]
    a["LeftFoot"]=[(4,.152,.121,.2,13,0)]
    a["RightFoot"]=[(4,-.15,.179,-.046,-28,34)]
    a["LeftKnee"]=(.84,.2,1)
    a["RightKnee"]=(-.71,.01,1)
    a["LeftHand"]=arm([(4,.065,.705,.35),(4.81,.074,.601,.48),(5.72,.022,.388,.565),
                       (21,.022,.388,.565),(22,.08,.45,.49)],(.93,-.12,-.33),
                      fingers=(-.06,-.32,1),palm=(0,-1,0),grip=[(4,.32),(5.49,.127),(6.23,.173),(19,.196),(22,.24)])
    a["RightHand"]=arm([(4,-.235,.675,.275),(5.31,-.205,.461,.493),
                        (6.15,-.22,.38,.567),(11.62,-.22,.38,.567),
                        (12.27,-.326,.601,.387),(12.75,-.323,.643,.364),
                        (13.08,-.335,.731,.317),(13.55,-.289,.636,.382),
                        (14.07,-.335,.699,.332),(14.59,-.356,.622,.365),
                        (15.33,-.28,.522,.441),(16.16,-.189,.394,.548),
                        (16.52,-.177,.379,.572),(20.35,-.177,.379,.572),
                        (21.05,-.203,.407,.534),(22,-.298,.532,.302)],
                       (-.42,-1,-.16),
                       fingers=beats((4,-.19,-.42,1),(6,-.16,-.14,1),(11.58,-.16,-.14,1),
                                     (12.68,.08,1,-.37),(14.12,.04,1,-.49),(15.49,-.21,-.39,.81),
                                     (16.39,-.03,-.16,1),(20.45,-.03,-.16,1),(21.82,.22,-.55,.69)),
                       palm=beats((4,.5,-.9,0),(6,0,-1,0),(11.58,0,-1,0),
                                  (12.55,1,0,-.23),(14.21,1,0,-.16),(16.38,.04,-1,0),(20.63,.04,-1,0),(22,1,0,0)),
                       grip=[(4,.31),(5.72,.16),(11.54,.17),(12.66,.54),(14.13,.55),(15.57,.209),
                             (16.3,.108),(16.8,.198),(20.21,.17),(22,.237)])
    return a


def return_to_pier(clem):
    if not clem:
        a=base((22,-.02,.755,.017,6,4,4,12,27,19,3),(22.8,.025,.741,.046,10,4,5,16,35,21,-1),
               (24.3,.056,.767,.025,3,3,5,18,25,17,-5),(25.6,.029,.755,.029,5,5,-1,13,29,18,3),
               (26.41,-.035,.748,.022,4,6,-3,9,21,6,1),(27.16,-.043,.768,.01,1,2,-2,1,3,-12,2),
               (28,-.009,.759,.014,2,3,2,-4,7,-8,0))
        a["LeftFoot"]=[(22,.107,.12,.055,12,0)]
        a["RightFoot"]=[(22,-.12,.12,-.024,-7,0)]
        a["say"]["elbow_R"]=[(22,22),(23.56,29),(24.44,22),(25.91,13),(27.3,2)]
        a["say"]["out_R"]=[(22,10),(23.64,18),(25.61,9),(27.5,3)]
        return a
    a=base((22,.01,.349,.079,26,15,6,-16,-12,-28,3),
           (22.71,.004,.356,.062,18,12,3,-23,-17,-23,5),
           (23.26,-.026,.365,.053,10,8,-3,-25,-12,-22,1),
           (23.84,-.036,.358,.057,17,11,-6,-16,-7,-26,-4),
           (24.99,-.021,.367,.063,13,8,-1,-15,-12,-29,-3),
           (25.67,.001,.352,.094,27,14,2,-7,21,-14,1),
           (26.32,.017,.343,.11,37,17,6,-4,52,-7,3),
           (27.16,-.01,.341,.126,42,17,-1,-6,48,-5,-1),
           (28,.011,.351,.111,35,14,4,1,43,-9,3))
    a["RightFoot"]=[(22,-.152,.148,-.252,-18,43)]
    a["LeftFoot"]=[(22,.169,.121,.225,16,0)]
    a["LeftKnee"]=(.83,.49,1)
    a["RightKnee"]=(-.13,-1,.13)
    a["RightHand"]=arm([(22,-.153,.31,.37),(23.17,-.237,.472,.361),(24.09,-.226,.452,.314),
                        (25.22,-.218,.40,.31),(26.28,-.19,.211,.4),
                        (26.91,-.136,.179,.459),(27.53,-.162,.222,.42),(28,-.204,.277,.363)],
                       (-1,-.5,-.34),fingers=(.34,-.59,.82),palm=(.8,-.6,-.12),
                       grip=[(22,.21),(25,.16),(26.81,.11),(27.39,.59),(28,.36)])
    a["LeftHand"]=arm([(22,.159,.431,.379),(23.34,.182,.467,.339),(24.71,.213,.442,.356),
                       (25.98,.132,.307,.421),(26.57,.027,.222,.431),
                       (27.24,.011,.182,.44),(28,.03,.221,.427)],
                      (.96,-.3,-.34),fingers=(-.35,-.76,.9),palm=(-.68,-.6,-.1),
                      grip=[(22,.29),(25,.23),(26.73,.32),(27.11,.16),(28,.31)])
    return a


def laugh(o,body,pose,t):
    # Hold the knuckle a finger-width clear of the mouth as the head rocks.
    share = o.curve([(11.61,0),(12.43,1),(14.0,1),(14.87,0)],t)
    if not share:
        return
    point, turn = pose.at["Head"]
    looking = turn @ body.cal["Head"][1].inverted()
    goal = point + looking @ o.Vector((-.032,-.047,.158))
    pose.limb("RightUpperArm","RightLowerArm","RightHand",goal,o.Vector((-.54,-1,.25)),share)
    direction = looking @ o.Vector((.37,.94,-.1))
    palm = looking @ o.Vector((.2,.02,-1))
    q=o.hand_turn(body,"Right",direction,palm)
    pose.set_turn("RightHand",pose.at["RightHand"][1].slerp(q,share))
    o.close(body,pose,"Right",.76,share)


def bake(actor, directory, roles):
    import bpy
    import opening_clips as o
    def save(name,spec,scene,length,folder):
        scene.frame_set(556)
        for frame,mark in [(0,"Welcome"),(150,"Brace"),(270,"Leak"),(360,"Shock"),
                           (420,"Laugh"),(510,"Bend"),(556,"Seam"),(720,"Rope")]:
            scene.timeline_markers.new(mark, frame=frame)
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(directory/(name+".blend")),compress=True)
    solve = o.solve
    o.draw = save
    data = json.loads((BASE/("witness_"+actor)/"poses.json").read_text())
    model = Path("assets/third_party/characters")/("twin_"+actor)/"approved/model.glb"
    for role in roles:
        name = role+"_"+actor
        clem = role == "clem"
        setups = [pier(clem), on_thwart() if clem else bracing(), return_to_pier(clem)]
        for shot in setups:
            shot["say"]["swell"]=[(i*.43,1.2*math.sin(.8*i+int(clem))) for i in range(68)]
        def perform(body,spec,t):
            cut = 4 if 4 < t < 5 else 23 if 23 < t < 24 else None
            if cut is not None:
                a = perform(body,spec,cut)[0]
                b = perform(body,spec,cut+1)[0]
                u = o.ease(t-cut)
                for key,(p,q) in a.at.items():
                    a.at[key] = p.lerp(b.at[key][0],u),q.slerp(b.at[key][1],u)
                return a,{}
            i = int(t>=5)+int(t>=24)
            pose,err=solve(body,setups[i],t-i)
            if not clem and i==1:
                laugh(o,body,pose,t-i)
            elif not clem:
                # Let the last two fingers lead a little as the hands settle.
                for side,delay in (("Left",.19),("Right",0)):
                    w = t-delay
                    o.close(body,pose,side,.286+.051*math.sin(2.77*w),1,.34)
                    pose.turn(side+"LittleProximal", o.turned(o.AHEAD,4*math.sin(w)))
            # Let the palm follow the forearm when the supporting arm runs
            # out of reach. Preserve the index direction while pointing.
            for side in ("Left", "Right"):
                hand = pose.at[side+"Hand"][0]
                fore = hand - pose.at[side+"LowerArm"][0]
                palm = pose.at[side+"MiddleProximal"][0] - hand
                angle = math.degrees(palm.angle(fore))
                if angle > 66:
                    pose.turn(side+"Hand",o.turned(palm.cross(fore).normalized(),angle-66))
                foot = pose.at[side+"Foot"][0]
                shin = foot - pose.at[side+"LowerLeg"][0]
                toe = pose.at[side+"Toes"][0] - foot
                bend = math.degrees(toe.angle(shin))
                if bend < 38 or bend > 105:
                    pose.turn(side+"Foot",o.turned(toe.cross(shin).normalized(),
                              bend - max(38,min(105,bend))))
            if round(t*30) in (30,115,245,379,420,556,761,813):
                print("KEY",name,t," ".join(n+str(tuple(round(x,3) for x in pose.at[n][0]))
                       for n in ["RightEye","Head","RightUpperArm","RightHand","RightIndexDistal","LeftHand"]))
            return pose,err
        o.solve=perform
        o.CLIPS[name]=lambda _: {"length":30}
        o.make(name,o.Body(data),str(model.resolve()),str(directory),True)


if __name__ == "__main__":
    if "--" in sys.argv:
        who,*roles = sys.argv[sys.argv.index("--")+1:]
        bake(who,(BASE/("inspection_"+who)).resolve(),roles)
    else:
        import shutil
        import re
        import reef_build as b
        DEST.mkdir(exist_ok=True)
        for who in ("boy","girl"):
            work = BASE/("inspection_"+who)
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
