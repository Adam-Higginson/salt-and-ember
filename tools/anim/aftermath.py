"""Bake the woodland lift, or pass --return for the bark, net and walk away.
Uses the Cal and Idle samples from balcony.py.
"""
import json
import math
from pathlib import Path
import struct
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import balcony
BASE = balcony.BASE
RETURN = "--return" in sys.argv
STEM = "woodland_return" if RETURN else "aftermath"
DEST = Path("assets/placeholder/anims") / STEM
ROLES = balcony.ROLES
MARKS = [(0,"Wind knocked out"),(49,"Brace"),(96,"Offer"),(127,"Accept"),(156,"Gather"),(171,"Push"),(199,"Catch"),(226,"Release"),(278,"Dust")]
# The helper thinks Clem might be hurt. Clem wants to manage alone but accepts.
# Left palm bears weight until the hips rise. Right palms meet 4.18 to 7.6. Left boot
# anchors the helper until 6.59. They restore their own balance before parting.
def stage(clem, girl):
    high = .751 if girl else .744
    say = dict(
        y=[(0,.185),(.5,.172),(1.34,.178),(2.16,.186),(2.92,.17),(3.74,.178),
           (4.22,.192),(4.61,.18),(4.99,.2),(5.23,.189),(5.54,.239),(5.88,.456),
           (6.17,.641),(6.44,.706),(6.68,.65),(6.98,.72),(7.29,high),(7.65,high-.015),
           (8.21,high),(8.77,high-.014),(9.31,high-.044),(9.88,high-.02),(10.27,high),(11.2,high-.008)]
            if clem else [(0,high-.034),(.45,high-.014),(.71,.684),(.94,.718),(1.32,.635),
            (1.75,.421),(1.93,.394),(2.28,.428),(2.9,.446),(3.6,.424),(4.21,.422),
            (4.77,.395),(5.23,.426),(5.49,.462),(5.82,.631),(6.22,.681),(6.62,.65),
            (6.88,.71),(7.18,high),(7.63,high-.021),(8.37,high),(9.62,high-.012),(10.42,high),(11.2,high-.005)],
        x=[(0,.065),(.87,.083),(2.25,.042),(3.2,.07),(4.25,.028),(4.55,.062),
           (5.2,.008),(5.63,-.055),(6.11,-.083),(6.54,.06),(6.84,.08),(7.26,.013),
           (8.42,-.054),(9.4,-.036),(10.55,.046),(11.2,.042)] if clem else
           [(0,.053),(.48,-.077),(.88,.042),(1.52,.082),(2.23,.055),(3.58,.033),
            (4.13,-.015),(4.93,.037),(5.32,.075),(6.16,.008),(6.61,-.08),
            (7.04,-.046),(7.64,.023),(9.5,.067),(11.2,.006)],
        z=[(0,-.143),(1,-.156),(2.6,-.137),(3.45,-.143),(4.19,-.066),(4.53,-.077),
           (4.98,.008),(5.25,-.015),(5.65,.074),(6.21,.178),(6.54,.211),(6.92,.16),
           (7.39,.128),(7.97,.127),(9.45,.128),(10.34,.109),(11.2,.125)] if clem else
           [(0,-.48),(.38,-.41),(.9,-.208),(1.36,-.086),(1.96,-.021),(2.56,-.069),
            (3.76,-.029),(4.54,-.013),(4.94,.028),(5.47,-.082),(5.99,-.105),
            (6.62,-.154),(7.24,-.174),(8.21,-.222),(9.6,-.242),(11.2,-.25)],
        tip=[(0,-16),(.68,-14),(1.3,-7),(2.47,-9),(3.1,4),(3.46,-5),(4.24,13),
             (4.69,10),(5.18,17),(5.55,22),(6.1,18),(6.62,10),(7.03,-3),
             (7.33,2),(8.37,4),(9.25,18),(9.77,12),(10.55,1),(11.2,3)] if clem else
            [(0,12),(.48,16),(.98,14),(1.77,26),(2.22,18),(2.94,13),(3.53,22),
             (4.91,26),(5.55,14),(6.07,-3),(6.73,3),(7.37,5),(8.4,9),(9.26,4),(10.55,1),(11.2,3)],
        bend=[(0,8),(1.56,1),(2.97,6),(4.39,2),(5.24,6),(5.96,0),(6.55,-3),(7.29,2),(9.48,5),(10.27,0)],
        nod=[(0,29),(.53,34),(.85,7),(1.19,-23),(1.83,-15),(2.53,-10),(2.91,19),
             (3.26,7),(3.57,-13),(3.99,24),(4.52,11),(4.97,17),(5.46,19),
             (6.08,15),(6.47,1),(6.93,-6),(7.27,5),(8.14,0),(8.56,24),(9.48,43),(9.94,18),(10.27,-6),(10.62,4),(11.2,1)]
             if clem else [(0,26),(.64,35),(1.28,25),(1.9,13),(2.55,9),(3.37,21),
             (3.84,6),(4.43,12),(5.13,26),(5.78,16),(6.42,-1),(6.87,6),
             (7.27,0),(7.91,21),(8.34,2),(9.04,11),(9.64,18),(10.34,-4),(11.2,2)],
        tilt=[(0,-7),(.96,5),(2.35,-6),(3.34,3),(4.43,-3),(5.37,-8),(6.67,7),
              (7.24,1),(8.27,-6),(9.56,3),(10.77,-4)],
        twist=[(0,-15),(1.42,-9),(2.88,-4),(3.44,-8),(4.26,14),(5.29,18),
               (6.1,8),(6.78,-9),(7.32,5),(8.42,-10),(9.05,-22),(9.56,-15),(10.64,1)]
               if clem else [(0,9),(.96,-12),(1.79,5),(2.38,3),(3.41,14),(4.73,13),
               (5.88,7),(6.53,-11),(7.44,9),(8.52,2),(10.19,-9),(11.2,0)],
        look=[(0,23),(.47,17),(.86,-4),(1.75,1),(2.93,9),(3.53,0),(4.37,-2),(5.3,-10),
              (6.6,5),(7.75,-3),(8.43,2),(9.08,21 if clem else -13),(9.74,17),(10.32,0)],
        swell=[(i*.29,1.45*math.sin(i*.96+int(clem))) for i in range(41)])
    spec = dict(length=11.2,say=say)
    spec["from"] = [("Idle",None,1)]
    if clem:
        spec['LeftFoot']=[(0,.159,.125,.419,24,0),(4.67,.035),(5.31,.151,.128,.181,18,0),
                          (6.07,.077),(6.54,.124,.125,.307,9,0)]
        spec['RightFoot']=[(0,-.14,.125,.184,-24,0),(4.17,.029),(4.79,-.154,.127,.082,-12,0)]
        for side,i in (("Left",1),("Right",-1)):
            import opening_clips as o
            def roll(t, keys=spec[side+'Foot'], start=4.67 if i==1 else 4.17):
                pos,yaw,heel=o.footing(keys,t)
                if t<6:
                    heel=o.curve([(0,-21),(start+.16,-19),(start+.6,0)],t)
                return pos,yaw,heel
            spec[side+'Foot']=roll
            spec[side+'Knee']=(i*.22,[(0,.91),(4.82,.82),(5.87,.07),(6.6,0)],1)
    else:
        spec["LeftFoot"]=[(0,.119,.125,-.573,8,0),(.34,.121 if girl else .089),(.85,.129,.125,.115 if girl else .129,16,0),
                          (6.59,.079 if girl else .052),(7.16,.133,.125,-.112,18,0)]
        spec["RightFoot"]=[(0,-.116,.125,-.303,-14,0),(1.18,.044),(1.65,-.148,.159,-.232,-25,16),
                           (5.55,.066),(6.24,-.143,.125,-.424,-17,0)]
    return spec
