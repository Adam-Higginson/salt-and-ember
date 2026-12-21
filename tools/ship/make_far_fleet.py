"""Blender 4.4: blender -b -t 4 -P tools/ship/make_far_fleet.py

Hull length is one unit. +Y is forward, converting to Godot -Z. Cloth
stores how free it is to move in UV.x, zero at yards and stay lines.
"""
from math import cos, pi, sin
from pathlib import Path
import bpy
from mathutils import Vector

OUT = Path(__file__).resolve().parents[2] / "assets/placeholder/fleet"


class Part:
    def __init__(self, name):
        self.name = name
        self.vertices = []
        self.faces = []
        self.free = []
        self.slots = []

    def point(self, xyz, movement=0):
        self.vertices.append(xyz)
        self.free.append(movement)
        return len(self.vertices)-1

    def face(self, slot, *indices):
        self.faces.append(indices)
        self.slots.append(slot)

    def rod(self, a, b, radius, mat='Oak', end=None, sides=5):
        a, b = Vector(a), Vector(b)
        axis = (b-a).normalized()
        x = axis.orthogonal().normalized()
        y = axis.cross(x)
        start = len(self.vertices)
        for centre, size in [(a, radius), (b, end or radius)]:
            for i in range(sides):
                angle = 2*pi*i/sides
                self.point(centre + (x*cos(angle)+y*sin(angle))*size)
        for i in range(sides):
            j, k = start+i, start+(i+1)%sides
            self.face(mat, j,k,k+sides,j+sides)
        for i in range(2):
            ring = list(range(start+i*sides,start+(i+1)*sides))
            self.face(mat, *(ring if i else reversed(ring)))

    def net(self, w, h, shape, material='Canvas'):
        last = []
        for j in range(h+1):
            row = [self.point(*shape(i/w,j/h)) for i in range(w+1)]
            if last:
                for i in range(w):
                    self.face(material,last[i],last[i+1],row[i+1],row[i])
            last = row

    def finish(self, origin=(0,0,0)):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.vertices,[],self.faces)
        materials = list(dict.fromkeys(self.slots))
        for mat in materials:
            mesh.materials.append(bpy.data.materials[mat])
        for poly, mat in zip(mesh.polygons,self.slots):
            poly.material_index = materials.index(mat)
        if any(self.free):
            uv = mesh.uv_layers.new()
            for loop in mesh.loops:
                value = self.free[loop.vertex_index]
                uv.data[loop.index].uv = value if isinstance(value, tuple) else (value, 0)
        mesh.update()
        obj = bpy.data.objects.new(self.name,mesh)
        bpy.context.collection.objects.link(obj)
        obj.location = origin


def hull():
    ship = Part('Hull')
    # Transom to stem, breadth at the wale, sheer at the rail.
    stations = [(-.50,.085,.177),(-.43,.115,.164),(-.30,.136,.126),
                (-.19,.149,.101),(0,.153,.092),(.18,.148,.092),
                (.3,.128,.101),(.41,.08,.119),(.48,.029,.142),(.50,.004,.16)]
    last = []
    for y,w,h in stations:
        section = [(.18,-.093),(.79,-.028),(1,.035),(1,.049),(.96,h-.018),(.96,h)]
        contour = section+[(-x,z) for x,z in reversed(section)]
        ring = [ship.point((x*w, y*(.85+min(1,(z+.093)/.186)*.15), z)) for x,z in contour]
        if last:
            for i in range(len(ring)):
                j=(i+1)%len(ring)
                mat = 'Brass' if i in (2,4,6,8) else 'Oak'
                if i == 5:
                    mat = 'Deck'
                ship.face(mat,last[i],ring[i],ring[j],last[j])
        else:
            ship.face('Oak',*ring)
        last=ring
    ship.face('Oak',*reversed(last))
    for side in [-1,1]:
        last=None
        for y,w,h in stations:
            foot=(side*w*.94,y,h-.015)
            tip=(foot[0],y,h+.031)
            ship.rod(foot,tip,.004)
            if last:
                ship.rod(last,tip,.005,'Brass')
            last=tip
    # Small lights between the sheer stripe and the rail.
    for side in [-1,1]:
        for y,w in [(-.36,.121),(-.29,.132),(-.22,.139),(-.15,.144),
                    (-.08,.146),(-.01,.148),(.06,.146),(.13,.144),(.20,.14),(.27,.13)]:
            h=.061 + .013*(y/.34)**2
            ship.rod((side*(w-.015),y,h),(side*(w+.006),y,h),.009,'Oak',sides=8)
            ship.rod((side*w,y,h),(side*(w+.007),y,h),.0065,'Light',sides=8)
    for i in range(-2,3):
        ship.rod((i*.03,-.487,.103),(i*.03,-.504,.103),.014,'Light',sides=6)
    ship.rod((0,.35,.085),(0,.733,.251),.012,end=.006)
    ship.rod((0,.467,.009),(0,.727,.25),.003)
    ship.finish()


