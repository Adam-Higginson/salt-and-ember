"""Gull's Rest. Run Blender 4.4 -b -P tools/props/gulls_rest.py from the project root.

Positions are (east, south, height) in metres from the island's rowing marker.
The editable master stays in reports/.blender. Export only our geometry and named sockets.
Existing private props, living plants and gulls are attached at runtime.
"""
from math import cos, sin, exp, pi, tau, sqrt, atan2
from pathlib import Path
import random
import bpy
import bmesh
from mathutils import Vector, noise, Matrix
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/placeholder/bay/gulls_rest.glb"
MASTER = ROOT / "reports/.blender/gulls_rest.blend"
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = random.Random(1154)
rand = rng.uniform
noise.seed_set(1154)


def smooth(a, b, x):
    t = min(1., max(0., (x-a)/(b-a)))
    return t*t*(3-2*t)


def n(x, z, h=0.):
    return noise.noise(Vector((x, z, h)), noise_basis="PERLIN_NEW")


def point(x, z, h):
    return Vector((x, -z, h))


def mark(name, p):
    obj = bpy.data.objects.new(name, None)
    obj.location = point(*p)
    obj.empty_display_type = 'SPHERE'
    obj.empty_display_size = .14
    bpy.context.collection.objects.link(obj)
    return obj


def mesh(name, verts, faces, closed=False, colors=None, shade=True):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    if closed:
        bm = bmesh.new()
        bm.from_mesh(data)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm.to_mesh(data)
        bm.free()
    if colors:
        paint = data.color_attributes.new(name='Pigment', type='FLOAT_COLOR', domain='POINT')
        for dot, color in zip(paint.data, colors):
            dot.color = (*color, 1.)
        data.color_attributes.active_color = paint
    if shade:
        for f in data.polygons:
            f.use_smooth = True
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    return obj


def ground(x, z):
    # The beach curls round a shallow turquoise basin. Keep the wash channel
    # in front of the driftwood clear, and both landing places above water.
    d = 2.46 * exp(-.014*(x+1.3)**2 - .035*(z+2.0)**2)
    h = .84 + d + (.095 + .19*smooth(.2, 2.1, d))*n(.58*x, .58*z)
    lip = 5.33 + 6.19*smooth(-1.96, 2.35, x) + .19*sin(x*2.3)
    coast = min(lip-z, 11.63-sqrt(.84*x*x+z*z)+.28*sin(x+z))
    h -= 4.2*smooth(5.95+.35*sin(z), 7.48+.5*sin(z), x)
    h -= .69*(1-smooth(-.4, 5.2, coast))
    h -= 2.64*(1-smooth(-3.5, .83, coast))
    h = .28+(h-.28)*smooth(1.29, 3.02, sqrt(x*x+(z-9.24)**2))
    h -= .99*smooth(9.57+.67*smooth(0, 3, x), 11.25, z)
    h += .47*exp(-.28*(x-3.8)**2-.44*(z-10.1)**2)
    # Ease the beach into the lee of the western spur. The exposed ledge
    # on the east remains in open water for the lantern's approach.
    bay = sqrt((x+4.76)**2 + ((z-9.61)*1.19)**2) - 3.05 + .029*n(x,z)
    front = 10.87+.43*x-z
    bank = min(bay, front) - .31*max(0.,1.-abs(front-bay)/1.24)**2
    cover = smooth(-8.6,-4.87,x) * (1-smooth(1.34,3.28,x)) * smooth(2.91,5.17,z)
    strand = .188*bank + .022*n(1.3*x,1.3*z) + .086*smooth(.55,3.6,bank)
    strand -= 1.12*smooth(.16,1.9,z-10.6)
    strand += .016*exp(-.52*(x+1.46)**2-1.17*(z-10.72)**2)
    h += (strand-h)*cover
    # A shallow crescent sweeps behind the bar where the twins step ashore.
    inlet = sqrt((x+2.93)**2 + ((z-7.76)*2.52)**2) - 4.34
    taper = smooth(2.27,5.12,z)*(1-smooth(8.59,10.25,z))*smooth(-5.74,-2.54,x)
    beach_height = .143*inlet + .009*n(1.3*x,1.3*z)
    beach_height = max(beach_height, -.108 + .027*x - .046*max(0.,-x)**2)
    h += (min(h,beach_height)-h)*taper
    h += .048*exp(-.43*(x-1.65)**2-.47*(z-9.42)**2)
    # A low dune behind the waterline catches light from the boat.
    h += .235*exp(-.093*(x-.39)**2-.41*(z-5.84)**2)
    dune = smooth(-4.6,-.85,x)*(1-smooth(1.74,3.12,x))*smooth(5.,6.55,z)
    dune *= 1-smooth(8.08,9.25,z-.26*min(x,0))
    h += max(0.,.204+.009*n(x,z)-h)*dune
    # Sweep a single arc between the western ledge and the boat.
    if -8.1 < x < 2.48 and 4.3 < z < 12.2:
        arc = sqrt((x+5.32)**2+((z-8.48)*1.81)**2)-5.01
        limit = 10.53+.43*x-z
        line = min(arc,limit)-.24*max(0.,1.-abs(arc-limit)/1.15)**2
        weight = smooth(-8.1,-5.32,x)*(1-smooth(.61,1.55,x))
        weight *= smooth(4.3,6.35,z)*(1-smooth(10.67,12.2,z))
        flat = .158*line+.004*n(1.4*x,1.4*z)
        flat += .054*exp(-.84*x*x-1.08*(z-8.24)**2)
        flat -= .119*smooth(.24,2.15,-line)
        h += (flat-h)*weight
    # Grade the path up to the bluff without a steep lip at the head of the cove.
    path = (1-smooth(.55,1.64,abs(x)))*smooth(1.23,2.41,z)*(1-smooth(4.24,5.32,z))
    h += (.61*(5.58-z) + .014*n(x,z) - h)*path
    # A flat patch big enough for both twins, including the first stride.
    landing = sqrt((x-.42)**2 + ((z-9.35)*1.17)**2)
    h += (.12-h)*(1-smooth(.41,.79,landing))
    # Carry the walking surface under the steps, turning into the upper bank.
    if 1.3 < x < 6.1 and -1.85 < z < 7.53:
        edge = abs(x-stairs_x(z))
        trail = (1-smooth(.48,1.25,edge))*smooth(-1.85,-.64,z)*(1-smooth(6.47,7.53,z))
        rise = 6.55-z
        tread = .354+.286*rise+.088*sin(.92*rise-2.46)
        h += (tread-h)*trail
    if h < 0:
        edge = sqrt(((x+3.05)*.83)**2+((z-7.63)*1.26)**2)+.32*n(x,z)
        shallow = .74*h/(.74-h) + .052*n(1.7*x,1.7*z)*smooth(0,.52,-h)
        h += (shallow-h)*(1-smooth(3.7,7.36,edge))
        # Reef below the arch. Keep open water through the throat.
        reef = smooth(5.72,7.32,x)*(1-smooth(9.2,11.6,x))*(1-smooth(3.3,6.2,abs(z-3.)))
        h += (max(h,-.48+.094*n(x,z))-h)*reef
    return max(-3.8, h)-5.0*smooth(11.9,14.4,max(abs(x),abs(z)))


def lawn(x, z):
    return smooth(1.19,1.54,ground(x,z)+.42*n(1.24*x,1.24*z))