RETURN_MARKS=[(0,"Notice"),(52,"Study"),(98,"Show"),(141,"Net"),(210,"Test"),(258,"Set down"),(288,"Boat"),(348,"Look back"),(395,"Go")]


def returning(clem,girl):
    h=.742 if girl else .735
    def y(*a):
        return [(t,h+v) for t,v in a]
    if clem:
        s=dict(
         x=[(0,.038),(.66,-.043),(1.44,-.06),(2.11,-.038),(3.23,.052),(4.22,.038),(4.69,.018),(5.48,-.067),(6.1,.012),(6.97,.041),(7.57,-.038),(8.36,.034),(8.91,.01),(9.58,.083),(10.09,-.144),(10.48,-.268),(10.96,-.323),(11.84,-.277),(12.68,-.27),(13.07,-.375),(13.54,-.629),(14,-.804)],
         z=[(0,.01),(.82,.047),(1.67,.008),(2.86,.041),(4.25,.016),(4.9,.026),(5.83,.114),(6.26,.101),(6.91,.028),(7.9,.067),(8.41,.112),(8.97,.047),(9.58,.015),(10.29,.044),(10.84,.096),(11.45,.071),(12.5,.067),(13.13,.021),(13.61,.134),(14,.063)],
         y=y((0,0),(.81,-.034),(1.5,0),(1.92,-.005),(2.59,-.024),(3.23,-.004),(4.62,-.014),(5.79,-.073),(6.08,-.077),(6.69,0),(7.3,-.014),(7.74,0),(8.51,-.062),(9.16,-.003),(9.63,-.023),(10.06,-.038),(10.39,-.019),(10.73,-.041),(11.22,0),(12.02,-.014),(12.55,0),(13.07,-.037),(13.38,-.009),(13.63,-.036),(14,-.024)),
         face=[(0,5),(2.24,0),(3.3,11),(4.62,5),(5.72,-6),(6.97,0),(8.47,4),(9.24,0),(9.88,-27),(10.55,-69),(11.02,-75),(11.75,-46),(12.53,-44),(13.15,-84),(14,-91)],
         twist=[(0,19),(.83,-12),(1.55,-4),(2.59,8),(3.37,16),(4.21,13),(4.87,4),(5.7,-13),(6.45,3),(7.52,17),(8.39,1),(9.3,19),(9.96,-19),(10.8,1),(11.57,51),(12.57,48),(13.23,-6),(14,6)],
         look=[(0,34),(.49,-17),(1.43,-7),(2.34,9),(2.84,12),(3.77,-18),(4.27,-21),(4.81,2),(5.63,-1),(6.52,-13),(7.36,54),(8.21,5),(8.87,21),(9.32,49),(9.82,-45),(10.35,-5),(10.94,14),(11.42,64),(12.59,66),(13.05,9),(13.81,-4)],
         tip=[(0,3),(.94,16),(1.82,5),(2.78,9),(3.46,3),(4.7,7),(5.94,25),(6.88,4),(7.57,6),(8.44,19),(9.33,1),(10.24,11),(10.93,3),(11.62,1),(12.29,6),(12.74,2),(13.21,14),(14,9)],
         nod=[(0,1),(.6,46),(1.65,29),(2.16,35),(2.8,4),(3.63,22),(4.21,0),(4.92,34),(6,39),(6.81,18),(7.39,-1),(7.8,6),(8.34,34),(9.15,0),(9.59,8),(10.31,13),(10.92,11),(11.56,-4),(12.06,10),(12.43,0),(13.07,11),(14,3)],
         tilt=[(0,4),(.7,-8),(1.7,11),(2.49,3),(3.17,-7),(4.59,6),(5.68,-5),(6.63,7),(7.66,-7),(8.48,5),(9.16,-3),(10.5,4),(11.6,-8),(12.51,-4),(13.21,2)],
         swing_L=[(0,6),(1.55,13),(3.47,-8),(4.7,4),(9,0),(9.91,19),(10.62,-15),(11.38,3),(12.59,0),(13.41,25),(13.94,-22)],
         swing_R=[(0,0),(9,0),(9.92,-13),(10.63,19),(11.46,5),(12.64,3),(13.44,-21),(13.96,24)])
    else:
        s=dict(x=[(0,.019),(1,.061),(2.42,-.051),(3.39,.046),(4.85,-.012),(5.86,-.063),(6.84,.032),(7.92,.052),(9.8,-.044),(11.26,-.05),(12.53,.05),(14,.026)],
         z=[(0,0),(1.21,.04),(2.67,.098),(3.26,.06),(4.05,-.021),(5.82,.03),(6.43,.06),(7.51,.02),(9.72,-.027),(11.14,.042),(12.35,.061),(14,.044)],
         y=y((0,0),(1.45,-.019),(2.66,-.055),(3.35,-.026),(4.03,0),(5.92,-.026),(6.67,-.009),(8.1,0),(9.58,-.013),(10.3,0),(12.36,-.026),(12.79,0),(14,-.014)),
         tip=[(0,5),(1.33,10),(2.44,23),(3.17,16),(4.11,3),(5.94,11),(6.49,18),(7.29,8),(8.48,13),(9.22,3),(10.52,5),(11.74,9),(12.74,3),(14,6)],
         nod=[(0,2),(.95,6),(1.29,29),(2.38,18),(3.34,25),(3.75,0),(4.46,3),(5.45,25),(6.72,15),(7.62,1),(8.7,22),(9.32,1),(10.21,8),(11.83,0),(12.51,13),(12.79,2),(14,5)],
         twist=[(0,-6),(1.65,11),(2.4,6),(4.16,-4),(5.87,19),(7.46,11),(8.55,16),(9.68,-7),(11.03,1),(12.14,-7),(14,0)],
         look=[(0,-9),(1.28,13),(2.78,4),(3.76,-13),(4.95,11),(6.46,16),(7.47,-13),(8.41,11),(9.32,-5),(10.5,-10),(12.5,-5),(14,2)],
         tilt=[(0,3),(1.6,-8),(2.61,7),(4.11,-4),(6.25,8),(7.56,-3),(9.74,5),(11.6,-5),(13.23,2)])
    s['swell']=[(i*.34,1.4*math.sin(i*.93+int(clem))) for i in range(43)]
    spec=dict(length=14,say=s)
    spec["from"]=[("Idle",None,1)]
    spec['LeftFoot']=[(0,.134,.125,.116,15,0)]
    spec['RightFoot']=[(0,-.131,.125,-.05,-14,0)]
    if clem:
        spec["RightFoot"] += [(9.52,.093),(10.15,-.374,.125,-.067,-69,0),(12.81,.091),(13.45,-.742,.125,-.05,-88,0)]
        spec["LeftFoot"] += [(10.16,.094),(10.81,-.231,.125,.212,-37,0),(13.42 if girl else 13.33,.104),(14,-.943,.125,.19,-85,0)]
    return spec


