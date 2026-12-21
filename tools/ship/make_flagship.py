"""Build the Returner flagship, in hull lengths, with +Y towards the bow.

Blender 4.4: blender -b -t 4 -P tools/ship/make_flagship.py
"""
from math import cos, pi, sin, tau
from pathlib import Path
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).parent))
from make_far_fleet import OUT, Part


class Carving(Part):
    def line(self, points, radius, paint="Gold", sides=6):
        for a, b in zip(points, points[1:]):
            self.rod(a, b, radius, paint, sides=sides)

    def ring(self, centre, radius, gauge, paint="Gold", vertical=False):
        self.line([Vector(centre) + Vector((cos(t)*radius, 0 if vertical else sin(t)*radius,
                                            sin(t)*radius if vertical else 0))
                   for t in (i*tau/24 for i in range(25))], gauge, paint)


# Longitudinal position, half breadth at rail, height above the water.
STATIONS = [(-.50,.081,.202),(-.46,.112,.19),(-.38,.14,.164),(-.30,.151,.133),
            (-.19,.161,.115),(0,.166,.108),(.15,.158,.112),(.26,.145,.129),
            (.35,.12,.15),(.415,.085,.177),(.47,.042,.205),(.505,.005,.233)]


def point(side, station, level, inset=0):
    y, width, height = station
    return (side * (width * (1 - .38 * (1-level)**3 + .055*sin(pi*level)) - inset),
            y * (1 - .14 * (1-level)**2), height * level)


def hull():
    body = Carving("Caravel")
    for side in (-1, 1):
        for i in range(12):
            base = (i-2)/10
            upper = base + .1
            courses = [(base, .001), (base+.008, 0), (upper-.009, 0), (upper, .001)]
            rows = [[body.point(point(side, st, a, inset)) for st in STATIONS]
                    for a, inset in courses]
            for j, (lo, high) in enumerate(zip(rows, rows[1:])):
                for k in range(len(STATIONS)-1):
                    pigment = ["Walnut", "Cedar", "Cedar", "Oak"][i % 4]
                    if j != 1:
                        pigment = "Seam"
                    indices = [lo[k], lo[k+1], high[k+1], high[k]]
                    body.face(pigment, *(indices if side > 0 else indices[::-1]))
        for level, radius, mat in [(.32,.006,"Tar"),(.36,.002,"Gold"),(.72,.005,"Oak"),
                                   (.78,.003,"Gold"),(.98,.007,"Tar"),(1,.0035,"Gold")]:
            body.line([point(side, st, level, -.002) for st in STATIONS], radius, mat)
        for a, b in zip(STATIONS, STATIONS[1:]):
            start, end = Vector(point(side,a,1)), Vector(point(side,b,1))
            high = Vector((0,0,.035))
            body.line([start+high,end+high],.0045,"Gold")
            body.line([start+high*.48,end+high*.48],.002,"Oak")
            n = max(2, round((end-start).length/.036))
            for j in range(n):
                foot = start.lerp(end,j/n)
                body.rod(foot,foot+high,.003,"Walnut")
                body.rod(foot+high*.79,foot+high,.004,"Gold")
            if b[0] > .355:
                continue
            for j in range(max(1, round((b[0]-a[0])/.076))):
                mid = Vector(point(side,a,.55)).lerp(Vector(point(side,b,.55)),
                        (j+.5)/max(1,round((b[0]-a[0])/.076)))
                outer = mid + Vector((side*.005,0,0))
                body.rod(mid,outer,.013,"Bronze",sides=12)
                body.rod(outer,outer+Vector((side*.002,0,0)),.009,"Ink",sides=12)
        # Gilded scrolls tucked under the prow.
        for y,z,r in [(.471,.183,.025),(.431,.151,.02),(.393,.127,.014)]:
            path = []
            for i in range(30):
                t = i*.23
                a = y + r*cos(t)*(1-i/35)
                h = z + r*sin(t)*(1-i/35)
                x = next(w+(v-w)*(a-u)/(b-u) for (u,w,_),(b,v,_) in
                         zip(STATIONS,STATIONS[1:]) if u <= a <= b)
                path.append((side*(x+.009), a, h))
            body.line(path,.0037,"Gold")
    for a,b in zip(STATIONS,STATIONS[1:]):
        body.face("Deck", *(body.point(point(s,st,1)) for s,st in
                           [(-1,a),(1,a),(1,b),(-1,b)]))
    for st in (STATIONS[0],STATIONS[-1]):
        body.face("Oak",*(body.point(point(s,st,h)) for s,h in
                          [(-1,0),(1,0),(1,1),(-1,1)]))
    body.line([(0,.43,-.02),(0,.506,.16),(0,.516,.23),(0,.56,.25)],.016,"Oak")
    body.rod((0,.38,.158),(0,.706,.325),.021,"Cedar",end=.011,sides=12)
    for i in range(9):
        p = Vector((0,.38,.158)).lerp(Vector((0,.706,.325)),.4+.066*i)
        body.rod(p,p+Vector((0,.008,.004)),.0195-i*.0008,"Gold",sides=12)
    body.line([(0,.5,.085),(0,.686,.316)],.0022,"Rope")
    body.line([(0,.692,.318),(0,.73,.334),(0,.747,.358),(0,.743,.38),
               (0,.727,.383),(0,.72,.37)],.007)
    body.finish()