def beach():
    verts, faces, colors = [], [], []
    for j in range(145):
        for i in range(145):
            x, z = (i-72)*.2, (j-72)*.2
            h = ground(x,z)
            green = lawn(x,z)
            if -3.2<x<2.4 and 3.0<z<6.6:
                # Let the grass thin into the sand on either side of the footpath.
                trail = abs(x-.21*sin(3*z))
                fringe = smooth(.17,.74,trail+.17*n(x,z))*smooth(.48,1.02,h)
                green = max(green,fringe*.84*smooth(0,.53,min(x+3.2,2.4-x,z-3.,6.6-z)))
            sand = (.86,.658,.472)
            turf = (.271,.202,.029)
            colors.append(tuple(a+(b-a)*green for a,b in zip(sand,turf)))
            k = len(verts)
            verts.append(point(x,z,h))
            if i and j:
                faces.append((k-146,k-1,k,k-145))
    mesh('Strand', verts, faces, colors=colors)
    for name,x,z in [('PineFoot',-1.25,-2.5),('LensFoot',1.72,-2.3)]:
        mark(name,(x,z,ground(x,z)))
    fins=mark('Pinnacles',(-8.91,3.33,-.64))
    fins.rotation_euler[1]=.875
    fins.rotation_euler[2]=-.306
    fins.scale=(4.68,3.51,7.98)
    for i,(x,z,w) in enumerate([(-9.6,8.35,3.1),(-8.5,9.2,2.),(-6.4,7.7,2.8),
            (-5.7,7.4,1.85),(-5.31,6.59,1.26),(4.65,13.18,2.34),(6.46,13.28,2.49),
            (10.98,11.65,2.63),(10.5,9.8,2.5),(11.8,5.8,1.86),(5.65,10.3,2.26)]):
        prop=mark('WrackStone%02d'%i,(x,z,-w*(.51 if x>3 else .48)))
        prop.rotation_euler.z=x*4.96 + (4.23 if x>0 else 1.74)
        prop.scale=(w,w*.89,w*.58)
    mark('Landing',(0,9.35,ground(0,9.35)))


def stitch(faces, first, count):
    for i in range(count):
        a = first + i
        b = first + (i+1)%count
        faces.append((a,b,b+count,a+count))


def signed(x, power):
    return (1 if x>0 else -1)*abs(x)**power


def block(verts, faces, x, z, top, w, depth, height, angle, lean=.22, tilt=.1, worn=.1):
    # Split strata, chipped corners and a much wider submerged foot.
    sides = 14
    phase = rand(0,tau)
    for j,(h,scale) in enumerate([(-1,.76),(-.7,1),(-.33,.94),(-.15,.85),(-.055,.67),(0,.41)]):
        k = len(verts)
        for i in range(sides):
            a = i*tau/sides
            s = scale*(1+worn*(sin(5*a+phase)+.54*cos(3*a+.43*j+phase)+rand(-.25,.25)))
            u = signed(cos(a),.68)*s*.5*w
            v = signed(sin(a),.68)*s*.5*depth
            q = u*cos(angle)-v*sin(angle)
            r = v*cos(angle)+u*sin(angle)
            y = top+h*height+tilt*q+.05*r + height*worn*rand(-.43,.43)
            verts.append(point(x+q+h*lean*height,z+r,y))
        if j:
            stitch(faces,k-sides,sides)
        if j in (0,5):
            faces.append(tuple(range(k,k+sides)))


def chalk_step(verts, faces, x, z, top, width, depth, angle, tilt):
    # Each worn nosing follows the bend, with a split corner and a planar top.
    rim = [(-.51,-.29),(-.34,-.48),(.12,-.46),(.4,-.49),(.5,-.34),
           (.51,.03),(.46,.38),(.34,.47),(.11,.48),(.07,.41),
           (.025,.49),(-.26,.47),(-.45,.37),(-.51,.23)]
    phase = rand(0,tau)
    for j,(level,scale) in enumerate([(-.51,.89),(-.31,.97),(-.14,.99),
                                      (-.061,1.),(-.017,.94),(0,.79)]):
        start = len(verts)
        for i,(u,v) in enumerate(rim):
            radius = scale*(1.+.047*sin(phase+i*1.7)+rand(-.015,.015))
            dx,dz = u*width*radius,v*depth*radius
            q = dx*cos(angle)-dz*sin(angle)
            r = dx*sin(angle)+dz*cos(angle)
            y = top+level+tilt*q+rand(-.011,.011)
            verts.append(point(x+q,z+r,y))
        if j:
            stitch(faces,start-len(rim),len(rim))
        if j in (0,5):
            faces.append(tuple(range(start,start+len(rim))))


def stairs_x(z):
    return 3.75-.17*exp(-1.7*(z-4.52)**2)+.72*cos((6.55-z)*.89) - .12*smooth(-.2,-1.8,z)


def western_sill():
    vs,fs=[],[]
    # Broken western sill descending from the gull's lookout into the inlet.
    for x,z,h,w,d in [(-7.19,9.38,1.16,2.23,1.96),(-6.16,9.38,.98,1.91,1.41),
                      (-6.4,10.14,.69,2.03,1.58),(-5.65,10.14,.37,1.15,1.36),
                      (-5.13,10.41,.19,.84,.74),(-7.63,9.84,.78,1.74,1.48)]:
        block(vs,fs,x,z,h,w,d,h+1.6,rand(-.68,.19),.06,.17,.089)
    # A worn cap with one level patch for the feet, broken along its outer edge.
    block(vs,fs,-6.89,9.56,1.31,1.76,1.42,1.85,-.26,.18,.13,.086)
    block(vs,fs,-7.88,10.19,.55,1.22,1.19,1.98,-.36,.08,.16,.093)
    block(vs,fs,-6.65,9.93,.86,1.45,1.18,2.19,-.22,.16,.19,.11)
    for p in vs:
        p.z = min(p.z,1.27 + .09*smooth(.27,.7,sqrt((p.x+6.9)**2+(p.y+9.56)**2)))
        if p.z < -.52:
            p.z += 4.8*(p.z+.52)
    mesh('WesternSill',vs,fs,True)


