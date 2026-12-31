"""Works out where the leaves grow on one of the bay's oak models (#1154).

    py tools/terrain/bay/leaf_spots.py <model folder under assets/third_party/tripo> <most leaves> \
            <lowest share of the height they grow at> <out.raw>

Spots are spread evenly over the model's green faces: a place in shares of its box (the middle of
its foot is 0) and the way that face looks. lay_leaves.gd packs them for the game.
"""
import sys,json,struct,numpy as np,glob
from PIL import Image
name,count=sys.argv[1],int(sys.argv[2]); d='assets/third_party/tripo/'+name+'/'
b=open(d+'model.glb','rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); bin_=b[20+n+8:]
T={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1',5122:'<i2',5120:'i1'}; W={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
def acc(i):
    a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; t=np.dtype(T[a['componentType']]); w=W[a['type']]
    o=v.get('byteOffset',0)+a.get('byteOffset',0); st=v.get('byteStride',t.itemsize*w)
    raw=np.frombuffer(bin_,np.uint8,count=st*(a['count']-1)+t.itemsize*w,offset=o)
    idx=(np.arange(a['count'])[:,None]*st+np.arange(t.itemsize*w)); r=raw[idx].copy().view(t).reshape(-1,w).astype('f8')
    if a.get('normalized'): r/= {5123:65535,5121:255,5122:32767,5120:127}[a['componentType']]
    return r
P=[];U=[]
def mat(nd):
    if 'matrix' in nd: return np.array(nd['matrix']).reshape(4,4).T
    M=np.eye(4); q=nd.get('rotation',[0,0,0,1]); x,y,z,w=q
    R=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
    M[:3,:3]=R*np.array(nd.get('scale',[1,1,1])); M[:3,3]=nd.get('translation',[0,0,0]); return M
def walk(i,M):
    nd=j['nodes'][i]; M=M@mat(nd)
    if 'mesh' in nd:
        for p in j['meshes'][nd['mesh']]['primitives']:
            v=acc(p['attributes']['POSITION'])@M[:3,:3].T+M[:3,3]; uv=acc(p['attributes']['TEXCOORD_0'])
            f=acc(p['indices']).astype(int).reshape(-1,3); P.append(v[f]); U.append(uv[f])
    for c in nd.get('children',[]): walk(c,M)
for r in j['scenes'][0]['nodes']: walk(r,np.eye(4))
P=np.concatenate(P);U=np.concatenate(U)
im=np.asarray(Image.open(glob.glob(d+'*.jpg')[0]).convert('RGB').resize((1024,1024))).astype('f8')
uv=U.mean(1)%1; c=im[(uv[:,1]*1023).astype(int),(uv[:,0]*1023).astype(int)]
lo,hi=P.reshape(-1,3).min(0),P.reshape(-1,3).max(0); mid=P.mean(1); tall=(mid[:,1]-lo[1])/(hi[1]-lo[1])
green=(c[:,1]>c[:,0]*1.02)&(c[:,1]>c[:,2]*1.15)
yellow=(c[:,0]>c[:,2]*1.9)&(c[:,1]>c[:,2]*1.7)&(c[:,1]>c[:,0]*.82)
leaf=(green|yellow)&(tall>float(sys.argv[3]))
N=np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]); A=np.linalg.norm(N,axis=1); N/=np.maximum(A,1e-12)[:,None]
print(name,'faces',len(P),'leaf share of area %.2f'%(A[leaf].sum()/A.sum()),'size',(hi-lo).round(3))
rng=np.random.default_rng(7); w=A*leaf; w/=w.sum()
k=rng.choice(len(P),count*6,p=w); r=rng.random((len(k),2)); s=np.sqrt(r[:,:1]); bar=np.concatenate([1-s,s*(1-r[:,1:]),s*r[:,1:]],1)
pt=(P[k]*bar[:,:,None]).sum(1); nn=N[k]
keep=[];gap=np.sqrt(A[leaf].sum()/2/count)*.72;cells={}
for i,q in enumerate(pt):
    key=tuple((q/gap).astype(int)); near=False
    for a in (-1,0,1):
        for b_ in (-1,0,1):
            for e in (-1,0,1):
                for m in cells.get((key[0]+a,key[1]+b_,key[2]+e),()):
                    if ((pt[m]-q)**2).sum()<gap*gap: near=True
    if near: continue
    cells.setdefault(key,[]).append(i); keep.append(i)
    if len(keep)>=count: break
# in shares of the box: middle of the foot at 0
size=hi-lo; o=(pt[keep]-np.array([(lo[0]+hi[0])/2,lo[1],(lo[2]+hi[2])/2]))/size
np.concatenate([o,nn[keep]],1).astype('<f4').tofile(sys.argv[4]); print(len(keep),'leaves')
