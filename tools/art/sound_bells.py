"""Blender 4.4: blender -b -P tools/art/sound_bells.py

One metre reference bell, axis X, crown pivot at zero. The stationary
bearing blocks and suspended iron tongue have their own origins.
"""
from pathlib import Path
from math import cos, pi, sin
import bpy
from mathutils import Vector, noise

OUT = Path(__file__).resolve().parents[2] / 'assets/placeholder/belfry'
bpy.ops.wm.read_factory_settings(use_empty=True)
noise.seed_set(113)


def material(name, color, metal, rough):
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    mat.diffuse_color=(*color,1)
    bsdf=mat.node_tree.nodes.get('Principled BSDF')
    bsdf.inputs['Metallic'].default_value=metal
    bsdf.inputs['Roughness'].default_value=rough
    bsdf.inputs['Base Color'].default_value=(*color,1)
    return mat


bronze=material('Sea bronze',(1,1,1),.36,.52)
gold=material('Worn gilding',(.72,.392,.088),.49,.37)
ink=material('Chased lines',(.074,.038,.025),.18,.6)
iron=material('Black iron',(.073,.058,.06),.34,.49)
oak=material('Oiled oak',(.236,.09,.036),0,.81)
interior=material('Inside cast',(.121,.064,.039),.21,.66)


def block(xyz,dims,mat,bevel=.009):
    bpy.ops.mesh.primitive_cube_add(size=1,location=xyz)
    ob=bpy.context.object
    ob.scale=dims
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    mod=ob.modifiers.new('Planed edges','BEVEL')
    mod.width=bevel
    mod.segments=2
    bpy.ops.object.modifier_apply(modifier=mod.name)
    ob.data.materials.append(mat)


def pin(xyz,r,h,mat,axis='X',sides=16):
    rotation={'X':(0,pi/2,0),'Y':(pi/2,0,0),'Z':(0,0,0)}[axis]
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides,radius=r,depth=h,
                                      location=xyz,rotation=rotation)
    bpy.context.object.data.materials.append(mat)


def finish(name):
    bpy.ops.object.select_all(action='SELECT')
    bpy.context.view_layer.objects.active=bpy.context.scene.objects[0]
    bpy.ops.object.join()
    obj=bpy.context.object
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    obj.name=name
    obj.data.name=name
    mesh=obj.data
    attr=mesh.color_attributes.new(name='Tint',type='FLOAT_COLOR',domain='CORNER')
    for face in mesh.polygons:
        is_cast=mesh.materials[face.material_index]==bronze
        for i in face.loop_indices:
            tint=Vector((1,1,1))
            if is_cast:
                v=mesh.vertices[mesh.loops[i].vertex_index].co
                n=noise.noise_vector(v*6).x
                streak=noise.noise_vector(Vector((v.x*29,v.y*29,v.z*5))).y
                edge=max(0,1-abs(v.z+.584)*15)
                amount=min(.93,max(0,.16+n*.75+streak*.44+edge*.33))
                tint=Vector((.426,.203,.075)).lerp(Vector((.058,.255,.217)),amount)
            attr.data[i].color=(*tint,1)
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+'.glb')),export_animations=False,
                              export_vertex_color='ACTIVE',export_format='GLB')
    bpy.ops.object.delete()


def spin(profile,mat,n=72):
    # Outside rings run down from the shoulder, then up the inside.
    verts=[]
    faces=[]
    for j,(r,z) in enumerate(profile):
        for i in range(n):
            theta=i*2*pi/n
            verts.append((r*cos(theta),r*sin(theta),z))
            if j:
                a=(j-1)*n+i
                b=(j-1)*n+(i+1)%n
                faces.append((a,a+n,b+n,b))
    mesh=bpy.data.meshes.new('Cast')
    mesh.from_pydata(verts,[],faces)
    for poly in mesh.polygons:
        poly.use_smooth=True
    mesh.materials.append(mat)
    obj=bpy.data.objects.new('Turned',mesh)
    bpy.context.collection.objects.link(obj)


def band(z,r,b,mat):
    spin([(r+b*cos(i*pi/6),z-b*sin(i*pi/6)) for i in range(13)],mat)


def star(theta):
    # Raised compass lights between the moulding wires.
    points=[(.232*cos(theta),.232*sin(theta),-.477)]
    for i in range(16):
        t=i*pi/8
        s=1 if i%4==0 else .55 if i%2==0 else .23
        a=theta+s*.244*cos(t)
        z=-.477+s*.081*sin(t)
        r=.213-(z+.477)*.192
        points.append((r*cos(a),r*sin(a),z))
    mesh=bpy.data.meshes.new('Light')
    mesh.from_pydata(points,[],[(0,1+i,1+(i+1)%16) for i in range(16)])
    mesh.materials.append(gold)
    obj=bpy.data.objects.new('Star',mesh)
    bpy.context.collection.objects.link(obj)


outside=[(.004,-.168),(.107,-.168),(.148,-.178),(.173,-.197),(.186,-.22),
         (.19,-.25),(.194,-.296),(.196,-.332),(.199,-.363),(.204,-.403),
         (.211,-.451),(.218,-.492),(.227,-.536),(.238,-.581),(.253,-.63),
         (.267,-.668),(.285,-.705),(.31,-.744),(.342,-.78),(.383,-.813),
         (.425,-.837),(.434,-.846),(.437,-.863),(.429,-.876),(.396,-.876)]
spin(outside,bronze)
spin([outside[-1],(.37,-.869),(.333,-.841),(.289,-.798),(.257,-.754),
      (.228,-.704),(.202,-.642),(.18,-.57),(.157,-.43),(.144,-.258),
      (.105,-.229),(.004,-.229)],interior)
for z,r,b,mat in [(-.235,.188,.011,gold),(-.264,.19,.005,ink),(-.32,.195,.005,ink),
                  (-.354,.198,.01,gold),(-.375,.2,.004,gold),(-.574,.237,.006,ink),
                  (-.596,.242,.009,gold),(-.617,.25,.004,gold),(-.753,.318,.008,ink),
                  (-.777,.34,.009,gold),(-.855,.433,.009,gold)]:
    band(z,r,b,mat)
for i in range(8):
    star(i*pi/4)
for i in range(24):
    t=i*pi/12
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=.011,
        location=(.193*cos(t),.193*sin(t),-.291))
    bpy.context.object.data.materials.append(gold)
pin((0,0,-.149),.086,.074,iron,'Z')
pin((0,0,-.17),.115,.022,gold,'Z')
block((0,0,-.082),(.462,.139,.102),oak)
pin((0,0,0),.044,.655,iron)
for s in [-1,1]:
    block((s*.164,0,-.06),(.046,.152,.157),iron)
    pin((s*.164,0,-.078),.016,.164,gold,'Y',8)
    pin((s*.329,0,0),.053,.019,gold)
finish('chime')

pin((0,0,-.271),.018,.556,iron,'Z')
pin((0,0,0),.042,.114,iron)
bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=16,radius=.067,location=(0,0,-.523))
bpy.context.object.data.materials.append(iron)
pin((0,0,-.629),.021,.14,iron,'Z')
pin((0,0,-.699),.037,.025,gold,'Z')
finish('tongue')

for s in [-1,1]:
    block((s*.272,0,.085),(.073,.344,.321),iron,.016)
    pin((s*.272,0,0),.08,.088,iron)
    pin((s*.272,0,0),.066,.092,gold)
    for z in [.052,.18]:
        pin((s*.272,0,z),.021,.368,gold,'Y',8)
block((0,0,.237),(.648,.322,.08),oak)
finish('bearings')