def rocks():
    vs,fs=[],[]
    for x,z,h,w,d in [(-8.98,5.6,1.5,3.4,3.7),(-6.93,4.7,1.71,3.6,3.6),
            (-5.13,3.93,2.07,3.45,3.6),(-3.65,3.54,1.61,2.98,2.72),
            (-9.64,7.31,1.04,2.6,2.8),(-11.04,3.18,2.42,2.73,3.8),
            (-10.7,-1.12,2.2,3.7,3.1),(5.96,3.65,2.17,1.94,3.6),
            (6.07,6.43,.89,2.39,3.2),(6.56,8.66,.52,2.38,3.55),
            (11.01,7.85,.83,2.45,3.08),(10.92,9.84,.59,2.46,2.3),
            (6.59,10.72,.58,2.64,3.38),(5.89,11.98,.88,2.54,2.29)]:
        block(vs,fs,x,z,h,w,d,h+.95,rand(-.58,.38),.33,.25)
    # Split shelves along the foot of the hill leave a sandy walk up the middle.
    shelf_state = rng.getstate()
    for x,z,h,w,d in [(-5.24,4.41,1.87,3.48,2.39),(-3.35,4.01,1.48,2.74,2.31),
                      (-2.21,4.39,1.15,2.18,1.67),(1.48,4.38,1.28,1.68,1.74),
                      (1.94,4.98,.79,1.24,1.25),(1.13,4.93,.65,1.13,1.07),
                      (5.91,5.51,1.31,1.53,2.43),(6.12,6.94,.82,1.71,2.24)]:
        block(vs,fs,x,z,h,w,d,h+.43,rand(-.51,.53),.13,.17,.127)
    # The flowering rim rises out of the low slabs beside the inlet.
    for x,z,h,w,d in [(7.32,11.16,1.8,2.78,2.35),(8.52,11.37,1.28,2.79,2.34),
                      (8.91,10.14,.62,2.55,2.19)]:
        block(vs,fs,x,z,h,w,d,h+.78,rand(-.53,.46),.28,.39,.14)
    # A run of overlapping chalk strata dips into the water below the flowers.
    for x,z,h,w,d in [(-3.48,5.59,1.66,3.31,2.06),(-4.91,6.22,1.37,3.64,2.32),
                      (-6.28,6.62,1.05,2.91,2.48),(-2.21,5.72,.84,1.75,1.58),
                      (-3.48,6.34,.56,2.13,1.39),(-5.17,7.16,.61,2.17,1.9)]:
        block(vs,fs,x,z,h,w,d,h+.89,rand(-.46,.02),.31,.27,.085)
    rng.setstate(shelf_state)
    for i in range(38):
        a = .02 + i*pi/39
        x,z = -10.78*cos(a),-10.42*sin(a)
        if x>6.:
            x=6.14+.39*cos(z)
        w=rand(1.6,3.5)
        h=rand(.74,1.96)
        block(vs,fs,x,z,h,w,rand(1.9,3.4),h+1.52,a,.15,rand(-.2,.26))
    for i in range(7):
        x,z=rand(4.76,5.94),rand(3.58,5.01)
        block(vs,fs,x,z,ground(x,z)+.38,rand(1.18,1.83),1.46,1.15,rand(-.5,.5),.16,.19)
    mesh('Bluffs',vs,fs,True)
    vs,fs=[],[]
    # The smaller tilted chalk beds break through the weathered west shelf.
    # The same joint runs along each ring, ending in a chipped brow.
    section = [(-.61,-.12),(-.42,-.4),(.26,-.48),(.51,-.22),(.46,.23),
               (.22,.36),(.03,.49),(-.14,.52),(-.23,.31),(-.34,.50),(-.54,.29)]
    for x,z,top,width,depth,slope in [(-5.86,4.89,4.07,1.76,1.26,.63),
                                      (-6.04,4.47,2.61,1.34,1.21,.69),
                                      (-10.12,4.87,2.49,2.36,1.82,.71)]:
        for ring,(t,scale) in enumerate([(0,1.18),(.36,1.04),(.554,.922),(.593,.864),(.7,.859),
                                         (.746,.781),(.87,.69),(.96,.46),(1,.22)]):
            start = len(vs)
            for i,(u,v) in enumerate(section):
                h = t*top
                chip = n(i*.63,t*5,x)*.17
                vs.append(point(x-(top-h)*slope + (u*scale+chip)*width,
                                z+v*scale*depth+.34*(1.-t)+chip,
                                h+u*scale*.36+chip*.91))
            if ring:
                stitch(fs,start-len(section),len(section))
            if ring in (0,8):
                fs.append(tuple(range(start,start+len(section))))
    shards = mesh('SplitChalk',vs,fs,True)
    shards.data.set_sharp_from_angle(angle=.69)
    vs,fs=[],[]
    block(vs,fs,-3.43,-.85,3.86,3.33,2.97,2.3,.04,.18,.085,.065)
    top=max(vs,key=lambda p:p.z)
    mark('ButtonNest',(top.x,-top.y,top.z-.035))
    mesh('Roost',vs,fs,True)
    vs,fs=[],[]
    for i in range(15):
        z=6.55-i*.52
        x=stairs_x(z)
        chalk_step(vs,fs,x,z,ground(x,z)+.054,rand(1.38,1.78),.74,
              -.54*sin((6.55-z)*.89),rand(-.032,.032))
    mesh('Treads',vs,fs,True)
    vs,fs=[],[]
    for i in range(340):
        x,z=rand(-10,10),rand(1.1,12.3)
        y=ground(x,z)
        if y< -1.2 or abs(x-stairs_x(z))<.84 or (abs(x)<1.2 and z>8.51):
            continue
        w=rand(.055,.38) if -2.45<x<5.28 else rand(.28,1.36)
        if y<0 and -6.9<x<0 and z>6.31:
            w*=.35
        if -2.64<x<1.21 and z>6.45 and y<.18:
            w *= .16
        block(vs,fs,x,z,y+w*rand(.14,.32),w,w*rand(.54,1.16),w*.67,rand(0,pi))
    for x,z,w in [(-8.94,7.36,2.44),(-7.17,7.11,2.3),(-6.08,6.44,1.82),
                  (-4.6,5.5,1.5),(-3.21,5.31,1.29),(-2.14,5.74,.89),
                  (4.96,10.94,1.57),(4.91,12.72,1.84),(6.42,12.4,1.91),(10.92,11.61,1.92)]:
        block(vs,fs,x,z,w*.37,w,w*1.16,w*.74,rand(-1.,1.),.33,.21,.12)
    # Apron of shell fragments cast up along the strand.
    shingle_state = rng.getstate()
    for x,z,h,w,d in [(3.02,13.55,.47,1.58,1.82),(4.41,13.15,.94,2.35,2.31),
                      (5.74,12.45,1.41,2.89,2.52),(6.68,12.82,1.71,2.65,2.68),
                      (-6.39,7.41,.98,2.81,2.58),(-5.08,6.84,.71,2.32,1.86)]:
        block(vs,fs,x,z,h,w,d,h+.79,rand(-.71,.58),.23,.22,.11)
    small_state = rng.getstate()
    for x,z,w in [(-7.28,9.32,2.54),(-6.32,9.58,1.55),(-5.76,9.66,.77)]:
        block(vs,fs,x,z,w*.33,w,w*.98,w*.84,rand(-.9,.68),.24,.11)
    # Low, overlapping slabs turn the mouth towards the landing.
    for x,z,h,w,d in [(3.05,13.91,.24,1.38,1.12),(4.18,14.1,.52,1.76,1.61),
                      (5.41,13.27,1.18,1.81,1.54),(6.48,13.36,1.34,2.11,2.04),
                      (7.23,12.84,1.73,1.33,1.68),(-6.94,8.63,1.18,2.22,1.83)]:
        block(vs,fs,x,z,h,w,d,h+.69,rand(-.41,.42),.36,.21,.12)
    # The outer margin breaks into low half-submerged teeth.
    for x,z,h,w,d in [(6.93,13.94,.86,2.03,1.84),(7.43,14.38,.44,1.67,1.51),
                      (6.21,14.32,.66,1.92,1.27),(5.67,14.81,.09,.61,.48),
                      (2.51,13.86,.24,.92,.77),(2.86,14.27,.095,.46,.51)]:
        block(vs,fs,x,z,h,w,d,h+1.4,rand(-.64,.53),.13,.21,.14)
    western_sill()
    rng.setstate(small_state)
    for _ in range(132):
        a=rand(-.32,1.48)
        radius=rand(5.36,5.85)
        x,z=-2.93+radius*cos(a),7.76-radius*sin(a)/2.52
        w=rand(.027,.108)
        block(vs,fs,x,z,ground(x,z)+w*.19,w,w*.78,w*.57,rand(0,pi))
    rng.setstate(shingle_state)
    # A few larger stones show where the sandbar turns back into the bay.
    reef_state = rng.getstate()
    for x,z,w in [(-1.42,10.14,.24),(-1.72,10.04,.18),(-1.48,10.38,.14),
                  (.37,10.24,.083),(.54,10.31,.124),(1.67,9.72,.43),
                  (1.79,9.48,.17),(1.48,9.66,.14)]:
        block(vs,fs,x,z,ground(x,z)+w*.32,w,w*.79,w*.72,rand(-1.,1.))
    rng.setstate(reef_state)
    mesh('Shingle',vs,fs,True)
    # A submerged chalk spur extends out from the eastern arm. Leave
    # room for the boat and its oars above the highest point of the bed.
    vs,fs=[],[]
    for x,z,h,w,d in [(6.11,15.26,-1.35,3.28,3.87),(5.2,16.34,-.98,3.43,2.94),
                      (4.65,17.34,-.81,2.65,2.21),(3.54,17.45,-.97,1.44,1.82),
                      (5.86,17.66,-.78,1.98,1.73),(6.89,16.54,-.92,2.31,2.6)]:
        block(vs,fs,x,z,h,w,d,4.8,rand(-.7,.4),.09,.21,.066)
    # Continue the reef underneath the raised tide line to meet the seabed.
    for x,z,h,w,d in [(2.89,13.83,-.53,1.52,1.61),(4.26,13.64,-.51,2.65,2.76),
                      (5.72,13.52,-.51,2.73,2.36),(7.06,13.35,-.56,2.57,2.88),
                      (6.28,12.11,-.63,2.95,3.04),(4.83,15.04,-1.18,2.88,2.13),
                      (3.41,15.34,-1.74,2.17,2.05),(2.98,17.36,-2.12,1.28,1.87),
                      (4.23,18.08,-2.11,2.62,1.46),(6.64,17.84,-2.27,2.19,1.13)]:
        block(vs,fs,x,z,h,w,d,6.3,rand(-.7,.4),.06,.19,.092)
    for p in vs:
        p.z = min(p.z,-.75 if p.y < -14.7 else -.45)
        if p.z < -3.6:
            p.z += (p.z+3.6)*2.7
    rng.setstate(reef_state)
    mesh('ReefSpur',vs,fs,True)


