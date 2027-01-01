"""Bristleback, Blender 4.4 --background --python tools/foes/bristleback/build.py.

An impatient little bulldozer. Stamps its alternating feet in travelling waves,
dips its nose, pulls the claws under cover and bowls forwards. Each claw bears
weight on the first half of its stride, alternating sides. The crest trails the
shell. In the roll only the shell should touch the floor.
"""
from pathlib import Path
from math import pi, sin, cos, radians, tau
import bpy
import numpy as np
from mathutils import Matrix, Vector

root = Path(__file__).resolve().parents[3]
dest = root / 'assets/third_party/tripo/bristleback'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(root / 'reports/decoder/bristleback.glb'))
mesh, = [obj for obj in bpy.context.scene.objects if obj.type == 'MESH']
mesh.name = 'Indigo'
# Level the feet and turn the scan to face Godot -Z.
mesh.data.transform(Matrix.Scale(.80, 4) @ Matrix.Rotation(radians(12), 4, 'X')
                    @ Matrix.Rotation(radians(45), 4, 'Z') @ mesh.matrix_world)
mesh.matrix_world = Matrix.Identity(4)
verts = mesh.data.vertices
for v in verts:
    v.co.z += .18 * v.co.x
ground = min(v.co.z for v in verts)
for v in verts:
    v.co.z -= ground
    v.co.x += .03

bpy.ops.object.armature_add(enter_editmode=True)
rig = bpy.context.object
rig.name = 'Bristleback'
bones = rig.data.edit_bones
bones.remove(bones[0])
def bone(name, xyz, parent='Shell'):
    b = bones.new(name)
    b.head = xyz
    b.tail = Vector(xyz) + Vector((0, .065, 0))
    if parent:
        b.parent = bones[parent]
    mesh.vertex_groups.new(name=name)

bone('Axle', (0, 0, .28), None)
bone('Shell', (0, 0, .28), 'Axle')
bone('Kelp', (0, 0, .49))
bone('Fold', (0,0,.24))
bone('Head', (0, .14, .30))
bone('Tail', (0, -.14, .30))
feet = {}
for s, offsets in ((1, [-.45, -.28, -.13, .01, .14, .27]),
                   (-1, [-.24, -.02, .13, .26, .36])):
    for i, y in enumerate(offsets):
        name = ('R' if s > 0 else 'L') + str(i)
        feet[name] = (s, i, y)
        bone(name, (.15*s, y*.83, .22))
bpy.ops.object.mode_set(mode='OBJECT')
mesh.parent = rig
mesh.modifiers.new('Plates', 'ARMATURE').object = rig

def ease(t):
    t = max(0, min(1, t))
    return t*t*(3-2*t)

# Keep each claw together across texture seams. Nearest-bone weighting alone
# splits the hooked tips between adjacent legs during the stride.
point = [tuple(v.co) for v in verts]
near = {p: set() for p in point if p[2] < .179}
for edge in mesh.data.edges:
    a, b = [point[i] for i in edge.vertices]
    if a in near and b in near:
        near[a].add(b)
        near[b].add(a)
owner = {}
while near:
    stack = [next(iter(near))]
    island = []
    while stack:
        p = stack.pop()
        if p in near:
            island.append(p)
            stack.extend(near.pop(p))
    x, y, z = min(island, key=lambda p:p[2])
    if z < .14 and abs(x) > .08:
        name = min(feet, key=lambda k: abs(feet[k][2]-y) + (feet[k][0]*x < 0))
        owner.update(dict.fromkeys(island, name))

