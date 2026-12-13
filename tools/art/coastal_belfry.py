"""Build the sundown tower. Blender 4.4 -b -P tools/art/coastal_belfry.py

World metres. The tower front is -Y in Blender, +Z in Godot. Bell bearings,
moving parts, the ship relief, sound and collisions stay in bell_tower.tscn.
"""
from pathlib import Path
from math import pi, sin, cos, sqrt
from random import Random
import bpy
import bmesh
import numpy as np
from mathutils import Vector

OUT = Path(__file__).resolve().parents[2] / 'assets/placeholder/belfry'
rng = Random(763)
bpy.ops.wm.read_factory_settings(use_empty=True)


def painted_wash():
    """Tileable brushwork. Pigment pools in the fibre and breaks over the ridges."""
    n=512
    r=np.random.default_rng(278)
    y,x=np.mgrid[:n,:n]/n

    def wash(nx,ny,u=x,v=y):
        field=r.normal(size=(ny,nx))
        a,b=u*nx,v*ny
        i,j=np.floor(a).astype(int),np.floor(b).astype(int)
        tx,ty=a-i,b-j
        tx=tx*tx*(3-2*tx)
        ty=ty*ty*(3-2*ty)
        def row(k):
            return (1-tx)*field[k%ny,i%nx]+tx*field[k%ny,(i+1)%nx]
        return (1-ty)*row(j)+ty*row(j+1)

    def ramp(value,edge,spread):
        t=np.clip((value-edge)/spread,0,1)
        return (t*t*(3-2*t))[:,:,None]

    def mix(a,b,t):
        return a*(1-t)+np.array(b)*t

    def tone(rgb,weight):
        return np.array(rgb)*weight[:,:,None]

    # Soft, irregular marks from a flat brush. Repeated coarse-to-fine
    # washes replace an even covering of high frequency noise.
    warp=x+.015*wash(4,3)+.008*wash(9,3)
    cross=y+.024*wash(5,5)
    broad=wash(5,5,warp,cross)
    mid=wash(17,16,warp,cross)
    fleck=wash(38,56,warp,cross)
    fine=wash(88,84,warp,cross)
    chalk=broad*.57+mid*.32+fleck*.19+fine*.09
    grain=wash(37,4,warp,y)
    strokes=wash(93,8,warp,y)
    scratches=wash(173,13,warp,y)
    fibre=.88+.095*grain+.058*strokes+.041*scratches+.11*wash(8,2,warp,y)
    fibre-=.23*ramp(strokes+.21*grain,1.04,.58)[:,:,0]
    salt=ramp(.84*wash(24,4,warp,y)+.42*grain+.17*strokes+.14*scratches,.46,.74)
    exposed=ramp(wash(64,6,warp,y)+.27*strokes+.19*scratches,1.02,.51)
    palette={}
    for name,base,fade in [('Salt oak',(.352,.157,.076),(.58,.399,.237)),
                           ('Smoked larch',(.165,.075,.052),(.38,.23,.155)),
                           ('Oxidised copper',(.052,.221,.191),(.384,.583,.408))]:
        wood=tone(base,fibre)
        wood=mix(wood,fade,.37*salt+.31*exposed)
        palette[name]=mix(wood,(.19,.124,.118),.29*ramp(chalk,.5,.44))
    # Oxidised browns sit in the cooler shadows. Rounded patches of
    # warm mineral crust follow mortar joints and the edges of tiles.
    dust=ramp(chalk+.21*fleck+.18*fine,.72,.29)
    for name,base,fade in [('Coast granite',(.293,.246,.196),(.584,.518,.381)),
                           ('Sundown clay',(.558,.149,.053),(.863,.341,.14))]:
        pigment=tone(base,.97+.258*chalk+.057*fleck+.024*fine)
        pigment=mix(pigment,fade,.29*dust+.095*ramp(mid,.06,.25))
        pigment=mix(pigment,(.164,.101,.08),.34*ramp(-chalk,.36,.45))
        palette[name]=pigment
    lichen=wash(7,10,warp,cross)+.38*mid+.28*fleck+.21*fine
    moss=tone((.205,.269,.078),.91+.17*mid+.18*fine)
    moss=mix(moss,(.501,.511,.168),.71*ramp(fleck+.48*fine,.32,.36))
    # Use only in damp courses or directly below a tile lap.
    for key,name in [('Coast granite','Damp granite'),('Sundown clay','Lichen clay')]:
        threshold=.36 if name=='Damp granite' else .87
        crust=mix(palette[key],(.398,.381,.202),.49*ramp(lichen,threshold-.11,.28))
        palette[name]=mix(crust,moss,.87*ramp(lichen,threshold+.05,.31))
    return palette