def arch_point(a,t):
    # A thick mass with a low scooped-out soffit, eroded back on the wave side.
    f=sin(a)
    cx=8.38-2.95*cos(a)
    c=cos(t)
    r=(1.02+.21*(1-f))*signed(c,.64)
    d=1.49+.19*sin(5*a)+.16*cos(7*a)
    z=3.38+d*signed(sin(t),.81)+.21*cos(6*a)
    x=cx-r*cos(a)+.12*sin(z*2.2+a)
    y=-.91+(3.55+.56*signed(c,.61))*f**.78+.12*cos(a*5)
    y+=.17*n(x*1.5,z*1.4,y)+.08*sin(9*a+t*2.0)+.05*n(x*4,z*5,y)
    y -= .63*smooth(8.24,11.43,x)
    y += .14*exp(-.84*(x-7.17)**2) - .21*smooth(7.04,9.07,x)*smooth(-.05,.8,c)
    x += .22*smooth(1.65,.05,y)*sin(3.1*a)
    z += .16*n(x*1.3,z,y*1.2)
    y+=.52*smooth(7.2,5,x) if x<7.2 else 0
    return point(x,z,y)


def bridge():
    vs,fs=[],[]
    for i in range(61):
        for j in range(32):
            vs.append(arch_point(pi*i/60,tau*j/32))
        if i:
            stitch(fs,(i-1)*32,32)
    mesh('TidalArch',vs,fs,True)
    top=max((p for p in vs if 7.91<p.x<8.76),key=lambda p:p.z)
    mark('ArchNest',(top.x,-top.y,top.z-.03))
    vs,fs=[],[]
    for x,z,h,w,d in [(6.11,4.12,2.59,2.21,2.25),(6.36,3.62,2.94,2.12,2.89),
                      (10.37,3.4,2.57,2.5,2.49),(11.22,4.53,1.69,1.65,2.14),
                      (11.34,2.21,2.06,2.52,2.25),(11.45,5.06,.96,1.83,1.91)]:
        side=1 if x<8 else -1
        block(vs,fs,x,z,h,w,d,h+1.22,rand(-.42,.42),.15*side,.43*side,.09)
    shelf_state = rng.getstate()
    for x,z,h,w,d in [(6.68,-.86,.74,1.88,1.93),(7.04,-1.25,.61,1.12,1.28),
                      (10.54,.45,.59,1.89,1.66),(9.36,-.35,.4,1.34,1.28)]:
        block(vs,fs,x,z,h,w,d,h+1.52,rand(-.36,.52),.18,.14)
    for x,z,h,w,d in [(9.26,-1.33,.54,1.96,1.53),(8.34,-1.42,.39,1.31,1.28),
                      (10.32,-1.01,.72,1.84,1.54),(9.64,-.44,.24,1.25,1.21)]:
        block(vs,fs,x,z,h,w,d,h+.76,rand(-.23,.31),.08,.14)
    for x,z,h,w,d in [(6.18,4.32,2.39,1.73,1.48),(6.36,5.05,1.87,1.24,1.11),
                      (10.56,4.88,1.56,1.78,1.38),(11.64,5.66,.94,1.83,1.53),
                      (11.31,6.3,.51,1.4,1.44),(9.78,5.1,.57,1.24,1.01),(9.34,4.68,.36,1.08,.97),(10.01,4.14,2.18,1.23,1.08)]:
        block(vs,fs,x,z,h,w,d,h+.8,rand(-.32,.55),.12,-.32,.13)
    rng.setstate(shelf_state)
    mesh('Buttress',vs,fs,True)


def oak_frame():
    foot = bpy.data.objects['PineFoot'].location
    return (Matrix.Translation(foot + Vector((.12,0,-1.36))) @ Matrix.Rotation(-.21,4,'Z')
            @ Matrix.Rotation(-.085,4,'X') @ Matrix.Rotation(.29,4,'Y')
            @ Matrix.Diagonal((.72,.49,.378,1)))


def bend_limb(p):
    p.z += .98*smooth(-.58,1.41,p.x) + .045*sin(8*p.x)*smooth(-.52,.2,p.x)


