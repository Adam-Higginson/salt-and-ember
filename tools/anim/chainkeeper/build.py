"""Blender 4.4 -b --factory-startup -P tools/anim/chainkeeper/build.py
The keeper wants the intruder back in the pool. He braces on the bank,
loads the hook shoulder, then uncoils. The heavy wrist follows the hips.
Local forward is -Y. All dimensions in metres. One painted skin and rig.
"""
import math
from math import sin, cos, pi, tau
from pathlib import Path
from random import Random

import bpy
from mathutils import Vector as V, Matrix, Euler, Quaternion
from mathutils.noise import noise

out = Path(__file__).resolve().parents[3] / "assets/placeholder/chainkeeper"
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = Random(1196)
scene = bpy.context.scene
scene.render.fps = 30
bpy.context.preferences.filepaths.save_version = 0
bones = {}
blends = []
verts, faces, colors, groups = [], [], [], {}
skin, dark, moss = "558584", "2d5056", "869f82"
cream, shadow, lip = "d7bd86", "987052", "c47554"
fin, gold, rust, iron = "c85426", "efa34f", "a9552d", "39404a"
red, wine = "a02b1c", "602026"


def joint(name, point, parent=None):
    bones[name] = (V(point), parent)
    groups[name] = []


def paint(hexcode):
    return V(tuple((x / 255)**2.2 for x in bytes.fromhex(hexcode)))


def point(b, pos, color, light=1):
    p = V(pos)
    n = noise(p * 5.2) + 0.38 * noise(p * 21)
    c = paint(color)
    if color in (skin, moss, dark, cream):
        c = c.lerp(paint(shadow if color == cream else dark), min(0.72, max(0, 3*(n-.094))))
    if color == iron:
        c = c.lerp(paint(rust), min(.85, max(0, n*2+.2)))
    colors.append((*[min(1, v * light * (1 + .27*n)) for v in c], 1))
    groups[b].append(len(verts))
    verts.append(p)
    return len(verts)-1


def join(a, b):
    for j in range(len(a)):
        faces.append((a[j-1], a[j], b[j], b[j-1]))


def oval(b, pos, size, color, rot=(0,0,0), n=16, rows=10, bottom=None):
    m = Euler(rot).to_matrix() @ Matrix.Diagonal(V(size))
    prev = []
    for i in range(rows+1):
        t = pi * (.001 + .998*i/rows) - pi/2
        ring = []
        for j in range(n):
            a = tau*j/n
            v = m @ V((cos(a)*cos(t), sin(a)*cos(t), sin(t)))
            ring.append(point(b, V(pos)+v, bottom if bottom and i<rows*.36 else color, .89+.22*sin(t)))
        if prev:
            join(prev, ring)
        else:
            faces.append(tuple(reversed(ring)))
        prev = ring
    faces.append(tuple(prev))


def tube(b, path, radii, color, n=10, closed=False):
    path = list(map(V, path))
    prev, normal = [], None
    for i,p in enumerate(path):
        tangent = (path[(i+1)%len(path) if closed else min(len(path)-1,i+1)] -
                   path[i-1 if closed or i else 0]).normalized()
        if normal is None:
            normal = tangent.orthogonal().normalized()
        other = tangent.cross(normal).normalized()
        normal = other.cross(tangent)
        r = radii[i] if isinstance(radii,list) else radii
        ring = [point(b, p+r*(normal*cos(tau*j/n)+other*sin(tau*j/n)),color,
                      .88+.22*cos(tau*j/n)) for j in range(n)]
        if prev:
            join(prev,ring)
        else:
            first = ring
        prev = ring
    if closed:
        join(prev, first)
    else:
        faces.extend([tuple(reversed(first)),tuple(prev)])


def loop(b, pos, x, y, r, color):
    tube(b,[V(pos)+V(x)*cos(tau*i/24)+V(y)*sin(tau*i/24) for i in range(24)],r,color,8,True)


def sail(b, root, tips, color):
    # Pleated membranes, pale rays on both faces.
    for i, tip in enumerate(tips):
        tube(b, [root, V(root).lerp(V(tip),.7),tip],[.054,.034,.008],gold,7)
        if i:
            mid = V(root).lerp((V(tip)+V(tips[i-1]))/2,.90)
            for side in (1,):
                f = [point(b,p,c) for p,c in [(root,rust),(tips[i-1],color),(mid,color),(tip,color)]]
                faces.append(tuple(f[::side]))