palette=painted_wash()


def paint(name, rgb, metal=0, rough=.8):
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    mat.diffuse_color=(*rgb,1)
    bsdf=mat.node_tree.nodes.get('Principled BSDF')
    bsdf.inputs['Metallic'].default_value=metal
    bsdf.inputs['Roughness'].default_value=rough
    bsdf.inputs['Base Color'].default_value=(*rgb,1)
    if name in palette:
        pixels=palette[name]
        n=len(pixels)
        image=bpy.data.images.new(name+' grain',width=n,height=n)
        rgba=np.concatenate((pixels,np.ones((n,n,1))),axis=2)
        image.pixels.foreach_set(np.clip(rgba,0,1).astype(np.float32).ravel())
        image.update()
        image.pack()
        texture=mat.node_tree.nodes.new('ShaderNodeTexImage')
        texture.image=image
        mat.node_tree.links.new(texture.outputs[0],bsdf.inputs['Base Color'])
    return mat


oak=paint('Salt oak',(.329,.144,.062))
smoke=paint('Smoked larch',(.148,.059,.033))
cream=paint('Sunbleached',(.776,.53,.256))
gold=paint('Brushed brass',(.83,.437,.073),.51,.32)
iron=paint('Dark iron',(.064,.049,.051),.36,.51)
teal=paint('Oxidised copper',(.049,.217,.20),.22,.51)
rope=paint('Flax',(.616,.379,.16))
red=paint('Worsted',(.494,.039,.017))
dry=paint('Coast granite',(.27,.25,.21))
damp=paint('Damp granite',(.196,.204,.133))
clay=paint('Sundown clay',(.513,.13,.043))
tile_moss=paint('Lichen clay',(.412,.159,.084))
axis_x=Vector((1,0,0))
axis_y=Vector((0,1,0))
up=Vector((0,0,1))
verts=[]
faces=[]
mats=[]
uvs=[]


def loop(points,coords):
    indices=[]
    for v,uv in zip(points,coords):
        indices.append(len(verts))
        verts.append(tuple(v))
        uvs.append(uv)
    return indices


def face(ring,mat):
    faces.append(tuple(ring))
    mats.append(mat)


def join(a,b,mat):
    for i in range(len(a)):
        face([a[i-1],a[i],b[i],b[i-1]],mat)


def frame(a,b,normal=None):
    a,b=Vector(a),Vector(b)
    direction=(b-a).normalized()
    if normal is None:
        normal=axis_x if abs(direction.z)>.998 else up
    x=direction.cross(normal).normalized()
    y=direction.cross(x).normalized()
    return a,b,x,y


def spar(a,b,w,d,mat,bevel=.012,normal=None):
    # Section corners clipped, arrises picked up in the sunset.
    a,b,x,y=frame(a,b,normal)
    m=min(bevel,w*.28,d*.28)
    h,k=w/2,d/2
    section=[(-h,-k+m),(-h+m,-k),(h-m,-k),(h,-k+m),(h,k-m),(h-m,k),(-h+m,k),(-h,k-m)]
    u,v=rng.random(),rng.random()
    rings=[]
    for p in (a,b):
        ring=loop((p+x*i+y*j for i,j in section),[(u+i+j,v+(p-a).length/2.5) for i,j in section])
        rings.append(ring)
    face(rings[0][::-1],mat)
    join(*rings,mat)
    face(rings[1],mat)