def square(name,y,z,width,height):
    sail=Part(name)
    def cut(u,v):
        a=u*2-1
        x=a*width*.5*(1-.22*v-.045*sin(pi*v))
        pocket=(1-a*a)*(.44+.56*sin(pi*(.08+.92*v)))*(1-v**5)
        flutter=(1-a*a*(1-v)**4)*sin(pi*(.2+.8*v))
        depth=width*(.21*pocket+.009*cos(12*pi*u)*(1-v))
        return (x,y+.014-.21*x+depth,z-height*(1-v)*(1-.17*(1-a*a))),flutter
    sail.net(12,7,cut)
    sail.finish()


def stay(name,a,b,c):
    s=Part(name)
    a,b,c=Vector(a),Vector(b),Vector(c)
    # Rows converge on the head. Use triangles at the apex.
    last=[]
    for j in range(9):
        v=j/9
        row=[]
        for i in range(8):
            u=i/7
            point=a.lerp(b,u).lerp(c,v)
            pocket=sin(pi*u)*sin(pi*(.21+.79*v))
            point.x+=.038*pocket
            row.append(s.point(point,pocket))
        for i in range(7):
            if last:
                s.face('Canvas',last[i],last[i+1],row[i+1],row[i])
        last=row
    tip=s.point(c)
    for i in range(7):
        s.face('Canvas',last[i],last[i+1],tip)
    s.finish()


def rig(count):
    spars={1:[(.09,.722,.43)],
           2:[(.205,.785,.387),(-.16,.674,.355)],
           3:[(.262,.755,.322),(-.038,.899,.413),(-.338,.617,.245)]}[count]
    for idx,(y,t,w) in enumerate(spars,3-count):
        pole=Part('Mast%d'%idx)
        pole.rod((0,y,.062),(0,y,t),.012,end=.005)
        pole.rod((0,y,t-.064),(0,y,t-.046),.014,'Brass',end=.031,sides=8)
        for side in [-1,1]:
            for dy in [-.108,.037]:
                anchor=side*(.088 if y+dy<-.36 else .111)
                pole.rod((anchor,y+dy,.066),(0,y,t*.69),.0021)
        if idx==3-count:
            pole.rod((0,.726,.25),(0,y,t-.048),.0029)
            stay('Jib',(0,.708,.25+.018*(t-.298)/(.726-y)),(0,y+.092,.203),
                 (0,y+.05,t-.048-.05*(t-.298)/(.726-y)))
            pole.rod((0,y,.15),(0,y+.092,.203),.0024)
        else:
            prev=spars[idx+count-4]
            pole.rod((0,prev[0],prev[1]-.041),(0,y,t-.063),.002)
        if idx==2:
            pole.rod((0,-.47,.18),(0,y,t-.032),.002)
            pole.rod((0,y,.18),(0,-.61,.225),.006)
            stay('Driver',(0,-.606,.228),(0,y-.014,.186),(0,y-.008,t-.084))
        top=t-.075
        low=.169 if y>-.29 else .21
        n=3 if idx==1 and count==3 else 2
        for j in range(n):
            z=low+(top-low)*(j+1)/n
            width=w*(1-.215*j)
            pole.rod((-.43*width,y+.014+.09*width,z),(.43*width,y+.014-.09*width,z),.006)
            for side in [-1,1]:
                foot=(.5*side*width,y+.014-.105*side*width,z-(top-low)/n+.018)
                pole.rod(foot,(.094*side,y-.085,.064) if j==0 else
                         (.4*side*width,y+.014-.084*side*width,z-(top-low)/n),.0016)
            square('Sail%d%s'%(idx,['Low','High','Royal'][j]),y,z,width,(top-low)/n-.018)
        pole.finish()
    y,t,_=max(spars,key=lambda item:item[1])
    flag=Part('Pennant')
    flag.net(10,2,lambda u,v:((0,-.199*u,(v-.5)*.055*(1-.8*u)),u),'Flag')
    flag.finish((0,y,t-.029))


if __name__ == "__main__":
    for count in [1,2,3]:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        for name,color in dict(Oak=(.067,.029,.028), Brass=(.62,.295,.067),
                               Deck=(.28,.12,.047), Light=(1,.58,.14),
                               Canvas=(1,.78,.47), Flag=(.72,.062,.03)).items():
            mat=bpy.data.materials.new(name)
            mat.diffuse_color=(*color,1)
            mat.use_backface_culling=False
        hull()
        rig(count)
        bpy.ops.export_scene.gltf(filepath=str(OUT/f'voyager_{count}.glb'),
                                  export_animations=False,export_format='GLB')
