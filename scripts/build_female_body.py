"""Build the neutral mesh, animation weights and control fields from the approved Honey study.
Run from Blender 5.1 with -- /absolute/path/to/HoneyWidth. The output stays in the study.
"""
import sys
from pathlib import Path

study_path=Path(sys.argv[sys.argv.index('--')+1]).resolve()
__file__=str(study_path/'series_model.py')
exec(compile(Path(__file__).read_text(encoding='utf-8-sig'),__file__,'exec'))

from mathutils.bvhtree import BVHTree
import io
S=1625.6/1.84896
# Invert the A-pose operation in Honey's original fitting script.
def unpose(v):
 p=v/S
 a=np.where((abs(p[:,0])>.23)&(p[:,2]>.95),.388,0.)
 r=np.abs(p[:,0])-.171
 h=p[:,2]-1.45
 for j in range(24):
  X=.171+r*np.cos(a)-h*np.sin(a)
  Z=1.45+r*np.sin(a)+h*np.cos(a)
  w=np.clip((X-.137)/.105,0,1)*np.clip((Z-1.22)/.12,0,1)
  a=.388*w*w*(3.-2.*w)
 return np.c_[np.sign(p[:,0])*X,Z+.002,-p[:,1]],a
P,rot=unpose(q0)
rot*=np.sign(xx)
def transform(field):
 a,b,c=field.T/S
 return np.c_[a*np.cos(rot)-c*np.sin(rot),c*np.cos(rot)+a*np.sin(rot),-b]
def expand(d):
 out=np.zeros_like(q0[:prior_count])
 if d.ndim==1:d=np.c_[d,d*0,d*0]
 if len(d)==n:
  out[:M]=extend(d)[keep_idx]
  for side,start in [(1,M),(-1,M+len(V))]:
   ids=(abs(wkeep)<.01)&(refhand[:M,0]*side>550.)
   out[start:start+len(V)]=out[:M][ids].mean(0)
 else:out[:len(d)]=d
 return densify(out)
pack=io.BytesIO()
def raw_array(a,t='<f4'):
 a=np.ascontiguousarray(a,dtype=t)
 assert np.isfinite(a).all()
 pack.write(a.tobytes())
def integer(v):pack.write(struct.pack('<I',v))
def word(key):
 b=key.encode('utf8');integer(len(b));pack.write(b)
word("HoneyBody1")
integer(len(P));raw_array(P)
# Give surfaces their original material slots. Share the same motion and
# skin weights across the wrist, boot opening and subdivided calf join.
cols=densify(np.vstack((handcolors,np.ones((len(feet),4)))))
parts=np.where(zz[F].mean(1)<305.92,3,np.where(zz[F].mean(1)<960,1,np.where(((F>=M)&(F<B)).any(1),2,0)))
roles=(cols[F,0].mean(1)<.25).astype(int)
parts[(parts==1)&(roles==0)&(zz[F].mean(1)>800)]=0
assert np.all(roles[parts>=2]==0)
total=0
def target_data(i):
 a=doc['accessors'][i]
 r=read(i).copy() if 'bufferView' in a else np.zeros((a['count'],3))
 if 'sparse' in a:
  s0=a['sparse']
  def unpack(v,dt,n0):
   return np.frombuffer(raw,dt,s0['count']*n0,begin+doc['bufferViews'][v['bufferView']].get('byteOffset',0)+v.get('byteOffset',0))
  indices=unpack(s0['indices'],{5121:'u1',5123:'<u2',5125:'<u4'}[s0['indices']['componentType']],1)
  r[indices]=unpack(s0['values'],'<f4',3).reshape(-1,3)
 return r
for slot,key in enumerate(['BaseTorso','BaseLegs','Hands','Feet']):
 load_glb('rowan.glb' if key=='Hands' else key+'.bin')
 node=next(o for o in doc['nodes'] if o.get('name') in [key,'Part_'+key])
 joint_names=[doc['nodes'][i]['name'] for i in doc['skins'][node['skin']]['joints']]
 assert joint_names==names0,(key,joint_names)
 primitives=doc['meshes'][node['mesh']]['primitives']
 word(key);integer(len(primitives))
 for mat,prim in enumerate(primitives):
  trs=F[(parts==slot)&(roles==mat)]
  total+=len(trs)
  ids,localtri=np.unique(trs,return_inverse=True)
  localtri=localtri.reshape(-1,3)
  # Barycentric transfer from the active rig, including knee/toe pose targets.
  attr=prim['attributes']
  vertices=read(attr['POSITION']).astype(float)
  faces=read(prim['indices']).ravel().reshape(-1,3)
  bvh=BVHTree.FromPolygons(vertices.tolist(),faces.tolist(),all_triangles=True)
  hits=[bvh.find_nearest(Vector(q)) for q in P[ids]]
  tri=faces[[v[2] for v in hits]]
  coords=np.array([list(v[0]) for v in hits])
  a,b,c=vertices[tri].transpose(1,0,2)
  basis=np.stack((b-a,c-a),axis=2)
  uv=np.einsum('ijk,ik->ij',np.linalg.pinv(basis),coords-a)
  factors=np.clip(np.c_[1.-uv.sum(1),uv],0,1)
  factors/=factors.sum(1,keepdims=True)
  joints=read(attr['JOINTS_0']).astype(int)
  wt0=read(attr['WEIGHTS_0']).astype(float)
  full=np.zeros((len(ids),len(names0)))
  for j in range(3):
   np.add.at(full,(np.arange(len(ids))[:,None],joints[tri[:,j]]),wt0[tri[:,j]]*factors[:,j,None])
  if key in ['BaseTorso','Hands']:
   for side,suffix in [(1,'_L'),(-1,'_R')]:
    idx=np.where((P[ids,0]*side>.738)&(P[ids,0]*side<.822))[0]
    t=np.clip((side*P[ids[idx],0]-.738)/.084,0,1)
    full[idx]=0.
    full[idx,names0.index("Hand"+suffix)]=t
    full[idx,names0.index("Elbow"+suffix)]=1-t
  j4=np.argsort(-full,axis=1)[:,:4]
  w4=np.take_along_axis(full,j4,axis=1)
  assert w4.sum(1).min()>.88
  w4/=w4.sum(1,keepdims=True)
  integer(len(ids));raw_array(ids,'<i4');integer(localtri.size);raw_array(localtri[:,[0,2,1]],'<i4')
  raw_array(j4,'<i4');raw_array(w4)
  integer(len(prim.get('targets',[])))
  for target in prim.get('targets',[]):
   raw_array((target_data(target['POSITION'])[tri]*factors[:,:,None]).sum(1))
  print(key,mat,len(ids),len(trs),'offset mm',np.percentile([h[3]*1000 for h in hits],[50,95,100]),flush=True)