def rod(a,b,r,mat,sides=10,r2=None):
    a,b,x,y=frame(a,b)
    rays=[x*cos(i*2*pi/sides)+y*sin(i*2*pi/sides) for i in range(sides)]
    bot=loop([a+r*d for d in rays],[(0,0)]*sides)
    top=loop([b+(r2 or r)*d for d in rays],[(0,1)]*sides)
    join(bot,top,mat)
    face(bot[::-1],mat)
    face(top,mat)


def plank(outline,offset,mat):
    n=len(outline)
    uv=(rng.random(),rng.random()) if mat in (clay,tile_moss) else (0,0)
    a=loop(outline,[uv]*n)
    b=loop([Vector(p)+Vector(offset) for p in outline],[uv]*n)
    join(a,b,mat)
    face(a[::-1],mat)
    face(b,mat)


def flush(name):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    slots=list(dict.fromkeys(mats))
    for mat in slots:
        mesh.materials.append(mat)
    uv=mesh.uv_layers.new()
    # Project the wet courses in continuous metres across their seams.
    # Strip the tiles in the direction of runoff, staggering the strokes.
    for poly,mat in zip(mesh.polygons,mats):
        for i in poly.loop_indices:
            vi=mesh.loops[i].vertex_index
            x,y,z=verts[vi]
            coords=uvs[vi]
            if mat in (dry,damp):
                n=poly.normal
                if abs(n.z)>.7:
                    coords=(x*.76,y*.76)
                elif abs(n.y)>.7:
                    coords=(x*.53+z*.197,z*.77)
                else:
                    coords=(y*.53-z*.159,z*.77)
            if mat in (clay,tile_moss):
                coords=(y*.67+coords[0],x*.74-z*.18+coords[1])
            uv.data[i].uv=coords
    for f,material in zip(mesh.polygons,mats):
        f.material_index=slots.index(material)
    bm=bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    verts.clear()
    faces.clear()
    mats.clear()
    uvs.clear()


def stone(x,y,z,w,d,h,mat):
    radius=.043
    outline=[(-w/2+radius,-d/2),(w/2-radius,-d/2),(w/2,-d/2+radius),(w/2,d/2-radius),
             (w/2-radius,d/2),(-w/2+radius,d/2),(-w/2,d/2-radius),(-w/2,-d/2+radius)]
    last=None
    for dz,trim in [(0,.021),(.026,0),(h-.026,0),(h,.024)]:
        points=[(x+a*(1-2*trim/w)+rng.uniform(-.008,.008),
                 y+b*(1-2*trim/d)+rng.uniform(-.008,.008),z+dz) for a,b in outline]
        ring=loop(points,[(0,0)]*8)
        if last:
            join(last,ring,mat)
        else:
            face(ring[::-1],mat)
        last=ring
    face(last,mat)


# Mortar core, five keyed masonry courses and a level flagstone floor.
spar((0,0,-.95),(0,0,.216),2.887,2.887,damp)
for row in range(5):
    for sign in (-1,1):
        for edge in (0,1):
            half=1.5 if edge==row%2 else 1.11
            cuts=[-half]+[half*(i/2-1)+rng.uniform(-.114,.114) for i in (1,2,3)]+[half]
            for a,b in zip(cuts,cuts[1:]):
                mid=(a+b)/2
                length=b-a-.01
                pos=sign*(1.31+rng.uniform(-.013,.007))
                coords=(mid,pos,length,.379) if edge else (pos,mid,.379,length)
                x,y,w,d=coords
                stone(x,y,-.95+.20*row,w,d,.196,damp if row in (1,2,4) else dry)
for i in range(5):
    for j in range(5):
        stone((i-2)*.6,(j-2)*.6,.049,.597,.597,.201,damp if i in (0,4) or j==4 else dry)
flush('Stone footing')


