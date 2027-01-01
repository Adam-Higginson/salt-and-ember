"""Performance poses in degrees, keyed at 30 Hz. Feet stay in world space.
R = throwing arm. Pose channels: squat, lean, twist, right arm, elbow,
spread, left arm, elbow, spread, jaw, look up, lateral weight, reach.
"""
from math import pi, sin, cos, sqrt, radians
from mathutils import Vector as V, Euler, Quaternion
import bpy

base = (0,0,0, 0,0,0, 0,0,0, 0,0,0,0)
alert = (.07,7,7, 6,18,12, 16,17,9, 6,3,.04,0)
# The keeper wants to rip the intruder off the bank. Right foot bears the
# load. Left foot plants on cast frame 7 and steps home after contact.
# The chain comes over the high shoulder twice before the fingers let go.
load = (.13,-12,-51, 133,20,24, 56,14,18, 13,2,-.14,0)
drive = (.20,21,43, 53,2,-7, -44,11,35, 21,1,.125,1)
snatch = (.18,24,39, 48,1,-10, -24,15,38, 16,0,.096,0)
brace = (.22,-7,-9, 19,43,19, 38,46,-13, 10,-6,-.06,0)
# Positive yaw on the right shoulder sends it forward. Load *back* first.

cast = (.12,13,31, 59,1,-9, -28,21,29, 17,5,.08,1)
pull = (.16,-12,-15, 28,47,16, 29,26,7, 11,-6,-.086,1)
low = (.18,21,5, -11,12,15, -9,14,9, 17,-6,.035,0)
down = (.76,58,7, -36,13,21, -38,22,16, 13,-4,.05,0)
# Each key is (arrival frame, pose). End holds feed the next action.
clips = {
    "idle":[(0,base),(90,base)],
    "alert":[(0,base),(9,alert),(18,alert)],
    # Recognition, intake, a sustained bellow with two pulses, teeth shut.
    "introduction":[(0,base),
        (8,(.06,8,5, -4,8,11, 3,10,9, 3,7,.035,0)),
        (19,(.26,27,-8, 5,31,6, 11,30,7, 7,-6,-.05,0)),
        (26,(.24,20,-11, 8,35,12, 10,38,13, 16,3,-.06,0)),
        (35,(.02,-12,5, -17,21,67, -11,25,72, 46,13,.025,0)),
        (43,(.08,-6,8, -14,12,58, -9,14,61, 40,8,.05,0)),
        (51,(.05,-8,-5, -18,18,63, -14,21,67, 47,9,-.02,0)),
        (62,(.15,12,-6, -23,17,51, -8,11,57, 43,6,-.04,0)),
        (69,(.18,17,6, -26,11,45, -16,7,49, 46,8,.02,0)),
        (75,(.20,19,7, -22,8,39, -17,11,43, 31,6,.045,0)),
        (79,(.22,22,6, -18,14,29, -9,16,28, 2,1,.065,0)),
        (86,alert),(93,base)],
    "roar":[(0,base),(10,low),(21,(.01,-8,1,1,22,39,4,19,46,29,14,0,0)),
            (35,(.056,-4,4,0,16,38,3,8,37,25,13,-.02,0)),(54,base)],
    "windup":[(0,base),(7,(.057,6,-9,-12,31,20,20,22,9,4,1,-.05,0)),
              (15,(.24,20,-34,-28,11,37,41,24,20,9,4,-.13,0)),
              (25,(.10,2,-47,49,38,34,61,18,9,12,9,-.095,0)),
              (33,(.06,-11,-3,114,34,10,21,22,31,19,8,.045,0)),
              (40,(.17,9,16,61,14,42,-15,10,33,9,-3,.096,0)),
              (46,(.22,7,-22,72,26,39,33,20,21,6,-3,-.076,0)),(51,load)],
    "cast":[(0,load),(3,(.108,-9,-41,143,18,17,46,25,17,14,1,-.11,0)),
            (8,(.135,7,13,89,3,8,-15,16,24,22,7,.056,1)),(12,drive),
            (17,(.132,11,30,56,8,1,-25,13,21,13,5,.064,1)),(22,snatch)],
    "reel":[(0,snatch),(4,(.25,26,41,55,2,-9,31,21,14,20,2,.13,0)),
            (9,brace),(12,(.18,3,4,37,23,6,39,35,-8,7,-2,.02,0)),(19,pull),(22,pull)],
    # The line runs out. A planted knee catches the shoulder, then the
    # back and free arm arrest the pitch before the first deliberate tug.
    "miss":[(0,snatch),(3,(.255,34,48,58,2,-6,-45,10,42,24,3,.14,1)),
            (5,(.32,38,49,61,3,-4,-59,12,49,29,1,.16,1)),
            (12,brace),(17,cast)],
    "struggle":[(0,cast),(8,brace),(14,pull),(18,pull),(24,cast)],
    "recovery":[(0,cast),(8,brace),(13,(.125,-22,-22,28,64,21,38,22,7,22,-9,-.1,0)),
                (19,(.054,-6,4,62,38,28,7,24,24,10,7,.06,0)),(26,low),(33,base)],
    # Reel finishes in the right hand. Cock the free fist, stamp through
    # the cross and hold beyond the target before he gets his guard back.
    # Sink onto the rear leg, keep the elbow folded until the last drive.
    "punch":[(0,pull),(6,(.26,13,25,35,34,11,-19,86,32,6,6,.09,0)),
             (12,(.43,-6,59,26,48,8,-61,98,46,19,6,.21,0)),
             (15,(.39,5,43,14,31,9,-49,93,36,30,3,.15,0)),
             (19,(.29,32,-58,-38,23,32,53,7,-36,20,4,-.16,0)),
             (23,(.39,43,-78,-56,18,41,46,12,-47,17,-4,-.22,0)),
             (29,(.34,36,-65,-40,27,43,21,25,-32,11,-7,-.15,0)),
             (36,(.19,18,-19,21,37,22,4,63,19,12,-4,.03,0)),(43,base)],
    # Load low, lead with the hips, let the hook overtake the wrist.
    "sweep":[(0,base),(12,(.14,13,-18,-4,24,26,12,24,9,6,0,-.07,0)),
             (24,(.31,18,-61,3,17,56,42,18,8,15,-3,-.16,0)),
             (28,(.29,14,-53,14,4,58,39,12,14,24,-5,-.15,0)),
             (34,(.20,12,21,49,2,3,-13,12,25,20,1,.055,0)),
             (41,(.23,18,69,53,2,-29,-38,6,51,12,2,.17,0)),
             (49,(.31,27,77,42,8,-31,-27,16,47,8,-10,.16,0)),
             (58,(.26,24,55,27,15,-16,5,24,37,6,-9,.12,0)),
             (71,base)],
    # A high hold and sudden drop. Keep the weight over the front foot
    # while he prises the hook free of the rock.
    "smash":[(0,base),(11,(.27,20,-19,14,39,28,22,19,9,8,-4,-.09,0)),
             (29,(.04,-15,-24,148,21,10,68,11,12,23,10,-.045,0)),
             (38,(.01,-20,-21,154,19,8,73,16,8,31,10,-.04,0)),
             (42,(.06,-7,-8,137,20,5,43,20,23,28,-4,0,0)),
             (48,(.39,46,31,7,4,-29,-51,7,42,17,-4,.12,0)),
             (53,(.46,53,38,9,6,-25,-58,9,49,12,-6,.12,0)),
             (64,(.42,45,32,14,9,-22,-34,15,41,8,-7,.09,0)),
             (73,(.36,40,29,17,10,-16,9,24,22,19,-5,.08,0)),
             (81,(.17,-5,12,47,39,11,22,44,13,26,7,0,0)),(92,base)],
    "flinch":[(0,base),(5,(.08,-10,11,2,10,9,3,16,17,9,7,.03,0)),(16,base)],
    "stagger":[(0,base),(9,(.1,-15,-26,7,19,16,1,29,26,13,8,-.09,0)),(24,low),(42,base)],
    "parried":[(0,cast),(11,(.04,-11,-22,34,23,34,14,27,19,23,11,-.077,0)),(24,low)],
    "stunned":[(0,low),(45,low)],
    # Recoil, one failed overhead throw, staggered knee contacts, last breath.
    "last_stand":[(0,alert),
        (7,(.07,-23,-19, 32,8,61, 12,16,66, 30,17,-.11,0)),
        (17,(.20,-9,14, -9,15,42, 19,18,39, 34,12,.13,0)),
        (29,(.28,25,20, -22,24,21, 14,41,17, 9,-13,.05,0)),
        (43,(.16,-5,-34, 92,33,39, 44,19,25, 17,9,-.11,0)),
        (53,load),
        (58,(.16,-10,-44, 120,29,29, 40,14,22, 25,11,-.14,1)),
        (63,(.25,6,-12, 86,21,32, 16,19,29, 26,5,-.11,1)),
        (69,(.54,34,19, 14,14,27, -16,16,38, 16,-7,-.08,1)),
        (74,(.62,51,14, -22,11,21, -29,16,20, 9,-11,.07,1)),
        (82,(.54,29,8, -16,19,15, -18,22,15, 22,5,.04,1)),
        (93,(.53,18,-5, -9,11,21, -9,18,21, 31,17,-.02,1)),
        (98,(.55,23,2, -16,16,19, -18,18,14, 24,11,.01,1)),
        (111,(.61,49,9, -28,11,21, -33,19,17, 7,-15,.05,1)),
        (119,(.60,46,8, -26,10,20, -31,18,16, 5,-13,.05,1)),
        (150,(.62,51,9, -29,9,19, -34,16,15, 4,-16,.05,1))],
    "collapse":[(0,base),(13,(.083,-13,7,1,21,19,2,24,18,26,14,.02,0)),
                (30,low),(47,down),(54,(.7,54,5,-35,15,18,-34,21,17,11,-2,.04,0)),(65,down)],
    "defeated":[(0,down),(90,down)],
}
# He wheels round to cuff a flanker with the free forearm. The hook
# hand stays low until the rising drag, when the palm overtakes the hip.
kneel = (.55,42,24,-6,18,14,-28,25,22,22,-11,.14,0)
clips.update({
    "backhand":[(0,low),(9,(.26,23,-53,1,27,33,47,48,-47,18,4,-.14,0)),
                (14,(.40,28,-79,-14,32,40,39,49,-68,23,5,-.21,0)),
                (18,(.34,26,-51,-6,22,30,42,23,-49,26,6,-.09,0)),
                (22,(.31,22,18,3,19,9,44,6,26,26,7,.05,0)),
                (26,(.36,33,76,24,21,-6,8,9,76,15,-4,.21,0)),
                (31,(.38,30,63,17,26,2,-9,22,53,10,-5,.17,0)),(38,low),(46,base)],
    "shove":[(0,alert),(9,(.26,-7,5,4,90,11,4,98,15,11,1,.09,0)),
             (16,(.24,32,0,44,7,-42,44,7,-42,24,2,0,0)),(21,low),(35,base)],
    "brace":[(0,alert),(6,(.14,5,-8,24,53,7,27,38,9,9,-4,-.085,0)),
             (14,(.42,28,43,-14,46,11,14,64,25,20,7,.18,0)),
             (19,(.31,38,46,-19,43,14,11,71,25,26,4,.07,0))],
    "drag":[(0,low),(12,(.28,28,-39,-39,14,31,36,37,12,12,-5,-.14,0)),
            (26,(.35,36,-54,-46,15,32,44,22,27,25,-1,-.17,0)),
            (32,(.3,31,1,9,7,11,3,25,26,22,3,.01,0)),
            (39,(.05,-14,48,114,9,-14,-54,16,34,12,13,.16,0)),
            (45,(.09,-18,55,122,11,-21,-44,23,39,12,7,.14,0)),(56,low),(68,base)],
    "spin":[(0,alert),(16,(.32,21,-58,4,27,56,38,23,12,17,0,-.16,0)),
            (25,(.22,9,-19,31,4,54,21,27,16,27,2,-.07,0)),
            (41,(.14,7,18,48,5,28,-16,25,29,25,4,.08,0)),
            (59,(.22,15,50,37,8,4,-38,17,42,18,-1,.14,0)),
            (68,(.32,27,62,27,14,-12,-41,12,44,13,-8,.16,0)),(81,low)],
    "rage":[(0,low),(15,(.09,-15,-19,114,16,23,98,31,34,35,19,-.06,0)),
            (21,(.06,-16,-12,121,19,28,118,14,24,32,17,-.04,0)),
            (29,(.54,51,12,-14,9,12,-20,13,20,18,-4,.08,0)),(34,kneel),
            (46,(.18,-11,9,1,34,31,6,46,46,34,18,.05,0)),(59,alert)],
    "exhausted":[(0,low),(10,kneel),(19,(.48,34,18,3,21,19,-22,25,19,29,-5,.12,0)),
                 (29,kneel),(39,(.46,33,16,2,21,22,-9,31,17,25,2,.1,0)),(52,alert)],
})
# Close pressure. Lift the free knee while the other boot holds the bank.
clips.update({
    # Feet planted. Lead the iron with the right elbow, then let the
    # shoulder carry the chest around before the arm comes back to guard.
    "backswing":[(0,low),(4,(.19,11,34,31,42,29,6,22,19,14,7,.10,0)),
                 (9,(.31,21,53,50,28,44,-3,26,30,25,4,.17,0)),
                 (11,(.28,17,42,37,20,55,8,26,30,24,5,.11,0)),
                 (14,(.20,10,-13,-18,13,69,37,24,33,22,9,-.04,0)),
                 (17,(.23,6,-72,-42,12,56,44,20,41,24,8,-.17,0)),
                 (21,(.34,17,-84,-32,18,42,39,16,35,17,6,-.16,0)),
                 (28,(.27,23,-44,-26,21,36,20,18,21,11,4,-.09,0)),(37,low)],
    "escape":[(0,alert),(9,(.41,27,4,-39,23,27,-41,27,19,9,-4,.02,0)),
              (13,(.045,16,-3,22,20,39,39,11,36,13,8,-.04,0)),
              (21,(.08,12,-13,53,24,47,61,18,39,20,12,-.08,0)),
              (28,(.05,6,11,21,14,52,28,17,44,15,4,.04,0)),
              (31,(.42,39,18,-24,27,27,-21,25,21,18,-6,.1,0)),
              (36,(.23,24,9,-13,21,17,4,21,16,9,2,.03,0)),(40,alert)],
    "knee":[(0,alert),(7,(.25,22,17,8,28,23,22,37,17,10,3,-.12,0)),
            (13,(.17,-9,-22,9,32,33,-14,32,33,19,6,-.19,0)),
            (16,(.17,-4,-25,3,27,32,-18,17,38,24,2,-.2,0)),(24,low),(32,base)],
    "stomp":[(0,low),(11,(.04,-8,-12,20,14,44,26,34,38,12,9,-.15,0)),
             (18,(.05,-13,-18,28,11,51,31,21,47,25,12,-.2,0)),
             (23,(.37,34,22,-15,26,14,-29,14,27,22,-4,.13,0)),(29,low),(45,base)],
    "retreat":[(0,low),(9,(.18,-6,-23,-16,18,22,19,22,16,19,4,-.11,0)),
               (18,(.24,12,16,-32,15,18,23,22,12,12,5,.11,0)),(28,alert)],
    "belly_slam":[(0,base),(12,kneel),(17,alert),
                  (29,(.02,44,0,78,12,68,80,12,68,20,5,0,1)),
                  (43,down),(53,kneel),(62,down),(80,low),(93,base)],
})
# A locked change of facing before the cuff. The free hand comes up as
# the heel passes, then the elbow tucks before the striking action starts.
pivots = {"wheel":150, "wheel_left":-150, "quarter":90, "quarter_left":-90}
for name, angle in pivots.items():
    side = 1 if angle>0 else -1
    clips[name] = [(0,alert),(4,(.25,19,side*26,-13,24,21,32,51,26,16,9,.11*side,0)),
                   (8,(.18,14,side*33,1,21,28,41,39,36,23,6,-.09*side,0)),
                   (12,(.29,23,-14,7,25,23,34,42,6,17,1,.09*side,0)),(16,low)]
