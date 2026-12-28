"""Export shoulder-local distance fields in garment metres, sampled in bind pose."""
from pathlib import Path
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
F=Path(__file__).parent
def geometry(name):
 parts={}
 with (F/'Runtime'/(name+'.bin')).open('rb') as f:
  while length:=int.from_bytes(f.read(4),'little'):
   key=f.read(length).decode('ascii')
   count,indices=struct.unpack('<II',f.read(8))
   p=np.fromfile(f,'<f4',3*count).reshape(-1,3)
   f.seek(16*count,1)
   parts[key]=(p,np.fromfile(f,'<i4',indices).reshape(-1,3))
 return parts
import struct
dest=F/'Finish'
dest.mkdir(exist_ok=True)
step=.005
size=(57,77,81)
low=np.array([-.14,-.235,-.20])
for name in ['AustrianRoll','HoneyRoll','AustrianLong','HoneyLong']:
 parts=geometry(name)
 with (dest/(name+'.sdf')).open('wb') as f:
  f.write(struct.pack('<3If3f',*size,step,*low))
  for s in [1,-1]:
   pivot=np.array([s*.182,1.46,-.054] if 'Austrian' in name else [s*.148,1.296,-.032])
   f.write(pivot.astype('<f4').tobytes())
   for key in ['Chest','Sleeve '+str(s)]:
    p,t=parts[key]
    tree=BVHTree.FromPolygons(p-pivot,t[:,::-1].copy(),all_triangles=True)
    a=np.full(size[::-1],.055,dtype='<f2')
    for iz,iy,ix in np.ndindex(a.shape):
     pt=Vector((ix*step+low[0],iy*step+low[1],iz*step+low[2]))
     v,n,idx,d=tree.find_nearest(pt,.055)
     if v is not None:a[iz,iy,ix]=d if (pt-v).dot(n)>0 else -d
    a.tofile(f)
    print(name,s,key,(a<0).sum(),flush=True)
