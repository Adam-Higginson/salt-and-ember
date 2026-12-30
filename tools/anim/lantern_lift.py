"""The twins' discovery at Gull's Rest. Body and fingers baked on the approved rig.

    blender -b --factory-startup -P tools/anim/lantern_lift.py -- boy POSES.json reports/lift
    As for opening_clips.py, sample Cal, Idle and the matching Ring_Grip before building.

A cautious reach turns into a tug, then quick surprise at how heavy it is.
Frames 0..209: toes, ankles and left palm braced against the shore.
The right hand finds brass at 31, encircles it through 49, tightens,
tests the weight, then pulls. The bar never teleports to the hand.
"""
import json
import math
import os
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opening_clips as O

LAST = 449
NORMAL = O.solve
TURN = O.turned


def export_turn(axis, degrees):
    # Preserve the original exporter's 209-frame anti-pruning oscillation
    # through the first two shots. Restart it at the cut to inspection.
    if isinstance(axis, tuple) and axis == (1, 0, 0):
        frame = export_turn.frame
        phase = frame/209 if frame <= 209 else (frame-209)/240
        degrees = .15 * math.sin(2 * math.pi * phase)
    return TURN(axis, degrees)


def inspection(f):
    return O.ease((f-211)/46) * (1-O.ease((f-303)/27))


def bar(f):
    def path(*points):
        return O.curve(points, f)
    if f > 209:
        offset = inspection(f)
        return Vector((
            path((209,-.418),(222,-.42),(249,-.245),(268,-.188),(287,-.181),(309,-.198),
                 (324,-.207),(343,-.289),(369,-.342),(392,-.313),(416,-.29),(449,-.295)),
            path((209,.722),(217,.708),(244,.891),(263,.95),(274,.94),(295,.957),
                 (314,.939),(335,.884),(350,.805),(372,.89),(401,.735),(422,.758),(449,.742)),
            path((209,.384),(234,.443),(259,.453),(283,.439),(311,.451),(337,.447),
                 (359,.374),(383,.23),(408,.11),(427,.147),(449,.128)))) + Vector((-.145,-.045,-.018))*offset
    return Vector((
        path((0,-.34),(53,-.34),(73,-.345),(84,-.341),(100,-.367),(130,-.414),
             (150,-.410),(179,-.408),(203,-.415),(209,-.418)),
        path((0,.30),(48,.30),(69,.331),(80,.323),(87,.344),(96,.492),
             (117,.685),(132,.737),(143,.705),(162,.727),(179,.715),(198,.724),(209,.722)),
        path((0,.60),(48,.60),(68,.582),(80,.59),(88,.56),(110,.435),(135,.38),
             (149,.395),(173,.38),(197,.385),(209,.384))))


def spec(body):
    return {"length": LAST/O.FPS, "from": [("Idle",None,1.)], "say": {}}