# A full cycle advances twice the stride. Opposite feet meet halfway.
steps = {"charge":(11,.72,0),"walk":(22,.42,0),"pursue":(15,.50,0),"sidestep":(23,0,.28),
         "sidestep_left":(23,0,-.28),"turn":(8,0,0),"turn_left":(8,0,0)}
for name,(duration,_,_) in steps.items():
    clips[name] = [(0,base),(duration,base)]


# Retime in Blender before solving feet. Preserve the recovery after contact.
for name, frames in {
    "windup": (0, 4, 9, 16, 21, 25, 29, 32),
    "punch": (0, 6, 12, 15, 19, 23, 29, 36, 43),
    "recovery": (0, 6, 10, 14, 19, 24),
    "spin": (0, 12, 19, 31, 45, 53, 66),
}.items():
    assert len(frames) == len(clips[name]), name
    clips[name] = [(frame, pose) for frame, (_, pose) in zip(frames, clips[name])]


# Same wind-up as a cross, then drive up under the ribs after a reel.
clips["uppercut"] = clips["punch"][:3] + [
    (15,(.52,19,28,6,34,18,-25,75,21,27,1,.14,0)),
    (19,(.32,30,-59,-28,23,32,50,12,-38,20,4,-.16,0)),
    (23,(.04,-4,-73,-46,21,35,94,37,-35,31,14,-.19,0)),
    (29,(.13,6,-58,-29,21,27,81,45,-29,21,9,-.14,0)),(39,low),(46,base)]