joint("Waist",(0,0,1.14))
joint("Spine",(0,0,1.32),"Waist")
joint("Belly",(0,-.24,1.69),"Spine")
joint("Skull",(0,-.12,2.23),"Spine")
joint("Chin",(0,-.48,2.39),"Skull")
joint("Crest",(0,.05,2.56),"Skull")
oval("Waist",(0,0,1.15),(.69,.49,.46),skin)
oval("Spine",(0,.01,1.92),(.94,.64,.83),skin,n=40,rows=26)
oval("Belly",(0,-.29,1.76),(.75,.55,.64),cream,n=40,rows=24,bottom="aa8963")
oval("Skull",(0,-.26,2.43),(.78,.67,.55),skin,n=40,rows=26)
oval("Chin",(0,-.58,2.245),(.55,.48,.285),cream,n=32,rows=18)
for j in range(3):
    tube("Chin",[(x,-1.041+.98*x*x+j*.035,2.19-j*.048+.32*x*x)
                 for x in [i*.035 for i in range(-9,10)]],.015,shadow)
for j in range(3):
    path = [(x,-1.09+.99*x*x,2.43-.78*x*x+j*.051) for x in [i*.05 for i in range(-10,11)]]
    tube("Chin" if j==0 else "Skull",path,[.009+.062*sin(pi*i/20) for i in range(21)],
         (lip,"361d21","b96a42")[j],12)
oval("Skull",(0,-.79,2.57),(.43,.254,.19),skin,n=24)
sail("Crest",(0,.02,2.44),[(0,-.48,2.95),(.078,-.19,3.18),(.193,.10,3.315),
     (.239,.46,3.19),(.281,.71,2.97),(0,.79,2.67),(0,.75,2.45)],fin)
for i in range(4):
    loop("Waist",(0,0,1.13+i*.056),(.73,0,.05), (0,.577,-.03*i),.069,red if i!=1 else wine)
oval("Waist",(.48,-.48,1.22),(.2,.15,.14),red)
for x in (-.105,.105):
    tube("Waist",[(x,-.667,1.125),(x,-.672,1.30)],.047,rust)
tube("Waist",[(-.26,-.68,1.32),(-.15,-.69,1.3),(.15,-.69,1.3),(.26,-.68,1.32)],
     [.028,.055,.055,.028],gold)