def knee(post,into,tangent,z,reach,rise,width,depth):
    # Curved hanging knees carry the upper frame on both axes.
    previous=None
    for i in range(13):
        t=i*pi/24
        centre=post+into*(.101+reach*(1-cos(t)))+up*(z+rise*sin(t))
        radial=into*cos(t)-up*sin(t)
        w=width*(.8+.46*cos(2*t)**2)
        section=[(-.5,-.38),(-.39,-.5),(.39,-.5),(.5,-.38),(.5,.38),(.39,.5),(-.39,.5),(-.5,.38)]
        ring=loop([centre+radial*x*w+tangent*y*depth for x,y in section],
                  [(.5+x*w+y*depth,t*.46) for x,y in section])
        if previous:
            join(previous,ring,oak)
        else:
            face(ring[::-1],oak)
        previous=ring
    face(previous,oak)


for sx in (-1,1):
    side=sx*.95
    # Side rails carry the ends of the bronze hinge beam at 6.40.
    for z,d,w,length,mat in [(3.65,.292,.247,.93,smoke),(6.405,.331,.31,1.35,oak),
                              (6.724,.246,.32,1.485,smoke),(6.87,.064,.341,1.504,cream)]:
        spar((side,-length,z),(side,length,z),w,d,mat)
    for sy in (-1,1):
        post=Vector((side,sy*.95,0))
        spar(post+up*.25,post+up*6.73,.32,.32,oak,.026)
        # The back two posts are cut into the bank. Rack the stone plinth
        # up behind the building and keep exposed end grain off the soil.
        if sy>0:
            stone(post.x,post.y,.25,.428,.428,.354,damp)
            stone(post.x,post.y,.603,.421,.421,.311,damp)
            stone(post.x,post.y,.913,.441,.441,.114,dry)
            spar(post+up*1.014,post+up*1.103,.358,.358,iron)
        else:
            stone(post.x,post.y,.25,.416,.416,.266,damp)
        for z,width,depth,mat in [(.534,.379,.105,iron),(.634,.346,.058,smoke),(.92,.336,.088,iron),
                                   (3.394,.348,.09,iron),(3.898,.348,.09,iron),(5.88,.347,.12,iron),
                                   (6.078,.394,.212,smoke),(6.182,.415,.062,cream)]:
            if sy>0 and z<1.0:
                continue
            spar(post+up*(z-depth/2),post+up*(z+depth/2),width,width,mat)
            if mat==iron:
                for ray in (sx*axis_x,sy*axis_y):
                    rod(post+up*z+ray*.152,post+up*z+ray*(width/2+.015),.027,gold,8)
        knee(post,-sx*axis_x,axis_y,5.178,.76,1.143,.199,.204)
        knee(post,-sy*axis_y,axis_x,5.39,.77,.928,.177,.20)
        knee(post,-sx*axis_x,axis_y,2.696,.581,.816,.152,.158)
        # Splayed overhang brackets terminate against the side rail.
        spar(post+up*5.88,post+up*6.338+sy*axis_y*.365,.128,.141,smoke)
    for z,h in [(3.65,.4),(6.385,.304),(6.76,.28)]:
        spar((-1.224,side,z),(1.224,side,z),.3,h,oak)
        for end in (-1,1):
            rod((end*.948,side,z),(end*.948,side+sx*.182,z),.058,iron,10)
            rod((end*.948,side+sx*.173,z),(end*.948,side+sx*.202,z),.031,gold,8)
    spar((-.94,side,6.578),(.94,side,6.578),.222,.13,smoke)
    # Ship relief border front face at -1.11.
    spar((-.761,-1.119,3.65+sx*.156),(.761,-1.119,3.65+sx*.156),.032,.021,gold)
    spar((sx*.755,-1.119,3.492),(sx*.755,-1.119,3.808),.024,.036,gold)
spar((-1.176,0,6.4),(1.176,0,6.4),.3,.3,smoke)
for x in (-.95,.95):
    rod((x,0,6.17),(x,0,6.26),.075,iron)
    rod((x,0,6.144),(x,0,6.18),.046,gold)