# Use the paint on the original shell to distinguish rigid contacts from kelp
# and folded legs. UV seams share a position, but may sample different paint.
texture = next(n.image for n in mesh.active_material.node_tree.nodes if n.type == 'TEX_IMAGE')
w, h = texture.size
pixels = np.empty(w*h*4, dtype=np.float32)
texture.pixels.foreach_get(pixels)
pixels = pixels.reshape((h,w,4))
shell = set()
foliage, orange = set(), set()
for loop, data in zip(mesh.data.loops, mesh.data.uv_layers.active.data):
    r, g, b, _ = pixels[int(data.uv.y*h)%h, int(data.uv.x*w)%w]
    if b > r and b > g*.78:
        shell.add(loop.vertex_index)
    if g > b*1.6 and g > r*.48 and point[loop.vertex_index][2] > .29:
        foliage.add(point[loop.vertex_index])
    if r > b*1.65 and r > g*1.8 and point[loop.vertex_index][2] < .4:
        orange.add(point[loop.vertex_index])
# Soften boundaries to keep the bases of each leaf connected to the crest.
adj = {p:set() for p in point}
for edge in mesh.data.edges:
    a,b = [point[i] for i in edge.vertices]
    adj[a].add(b)
    adj[b].add(a)
def soften(mask):
    weights = {p:float(p in mask) for p in adj}
    for _ in range(2):
        weights = {p:(weights[p]+sum(weights[q] for q in n)/max(len(n),1))*.5
                   for p,n in adj.items()}
    return weights
fronds = soften(foliage)
claws = soften(orange)


contacts = {k: [] for k in feet}
for v in verts:
    x, y, z = v.co
    foot = min(feet, key=lambda k: abs(feet[k][2]-y) + (feet[k][0]*x < 0))
    foot = owner.get(point[v.index], foot)
    leg = ease((.195-z)/.08) * ease((abs(x)-.04)/.055)
    if leg > .5:
        contacts[foot].append(v)
    crest = fronds[point[v.index]] * (1-leg)
    folded = ease(claws[point[v.index]]*1.4) * (1-crest-leg)
    end = ease((abs(y)-.095)/.15) * (1-crest-leg-folded)
    for group, weight in [(foot,leg), ('Fold',folded), ('Kelp',crest), ('Head' if y>0 else 'Tail',end),
                          ('Shell',1-leg-crest-end-folded)]:
        if weight > 0:
            mesh.vertex_groups[group].add([v.index], weight, 'REPLACE')
for name, points in contacts.items():
    if points:
        low = min(v.co.z for v in points)
        for v in points:
            v.co.z -= low*ease((.17-v.co.z)/.075)
        print(name, len(points), low)

scene = bpy.context.scene
scene.render.fps = 60
rig.animation_data_create()
def key(name, loc=(0,0,0), rot=(0,0,0), scale=(1,1,1)):
    b = rig.pose.bones[name]
    b.rotation_mode = 'XYZ'
    b.location, b.rotation_euler, b.scale = loc, rot, scale
    for prop in ('location','rotation_euler','scale'):
        b.keyframe_insert(data_path=prop,frame=f)


def overturn(frame):
    # Sideways through half a turn, then rock on the shell as the claws
    # bicycle for purchase. The crest folds out of the way before contact.
    flight = min(frame/22, 1)
    settle = max(0, frame-22)
    rock = .24*cos(settle*.38)*max(0, 1-settle/24)**2
    bank = (pi+.24)*flight if frame < 22 else pi+rock
    crest = ease((frame-7)/13)
    collapse = ease((frame-42)/10)
    scale = 1-.965*collapse
    key('Axle', rot=(0,bank,0), scale=(scale,)*3)
    key('Shell', rot=(.14*sin(pi*flight),0,.12*flight),
        scale=(1,1,1-.30*collapse))
    key('Kelp', (0,-.035*crest,-.116*crest), (.55*crest,0,0),
        (1-.38*crest,1-.55*crest,1-.44*crest))
    key('Fold')
    key('Head', rot=(.17*sin(pi*flight)-.08*crest,0,0))
    key('Tail', rot=(-.23*sin(pi*flight),0,0))
    for name,(side,index,_) in feet.items():
        pulse = ease((frame-7-index)/10)*(1-ease((frame-33-index)/10))
        kick = side*sin(.38*frame+index*1.6)*pulse
        key(name, (0,.034*kick,.025*pulse),
            (.215*kick,side*(.21*kick-.16*pulse+.36*collapse),0))