def wind_oak():
    # Fit the bay oak to this headland. Bend its wood and the hand-laid
    # forks together. Keep the original leaf markers and wind in Godot.
    original = ROOT / "assets/placeholder/bay/wind_oak.glb"
    bpy.ops.import_scene.gltf(filepath=str(original))
    bpy.data.objects.remove(bpy.data.objects["Leaves"], do_unlink=True)
    wood = bpy.data.objects["Wood"]
    forks = bpy.data.objects["OakForks"]
    tree = oak_frame()
    mesh = wood.data
    pigment = mesh.color_attributes.new(name="Pigment", type="FLOAT_COLOR", domain="POINT")
    for corner, tone in zip(mesh.loops, mesh.color_attributes["Color"].data):
        pigment.data[corner.vertex_index].color = tone.color
    mesh.color_attributes.remove(mesh.color_attributes["Color"])
    mesh.color_attributes.active_color = pigment
    if mesh.has_custom_normals:
        bpy.context.view_layer.objects.active = wood
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    # Sweep the low lateral limb back into the elbow. Follow connected
    # vertices so the branch rising directly behind it keeps its thickness.
    bm = bmesh.new()
    bm.from_mesh(mesh)
    todo = set(bm.verts)
    while todo:
        stack = [todo.pop()]
        limb = []
        while stack:
            v = stack.pop()
            limb.append(v)
            for edge in v.link_edges:
                other = edge.other_vert(v)
                if other in todo:
                    todo.remove(other)
                    stack.append(other)
        low = max(v.co.z for v in limb) < 9.
        for v in limb:
            v.co = tree @ v.co
            if low:
                bend_limb(v.co)
    bm.to_mesh(mesh)
    bm.free()
    bpy.ops.object.select_all(action='DESELECT')
    for obj in [wood, forks]:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = forks
    bpy.ops.object.join()
    forks.data.update()
    pigment = forks.data.color_attributes["Pigment"].data
    for vertex in forks.data.vertices:
        p = vertex.co
        lift = smooth(3.78,4.8,p.z)*(1-smooth(5.05,6.49,p.z))*(1-smooth(1.43,4.92,p.x))
        p.z += lift*(.54 + .064*sin(4.6*p.x-p.y))
        p.x += lift*.047
        # Roughen the ridges of weathered wood, fading out on fine tips.
        ridges = n(p.x*4.2, p.y*7.1, p.z*4.8)
        dot = pigment[vertex.index]
        value = dot.color[0]
        grain = n(12*p.x, 12*p.y, 8*p.z)
        dot.color[0] = min(1.,value*(.99+.56*ridges+.41*grain))
        vertex.co += vertex.normal * (.024*ridges*(1.-smooth(4.88,6.04,p.z)))
        # Tilt the central fork into the wind without lifting the roots.
        reach = smooth(2.1,5.4,p.x)
        rise = smooth(3.68,5.12,p.z)
        elbow = sin(5.6*(p.z-3.58))*(1.-smooth(4.35,5.08,p.z))
        p.x += rise*(.13+.16*elbow)
        p.z += rise*(-.19+.19*reach+.18*(1.-smooth(.2,1.8,p.x))-.21*smooth(2.8,3.5,p.x)*(1.-reach))
    forks.data.update()