flush('Scarfed oak')

# Jib arm, drum and a hand-braided pull. Lead its line down the inside of
# the front post, clear of the smaller bell's full 22 degree excursion.
axle=.45+.82*.33
rod((axle-.017,0,6.25),(.759,0,6.25),.035,iron)
rod((.751,0,6.25),(.751,-.692,6.057),.038,smoke,12,.027)
rod((.751,-.66,6.067),(.751,-.714,6.052),.043,gold)
for level in [5.062,2.248]:
    rod((.749,-.699,level),(.929,-.909,level),.022,iron)
    rod((.751,-.691,level-.041),(.751,-.691,level+.041),.047,iron)
    rod((.751,-.691,level-.013),(.751,-.691,level+.013),.049,gold)
rod((.751,-.691,.907),(.751,-.691,6.069),.019,rope)
for i in range(24):
    z=1.31+.017*i
    radius=.035+.008*sin(i*pi/23)+.007*cos(i*pi/6)
    rod((.751,-.691,z),(.751,-.691,z+.018),radius,
        cream if i in (1,2,7,16,21,22) else red,12)
for end in (1.271,1.749):
    rod((.751,-.691,end-.04),(.751,-.691,end+.04),.041,rope)
for j in range(24):
    t=j*pi/12
    def turn(a):
        return (.751+.041*sin(a),-.691,.883+.055*cos(a))
    rod(turn(t),turn(t+pi/12),.015,rope,6)
flush('Pull')


def roof(x):
    return 8.327-1.161*x+.228*x*x


# Recessed boarded gables, king posts and the star rosettes below the ridge.
for sy in (-1,1):
    for i in range(-6,7):
        x=i*.16
        spar((x,sy*1.045,6.864),(x,sy*1.045,roof(abs(x))-.1),.157,.094,
             teal if i%3 else smoke,.006,axis_y)
    spar((0,sy*1.114,6.81),(0,sy*1.114,8.23),.137,.129,smoke)
    for sx in (-1,1):
        spar((sx*.724,sy*1.127,6.847),(0,sy*1.127,7.57),.094,.12,oak)
    rod((0,sy*1.125,7.348),(0,sy*1.207,7.348),.304,smoke,24)
    rod((0,sy*1.205,7.348),(0,sy*1.231,7.348),.277,gold,24)
    rod((0,sy*1.222,7.348),(0,sy*1.246,7.348),.252,teal,24)
    star=[]
    for i in range(16):
        t=i*pi/8
        r=.236 if i%4==0 else .151 if i%2==0 else .067
        star.append((r*cos(t),sy*1.244,7.348+r*sin(t)))
    plank(star,(0,.024*sy,0),cream)
    rod((0,sy*1.26,7.348),(0,sy*1.31,7.348),.053,gold,10,.031)