def sample(keys,t):
    for (a,p),(b,q) in zip(keys,keys[1:]):
        if t <= b:
            u = min(1,max(0,(t-a)/(b-a)))
            u = u*u*(3-2*u)
            return [x+(y-x)*u for x,y in zip(p,q)]
    return keys[-1][1]


def rot(x=0,y=0,z=0):
    return Euler(tuple(map(radians,(x,y,z)))).to_quaternion()


def animate(rig,bones):
    rig.animation_data_create()
    for name,keys in clips.items():
        action = bpy.data.actions.new(name)
        action.use_fake_user = True
        rig.animation_data.action = action
        duration = keys[-1][0]
        prev = {}
        for frame in range(duration+1):
            phase = 2*pi*frame/duration
            squat,lean,yaw,ra,re,rs,la,le,ls,jaw,look,shift,reach = sample(keys,frame)
            breath = sin(phase)
            stride = 0
            if name in steps:
                stride = sin(phase)
                shift = -.098*stride
                squat = .06+.022*cos(2*phase)
                lean = 9 if name=="pursue" else 4
                yaw = 6*cos(phase)
                ra,la = 8+14*cos(phase),10-14*cos(phase)
                re,le = 8,18
                if name == "charge":
                    lean, squat, yaw = 36+4*cos(2*phase), .28+.052*cos(2*phase), 42+5*cos(phase)
                    ra, re, la, le, jaw = -27+11*cos(phase), 41, 13-6*cos(phase), 70, 25
                elif name in ("walk","pursue"):
                    ra, re, la, le = -18+6*cos(phase), 9, 23-17*cos(phase), 35
                    lean += 7
                    jaw = 9+5*sin(phase-.4)
            if name in ("stunned","defeated","idle"):
                shift += .023*breath
                lean += 1.7*cos(phase)
                yaw += 2.6*breath
                ra += 2*sin(phase-.5)
                le += 3*breath
                look += 2*sin(phase-.3)
                squat += .017*breath
            offset = V((shift,-.065*lean/15,-squat))
            if name == "escape":
                air = min(1,max(0,(frame-13)/16))
                arc = 4*air*(1-air)
                offset.z += .87*arc
            if name == "knee":
                drive = sample([(0,(0,)),(7,(0,)),(13,(1,)),(16,(1,)),(24,(0,))],frame)[0]
                offset.y -= .49*drive
            if name == "shove":
                drive = sample([(0,(0,)),(9,(0,)),(16,(1,)),(18,(1,)),(26,(0,))],frame)[0]
                offset.y -= .23*drive
            if name == "last_stand":
                def progress(start,end):
                    t = min(1,max(0,(frame-start)/(end-start)))
                    return t*t*(3-2*t)
                offset.y += .24*progress(2,23)
            poses = {}
            def put(b,q,world=None):
                origin,parent = bones[b]
                if parent:
                    pp,pq = poses[parent]
                    neutral = pp+pq@(origin-bones[parent][0])
                else:
                    pq,neutral = Quaternion(),origin
                pos = neutral if world is None else world
                poses[b] = pos,pq@q
                pose = rig.pose.bones[b]
                if b in prev and prev[b].dot(q)<0:
                    q.negate()
                prev[b] = q.copy()
                pose.rotation_quaternion = q
                pose.location = pq.inverted()@(pos-neutral)
                for channel in ("location","rotation_quaternion"):
                    pose.keyframe_insert(channel,frame=frame,group=b)

            # Lead with the pelvis. Counter-rotate the spine so the fist
            # still crosses the original contact point on both skeletons.
            striking = name in ("punch","uppercut","backhand")
            lead_turn = 0
            if striking:
                future = sample(keys,frame+2)[2]
                lead_turn = (future-yaw)*.24
            put("Waist",rot(lean*.25,0,yaw*.23+lead_turn),bones["Waist"][0]+offset)
            put("Spine",rot(lean*.75,shift*37,yaw*.77-lead_turn))
            put("Belly",rot(-lean*.24+2*sin(phase-.6)))
            put("Skull",rot(-look-lean*.48,-shift*21,-yaw*.61))
            put("Chin",rot(jaw))
            put("Crest",rot(-lean*.27+3*sin(phase-.7),-shift*45))
            for j in range(2):
                put("Sash%d"%j,rot(-4+6*sin(phase-.5*j)-squat*53,shift*92))
            for s in (-1,1):
                side = ".R" if s<0 else ".L"
                a,e,spread = (ra,re,rs) if s<0 else (la,le,ls)
                put("Arm"+side,rot(-a,-s*spread,-yaw*.47))
                put("Forearm"+side,rot(-e))
                put("Hand"+side,rot((a+e)*.23+3*sin(phase-.42),s*spread*.25))
                if name == "shove" and drive > 0:
                    # Aim both palms inwards, using the actual knuckle positions
                    # of this rig. Preserve the reach of the bent arm.
                    start,orientation = poses["Arm"+side]
                    palm,hand_q = poses["Hand"+side]
                    tip = palm + hand_q@(bones["Digit1"+side][0]-bones["Hand"+side][0])
                    goal = V((s*.26,-1.48,.95))
                    swing = (tip-start).rotation_difference(goal-start)
                    correction = Quaternion().slerp(swing,drive)
                    put("Arm"+side,poses["Spine"][1].inverted()@correction@orientation)
                for j in range(4):
                    put("Digit%d%s"%(j,side),rot(-(reach*(42+j*3) if s<0 else (12 if name in ("idle","defeated") else 0)+4*sin(phase+.41*j))))
                put("Thumb"+side,rot(0,reach*19 if s<0 else 3*breath))
                if s<0:
                    put("Socket",rot())
                hip,knee,ankle = [k+side for k in ("Thigh","Shin","Foot")]
                h,k,f = [bones[b][0] for b in (hip,knee,ankle)]
                target = f.copy()
                # The non-throwing foot steps out under the moving centre of mass.
                if s>0 and name in ("cast","miss","reel","parried"):
                    step = min(1,frame/7) if name=="cast" else 1-min(1,max(0,(frame-4)/11))
                    target.y -= .29*step*step*(3-2*step)
                    target.z += .116*sin(pi*step)**2
                # Subtract the gameplay lunge so a planted foot holds the
                # floor until the trailing leg catches up.
                lunges = {"punch":(12,19,30,.7,-1), "smash":(36,48,72,.82,1),
                          "sweep":(22,35,47,.48,1), "drag":(21,34,46,.58,-1),
                          "shove":(8,16,23,.34,1), "backhand":(12,21,30,.42,-1)}
                if name == "escape":
                    target += V((s*.09,.27-s*.19,1.15+s*.06))*arc
                if name == "uppercut":
                    lunges[name] = lunges["punch"]
                if name == "retreat":
                    lunges[name] = (3,18,27,-.82,-1)
                if name in ("knee","stomp") and s>0:
                    lift = sample([(0,(0,)),(7,(0,)),(13,(1,)),(16,(1,)),(24,(0,))] if name=="knee"
                                  else [(0,(0,)),(5,(0,)),(14,(1,)),(18,(1,)),(23,(0,))],frame)[0]
                    target += (V((-.30,-.83,.36)) if name=="knee" else V((-.26,-.49,.72)))*lift
                if name == "last_stand":
                    back = progress(4,16) if s>0 else progress(14,27)
                    fold = progress(58,69) if s<0 else progress(63,74)
                    target.y += .24*back + .59*fold
                    target.z += .11*sin(pi*back)**2 + .07*fold
                if name in lunges:
                    begin, plant, release, distance, lead = lunges[name]
                    def ease(a,b):
                        t=min(1,max(0,(frame-a)/(b-a)))
                        return t*t*(3-2*t)
                    travel=ease(begin,plant)
                    step=ease(begin-3,plant-1) if s==lead else ease(plant-5,release-3)
                    drag = striking and s != lead
                    if drag:
                        step = ease(plant-3,release)
                    target.y += distance*(travel-step)
                    target.z += (.045 if drag else .17)*sin(pi*step)**2
                if name in ("exhausted","rage") and s<0:
                    kneeling = max(0,(squat-.18)/.37)
                    target.y += .56*kneeling
                    target.z += .07*kneeling
                if name == "spin" and frame < 18:
                    # Step into the turn, planting the lead foot first.
                    slide = min(1, max(0, (frame-3)/12))
                    step = min(1, max(0, (frame-(1 if s>0 else 8))/9))
                    target.y += .30*(slide*slide*(3-2*slide) - step*step*(3-2*step))
                    target.z += .095*sin(pi*step)**2
                turn = 0
                if name=="spin" or name in pivots:
                    t=min(1,max(0,(frame-18)/29)) if name=="spin" else frame/duration
                    degrees=pivots.get(name,360)
                    passes=4 if name=="spin" else 2
                    yaw_root=degrees*t*t*(3-2*t)
                    # During a plant the entire root yaw is subtracted.
                    # Move each foot to the yaw at the middle of its next
                    # support interval. The two heels land alternately.
                    for j in range(passes):
                        beat=2*j+(0 if s*degrees>0 else 1)
                        u=min(1,max(0,t*(2*passes)-beat))
                        a=max(0,(beat-.5)/(2*passes)) if j else 0
                        b=min(1,(beat+1.5)/(2*passes)) if j<passes-1 else 1
                        turn+=degrees*(b*b*(3-2*b)-a*a*(3-2*a))*u*u*(3-2*u)
                        target.z+=.09*sin(pi*u)
                    turn-=yaw_root
                    target=rot(0,0,turn)@target
                if name in steps:
                    _,forward,lateral = steps[name]
                    u = (frame/duration + (.5 if s>0 else 0))%1*2
                    travel = u-.5
                    if u>=1:
                        t = u-1
                        travel = .5+t-6*t*t+4*t**3
                        target.z += .159*sin(pi*t)**2
                    if name.startswith("turn"):
                        # A complete shuffle pivots the root thirty degrees.
                        # Subtract that yaw so the loaded foot stays on its mark.
                        t = frame/duration
                        sign = 1 if name=="turn" else -1
                        u = min(1,max(0,2*t-(0 if s>0 else 1)))
                        turn = sign*30*(u*u*(3-2*u)-t*t*(3-2*t))
                        target = rot(0,0,turn)@f
                        target.z += .143*sin(pi*u)**2
                    target += V((-lateral*travel,forward*travel,0))
                root,body_q = poses["Waist"]
                at = root+body_q@(h-bones["Waist"][0])
                direction = target-at
                length = direction.length
                unit = direction.normalized()
                pole = V((s*.35,-1,0))
                pole = (pole-unit*pole.dot(unit)).normalized()
                upper,lower = (k-h).length,(f-k).length
                along = (length**2+upper**2-lower**2)/(2*length)
                bend = upper**2-along**2
                if name in lunges or name in ("spin","last_stand") or name in pivots:
                    # Ease into extension. Hitting a perfectly straight knee
                    # for one sample makes the pole reverse on the next.
                    bend = .5*(bend+sqrt(bend*bend+.00055))
                middle = at+along*unit+sqrt(max(0,bend))*pole
                q1 = (k-h).rotation_difference(middle-at)
                q2 = (f-k).rotation_difference(target-middle)
                put(hip,body_q.inverted()@q1)
                put(knee,q1.inverted()@q2,middle)
                put(ankle,q2.inverted()@rot(0,0,turn),target)
        print("Baked",name,duration)
    rig.animation_data.action = bpy.data.actions["idle"]
    bpy.context.scene.frame_set(0)