def solve(body,spec,t):
    f = t*O.FPS
    export_turn.frame = round(f)
    def value(*points):
        return O.curve(points, f)
    dip = value((0,0),(16,.26),(36,1),(52,.89),(67,.51),(79,1.13),(90,.4),(111,0))
    haul = value((0,0),(57,0),(69,.09),(80,.01),(99,.5),(121,1),(139,.88),(167,.99),(190,.93),(209,.97))
    lead = value((0,0),(51,0),(63,.09),(77,-.08),(95,.68),(115,1),(136,.83),(165,.93),(191,.89),(209,.92))
    breath = math.sin((f+17)*.088)
    foot = body.cal["RightFoot"][0].y
    spec["LeftFoot"] = [(0,.119,foot,-.15,51,0)]
    spec["RightFoot"] = [(0,-.085,foot,.129,5,0)]
    spec["say"] = {
        "x": -.119 - .005*dip + .032*lead,
        "y": .37 - .013*dip + .091*lead + breath*.0025,
        "z": .128 + .017*dip - .033*lead,
        "tip": 29+5*dip-13*lead,
        "bend": 23+2*dip-2*haul,
        "lean": 12-4*dip+25*haul,
        "twist": 1+10*dip-13*haul,
        "shrug_R": 4*dip+13*haul,
        "shrug_L": -8,
        "swell": breath*1.4,
        "look": value((0,-39),(19,-36),(52,-44),(83,-46),(101,-51),(130,-38),
                      (158,-43),(181,-35),(209,-38)),
        "nod": value((0,34),(12,37),(40,41),(68,37),(85,43),(94,39),(118,23),
                     (138,23),(165,29),(193,25),(209,26)),
        "tilt": value((0,2),(39,-4),(81,-3),(105,4),(130,9),(172,2),(209,5)),
    }
    study = O.ease((f-209)/51)
    rise = O.ease((f-348)/45)
    if f > 209:
        say = spec["say"]
        balance = value((209,0),(233,.42),(266,1),(304,.92),(348,1.2),(389,.08),(405,-.03),(449,0))
        for name,target in {
            "x": -.076, "y": .447 + .004*breath, "z": .11,
            "tip": 15, "bend": 18, "lean": 24, "twist": -28,
            "shrug_R": 16, "shrug_L": 0,
        }.items():
            say[name] += (target-say[name])*balance
        for name,target in {
            "x": .003, "y": .749 + .003*breath, "z": .011,
            "tip": 3, "bend": 2, "lean": -3, "twist": 3, "shrug_R": -3, "shrug_L": 1,
        }.items():
            say[name] += (target-say[name])*rise
        say["look"] = value((209,-38),(225,-29),(258,-3),(291,2),(319,-6),(355,-22),(383,-31),(405,-24),(434,9),(449,7))
        say["nod"] = value((209,26),(224,23),(260,12),(275,19),(299,10),(320,20),(349,31),(389,20),(406,33),(440,3),(449,4))
        say["tilt"] = value((209,5),(244,-4),(277,-11),(308,6),(366,-3),(427,2),(449,1))
    inspect = inspection(f)
    if inspect:
        say["lean"] += inspect*8
        say["x"] -= inspect*.011
        say["nod"] += inspect*10
        say["twist"] -= inspect*4
        say["look"] += inspect*12
    pose,missed = NORMAL(body,spec,t)
    # A spread, planted left palm, fingers splayed over the stone edge.
    for side in ["Left","Right"]:
        hand=side+"Hand"
        for n in body.order:
            if n.startswith(side) and any(d in n for d in (*O.FINGERS,"Thumb")):
                parent = body.parent[n]
                local=body.local(body.cal,n)[1]
                if side=="Right":
                    finger = next(d for d in (*O.FINGERS,"Thumb") if d in n)
                    delay = {"Index":3,"Middle":1,"Ring":0,"Little":-1,"Thumb":6}[finger]
                    close = O.ease((f-21-delay)/22)
                    tension = value((0,0),(44,.16),(61,.85),(74,.55),(87,1),(122,.93),(147,.79),(209,.68))
                    shape = body.local(body.clips["Ring_Grip"][0],n)[1].slerp(
                        body.local(body.clips["Ring_Grip"][-1],n)[1],tension)
                    local = local.slerp(shape,.095+close*.905)
                pose.set_turn(n,pose.at[parent][1] @ local)
    pose.set_turn("LeftHand", O.hand_turn(body,"Left", Vector((.51,-.06,.85)),Vector((0,-1,0))))
    # The other hand turns palm up as it comes off the shelf, feels the
    # lamp's base, then withdraws before the legs start taking the weight.
    support = O.ease((f-217)/45) * (1-O.ease((f-316)/33))
    relax = O.ease((f-333)/47)
    if f > 217:
        turn=pose.at["LeftHand"][1]
        cup = O.ease((f-238)/24)*(1-O.ease((f-319)/15))
        fingers = Vector((-.95,0,.31)).lerp(Vector((-.78,.03,.63)),cup)
        face_up=O.hand_turn(body,"Left",fingers,O.UP)
        free=O.hand_turn(body,"Left",Vector((.11,-.9,.24)),Vector((-.85,-.1,-.3)))
        turn=turn.slerp(face_up,O.ease((f-217)/33))
        turn=turn.slerp(free,O.ease((f-319)/53))
        release = O.ease((f-314)/18)*(1-O.ease((f-332)/21))
        curl_axis = fingers.cross(O.UP).normalized()
        pose.set_turn("LeftHand",O.turned(curl_axis,-25*release) @ turn)
        for i,digit in enumerate(("Little","Ring","Middle","Index")):
            curl = O.ease((f-249-i)/12)*(1-O.ease((f-313-i)/8))
            pose.turn("Left"+digit+"Intermediate",O.turned(curl_axis,14*curl))
            pose.turn("Left"+digit+"Distal",O.turned(curl_axis,9*curl))
    carry = bar(f)+Vector((.108+.031*inspect,-.510+.004*inspect,-.03+.030*inspect))
    free_wrist=Vector((
        value((209,.14),(234,.117),(254,.048),(320,.027),(348,.172),(374,.265),(416,.209),(449,.212)),
        value((209,.31),(234,.358),(253,.372),(318,.37),(349,.386),(393,.728),(416,.707),(449,.718)),
        value((209,.27),(239,.369),(257,.415),(320,.423),(346,.322),(383,.065),(417,.115),(449,.086))))
    wrist_l=free_wrist.lerp(carry,support)
    # Keep a soft elbow until the weight settles into the palm. The
    # shorter arm glides under the near rim before taking the centre.
    if body.padding < .028:
        slide = O.ease((f-231)/20) * (1-O.ease((f-254)/18))
        wrist_l += Vector((.033,0,-.015))*slide
    wrist_l.x += .013*inspect
    withdraw = O.ease((f-286)/16) * (1-O.ease((f-311)/14))
    wrist_l += Vector((.016,0,-.012))*withdraw
    pole_l=Vector((.9,.1,-.65)).lerp(Vector((.6,-1,-.13)),study).lerp(Vector((.7,-.1,-1)),relax)
    missed["LeftHand"]=aim(pose,body,"Left",wrist_l,pole_l)
    pitch=math.radians(value((0,31),(30,19),(55,21),(83,28),(114,6),(135,-7),(155,1),(209,-4)))
    if f > 209:
        pitch=math.radians(value((209,-4),(239,-18),(276,-21),(314,-17),(355,6),(397,38),(449,34)))
    axis=Vector((0,-math.sin(pitch),math.cos(pitch)))
    palm=Vector((0,-math.cos(pitch),-math.sin(pitch)))
    pose.set_turn("RightHand",O.hand_turn(body,"Right",axis,palm))
    above=value((0,.115),(8,.097),(15,.104),(31,.002),(36,0))
    reach=value((0,-.068),(11,-.04),(16,-.045),(31,0))
    across=value((0,.028),(16,.014),(30,0))
    wire = bar(f) + Vector((across,above,reach))
    wrist=wire-(pose.at["RightMiddleProximal"][0]-pose.at["RightHand"][0]+axis*.002+palm*body.padding)
    missed["RightHand"]=aim(pose,body,"Right",wrist,Vector((-1.0,.22-.7*haul,-.52)))
    # The thin ring clip is the starting shape. Keep the nearest knuckles clear
    # of the curved crown and wrap the thumb underneath the forefinger.
    press = O.ease((f-26)/21)
    around = O.ease((f-31)/22)
    boy = body.padding < .028
    for digit, gap in (("Index", 23 if boy else -3), ("Middle", 8), ("Ring", 10), ("Little", 20 if boy else 11)):
        pose.turn("Right"+digit+"Proximal", O.turned(O.LEFT, -gap*press))
        pose.turn("Right"+digit+"Distal", O.turned(O.LEFT, -10*press))
        if digit in ("Ring", "Little"):
            # The bail drops away at its sides. Leave room for the rolled edge.
            release = O.ease((f-38)/10)
            pose.turn("Right"+digit+"Intermediate", O.turned(O.LEFT,-10*release))
            pose.turn("Right"+digit+"Distal", O.turned(O.LEFT,-16*release))
    # Sweep both thumbs down behind the brass before opposing the fingers.
    # Release the spread only as the outer joints wrap underneath the arc.
    spread = O.ease((f-10)/16) * (1-O.ease((f-40)/13))
    pose.turn("RightThumbMetacarpal", O.turned(O.LEFT,(36 if boy else 29)*spread)
              @ O.turned(O.UP,9*spread))
    pose.turn("RightThumbProximal", O.turned(axis,-33*around) @ O.turned(O.LEFT,(79 if boy else 77)*around))
    pose.turn("RightThumbDistal", O.turned(axis,-39*around) @ O.turned(O.LEFT,32*around))
    if round(f) in [0,35,81,106,129,158,209,230,249,265,287,319,335,350,369,386,406,449]:
        print("KEY",round(f), " ".join(n+str(tuple(round(x,3) for x in pose.at[n][0])) for n in
              ("Head","RightUpperArm","RightLowerArm","RightHand","LeftUpperArm","LeftLowerArm","LeftHand","RightLowerLeg","LeftLowerLeg")))
    return pose,missed