for s in (-1,1):
    oval("Skull",(s*.32,-.802,2.72),(.221,.129,.156),dark,(0,s*.27,-s*.38))
    oval("Skull",(s*.326,-.904,2.725),(.119,.061,.088),"ff9b18")
    oval("Skull",(s*.305,-.962,2.725),(.034,.014,.069),"21151a",n=10)
    oval("Skull",(s*.33,-.975,2.752),(.015,.011,.016),"fff2b4",n=8)
    tube("Skull",[(s*.079,-.872,2.696),(s*.20,-.928,2.76),(s*.345,-.90,2.811),
          (s*.48,-.77,2.862),(s*.56,-.57,2.861),(s*.68,-.41,2.788)],
         [.023,.056,.069,.076,.067,.01],skin,12)
    oval("Skull",(s*.129,-1.031,2.626),(.043,.014,.027),dark,(0,-s*.43,0))
    sail("Skull",(s*.49,-.51,2.52),[(s*.91,-.32,2.83),(s*.999,-.42,2.65),
         (s*1.03,-.49,2.47),(s*.94,-.54,2.29),(s*.79,-.61,2.13)],"da7839")
    for i in range(3):
        tube("Skull",[(s*.42,-.72,2.54-i*.1),(s*.64,-.63,2.56-i*.11),
             (s*.864,-.53,2.64-i*.14)],[.098,.084,.012],moss)

    side = ".R" if s == -1 else ".L"
    upper, lower, hand = [k+side for k in ("Arm","Forearm","Hand")]
    thigh, shin, foot = [k+side for k in ("Thigh","Shin","Foot")]
    joint(upper,(s*.843,0,2.204),"Spine")
    joint(lower,(s*1.125,-.008,1.655),upper)
    joint(hand,(s*1.225,-.34,1.123),lower)
    joint(thigh,(s*.43,0,1.095),"Waist")
    joint(shin,(s*.65,-.237,.626),thigh)
    joint(foot,(s*.68,.04,.161),shin)
    # One continuous surface. The loose skin on the outside of the elbow
    # follows the forearm a little later than the inside of the crook.
    rings = [
        (.804,.02,2.55,.04),(.83,.02,2.525,.162),(.855,.01,2.47,.256),
        (.883,0,2.372,.35),(.914,0,2.25,.404),(.953,0,2.135,.412),
        (.992,.0,2.02,.385),(1.043,0,1.92,.349),(1.076,0,1.824,.316),
        (1.105,.004,1.739,.278),(1.125,-.008,1.655,.263),
        (1.147,-.048,1.587,.278),(1.166,-.102,1.507,.307),
        (1.183,-.161,1.422,.312),(1.195,-.217,1.338,.283),
        (1.205,-.269,1.257,.237),(1.219,-.316,1.18,.201),
        (1.225,-.34,1.123,.187),(1.23,-.369,1.056,.16),(1.24,-.394,.99,.076)]
    for i,(x,y,z,r) in enumerate(rings):
        row = []
        for j in range(28):
            a = tau*j/28
            tilt = .49*min(1,max(0,(i-8)/5))
            p = (s*x+r*cos(a),y-r*sin(a)*cos(tilt),z+r*sin(a)*sin(tilt))
            idx = point(upper if i<=10 else lower,p,skin,1+.12*cos(a)*s)
            mix = min(1,max(0,(1.45-z)/.34))
            c = V(colors[idx][:3]).lerp(paint(moss),.48*mix)
            colors[idx] = (*c,1)
            if 8<=i<=12:
                blends.append((idx,upper,lower,min(1,max(0,.5+(i-10)*.2+.05*sin(a)))))
            if i>=15:
                blends.append((idx,lower,hand,min(1,(i-15)*.25)))
            row.append(idx)
        if i:
            join(prev,row)
        else:
            faces.append(tuple(reversed(row)))
        prev = row
    faces.append(tuple(prev))
    for i in range(23):
        a,t = rng.uniform(-1.42,.65),rng.uniform(.08,1.44)
        p = (s*(.878+.399*cos(t)*cos(a)),.409*cos(t)*sin(a),2.154+.39*sin(t))
        r = rng.uniform(.019,.067)
        oval(upper,p,(r,r,r),rng.choice([shadow,moss,dark]),n=8,rows=5)
    oval(hand,(s*1.24,-.41,1.036),(.205,.204,.222),skin,(-.35,0,0))
    for j in range(4):
        x = s*(1.105+.089*j)
        z = 1.051-.02*abs(j-1)
        finger = "Digit%d%s"%(j,side)
        joint(finger,(x,-.518,z),hand)
        tube(finger,[(x,-.497,z),(x,-.61,z-.066),(x,-.59,z-.172),
                     (x,-.486,z-.188),(x,-.448,z-.156)],[.062,.066,.061,.057,.033],moss)
    joint("Thumb"+side,(s*1.102,-.412,1.106),hand)
    tube("Thumb"+side,[(s*1.104,-.412,1.106),(s*1.03,-.555,1.061),
         (s*1.079,-.645,1.016),(s*1.171,-.669,.988)],[.093,.083,.076,.044],skin)
    oval(thigh,(s*.521,-.124,.891),(.332,.349,.47),skin,(-.39,-s*.401,0),n=20)
    oval(shin,(s*.663,-.10,.432),(.209,.238,.394),moss,(.53,0,0))
    oval(shin,(s*.65,-.271,.645),(.214,.229,.19),skin)
    oval(foot,(s*.72,-.123,.133),(.262,.40,.132),skin)
    for j in range(4):
        x = s*(.43+.217*j)
        end = (x,-.536-.11*sin(j*pi/3),.062)
        start = (s*(.59+.09*j),-.16,.14)
        tube(foot,[start,(x,-.437,.078),end],[.105,.072,.052],moss)
        oval(foot,end,(.068,.093,.052),shadow,n=10,rows=6)
        if j:
            f = [point(foot,p,shadow) for p in (start,end,(s*(.43+.217*j-.11),-.489,.028),last)]
            faces.append(tuple(f[::s]))

        last = end
    if s==-1:
        for h in range(2):
            for i in range(8):
                a = tau*i/8+h*.38
                axis = V((0,.52,.854))
                rad = V((cos(a),.854*sin(a),-.52*sin(a)))
                center = V((-1.17,-.132,1.45))+axis*(h-.51)*.217+rad*(.34-h*.012)
                loop(lower,center,axis.cross(rad)*.194,(axis if i%2 else rad)*.092,.037,iron)