def gesture(o, body, spec, t, clem, other, solve):
    # Round the changes in elbow speed near the limit of each reach.
    # Keep the wrist on the same beat as the arm under load. Let the hand
    # lag a frame behind the forearm when it hangs free.
    frame=round(t*30)
    last=round(spec['length']*30)
    release=9.1 if RETURN else 7.6
    cache=spec.setdefault("samples",{})
    for j in range(max(0,frame-5),min(last,frame+4)+1):
        if j not in cache:
            cache[j]=act(o,body,spec,j/30,clem,other,solve)
    pose,err=cache[frame]
    import copy
    result=copy.copy(pose)
    result.at=pose.at.copy()
    for s in ("Right","Left"):
        for joint in ("UpperArm","LowerArm","Hand","UpperLeg","LowerLeg","Foot"):
            name=s+joint
            lag=joint=="Hand" and s=="Right" and t>release
            q=None
            total=0
            for i,w in enumerate((1,4,10,16,20,16,10,4,1)):
                at=cache[max(0,min(last,frame-4+i))][0].at
                sample=at[name][1]
                if lag:
                    prev=cache[max(0,min(last,frame-5+i))][0].at
                    sample=sample.slerp(prev[name][1],min(1,(t-release)*4))
                total+=w
                q=sample if q is None else q.slerp(sample,w/total)
            if joint in ("UpperLeg","LowerLeg","Foot"):
                # Only ease over heel strike and toe peel, preserve the long plants.
                f=o.curve([(0,0),(.39,0),(.71,1),(1.06,1),(1.55,0),(5.2,0),(5.93,.69),(6.85,.74),(7.48,0)],t) if not clem else 0
                if RETURN and clem:
                    f=o.curve([(0,0),(12.74,0),(13.22,.95),(13.59,.87),(14,0)],t)
                q=pose.at[name][1].slerp(q,f)
            result.set_turn(name,q)
    return result,err
