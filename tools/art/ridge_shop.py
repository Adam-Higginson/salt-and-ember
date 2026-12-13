"""Blender 4.4 -b -P tools/art/ridge_shop.py. Metres, -Y faces the trail."""
from math import cos, sin, pi, hypot
from pathlib import Path
from random import Random

import bpy
import bmesh
import numpy as np

bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(__file__).resolve().parents[2] / "assets/placeholder/shop"
out.mkdir(exist_ok=True)
rng = Random(448)
bm = bmesh.new()
palette = []


def paint(name, color):
    palette.append((name,color))
    return len(palette)-1


oak = paint("Honey oak", (.43,.19,.066))
umber = paint("End grain", (.19,.066,.032))
linen = paint("Unbleached linen", (.98,.75,.42))
rust = paint("Madder", (.73,.135,.062))
gilt = paint("Ochre", (.97,.45,.064))
leaf = paint("Sage", (.19,.33,.052))
sage = paint("Thyme", (.39,.48,.12))
berry = paint("Damson", (.45,.18,.38))
apple = paint("Russet", (.69,.045,.021))
orange = paint("Tangerine", (.99,.27,.014))
stone = [paint("Sandstone", c) for c in [
    (.49,.34,.23), (.62,.46,.32), (.46,.36,.32), (.58,.41,.25), (.39,.30,.26)]]


def face(vs, mat):
    bm.faces.new(vs).material_index = mat


def block(x,y,z,w,d,h,mat,r=.012):
    # Clipped corners and a light-catching bevel along the upper edge.
    last = None
    for level, inset in [(z-h,0),(z-r,0),(z,r*.65)]:
        a,b = w/2-inset,d/2-inset
        ring = [bm.verts.new((x+u,y+v,level)) for u,v in [
            (-a+r,-b),(a-r,-b),(a,-b+r),(a,b-r),(a-r,b),(-a+r,b),(-a,b-r),(-a,-b+r)]]
        if last:
            for i in range(8):
                face([last[i-1],last[i],ring[i],ring[i-1]],mat)
        else:
            face(ring[::-1],mat)
        last = ring
    face(last,mat)


def oval(x,y,z,a,b,c,mat,angle=0):
    verts = bmesh.ops.create_uvsphere(bm,u_segments=10,v_segments=6,radius=1)['verts']
    for v in verts:
        u,t,h = v.co
        v.co = (x+a*u*cos(angle)-c*h*sin(angle),y+b*t,z+a*u*sin(angle)+c*h*cos(angle))
    for f in {f for v in verts for f in v.link_faces}:
        f.material_index = mat
        f.smooth = True