def timber():
    # Irregular taper and broken forks along the length of each trunk.
    logs=[
        [(1.71,9.68,.39,.025),(2.48,9.56,.61,.105),(3.41,9.83,1.08,.146),
         (4.04,9.91,1.12,.143),(4.66,10.03,.92,.095),(5.55,10.1,.35,.014)],
        [(1.82,8.94,.43,.021),(2.67,9.39,.69,.145),(3.25,9.91,.97,.114),
         (4.23,10.34,.72,.115),(5.07,10.48,.43,.04)],
        [(2.36,8.39,.61,.017),(2.94,9.17,.82,.124),(3.64,9.68,1.18,.115),
         (4.44,9.92,1.2,.078),(5.33,9.83,.98,.03)],
        [(2.6,9.45,.67,.087),(2.53,9.35,1.15,.07),(2.30,8.89,1.55,.036),(1.49,8.69,1.58,.009)],
        [(2.52,9.25,1.14,.059),(2.43,9,1.54,.035),(1.77,9,1.78,.013)],
        [(3.65,9.68,1.18,.058),(3.5,9,1.35,.035),(3.05,8.75,1.43,.012)],
        [(2.35,10.51,.32,.019),(3.18,10.37,.81,.084),(4.07,10.1,.87,.078),(5.34,10,.36,.029)],
        [(2.11,10.35,.32,.046),(2.89,10.24,.53,.088),(4.13,10.43,.67,.073),(5.2,10.64,.29,.018)],
    ]
    # Salt scours one side of each branch. Scattered twigs and a half buried
    # fork support the drift line where it rests against the beach.
    for i in range(13):
        cx,cz=rand(2.41,4.93),rand(9.24,10.51)
        angle=rand(-1.,1.)
        length=rand(.58,1.13)
        line=[]
        for j in range(5):
            u=(j-2)*.5
            x=cx+length*u*cos(angle)
            z=cz+length*u*sin(angle)+rand(-.087,.087)
            h=.63+.042*(i%6)+(.19 if i%2 else -.17)*u+rand(-.085,.05)
            # Bed one end of the smaller sticks in the sand.
            if x<2.64:
                h+=(ground(x,z)-h)*(1.-smooth(1.93,2.64,x))
            line.append((x,z,h,.066-.042*abs(u)))
        logs.append(line)
    # Short weathered splinters on the lee side, clear of the wash channel.
    first_chip = len(logs)
    trail_state = rng.getstate()
    for i in range(31):
        x=rand(1.55,3.58)
        z=rand(8.78,10.13)
        width=rand(.012,.041)
        length=rand(.11,.54)
        turn=rand(-.37,1.35)
        line=[]
        for j in range(4):
            t=j/3
            sx=x+length*t*cos(turn)
            sz=z+length*t*sin(turn)+.021*sin(4*t+i)
            h=ground(sx,sz)+width*(.18+.62*sin(pi*t))
            line.append((sx,sz,h,width*(1.2-.75*t)))
        logs.append(line)
    rng.setstate(trail_state)
    # The bay's windswept oak ends in an oblique cut above the crest.
    # Splay its foot on every side, tucking each tip back into the ground.
    first_fork = len(logs)
    logs.append([(-.78,-2.78,2.87,.6),(-.78,-2.78,3.25,.53),
                 (-.79,-2.77,3.58,.422),(-.63,-2.69,3.81,.266),(-.53,-2.65,3.94,.103),(-.41,-2.63,4.04,.034)])
    for i in range(9):
        a = tau*i/9 + .13*sin(3*i)
        span = 1.46 + .52*sin(i*1.6) + .69*max(sin(a),0)
        rise = .108*sin(5*a)
        root = [(-.49,-2.66,3.99,.025),
                (-.63+.22*cos(a),-2.71+.16*sin(a),3.82+rise,.111),
                (-.72+.32*cos(a),-2.74+.26*sin(a),3.59+rise,.168)]
        for j in range(7):
            t = j/6
            bend = a+.16*sin(t*6+i)
            x = -.76+(.45+t*span)*cos(bend)
            z = -2.76+(.39+t*span)*sin(bend)
            h = ground(x,z)+.23*(1-t)**2 + .083*sin(7*t+i) + .124*sin(pi*t) - .19*t**3
            root.append((x,z,h,(.188+.054*sin(i*2))*(1-t)**1.16+.023))
        logs.append(root)
    # Wind oak fork marks use the tree's own right, forward and up axes.
    # Grow into the existing limbs, then run the forks through the same
    # tapered wood pass as the roots. Keep the other bays' oak unchanged.
    forks = [
        # Exposed knees and return branches, sweeping back through the crown.
        [(1.62,.44,7.26,.102),(2.1,.61,7.61,.083),(2.46,.76,7.92,.073),
         (2.85,.79,8.03,.051),(3.09,.85,8.54,.027),(3.41,.96,8.73,.007)],
        [(2.58,.62,9.97,.165),(2.12,.85,10.42,.137),(1.05,.81,10.59,.099),
         (.54,.62,11.41,.085),(.53,.48,12.22,.053),(.05,.32,12.67,.011)],
        [(1.05,.81,10.59,.107),(.63,.94,10.69,.076),(.39,1.1,11.23,.05),
         (-.03,1.22,11.26,.042),(-.48,1.24,11.9,.009)],
        [(2.41,.52,9.56,.17),(3.05,.91,9.81,.113),(3.66,1.08,9.68,.09),
         (4.07,1.15,9.98,.068),(4.48,1.2,10.42,.039),(4.62,1.17,10.59,.022)],
        [(2.53,.8,7.96,.046),(2.92,1.08,7.93,.021),(3.3,1.34,8.13,.005)],
        [(3.66,1.08,9.68,.076),(4.15,1.63,9.79,.058),(4.56,1.82,9.52,.034),
         (4.93,1.94,9.68,.024),(5.04,2.08,10.06,.008)],
        [(2.46,.4,10.84,.12),(2.05,.31,11.29,.105),(1.56,.13,11.42,.076),
         (1.21,.15,11.96,.061),(.67,.23,12.06,.039),(.38,.08,12.23,.011)],
        [(1.56,.13,11.42,.067),(1.28,-.14,11.48,.05),(.81,-.56,11.91,.042),
         (.64,-1.2,12.42,.012)],
        [(3.41,.81,10.397,.046),(3.98,1,10.4,.067),(4.57,1.18,10.6,.078),(5.12,1.35,10.56,.065),
         (5.45,1.4,10.79,.056),(5.92,1.43,10.81,.057),(6.47,1.36,11.6,.03),
         (6.74,1.35,11.81,.009)],
        [(5.12,1.35,10.56,.062),(5.64,1.87,11.11,.048),(6.21,2,11.17,.029),
         (6.46,2.35,11.64,.009)],
        [(4.78,1.2,10.58,.08),(5.12,.72,11.44,.063),(5.72,.22,11.93,.044),
         (5.74,-.21,12.53,.025),(6.4,-.33,12.62,.009)],
        [(3.95,1.,11.97,.112),(4.86,.63,11.45,.087),(5.56,.44,11.54,.068),
         (5.8,.38,11.92,.049),(6.55,.34,12.25,.025),(6.96,.15,12.98,.009)],
        [(6.5,1.3,12.84,.078),(6.92,1.24,12.93,.062),(7.47,1.11,12.77,.04),
         (7.93,1.02,12.95,.011)],
        [(4.12,1.12,10.51,.058),(4.5,1.45,10.53,.044),(4.98,1.44,10.31,.041),
         (5.64,1.38,10.58,.035),(6.2,1.2,10.69,.019),(6.83,1.23,11.41,.005)],
        [(5.43,1.36,10.74,.046),(5.84,1.17,10.52,.034),(6.11,1.21,10.78,.028),
         (6.48,1.25,10.8,.016),(6.96,1.19,11.16,.008)],
        [(1.36,.64,10.56,.092),(.95,.78,10.39,.074),(.29,.91,10.65,.058),
         (.13,.96,11.22,.042),(-.55,.99,11.86,.014)],
        [(5.23,1.36,10.59,.06),(5.82,1.24,10.73,.057),(6.06,1.35,11.09,.05),
         (6.46,1.33,11.24,.033),(7.15,1.23,11.96,.017),(7.51,1.31,12.45,.008)],
        [(6.21,1.22,10.96,.035),(6.62,1.14,11.16,.024),(6.96,1.28,11.26,.019),
         (7.38,1.26,11.72,.009)],
        [(4.1,1.2,10.47,.068),(4.66,1.3,10.11,.041),(5.14,1.32,10.33,.028),
         (5.34,1.37,10.72,.018),(5.66,1.52,10.82,.006)],
        [(1.49,.5,9.27,.17),(1.36,.48,9.52,.137),(1.09,.57,9.92,.116),
         (.96,.64,10.39,.087),(.58,.67,10.51,.055),(.05,.68,11.32,.014)],
        [(3.3,.87,10.24,.083),(3.66,.77,10.37,.063),(4.23,.69,10.17,.04),
         (4.71,.76,10.46,.032),(5.24,.65,11.41,.008)]
    ]
    tree = oak_frame()
    for branch in forks:
        twig = []
        for x,z,y,r in branch:
            pos = tree @ point(x,z,y)
            if branch[0][2] < 8.:
                bend_limb(pos)
            twig.append((pos.x,-pos.y,pos.z,r*.67))
        logs.append(twig)
    vs,fs,colors=[],[],[]
    bark = []
    for idx,log in enumerate(logs):
        if idx == first_chip:
            trail_state = rng.getstate()
        if idx == first_fork:
            rng.setstate(trail_state)
            mesh("DriftAndRoots",vs,fs,True,colors)
            vs,fs,colors=[],[],[]
        if idx<8:
            log=[(x,z,y-.08+rand(-.14,.082),r) for x,z,y,r in log]
        if idx in (0,1,2,6,7):
            x,z,_,r=log[0]
            log[0]=(x,z,ground(x,z)-r,r)
        passes = 0 if first_chip <= idx < first_fork else 2
        grain = idx if idx < first_fork else idx - (first_fork - first_chip)
        path=[point(*p[:3]) for p in log]
        for _ in range(passes):
            path=[path[0]]+[a.lerp(b,u) for a,b in zip(path,path[1:]) for u in (.31,.69)]+[path[-1]]
        widths=[v[3] for v in log]
        for _ in range(passes):
            widths=[widths[0]]+[a+(b-a)*u for a,b in zip(widths,widths[1:]) for u in (.31,.69)]+[widths[-1]]
        ripple = .28 if idx >= first_fork else (.59 if idx<first_chip else .11)
        path=[p+ripple*Vector((.022*sin(i*1.05),.031*cos(.74*i+grain),.028*sin(.96*i+grain))) for i,p in enumerate(path)]
        side=Vector((0,0,1))
        along = 0.
        strips = max(1,round(max(widths)*9))
        for j,p in enumerate(path):
            if j:
                along += (p-path[j-1]).length
            axis=(path[min(j+1,len(path)-1)]-path[max(0,j-1)]).normalized()
            side=(side-axis.dot(side)*axis).normalized()
            up=axis.cross(side)
            k=len(vs)
            for i in range(16):
                a=tau*i/16
                r=widths[j]*(1+.155*cos(5*a+j*.5)+.08*sin(a*3+grain))
                vs.append(p+(side*cos(a)+up*sin(a))*r)
                shade=(.51 if idx>=first_fork else (.63 if 8<=idx<first_fork else 1.04))*(.77+.2*cos(a*5)+.17*sin(3*a+grain)+rand(-.09,.09))
                if idx < first_fork:
                    # Long bleached flutes interrupted by patches of dark bark.
                    flake = sin(5*a + .44*along + idx) + .51*cos(3*a+1.2*along)
                    shade *= .94 + .31*flake
                    shade *= .58 + .42*smooth(.29,.84,p.z)
                if idx >= first_fork:
                    bark.append((i/16, strips*2, along*1.48))
                    shade = .67 + .23*cos(a*5) + .17*sin(3*a+grain)
                colors.append((min(1.,shade),shade*.61,shade*.33))
            if j:
                stitch(fs,k-16,16)
            if j==0 or j==len(path)-1:
                fs.append(tuple(range(k,k+16)))
    wood = mesh("OakForks",vs,fs,True,colors).data
    # Unwrap each limb along its grain. Split UVs only where the ring wraps.
    layer = wood.uv_layers.new(name="UVMap")
    for face in wood.polygons:
        seam = any(bark[k][0] == 15/16 for k in face.vertices)
        for index in face.loop_indices:
            u, strips, v = bark[wood.loops[index].vertex_index]
            layer.data[index].uv = ((1. if seam and u == 0 else u)*strips,v)