# Curved sheathing. The round tails of successive tiles overlap the row
# below. Shift alternate courses by half a shingle.
for sx in (-1,1):
    # A raised wall plate takes every rafter. Its ends finish under the cheeks
    # of the bargeboards, with only a small projection beyond each gable.
    spar((sx*.95,-1.465,7.068),(sx*.95,1.465,7.068),.258,.362,oak)
    for sy in (-1,1):
        spar((sx*.95,sy*1.266,6.76),(sx*.95,sy*1.266,7.215),.281,.318,iron)
        for z in (6.936,7.12):
            rod((sx*1.076,sy*1.266,z),(sx*1.132,sy*1.266,z),.034,gold,8)
        # Tie the plate to the upright, with visible pegged tenons.
        for z in (6.404,6.755):
            rod((sx*1.195,sy*.95,z),(sx*1.242,sy*.95,z),.061,smoke,8)
        rod((sx*.95,sy*1.326,6.405),(sx*.95,sy*1.358,6.405),.07,iron)
        rod((sx*.95,sy*1.349,6.405),(sx*.95,sy*1.376,6.405),.038,gold,8)
    for j in range(8):
        a,b=j*.194,(j+1)*.194
        board=[(sx*x,-1.492,roof(x)+z) for x,z in
               ((a,0),(b,0),(b,-.112),(a,-.112))]
        plank(board,(0,2.984,0),smoke)
        for y in (-1.44,-.95,-.485,0,.485,.95,1.44):
            spar((sx*a,y,roof(a)-.129),(sx*b,y,roof(b)-.129),.116,.108,oak)
        for sy in (-1,1):
            y=sy*1.524
            spar((sx*a,y,roof(a)-.061),(sx*b,y,roof(b)-.061),.147,.198,smoke)
            spar((sx*a,y+sy*.073,roof(a)-.074),(sx*b,y+sy*.073,roof(b)-.074),
                 .028,.047,cream,.004)
            if j%2:
                rod((sx*b,y,roof(b)-.073),(sx*b,y+sy*.102,roof(b)-.073),.039,gold)
    spar((sx*1.492,-1.58,roof(1.492)-.128),(sx*1.492,1.58,roof(1.492)-.128),
         .161,.195,smoke)
    for j in range(8):
        bottom=1.583-j*.2
        cuts=[-1.492]+[i*.2984+.1492*(j%2) for i in range(-5,5)
                       if -1.48<i*.2984+.1492*(j%2)<1.48]+[1.492]
        for y0,y1 in zip(cuts,cuts[1:]):
            mid=(y0+y1)/2
            r=(y1-y0)/2-.002
            toe=bottom+rng.uniform(-.012,.012)
            heel=max(-.007,bottom-.321)
            def corner(x,y):
                return (sx*x,y,roof(x)+.028+.070*(x-heel)/.322)
            outline=[corner(heel,mid-r)]
            for k in range(7):
                t=k*pi/6
                outline.append(corner(toe-.081+.081*sin(t),mid-r*cos(t)))
            outline.append(corner(heel,mid+r))
            plank(outline,(0,0,-.049),tile_moss if (j<2 or j==6) and rng.random()<.71 else clay)
for j in range(13):
    y=j*.244-1.59
    rod((0,y,8.32),(0,y+.253,8.32),.147,clay,12,.12)
for sy in (-1,1):
    rod((0,sy*1.574,8.32),(0,sy*1.663,8.32),.153,teal,16,.126)
    rod((0,sy*1.653,8.32),(0,sy*1.701,8.32),.076,gold)
flush('Scalloped tiles')

# A verdigris sailing vane, its silhouette echoing the relief in the beam.
rod((0,0,8.366),(0,0,8.529),.148,teal,12,.077)
rod((0,0,8.48),(0,0,9.211),.025,iron)
for level,r in [(8.522,.082),(8.733,.051),(9.204,.05)]:
    rod((0,0,level-.035),(0,0,level+.035),r,gold,12,r*.76)
rod((-.57,0,8.663),(.574,0,8.663),.017,gold)
plank([(-.672,-.015,8.663),(-.487,-.015,8.737),(-.487,-.015,8.589)],(0,.03,0),gold)
plank([(.38,-.015,8.663),(.479,-.015,8.747),(.649,-.015,8.747),
       (.559,-.015,8.663),(.649,-.015,8.579),(.479,-.015,8.579)],(0,.03,0),teal)
plank([(-.351,-.025,8.85),(-.211,-.025,8.748),(.208,-.025,8.748),
       (.324,-.025,8.825)],(0,.05,0),teal)
rod((-.341,0,8.851),(.318,0,8.825),.012,gold)
plank([(-.321,-.014,8.847),(0,-.014,9.167),(0,-.014,8.88)],(0,.028,0),gold)
plank([(0,-.014,8.867),(0,-.014,9.141),(.235,-.014,8.821)],(0,.028,0),gold)
flush('Homeward vane')
bpy.ops.export_scene.gltf(filepath=str(OUT/'sundown.glb'),export_animations=False,
                          export_format='GLB')