for j in range(2):
    b = "Sash%d"%j
    joint(b,(.477,-.573,1.241),"Waist")
    for i in range(10):
        t = i/9
        row = []
        for k in range(14):
            u = cos(tau*k/14)
            p = (.47+.105*j+t*(.32*j-.127)+.114*u*(1+t*.2),
                 -.589-.131*t+.036*sin(tau*k/14)+.025*cos(5*u+t*4)+.053*j,
                 1.194-(.525-.123*j)*t-.111*t**9*sin(6*u+2*j))
            row.append(point(b,p,red if j else "89261b",.83+.22*cos(5*u+t*4)))
        if i:
            join(row,prev)
        prev = row

joint("Socket",(-1.24,-.502,.968),"Hand.R")


def mesh(name):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts,[],faces)
    assert not data.validate(verbose=True)
    data.update()
    attr = data.color_attributes.new(name="Pigment",type='FLOAT_COLOR',domain='POINT')
    for p,c in zip(attr.data,colors):
        p.color = c
    for poly in data.polygons:
        poly.use_smooth = True
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    vc = tree.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "Pigment"
    tree.links.new(vc.outputs[0],tree.nodes["Principled BSDF"].inputs[0])
    data.materials.append(mat)
    obj = bpy.data.objects.new(name,data)
    scene.collection.objects.link(obj)
    return obj


body = mesh("Keeper")
bpy.ops.object.armature_add(enter_editmode=True)
rig = bpy.context.object
rig.name = "Chainkeeper"
eb = rig.data.edit_bones
eb.remove(eb[0])
for b,(p,parent) in bones.items():
    bone = eb.new(b)
    bone.head = p
    bone.tail = p + V((0,.12,0))
    if parent:
        bone.parent = eb[parent]
bpy.ops.object.mode_set(mode='OBJECT')
for b,v in groups.items():
    if v:
        body.vertex_groups.new(name=b).add(v,1,'REPLACE')
for idx,first,second,amount in blends:
    body.vertex_groups[first].add([idx],1-amount,'REPLACE')
    body.vertex_groups[second].add([idx],amount,'REPLACE')
body.modifiers.new("Pose","ARMATURE").object = rig
body.parent = rig
verts,faces,colors = [],[],[]
tube("Socket",[(0,0,.174),(0,0,-.17),(0,0,-.35),(-.018,0,-.42),(-.054,0,-.484),
     (-.173,0,-.534),(-.294,0,-.48),(-.336,0,-.353),(-.318,0,-.238),(-.251,0,-.132)],
     [.052,.062,.08,.085,.088,.081,.067,.049,.031,.003],iron,14)
loop("Socket",(0,0,.21),(.076,0,0),(0,0,.098),.029,iron)
for z in (-.19,-.14,.13):
    loop("Socket",(0,0,z),(.065,0,0),(0,.065,0),.016,rust)
# Worn silver on the cutting edge.
for i,p in enumerate(verts):
    if p.z < -.26 and (p-V((-.17,0,-.34))).length < .134:
        colors[i] = (*paint("ab9681"),1)
hook = mesh("Hook")
hook.parent = rig
hook.parent_type = 'BONE'
hook.parent_bone = "Socket"
hook.location.y = -.12
hook.scale = (1.37,1.18,1.37)


import sys
sys.path.insert(0,str(Path(__file__).parent))
from moves import animate
animate(rig,bones)
scene.frame_start,scene.frame_end = 0,150
bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_name("chainkeeper.blend")),compress=True)
bpy.ops.export_scene.gltf(filepath=str(out/"chainkeeper.glb"),export_format="GLB",
                          export_animation_mode="ACTIONS",export_force_sampling=True,
                          export_optimize_animation_size=True,export_yup=True,
                          export_rest_position_armature=True,export_frame_range=False)