def planting():
    # Tiny triangles are planting marks only. They become wind-driven instances.
    for name in ['Tufts','Blossoms']:
        vs,fs=[],[]
        def spray(p):
            if -1.15 < -p.y < 6.94 and abs(p.x-stairs_x(-p.y)) < 1.04:
                return
            if name == 'Blossoms' and 2.3 < -p.y < 6.2 and abs(p.x-.21*sin(-3*p.y)) < .84:
                return
            k=len(vs)
            vs.extend((p,p+Vector((.02,0,0)),p+Vector((0,.02,0))))
            fs.append((k,k+1,k+2))
        if name=='Tufts':
            for _ in range(15600):
                x,z=rand(-10,6),rand(-9,6)
                if lawn(x,z)<.37 or (z>-1.3 and abs(x-stairs_x(z))<.73):
                    continue
                spray(point(x,z,ground(x,z)))
                if len(fs)>=4700:
                    break
            for _ in range(350):
                spray(arch_point(rand(.72,2.55),rand(-.46,.48)))
        else:
            for cx,cz in [(-5.3,1.41),(-3,2.47),(-1.63,3.05),(-.26,3.64),
                          (4.79,2.49),(5.1,5.91),(-7,-2.38),(2.1,-5.3),(-5,-5.6)]:
                for _ in range(11):
                    x,z=cx+rand(-1.21,1.21),cz+rand(-.66,.66)
                    spray(point(x,z,ground(x,z)))
        # Wind-cut clumps sit directly on the modelled slabs.
        bank=BVHTree.FromObject(bpy.data.objects["Bluffs"],bpy.context.evaluated_depsgraph_get())
        for _ in range(2400 if name=="Tufts" else 225):
            x,z=rand(-10.,-2.2),rand(1.97,5.35)
            p,normal,_,_=bank.ray_cast(point(x,z,7),Vector((0,0,-1)))
            if p is None or normal.z<.62 or p.z<ground(x,z) or p.z<1.25:
                continue
            if n(x,z*.73)>.0 or z<3.76:
                spray(p)
        for _ in range(355 if name=="Tufts" else 35):
            x,z=rand(5.55,9.15),rand(7.48,10.35)
            p,normal,_,_=bank.ray_cast(point(x,z,7),Vector((0,0,-1)))
            if p is not None and normal.z>.65 and p.z>.85 and n(x,z)>.025:
                spray(p)
        for _ in range(375 if name=="Tufts" else 34):
            x,z=rand(.74,2.08),rand(3.97,5.48)
            p,normal,_,_=bank.ray_cast(point(x,z,7),Vector((0,0,-1)))
            if p is not None and normal.z>.52 and p.z>ground(x,z):
                spray(p)
        # Sea pinks root in pockets on the shelves, following the exposed
        # rock surface rather than the strand several feet underneath.
        steppe = rng.getstate()
        for cx,cz,rx,rz in [(5.82,10.6,.86,1.3),(5.43,11.63,.8,.82),
                            (6.39,8.08,.57,1.43),(-5.32,4.42,1.36,.55),
                            (-3.64,4.6,1.07,.61),(-7.32,4.14,.81,.52),
                            (1.63,5.01,.58,.58),(-2.32,4.74,.62,.46),
                            (7.39,11.38,.47,.31),(8.34,11.23,.83,.64)]:
            for _ in range(158 if name=='Tufts' else 12):
                a=rand(0,tau)
                r=sqrt(rand(0,1))
                x,z=cx+rx*r*cos(a),cz+rz*r*sin(a)
                p,normal,_,_=bank.ray_cast(point(x,z,7),Vector((0,0,-1)))
                if p is not None and normal.z>.52 and p.z>max(ground(x,z),.74):
                    spray(p)
        if name=='Tufts':
            for _ in range(770):
                x,z=rand(-2.84,1.86),rand(3.22,6.63)
                y=ground(x,z)
                trail=abs(x-.21*sin(3*z))
                if trail<.58+.21*n(x,z) or y<.63+.19*n(x,z):
                    continue
                p,_,_,_=bank.ray_cast(point(x,z,7),Vector((0,0,-1)))
                if p is None or p.z<y:
                    spray(point(x,z,y))
        # Thin line of thrift rooted in the joints above the water.
        rim = BVHTree.FromObject(bpy.data.objects["Shingle"],bpy.context.evaluated_depsgraph_get())
        for _ in range(165 if name == 'Tufts' else 23):
            x=rand(4.4,6.92)
            z=12.54+.27*sin(6*x)+rand(-.34,.38)
            p,normal,_,_=rim.ray_cast(point(x,z,7),Vector((0,0,-1)))
            if p is not None and normal.z>.62 and p.z>1.05:
                spray(p)
        # A ribbon of coastal thrift follows the lee of the chalk fins.
        for i in range(490 if name == 'Tufts' else 37):
            x = rand(-5.85,-.92)
            z = 2.68+.36*sin(1.72*x)+.07*(x+3.4)+rand(-.49,.49)
            y = ground(x,z)
            p,normal,_,_ = bank.ray_cast(point(x,z,7),Vector((0,0,-1)))
            if p is None or p.z < y:
                spray(point(x,z,y))
            elif normal.z > .54:
                spray(p)
        if name == 'Tufts':
            for i in range(240):
                z = rand(2.8,4.93)
                x = .21*sin(3*z)+rand(.51,1.01)*(-1 if i%2 else 1)
                spray(point(x,z,ground(x,z)))
        rng.setstate(steppe)
        obj=mesh(name,vs,fs)
        obj.display_type='WIRE'