def lantern():
    # Pivot at the hook so the cage can hang independently of the hull.
    lamp = Carving("Lantern")
    lamp.rod((0,0,.027),(0,0,.004),.006,"Bronze")
    lamp.ring((0,0,-.015), .021, .004, vertical=True)
    def level(z, radius, bottom, lower, material):
        lamp.rod((0,0,z),(0,0,bottom),radius,material,end=lower,sides=24)

    level(-.03,.009,-.051,.035,"Bronze")
    level(-.051,.035,-.064,.055,"Tar")
    level(-.064,.055,-.068,.054,"Gold")
    level(-.184,.054,-.196,.039,"Bronze")
    level(-.196,.039,-.21,.008,"Tar")
    level(-.21,.012,-.218,.004,"Gold")
    for i in range(10):
        angle = tau*i/10
        lamp.line([(cos(angle)*(.048+.019*sin(pi*j/10)),
                    sin(angle)*(.048+.019*sin(pi*j/10)), -.066-.118*j/10)
                   for j in range(11)],.0047,"Tar")
    for z,r in [(-.068,.051),(-.124,.067),(-.183,.053),(-.196,.04)]:
        lamp.ring((0,0,z),r,.0034)
    for i in range(12):
        level(-.069-.0095*i,.044+.017*sin(pi*i/12),
              -.069-.0095*(i+1),.044+.017*sin(pi*(i+1)/12),"Fire")
    lamp.finish((0,.72,.307))


# First mast carries the colours. Each entry gives station, height, beam,
# foot of the lowest sail and number of yards.
RIGS = {
    "flagship": [(.242,.84,.416,.257,2), (-.065,.767,.39,.254,2), (-.348,.635,.27,.337,2)],
    "escort": [(.19,.86,.492,.234,2), (-.21,.71,.385,.302,2)],
    "cutter": [(.05,.78,.56,.225,1)],
}


def rig(name):
    spars = Carving("Spars")
    sails = Part("Linen")
    # Keep the bowsprit clear so the lamp reads against open water.
    masts = RIGS[name]
    for index,(y,top,w,low,n) in enumerate(masts):
        spars.rod((0,y,.104),(0,y,top+(.042 if index==0 else 0)),.013,"Walnut",end=.005,sides=10)
        spars.rod((0,y,top-.102),(0,y,top-.079),.014,"Oak",end=.039,sides=12)
        spars.ring((0,y,top-.079),.039,.003)
        if index == 0:
            spars.line([(0,.729,.351),(0,y,top-.079)],.0027,"Rope")
        else:
            spars.line([previous,(0,y,top-.079)],.0023,"Rope")
        previous = (0,y,top-.079)
        for side in (-1,1):
            a = Vector((side*.136,y-.10,.14 if index<2 else .195))
            b = a+Vector((0,.082,0))
            tip = Vector((0,y,top-.08))
            for k in range(4):
                spars.rod(a.lerp(b,k/3),tip,.0019,"Rope")
            for k in range(16):
                spars.rod(a.lerp(tip,k*.049),b.lerp(tip,k*.049),.0011,"Rope")
        height = (top-.103-low)/n
        for j in range(n):
            z = low + (j+1)*height
            width = w*(1-.38*j)

            def cut(u,v):
                a = 2*u-1
                x = a*width*.5*(1-.35*v-.037*sin(pi*v))
                pocket = (.95-.56*a*a)*sin(pi*(.1+.9*v))
                pleat = .008*cos(16*pi*u)*(.18+.82*abs(2*v-1)**3)
                return (x, y+.012+.27*x+width*(.24*pocket+pleat),
                        z-(height-.021)*(1-v)*(1-.23*(1-a*a))), (u,v)

            sails.net(40,18,cut)
            spars.rod((-.37*width,y+.012-.10*width,z),
                      (.37*width,y+.012+.10*width,z),.0055,"Oak",sides=8)
            for side in (-1,1):
                corner = cut((side+1)/2,0)[0]
                head = (side*.37*width,y+.012+side*.10*width,z)
                spars.line([(0,y,top-.08),head,corner],.0016,"Rope")
                spars.line([corner,(side*.133,y-.06,.15) if j==0 else
                            (side*.2*w,y,z-height)],.0016,"Rope")
                for k in range(4):
                    x = side*width*(.12+.05*k)
                    spars.rod((x,y+.27*x+.012,z-.005),(x,y+.27*x+.012,z+.005),
                              .003,"Gold")
    spars.finish()
    sails.finish()
    flag = Part("Standard")
    def cut_flag(u,v):
        tail = u-.09*u**9*sin(pi*v)
        return (-.24*tail,.012*sin(9*u)*u-.28*tail,
                (v-.5)*.115*(1-.49*u)-.034*u),(u,v)
    flag.net(42,12,cut_flag,"Flag")
    station, peak = masts[0][:2]
    flag.finish((0,station,peak-.032))


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for name, colour in dict(Oak="63302a", Walnut="78362a", Cedar="974934", Gold="e19b49",
                             Bronze="9f5425", Tar="361d21", Seam="40202a", Deck="be764a",
                             Ink="130f20", Rope="35212c", Fire="ffcc44", Canvas="ffe6c5",
                             Flag="164581").items():
        mat = bpy.data.materials.new(name)
        mat.diffuse_color = (*(pow(c/255,2.2) for c in bytes.fromhex(colour)),1)
    # The smaller rigs use the same carved hull and lantern in Godot.
    for name in RIGS:
        if "--escorts" in sys.argv and name == "flagship":
            continue
        bpy.ops.object.select_all(action="SELECT")
        bpy.ops.object.delete()
        if name == "flagship":
            hull()
            lantern()
        rig(name)
        bpy.ops.export_scene.gltf(filepath=str(OUT/(name+".glb")), export_animations=False,
                                  export_format="GLB")