assert total==len(F)
# Sparse displacement bases. Independent sliders use the original five anchors.
fields={}
def addfield(key,d,absolute=False):
 if not absolute:d=transform(expand(d) if len(d)!=len(P) else d)
 assert d.shape==P.shape and np.isfinite(d).all()
 fields[key]=d.copy()
for j in (0,1,3,4):
 for key,data in [('hip',dx[j]),('thigh',thighStudy['dx_mm'][2,j]),('rib',ribdx(signed[j])),('arm',arm(signed[j])-neutral),('shoulder',shdx(signed[j]))]:
  addfield(key+str(j),data)
for j in range(1,5):
 for key,data in [('glute',scale[j]),('rise',height[j]),('belly',ab[j])]:addfield(key+str(j),data)
addfield('thighGain',thighStudy['dx_mm'][0,4]-thighStudy['dx_mm'][2,4])
addfield('waist',delta);addfield('soft',soft)
for key,d0 in [('wrist',handsize(0,100)-refhand),('hand',handsize(100)-refhand),('fore',handsize(0,0,100)-refhand),('thin',handsize(0,0,-100)-refhand)]:
 addfield(key,d0)
addfield('forelin',np.vstack([lin[keep_idx],np.zeros((2*len(V),3))]))
addfield('forecurve',np.vstack([quad[keep_idx],np.zeros((2*len(V),3))]))
for key,d0 in [('calf',D),('calfArc',round_delta),('ankle',ankle_d),('foot',foot_d)]:
 addfield(key,d0)
# Hand/shoulder translation is horizontal in the bind pose as well.
for j in (0,1,3,4):
 dd=expand(shdx(signed[j]))
 addfield('shoulder'+str(j),np.c_[dd[:,0],dd[:,0]*0,dd[:,0]*0]/S,True)
for j in [4,6,*range(7,19)]:addfield('b'+str(j),shapes[j,0]*1000.)
data=(OUT/'Lab/width.dat').read_bytes()
count,num,rows,cols0=struct.unpack_from('<IIII',data)
widths=np.frombuffer(data,'<f4',n*(num+3)*4,16).reshape(num+3,-1)
for i,row in enumerate(widths):addfield('w'+str(i),row[:n]*1000)
integer(num);raw_array(np.frombuffer(data,'<f4',rows*cols0,16+widths.nbytes))
def vertical(t):return np.c_[t*0,t/S,t*0]
addfield('leg',vertical(72*legs),True)
addfield('torso',vertical(44*torso),True)
f=weights(q0)
hip=f[:,0]*(-k*(zz-floor))+f[:,1]*(-k*(seat-floor)+d/rise*(zz-seat))+f[:,2]*(k*(crown-zz))
addfield('length',vertical(hip),True)
integer(len(fields))
for key,data in fields.items():
 ids=np.flatnonzero(norm(data)>1.e-8)
 print(key,len(ids),round(norm(data).max()*1000,3))
 word(key);integer(len(ids));raw_array(ids,'<i4');raw_array(data[ids])
# Sparse lookup for continuous garment deformation. Cache nearest surface
# anchors in bind space. Runtime interpolates the eight neighboring cells.
from mathutils.kdtree import KDTree
tree=KDTree(len(active))
for i in active:tree.insert(Vector(P[i]),int(i))
tree.balance()
grid=np.zeros((30,74,81),np.int32)
for iz,iy,ix0 in np.ndindex(grid.shape):
 pt=((ix0-40)*.025,iy*.025,(iz-13)*.025)
 grid[iz,iy,ix0]=tree.find(Vector(pt))[1]
raw_array(grid,'<i4')
(OUT/'FemaleBody.bin').write_bytes(pack.getvalue())
print('wrote',len(pack.getvalue()),len(fields),len(F))
