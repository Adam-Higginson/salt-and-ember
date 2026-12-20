"""Blender 4.4: blender -b -t 4 -P tools/ship/make_watch.py
Deck geometry shares the flagship's hull stations. Sailors are in metres.
"""
from pathlib import Path
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).parent))
from make_flagship import Carving, OUT, STATIONS


class Timber(Carving):
    def box(self, center, size, mat):
        start = len(self.vertices)
        for z in (-1, 1):
            for x, y in [(-1,-1), (1,-1), (1,1), (-1,1)]:
                self.point(Vector(center) + Vector((x*size[0], y*size[1], z*size[2])) * .5)
        for face in [(0,3,2,1), (4,5,6,7), (0,1,5,4), (1,2,6,5), (2,3,7,6), (3,0,4,7)]:
            self.face(mat, *(start+i for i in face))


def deck():
    wood = Timber("Quarterdeck")
    for a, b in zip(STATIONS, STATIONS[1:]):
        for i in range(-8, 9):
            edge = min(a[1], b[1])
            x = i*.018
            if abs(x) < edge:
                wood.rod((x,a[0],a[2]), (x,b[0],b[2]), .0009, "Pitch")
    # Chart cabin, glazed transom and the helm above.
    wood.box((0,-.344,.164),(.215,.206,.097),"Teak")
    for j in range(6):
        wood.box((0,-.344,.127+j*.015),(.218,.21,.012),"Cedar")
    for side in [-1,1]:
        for j in range(4):
            x, y = side*.111, -.27-j*.046
            wood.box((x,y,.177),(.006,.039,.047),"Pitch")
            wood.box((x*1.03,y,.177),(.004,.031,.038),"Pane")
            wood.box((x*1.06,y,.177),(.003,.004,.04),"Teak")
            wood.box((x*1.06,y,.183),(.003,.033,.004),"Teak")
        x = side*.071
        wood.box((x,-.235,.17),(.055,.01,.059),"Pitch")
        for i in [-1,1]:
            wood.box((x+i*.012,-.228,.175),(.018,.005,.034),"Pane")
        wood.box((x,-.224,.181),(.049,.004,.004),"Teak")
    for i in range(7):
        wood.box(((i-3)*.009,-.231,.164),(.008,.015,.085),"Teak")
    wood.box((0,-.225,.207),(.08,.016,.007),"Brass")
    wood.box((0,-.34,.213),(.246,.24,.011),"Pitch")
    for i in range(-7,8):
        wood.box((i*.016,-.34,.221),(.015,.24,.006),"Teak" if i%3 else "Cedar")
    for side in [-1,1]:
        x = side*.121
        for j in range(9):
            y = -.22-j*.03
            wood.rod((x,y,.214),(x,y,.259),.003,"Teak")
        for h in [.236,.258]:
            wood.line([(x,-.22,h),(x,-.46,h),(0,-.46,h)],.003,"Brass")
        wood.line([(x,-.22,.215),(x,-.46,.215)],.003)
    for j in range(9):
        wood.box((-.084,-.098-j*.0145,.114+j*.013),(.06,.017,.009),"Cedar")
    for x in [-.114,-.054]:
        wood.line([(x,-.098,.109),(x,-.22,.221)],.004,"Pitch")
        wood.line([(x,-.098,.145),(x,-.22,.257)],.003,"Brass")
        for j in range(4):
            y, z = -.098-j*.041,.11+j*.037
            wood.rod((x,y,z),(x,y,z+.035),.003,"Teak")
    # Running lines down to the two sailors.
    for x,y in [(-.142,.076),(.14,-.14)]:
        wood.line([(x,y,.115),(x,y,.19),(0,y+.102,.53)],.0019,"Flax")
    wood.finish()


def sailor():
    for sign, side in [(-1,"Port"),(1,"Starboard")]:
        leg = Timber(side+"Leg")
        leg.rod((0,0,0),(0,0,-.38),.117,"Navy",end=.093,sides=9)
        leg.finish((sign*.117,0,.78))
        boot = Timber(side+"Boot")
        boot.rod((0,0,.02),(0,0,-.34),.094,"Pitch",end=.071,sides=9)
        boot.box((0,.048,-.34),(.153,.279,.12),"Pitch")
        boot.finish((0,0,-.38))
        bpy.data.objects[boot.name].parent = bpy.data.objects[leg.name]
        arm = Timber(side+"Arm")
        arm.rod((0,0,.05),(0,0,-.29),.117,"Linen",end=.091,sides=9)
        arm.rod((0,0,-.24),(0,0,-.32),.104,"Flax",sides=9)
        arm.rod((0,0,-.30),(0,.235,-.49),.079,"Skin",end=.066,sides=9)
        arm.rod((0,.226,-.485),(0,.298,-.55),.081,"Skin",sides=9)
        arm.finish((sign*.235,0,1.27))
    body = Timber("Jacket")
    for a,b,r,s,m in [(0,.21,.262,.20,"Coat"),(.16,.245,.216,.215,"Pitch"),
                       (.24,.519,.216,.271,"Coat"),(.49,.563,.277,.159,"Scarf"),
                       (.55,.66,.118,.12,"Skin"),(.607,.72,.115,.188,"Skin"),
                       (.72,.887,.188,.195,"Skin"),(.86,.98,.205,.141,"Pitch"),
                       (.86,.9,.233,.23,"Scarf"),(.9,1.003,.209,.137,"Scarf")]:
        body.rod((0,0,a),(0,0,b),r,m,end=s,sides=12)
    body.box((0,.183,.763),(.07,.084,.063),"Skin")
    for side in (-1,1):
        body.box((side*.083,.165,.809),(.034,.032,.038),"Pitch")
    body.box((0,-.23,.405),(.095,.059,.265),"Scarf")
    body.finish((0,0,.78))


bpy.ops.wm.read_factory_settings(use_empty=True)
for name, colour in dict(Pitch="301f31",Teak="793726",Cedar="ac5838",Gold="ce8438",
                         Brass="efa649",Pane="ffad39",Flax="c6905a",Navy="243454",
                         Linen="f5e5be",Skin="cf8051",Coat="178382",Scarf="db3931").items():
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*(pow(c/255,2.2) for c in bytes.fromhex(colour)),1)
for make, name in [(deck,"quarterdeck"), (sailor,"deckhand")]:
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    make()
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+".glb")), export_animations=False,
                              export_format="GLB")