def act(o, body, spec, t, clem, other, solve):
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
        ease_bend(side, ("LowerArm","Hand","MiddleProximal"), (36 if clem and not RETURN else 26) if side == "Right" else k((0,64),(5.28,64),(6.0,33),(9.7,32)))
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
    if RETURN:
        return handle_props(pose,err,clem,k,reach)
    # The player offers. Clem decides. The joined hands follow a single arc.
    # Clear the descending knee and rotate the palm out of the resting pose.
    offer=k((.25,0),(.87,.7),(1.62,1),(7.31,1),(7.65,.72),(8.16,0))
    accept=k((3.52,0),(3.71,.17),(4.18,1),(7.36,1),(7.74,.81),(8.42,0))
    shift=k((3.2,0),(4.26,.014),(4.61,.029),(5.02,-.05),(5.56,-.173),(6.12,-.162),
            (6.44,-.156),(6.85,-.132),(7.25,-.13),(7.8,-.135))
    h=k((.42,.665),(1.57,.409),(2.46,.376),(3.36,.551),(3.92,.529),(4.27,.512),(4.68,.496),(5.16,.457),
        (5.64,.519),(5.98,.763),(6.29,.986),(6.61,.93),(6.99,.848),(7.48,.761),(7.96,.537),(8.27,.59))
    lead=k((3.72,.0),(4.2,.012),(5.03,.014),(5.73,.006),(6.31,.017),(6.73,.013),(7.94,0))
    side=1 if clem else -1
    grip=k((2.38,.22),(3.39,.045),(3.99,.045),(4.17,.08),(4.42,.48),(5.43,.57),(6.47,.5),(7.16,.44),(7.53,.09),(7.92,.18))
    x=-.048 if clem else k((2.33,-.278),(2.81,-.163),(3.38,-.048))
    z=.363 if clem else k((0,-.311),(.98,-.103),(1.57,.047),(2.46,.079),(3.38,.363))
    reach("Right",accept if clem else offer,(x,h-lead*side,z-shift*side),
          (0,k((2.38,-.87),(3.37,.21),(4.17,.29),(5.56,.11),(6.32,-.19 if clem else .19),(6.77,-.13 if clem else .16),(7.4,.04),(7.88,-.68),(8.4,-1)),1),(1,.13,0),grip,(-.74,-1.24,-.39))
    if clem:
        # A second point of support. Peel the hand off once the hips are up.
        brace=k((0,1),(5.25,1),(5.65,.9),(6.13,.49),(6.5,.79),(6.94,.68),(7.59,0))
        reach("Left",brace,(k((0,.244),(5.2,.244),(5.89,.321),(6.61,.492),(7.47,.24)),
              k((0,.074),(5.14,.074),(5.63,.291),(6.22,.627),(6.69,.834),(7.31,.7)),
              k((0,-.16),(4.35,-.16),(4.93,-.08),(5.25,.02),(5.74,.1),(6.52,.127),(7.44,.02))),
              (.64,k((5.18,-.28),(6.22,-1.25)),-.47),(.03,-1,-.2),.05,(1,-.37,-1))
        # A testing flex, then a brush across the thigh.
        reach("Right",k((0,.93),(.81,1),(2.57,.9),(3.44,0)),
              (-.133,k((0,.224),(1.15,.326),(2.13,.343),(2.95,.295)),.236),
              (.61,-.32,.47),(0,-1,0),.18,(-1,-.67,-.53))
        reach("Left",k((8.3,0),(8.93,.96),(9.61,1),(10.32,0)),
              (.124,k((8.42,.731),(9.06,.708),(9.39,.561),(9.68,.638),(9.97,.587),(10.3,.68)),.253),
              (-.27,-1,.13),(-.15,.04,-1),.076,(1,-.3,-1))
    else:
        knee=pose.at["LeftLowerLeg"][0]
        reach("Left",k((.74,0),(1.62,.92),(1.84,1),(4.95,1),(5.42,.84),(5.92,.26),(6.41,0)),
              knee+o.Vector((.018,.055,-.046)),(-.25,-.12,1),(0,-1,0),.085,(1,-1,-1))
        reach("Left",k((6.02,0),(6.51,.91),(6.96,.58),(7.49,0)),(.359,.835,-.26),
              (.33,-1,.1),(-1,-.16,-.21),.18,(1,-1,-.6))
    return pose,err