def pigment():
    """Layer broad patches of pigment and fine, broken bristle marks."""
    noise = np.random.default_rng(448)
    y,x = np.mgrid[:512,:512]/512
    tone = np.full_like(x,.84)
    for w,h,amount in [(7,8,.068),(17,22,.046),(33,54,.036),(65,190,.044)]:
        patch = noise.normal(size=(h,w))
        u,v = x*w,y*h
        a,b = u.astype(int),v.astype(int)
        s,t = u-a,v-b
        def row(k):
            return patch[k%h,a]*(1-s)+patch[k%h,(a+1)%w]*s
        tone += amount*(row(b)*(1-t)+row(b+1)*t)
    image = bpy.data.images.new("Dry brush",width=1024,height=1024)
    pixels = np.ones((1024,1024,4))
    for index,(_,color) in enumerate(palette):
        i,j = (index//4)*256,(index%4)*256
        shade = np.clip(tone[:256,:256],.52,1)
        pixels[i:i+256,j:j+256,:3] = shade[:,:,None]*np.power(color,1/2.2)
    image.pixels = pixels.ravel()
    image.pack()
    mat = bpy.data.materials.new("Sunwashed")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = image
    shader = nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .91
    mat.node_tree.links.new(texture.outputs[0],shader.inputs["Base Color"])
    return mat


wash = pigment()


def finish(name):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.clear()
    mesh.materials.append(wash)
    uv = mesh.uv_layers.new()
    for poly in mesh.polygons:
        index = poly.material_index
        poly.material_index = 0
        for i in poly.loop_indices:
            x,y,z = mesh.vertices[mesh.loops[i].vertex_index].co
            u = .5+.41*sin(2.2*x+.58*y)
            v = .5+.41*sin(2.6*z+1.6*y)
            uv.data[i].uv = ((index%4+u)/4,(index//4+v)/4)
    obj = bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)


# The shelf falls towards the sea and down the approach. Sink the perimeter
# blocks into the slope, leaving only a few exposed courses at the edge.
for j in range(7):
    y = 1.35-j*.48
    half = [2.61,2.7,2.77,2.92,2.93,2.76,2.15][j]
    x = -half + [.0,.0,.0,.0,.0,.16,.37][j]
    while x < half-.06:
        width = rng.uniform(.45,.89)
        if half-x < width+.32:
            width = half-x
        # Local X crosses the contour now the shop turns towards the steps.
        along = y*.978 + (x+width/2)*.208
        top = .238 + .185*along + rng.uniform(-.013,.013)
        if x > 2.05:
            top -= .11
        block(x+width/2,y,top,width-.012,.469,.65,rng.choice(stone),rng.uniform(.033,.071))
        x += width
for side in (-1,1):
    for layer in range(2):
        w = .53-.08*layer
        block(side*2.6,-1,.23+layer*.19,w,w,.22 if layer else .77,stone[1+layer],.046)
    for k in range(4):
        block(side*2.6,-1,1.48+k*.032,.196,.196,.029,linen,.009)
finish("Quay stone")

# Striped canvas over the rafters, with a gathered, piped edge.
for panel in range(5):
    prev = None
    for i in range(25):
        t = i/24
        x = (panel+t-2.5)*1.144
        drop = sin(pi*t)
        ripple = .018*cos(6*pi*t)
        row = []
        for j in range(10):
            f = j/9
            row.append((x,1.91-3.26*f,3.285-.75*f-.042*sin(pi*f)+ripple))
        for f in (.14,.45,.85,.94,1):
            row.append((x,-1.35-.07*sin(pi*f)-ripple,2.535+ripple-f*(.12+.22*drop)))
        row = [bm.verts.new(v) for v in row]
        if prev:
            for k in range(1,len(row)):
                mat = linen if 8 < i <= 16 else rust
                face([prev[k-1],prev[k],row[k],row[k-1]],gilt if k==14 else mat)
        prev = row
# Bed the fabric on timber at the two gables and close the daylight at the ridge.
for side in (-1,1):
    first = len(bm.verts)
    block(side*2.61,.28,2.48,.185,3.17,.168,umber)
    for v in list(bm.verts)[first:]:
        v.co.z += .226*(v.co.y+1.26)
block(0,1.58,3.105,5.42,.25,.26,umber)
block(0,-1.18,2.51,5.43,.14,.15,oak)
finish("Five sails")

# A carved loaf swinging on two brass links.
for x in (-2.32,-1.87):
    block(x,-1.14,2.38,.028,.028,.58,umber,.005)
oval(-2.1,-1.14,1.72,.45,.063,.256,umber)
oval(-2.1,-1.19,1.72,.406,.04,.216,oak)
oval(-2.1,-1.23,1.72,.287,.067,.133,gilt)
for x in (-2.21,-2.1,-1.99):
    oval(x,-1.294,1.767,.014,.011,.062,umber,-.48)

for bunch in range(5):
    x = -1.47+.228*bunch
    z = rng.uniform(2.29,2.46)
    block(x,.86,2.86,.022,.022,2.86-z,umber,.005)
    for k in range(12):
        a = rng.uniform(-.55,.55)
        oval(x+a*.16,.86+rng.uniform(-.062,.062),z-rng.uniform(.07,.275),
             .037,.023,.126,leaf if k%2 else sage,a)
        if bunch%2:
            oval(x+a*.22,.79,z-rng.uniform(.21,.37),.032,.03,.064,berry,a)
    oval(x,.86,z,.07,.058,.035,linen)
finish("Bread and drying herbs")

# Two slatted boxes flank the serving space.
for side,fruit in [(-1,orange),(1,apple)]:
    x = side*2.04
    for k in range(6):
        for dy in (-.28,.28):
            block(x,.18+dy,.24+.115*k,.67,.04,.094,oak if k%2 else umber)
        for dx in (-.315,.315):
            block(x+dx,.18,.24+.115*k,.04,.51,.094,oak)
    for dx in (-.27,.27):
        for dy in (-.22,.22):
            block(x+dx,.18+dy,.83,.055,.055,.67,oak)
    block(x,.18,.72,.58,.5,.065,umber)
    for layer in range(2):
        for i in range(4-layer):
            for j in range(3-layer):
                u = x+(i-1.5+.5*layer)*.147
                v = .18+(j-1+.5*layer)*.153
                h = .805+layer*.118+rng.uniform(-.016,.016)
                oval(u,v,h,.078,.078,.079,fruit)
                if layer:
                    oval(u+.022,v,h+.078,.044,.019,.013,leaf,.46)
finish("Fruit crates")
bpy.ops.export_scene.gltf(filepath=str(out/"ridge_shop.glb"),export_format="GLB",
                          export_animations=False)

# Second export in island coordinates relative to the bend (35, 13, 41).
# Each point gives X, Z and the cap height. Use a plain closed collision
# strip so the player slides past the uneven joints between individual rocks.
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete()
rim = [(34.6,40.9,13.48),(37,41.05,13.58),(39,41.26,13.83),
       (40.6,41.93,14.05),(41.85,43.1,14.37),(42.82,44.8,14.62),
       (43.31,46.5,14.86),(43.42,48.4,15.24)]


def spans():
    for a,b in zip(rim,rim[1:]):
        dx,dz = b[0]-a[0],b[1]-a[1]
        length = hypot(dx,dz)
        yield a,b,length,dx/length,dz/length


def lay(a,b,length,tx,tz,brick):
    first = len(bm.verts)
    block(*brick)
    bm.verts.ensure_lookup_table()
    for v in list(bm.verts)[first:]:
        u,t,h = v.co
        v.co = (a[0]-35+u*tx+t*tz,41-a[1]-u*tz+t*tx,
                a[2]-13+h+(b[2]-a[2])*u/length)


def course(a,b,length,tx,tz,layer):
    start = 0
    while start < length:
        width = rng.uniform(.43,.72)
        if length-start < width+.3:
            width = length-start
        mid = start+width/2
        cap = layer == 0
        depth = .53 if cap else rng.uniform(.406,.48)
        mat = rng.choice(stone[:3] if cap else stone[2:])
        # Bend each brick into the course and pitch its top with the path.
        # Lap the ends at changes of direction to close the outside joints.
        left = .07 if start == 0 else .006
        right = .07 if start+width >= length-.001 else .006
        mid += (right-left)/2
        lay(a,b,length,tx,tz,(mid,0,-.2*layer,width+left+right,depth,.217,mat,.043))
        start += width


for span in spans():
    for layer in range(13):
        course(*span,layer)
finish("Salt weathered parapet")
for a,b,length,tx,tz in spans():
    lay(a,b,length,tx,tz,(length/2,0,0,length+.1,.46,1.94,oak))
finish("Parapet-colonly")
bpy.ops.export_scene.gltf(filepath=str(out/"ridge_wall.glb"),export_format="GLB",
                          export_animations=False)