for clip, frames in [('Idle',100),('Scuttle',14),('Tuck',39),('Roll',18),
                     ('Unfold',33),('Flinch',19),('Break',52)]:
    action = bpy.data.actions.new(clip)
    action.use_fake_user = True
    rig.animation_data.action = action
    for f in range(frames+1):
        if clip == 'Break':
            overturn(f)
            continue
        t = f/frames
        a = t*tau
        walking = clip == 'Scuttle'
        hit = clip == 'Flinch'
        recoil = sin(pi*t**.72)**2 if hit else 0
        curl = {'Tuck':ease((t-.3)/.68), 'Roll':1, 'Unfold':1-ease(t/.74)}.get(clip,0)
        brace = sin(pi*min(t/.55,1))**2 if clip=='Tuck' else 0
        bob = .009*sin(a*2) if walking else .006*sin(a) if clip=='Idle' else 0
        key('Axle',(0,0,.09*recoil),(-a if clip=='Roll' else 0,0,0))
        key('Shell',(0,.024*curl,bob-.046*brace+.008*curl),
            (.24*recoil-.14*brace,.06*sin(a) if walking else .11*recoil,0),
            (1-.13*curl,1+.012*curl,1-.12*curl))
        key('Fold',(0,0,.045*curl),scale=(1-.58*curl,)*3)
        key('Head',(0,-.076*curl,-.049*curl),rot=(-1.98*curl+.1*recoil+.038*sin(a)*(1-curl),0,0))
        key('Tail',(0,.072*curl,-.045*curl),rot=(1.63*curl-.12*brace,0,0))
        key('Kelp',(0,-.04*curl,-.112*curl),rot=(.32*curl+.12*sin(a-.6)*(1-curl)+.3*recoil,0,0),
            scale=(1-.39*curl,1-.57*curl,1-.42*curl))
        for name,(s,i,y) in feet.items():
            phase = (t+i*.39+.5*(s==1))%1
            lift = max(0,-sin(tau*phase))**2 if walking else 0
            stride = (.25-phase if phase<.5 else ease((phase-.5)*2)-phase+.25)
            key(name,(-s*.105*curl, .268*stride if walking else -y*.6*curl,
                      .046*lift+.135*curl-bob+.046*brace+(.15*s*.06*sin(a) if walking else 0)),
                (0,s*(1.22*curl-.13*lift),0), (1-.60*curl,)*3)
    # The folded shell is not perfectly spherical. Measure the actual skin and
    # bake axle travel to follow it instead of rotating above a fixed shadow.
    if clip in ('Roll','Unfold','Tuck','Break'):
        heights = []
        deps = bpy.context.evaluated_depsgraph_get()
        for f in range(frames+1):
            scene.frame_set(f)
            skin = mesh.evaluated_get(deps).data
            low = min(v.co.z for v in skin.vertices)
            contact = min(skin.vertices[i].co.z for i in shell)
            heights.append(-contact if clip == 'Roll' else -low)
        for f, h in enumerate(heights):
            scene.frame_set(f)
            prev = heights[f-1] if f else (heights[-2] if clip=='Roll' else h)
            after = heights[f+1] if f<frames else (heights[1] if clip=='Roll' else h)
            axle = rig.pose.bones['Axle']
            axle.location.z = .5*h+.25*(prev+after)
            if clip == 'Break':
                # A ballistic arc between measured contacts and one short bounce.
                if f < 22:
                    u = f / 22
                    axle.location.z = max(h, heights[0]*(1-u)+heights[22]*u+1.04*u*(1-u))
                else:
                    u = min((f-22)/7, 1)
                    axle.location.z = h+.15*u*(1-u)
            axle.keyframe_insert(data_path='location',frame=f)
        print(clip, [round(h,3) for h in heights])
    rig.animation_data.action = None
bpy.ops.export_scene.gltf(filepath=str(dest/'rigged.glb'),export_format='GLB',
    export_animation_mode='ACTIONS',export_force_sampling=True,export_image_format='AUTO')