def aim(pose,body,side,goal,pole):
    hand=side+"Hand"
    turn=pose.at[hand][1].copy()
    error=pose.limb(side+"UpperArm", side+"LowerArm", hand, goal, pole)
    pose.set_turn(hand,turn)
    return error


def save(name,spec,scene,length,folder):
    scene.frame_set(44)
    scene.timeline_markers.new("Grip",frame=31)
    scene.timeline_markers.new("Weight",frame=60)
    scene.timeline_markers.new("Free",frame=88)
    scene.timeline_markers.new("Examine",frame=210)
    scene.timeline_markers.new("Stand",frame=330)
    bpy.context.preferences.filepaths.save_version=0
    private = Path(folder)/"editable"
    private.mkdir(exist_ok=True)
    (private/".gdignore").touch()
    bpy.ops.wm.save_as_mainfile(filepath=str(private/"Lift.blend"),compress=True)



def save_bail(root):
    points = [list(bar(i)) for i in range(LAST+1)]
    (root/"bar.json").write_text(json.dumps(points))
    # Curve3D is a timed list. Read each point by frame, not by arc length.
    values = ", ".join("0, 0, 0, 0, 0, 0, %.7f, %.7f, %.7f" % tuple(point) for point in points)
    tilt = ", ".join("0" for _ in points)
    target = Path("assets/placeholder/anims/lift/bail.tres")
    target.parent.mkdir(parents=True,exist_ok=True)
    target.write_text(
        '[gd_resource type="Curve3D" format=3]\n\n[resource]\n_data = {\n'
        '"points": PackedVector3Array(' + values + '),\n'
        '"tilts": PackedFloat32Array(' + tilt + ')\n}\n'
        'point_count = ' + str(len(points)) + '\n', encoding='utf8',newline='\n')


def main():
    who,said,base=sys.argv[sys.argv.index("--")+1:]
    root=Path(base).resolve()
    name="twin_"+who
    folder=root/name
    folder.mkdir(parents=True,exist_ok=True)
    save_bail(root)
    body=O.Body(json.loads(Path(said).read_text()))
    body.padding=.0255 if who=="boy" else .0295
    O.CLIPS["Lift"]=spec
    O.solve=solve
    O.turned=export_turn
    O.draw=save
    model=Path("assets/third_party/characters")/name/"approved/model.glb"
    export_turn.frame = 0
    O.make("Lift",body,str(model.resolve()),str(folder),True)


if __name__=="__main__":
    main()