def bladderwrack():
    """Drape ridged ribbons down the exposed faces of the wrack line."""
    bank=BVHTree.FromObject(bpy.data.objects["Shingle"],bpy.context.evaluated_depsgraph_get())
    vs,fs,pigment=[],[],[]
    west=BVHTree.FromObject(bpy.data.objects["WesternSill"],bpy.context.evaluated_depsgraph_get())
    shingle = [(4.16,13.98,.74,.51),(3.41,13.68,.45,.38),
               (5.47,12.58,.67,.46),(6.84,12.9,.58,.36),
               (-6.45,7.64,.82,.66),(-5.02,6.94,.67,.36),
               (-7.37,7.25,.75,.47),(-8.97,7.41,.82,.56)]
    sill = [(-6.8,9.92,.79,.54),(-5.72,9.45,.45,.37)]
    for surface, groups in [(bank,shingle),(west,sill)]:
        before = rng.getstate()
        for cx,cz,top,width in groups:
            for i in range(30):
                x=cx+rand(-width,width)
                crown=1.-.49*abs(x-cx)/width
                start=top*rand(.66,1.36)*crown
                end=rand(-.24,.18)
                phase=rand(0,tau)
                sweep=.18*sin(3*cx)+.48*(x-cx)+rand(-.1,.1)
                gold=rand(.32,1.17)
                size=rand(.014,.044)
                last=None
                for j in range(14):
                    u=j/13
                    h=start+(end-start)*u
                    sx=x+sweep*u+.019*sin(phase+u*10)
                    hit,normal,_,_=surface.ray_cast(point(sx,cz+2.1,h+.55),Vector((0,1,-.44)),3.7)
                    if hit is None or hit.z<-.16:
                        break
                    centre=hit+normal*(.014+.011*sin(phase+u*14)-.036*(1.-smooth(0,.18,u)))
                    if last is not None and (centre-last).length>.24:
                        break
                    last=centre
                    k=len(vs)
                    w=size*(.89+.41*cos(phase+u*20))*smooth(-.07,.12,u)*(.07+1-u**6)
                    for side in [-1,0,1]:
                        vs.append(centre+Vector((w*side,0,w*side*.5*sin(phase+u*11)))+normal*(.004*(1-abs(side))))
                        tint=gold*(1.36 if side==0 else (.76 if side<0 else .52))*(1.-.45*u)
                        pigment.append((.31*tint,.191*tint,.019*tint))
                    if j:
                        fs.extend([(k-3,k-2,k+1,k),(k-2,k-1,k+2,k+1)])
        if surface is west:
            rng.setstate(before)
    fixed = len(vs)
    seat,_,_,_ = west.ray_cast(point(-6.9,9.56,3),Vector((0,0,-1)))
    mark('SillPerch',(seat.x,-seat.y,seat.z))
    # Sweep the long floating ends of the wrack across the submerged rock.
    reef_state = rng.getstate()
    bank=BVHTree.FromObject(bpy.data.objects["ReefSpur"],bpy.context.evaluated_depsgraph_get())
    segments = 15
    for cx,cz,width in [(3.29,17.04,.39),(4.08,16.76,.76),(5.37,17.28,.67),(6.21,17.64,.58)]:
        for _ in range(32):
            x = cx+rand(-width,width)
            z = cz+rand(-.56,.56)
            hit,_,_,_=bank.ray_cast(point(x,z,0),Vector((0,0,-1)))
            if hit is None or hit.z < -1.38:
                continue
            reach = rand(.65,1.48)
            top = rand(-.069,.107) - .15*abs(x-cx)/width
            w = rand(.038,.083)
            phase = rand(0,tau)
            tint = rand(.56,1.46)
            for j in range(segments):
                t = j/(segments-1)
                k = len(vs)
                h = hit.z+(top-hit.z)*sin(t*2.14) + .043*sin(9*t+phase)
                centre = point(x-reach*t**1.7+.11*t*sin(t*6+phase),z+.76*t+.14*t*sin(t*5+phase),h-.076*(1-t))
                size = w*(1+.27*sin(t*12+phase))*(1-t**6)
                for side in (-1,0,1):
                    vs.append(centre+Vector((size*side*cos(t*7+phase),-size*side,.016*(1-abs(side))+size*side*sin(t*7+phase))))
                    value = tint*(1.2 if not side else .65)
                    pigment.append((.195*value,.162*value,.014*value))
                if j:
                    fs.extend([(k-3,k-2,k+1,k),(k-2,k-1,k+2,k+1)])
    rng.setstate(reef_state)
    wrack = mesh("Wrack",vs,fs,colors=pigment).data
    # The first UV coordinate is the freedom to move under wave action.
    uv = wrack.uv_layers.new(name="UVMap")
    for loop in wrack.loops:
        offset = loop.vertex_index - fixed
        u = (offset//3 % segments)/(segments-1) if offset >= 0 else 0.
        uv.data[loop.index].uv = (u,0)


def roosts():
    """Bowls of sea grass woven through bent twigs on the two chalk perches."""
    vs,fs,colors=[],[],[]
    for name in ('ButtonNest','ArchNest'):
        centre=bpy.data.objects[name].location.copy()
        # The matted lining sinks into the crest. Keep the centre at foot level.
        for radius,h in [(.13,-.22),(.29,-.068),(.32,.012),(.26,.075),(.18,.052),(.09,.036),(.001,.03)]:
            k=len(vs)
            for i in range(32):
                a=tau*i/32
                vs.append(centre+Vector((radius*cos(a),radius*sin(a),h+.007*sin(3*a))))
                colors.append((.29,.154,.061))
            if radius!=.13:
                stitch(fs,k-32,32)
        for i in range(128):
            start=rand(0,tau)
            arc=rand(.76,2.36)
            width=rand(.005,.014)
            radius=rand(.21,.341)
            height=rand(.031,.113)-.081*smooth(.30,.34,radius)
            if i>=92:
                radius=rand(.245,.32)
                height=rand(-.12,-.022)
                width*=1.26
            tint=rand(.47,1.)
            for j in range(9):
                t=j/8
                a=start+arc*t
                side=Vector((cos(a),sin(a),0))
                lift=Vector((0,0,1))
                r=radius+.018*sin(5*a+i)+(.048 if i%3 else .117)*t**5
                p=centre+r*side+lift*(height+.024*sin(a*3+i)+.044*cos(i)*t)
                k=len(vs)
                for l in range(5):
                    b=tau*l/5
                    vs.append(p+width*(1.-.78*t**3)*(cos(b)*side+sin(b)*lift))
                    light=tint*(.76+.24*sin(b))
                    colors.append((.92*light,.56*light,.23*light))
                if j:
                    stitch(fs,k-5,5)
                if j in (0,8):
                    fs.append(tuple(range(k,k+5)))
    mesh("NestReeds",vs,fs,True,colors)


def contact_shade():
    """Bake nearby occlusion into pigment. Leave the sun to the game clock."""
    solids = [o.data for o in bpy.context.scene.objects
              if o.type == 'MESH' and o.name not in ('Tufts', 'Blossoms')]
    vertices, faces = [], []
    for data in solids:
        start = len(vertices)
        vertices.extend(v.co.copy() for v in data.vertices)
        faces.extend(tuple(i + start for i in f.vertices) for f in data.polygons)
    island = BVHTree.FromPolygons(vertices, faces)
    # Cosine-weighted hemisphere, closest contacts dominate. In particular
    # the treads shade the sand beneath them, and fissures stay cool at noon.
    rays = []
    for i in range(16):
        a = i * 2.399963
        r = sqrt((i + .5) / 16)
        rays.append(Vector((r*cos(a), r*sin(a), sqrt(1-r*r))))
    for data in solids:
        paint = data.color_attributes.active_color
        tinted = paint is not None
        if not tinted:
            paint = data.color_attributes.new(name="Pigment", type="FLOAT_COLOR", domain="POINT")
            data.color_attributes.active_color = paint
        for v, dot in zip(data.vertices, paint.data):
            if v.co.z < -.7:
                if not tinted:
                    dot.color = (1, 1, 1, 1)
                continue
            pos = v.co + v.normal * .018
            turn = v.normal.to_track_quat('Z', 'Y')
            shade = 0.
            for axis in rays:
                distance = island.ray_cast(pos, turn @ axis, 1.62)[3]
                if distance is not None:
                    shade += (1 - distance / 1.62)**2
            cavity = min(.88, shade / 16)
            r, g, b = dot.color[:3] if tinted else (1, 1, 1)
            dot.color = (r*(1-cavity), g*(1-.91*cavity), b*(1-.72*cavity), 1.)


beach()
rocks()
bridge()
timber()
planting()
contact_shade()
bladderwrack()
roosts()
wind_oak()
MASTER.parent.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.save_as_mainfile(filepath=str(MASTER))
bpy.ops.export_scene.gltf(filepath=str(OUT), export_format='GLB', export_yup=True,
                          export_vertex_color="ACTIVE", export_materials="EXPORT")