def handle_props(pose,err,clem,k,reach):
    if clem:
        reach("Right",k((0,.93),(.69,1),(4.16,1),(4.68,0)),
              (k((0,-.16),(1.06,-.106),(1.81,-.056),(2.78,.131),(3.41,.213),(4.18,.093)),
               k((0,.715),(.88,.803),(1.77,.994),(2.05,.975),(3.03,.95),(4.18,.941)),
               k((0,.194),(.89,.299),(1.7,.309),(2.67,.392),(3.22,.335),(4.18,.302))),
              (k((0,.1),(1.9,.34),(3.18,.88)),.09,1),(0,1,0),
              k((0,.32),(.82,.23),(1.19,.12),(2,.084),(4.11,.143),(4.55,.28)),(-1,-1,-.34))
        for side,i in (("Right",-1),("Left",1)):
            reach(side,k((5.16+.18*i,0),(5.91+.14*i,1),(8.62+.086*i,1),(9.39+.09*i,0)),
                  (.154*i+k((5,0),(6.41,0),(7.41,.066),(8.33,0)),
                   k((5,.8),(5.98,.909),(6.25,.894),(6.91,1.055),(7.38,1.006),(7.82,1.022),(8.48,.902),(8.71,.923),(9.29,.76))+.021*i,
                   k((5,.255),(5.92,.413),(6.29,.411),(7,.34),(7.8,.375),(8.45,.411),(9.22,.287))),
                   (-i*.69,.51,.43),(-i,.06,-.43),k((5,.09),(6+.08*i,.14),(6.31,.56),(8.48,.53),(8.86,.084)),(i,-1,-.48))
    else:
        reach("Right",k((1.27,0),(2.38,.88),(2.98,.67),(3.83,0)),
             (-.113,.867,.298),(.2,.1,1),(.1,-1,.01),.13,(-1,-1,-.39))
        reach("Left",k((5.61,0),(6.53,.68),(7.33,.88),(8.01,.68),(9.1,0)),
             (.191,.827,.301),(-.1,.27,1),(-.1,1,.01),.19,(1,-1,-.39))
    return pose,err


if __name__ == "__main__":
    if "--" in sys.argv:
        who,*roles = [v for v in sys.argv[sys.argv.index("--")+1:] if v!="--return"]
        balcony.bake(who,(BASE/(STEM+"_"+who)).resolve(),roles,returning if RETURN else stage,gesture,RETURN_MARKS if RETURN else MARKS)
    else:
        import shutil
        import re
        import reef_build as b
        if RETURN: sys.argv.remove("--return")
        DEST.mkdir(exist_ok=True)
        for who in ("boy","girl"):
            work = BASE/(STEM+"_"+who)
            work.mkdir(parents=True,exist_ok=True)
            (work/".gdignore").touch()
            roles = [role for role in ROLES if not sys.argv[1:] or role+"_"+who in sys.argv[1:]]
            if not roles:
                continue
            if b.run([b.BLENDER,"-b","--factory-startup","--python-exit-code","1",
                      "-P",__file__,"--",who,*roles,*(["--return"] if RETURN else [])],"KEY|CLIP|Error|missed|Traceback"):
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
