"""Kestrel leather over-armor. Input is the neutral creator export from measure_kestrel.gd.
Usage: python scripts/build_kestrel.py MEASUREMENTS [--plain]. Requires numpy and Pillow.
"""
import io, json, struct, sys
from pathlib import Path
import numpy as np
from PIL import Image
from math import pi
from numpy import sin,cos,exp,sqrt,abs,linspace as L
root=Path(__file__).resolve().parents[1]/'native/godot/creator'
work=Path(sys.argv[1])
plain='--plain' in sys.argv
def norm(x):
 return x/np.maximum(np.linalg.norm(x,axis=-1,keepdims=True),1e-10)
def vec(*x):return np.stack(np.broadcast_arrays(*x),-1)
def smooth(x):
 x=np.clip(x,0.,1.)
 return x*x*(3-2*x)
def mix(a,b,t):return a+(b-a)*t
def sample(x,xp,yp):return np.interp(x,xp,yp)
def read(name):return json.loads((work/('0'+name+'.json')).read_text())
# Retain the base skeleton including axis conversion, bind matrices and joint order.
raw=(root/'BaseTorso.bin').read_bytes()
k=20+struct.unpack_from('<I',raw,12)[0]
g=json.loads(raw[20:k])
skin=g['skins'][0]
access=g['accessors'][skin['inverseBindMatrices']]
off=g['bufferViews'][access['bufferView']].get('byteOffset',0)+access.get('byteOffset',0)
binary=bytearray(raw[k+8+off:k+8+off+64*access['count']])
g['accessors']=[dict(bufferView=0,componentType=5126,count=access['count'],type='MAT4')]
g['bufferViews']=[dict(buffer=0,byteLength=len(binary))]
skin['inverseBindMatrices']=0
g['nodes'][50]['children']=[48]
g['materials']=[];g['meshes']=[]
for key in ['textures','images','samplers','animations','extensionsUsed','extensionsRequired','extensions']:g.pop(key,None)
names=[g['nodes'][i]['name'] for i in skin['joints']]
def view(data):
 binary.extend(bytes(-len(binary)%4))
 g['bufferViews'].append(dict(buffer=0,byteOffset=len(binary),byteLength=len(data)))
 binary.extend(data)
 return len(g['bufferViews'])-1
def buf(data,kind,integer=False):
 ar=np.asarray(data,dtype='<u2' if integer else '<f4')
 assert np.all(np.isfinite(ar))
 acc=dict(bufferView=view(ar.tobytes()),componentType=5123 if integer else 5126,count=len(ar),type=kind)
 if kind=='VEC3':acc.update(min=ar.min(0).tolist(),max=ar.max(0).tolist())
 g['accessors'].append(acc)
 return len(g['accessors'])-1
def texture(rgb):
 data=io.BytesIO()
 Image.fromarray(np.clip(rgb,0,255).astype('uint8')).save(data,format='PNG')
 ix=len(g.setdefault('images',[]))
 g['images'].append(dict(bufferView=view(data.getvalue()),mimeType="image/png"))
 g.setdefault('textures',[]).append(dict(source=ix))
 return dict(index=ix)
# Tileable mottling and pebbled relief shared across the hide surfaces.
rng=np.random.default_rng(37)
def noise(n):
 a=rng.normal(size=(n,n))
 x=np.arange(512)*n/512
 i=x.astype(int);j=(i+1)%n;t=smooth(x-i)
 b=mix(a[:,i],a[:,j],t)
 return mix(b[i],b[j],t[:,None])
grain=noise(220)*.64+noise(116)*.37+noise(45)*.28
mottle=noise(9)+.58*noise(23)+.38*noise(64)
grey=texture(np.repeat((223+9*mottle+15*grain)[:,:,None],3,axis=2))
dx,dy=[np.roll(grain,1,a)-np.roll(grain,-1,a) for a in [1,0]]
relief=texture((norm(vec(dx*.31,-dy*.31,1))+1)*127.5)
rough=texture(vec(255,148+grain*19+mottle*8,0))
for i,(name,col) in enumerate([('HidePanel','3d2121'),('Oxblood','80402e'),('Welt','b56b42'),('Recess','2b1416'),('Antique','b67b4d'),('Caps','ead3a6')]):
 metal=i>=4
 pbr=dict(baseColorFactor=[(c/255)**2.2 for c in bytes.fromhex(col)]+[1.],metallicFactor=.68 if metal else 0.,roughnessFactor=.32 if metal else 1.)
 mat=dict(name=name,doubleSided=True,pbrMetallicRoughness=pbr)
 if not metal:
  pbr.update(baseColorTexture=grey,metallicRoughnessTexture=rough)
  mat.update(normalTexture=dict(**relief,scale=.34))
 g['materials'].append(mat)
# Radial support of horizontal sections through actual cloth triangles. Exclude
# the sleeves, fastenings and the removable belt. Fair the profile vertically.
def fit():
 global table
 hip=np.vstack([np.reshape(v,(-1,3)) for _,v,*_ in read('BaseLegs')[1]])
 hip=hip[hip[:,1]>.79]
 print('Hip contact',hip[hip[:,0].argmax()])
 n,d=read('BasicTunic')
 assert n==names
 tri=[]
 for idx in [0,3]:
  _,v,j,w,f=d[idx]
  tri.append(np.reshape(v,(-1,3))[np.reshape(f,(-1,3))])
 _,v,_,_,f=read('Blouse')[1][0]
 dress=np.reshape(v,(-1,3))[np.reshape(f,(-1,3))]
 tri.append(dress[(dress[:,:,1].max(1)>1.24)&(abs(dress[:,:,0]).min(1)<.158)])
 tri=np.concatenate(tri)
 a=tri.reshape(-1,3);b=np.roll(tri,1,axis=1).reshape(-1,3)
 phi=L(-pi,pi,181)
 dirs=vec(sin(phi),cos(phi))
 dots=dirs@dirs.T
 table=[]
 for y in L(1.00,1.46,93):
  mask=(a[:,1]<y)!=(b[:,1]<y)
  e=a[mask];f=b[mask]
  pts=e+(f-e)*((y-e[:,1])/(f[:,1]-e[:,1]))[:,None]
  limit=sample(y,[1.,1.13,1.32,1.44],[.208,.192,.183,.182])
  pts=pts[abs(pts[:,0])<limit][:,[0,2]]
  pts=np.concatenate([pts,pts*[-1,1]])
  support=(pts@dirs.T).max(0)+.010+.007*exp(-((y-1.33)/.048)**2)*np.maximum(dirs[:,1],0)
  table.append((support[:,None]/np.maximum(dots,.001)).min(0))
 table=np.array(table)
 for ax in [1,1,0,0,0]:
  table=(np.roll(table,1,ax)+2*table+np.roll(table,-1,ax))/4 if ax else np.vstack((table[:1],(table[:-2]+2*table[1:-1]+table[2:])/4,table[-1:]))
def at(a,y,h=0):
 u=(a/pi*90+90)%180;i=u.astype(int)
 v=np.clip((y-1)*200,0,91.999);j=v.astype(int)
 r=mix(mix(table[j,i],table[j,i+1],u-i),mix(table[j+1,i],table[j+1,i+1],u-i),v-j)+h
 return vec(r*sin(a),y,r*cos(a))
def panel(u,t,h=0):
 # u and t run from centre to flank and from hem to neckline.
 u,t=np.broadcast_arrays(u,t)
 x=abs(u)
 base=1.057-.039*exp(-(x/.32)**2)+.009*x
 crown=(1.365+.026*exp(-(x/.62)**2) if back else 1.419+.025*exp(-((x-.51)/.33)**2)-.029*exp(-(x/.21)**2)-.081*smooth((x-.56)/.44))
 y=mix(base,crown,t)
 if back:h=h+.014*exp(-(u/.31)**2-((y-1.369)/.062)**2)
 return at((pi-u*1.36) if back else u*1.36,y,h)
def grid(mat,p,uv=None,flip=False,shade=None):
 m,n=p.shape[:2]
 ids=np.arange(m*n).reshape(m,n)[:-1,:-1].ravel()
 faces=ids[:,None]+np.array([0,1,n,1,n+1,n])
 if flip:faces=faces.reshape(-1,3)[:,::-1]
 if uv is None:
  def lengths(a):return np.cumsum(np.linalg.norm(np.diff(p,axis=a,prepend=np.take(p,[0],axis=a)),axis=2),axis=a)
  uv=vec(lengths(1),lengths(0))/.29
 streams[mat].append((p.reshape(-1,3),faces.reshape(-1,3),uv.reshape(-1,2),np.ones(m*n) if shade is None else shade.ravel()))
def patch(m,u,t,h):
 u,t=np.meshgrid(u,t)
 grid(m,panel(u,t,h),vec(u*.209,t*.37)/.31,back)
def band(m,fn,n=38,flip=False):
 # Soft rolled shoulders, flat centre. Three cross sections for straps.
 t,u=np.meshgrid(L(0,1,n),np.array([-1.,-.76,.76,1.]),indexing='ij')
 surface=fn(t,u,.00185*(1-u*u))
 shade=np.where(abs(u)>.92,.20,.98)
 if m==3:shade[:]=1
 grid(m,surface,flip=flip,shade=shade)
def body():
 for s in [-1,1]:
  patch(0,L(s*.178,s,18) if s>0 else L(-1,-.178,18),L(0,1,24),0)
 for t in [L(0,.155,6),L(.835,1,6)]:patch(0,L(-.178,.178,11),t,0)
 for t in [0,.94]:patch(1,L(-1,1,55),L(t,t+.06,4),.0023)
 for u in [-1.,.912,-.24,.176]:patch(1,L(u,u+(.088 if abs(u)>.5 else .064),4),L(.0,1.,31),.002)
 for t in [0,1]:
  u,h=np.meshgrid(L(-1,1,55),[-.004,.0025])
  grid(3,panel(u,t,h))
 for u in [-1,1,-.178,.178]:
  h,t=np.meshgrid([-.004,.0025],L(.155,.835,22) if abs(u)<.5 else L(0,1,27))
  grid(3,panel(u,t,h))
 for t in [.155,.835]:
  u,h=np.meshgrid(L(-.18,.18,11),[-.004,.0023])
  grid(3,panel(u,t,h))
 for side in [-1,1]:
  def centre(t,u,h):
   phase=t*pi*3
   return panel(side*.143*sin(phase)+.072*u,.114+.768*t,.008+h+.004*side*cos(phase))
  band(1,centre,52)
def cross(t,u,h,s,y):
 a=s*(pi*.5+(t-.5)*.74)
 return at(a,y+.014*u,h+.004)
def strap(s):
 global back
 back=False
 a=panel(s*.515,.94,.004)
 back=True
 b=panel(s*.515,.945,.004)
 x=.108
 path=np.array([a,[x,1.46,.099],[x,1.49,.084],[x,1.516,.056],[x,1.53,.027],[x,1.533,-.012],[x,1.526,-.052],[x,1.515,-.085],[x,1.487,-.115],[x,1.45,-.126],b])
 path[1:-1,0]*=s

 dist=np.r_[0,np.cumsum(np.linalg.norm(np.diff(path,axis=0),axis=1))]
 def arc(t,u,h):
  q=t*dist[-1]
  p=vec(*(sample(q,dist,v) for v in path.T))
  normal=norm(np.cross(vec(1.,0.,0.),np.gradient(p,axis=0)))
  return p+vec(u*.015,0,0)+normal*h[...,None]
 band(1,arc,49)
 if not plain:braid(arc)
def harness():
 global back
 for back in [False,True]:
  body()
  if not plain:ornament()
 for s in [-1,1]:
  strap(s)
  for y in [1.091,1.196,1.309]:
   band(1,lambda t,u,h:cross(t,u,h,s,y),18,s<0)
   if not plain:buckle(s,y)
# Turned fittings. Local frames keep the metal tangent to the dressed surface.
def frame(s,t):
 p=panel(s,t,.006); y=norm(panel(s,t+.003)-panel(s,t-.003))
 n=norm(np.cross(panel(s+.002,t)-panel(s-.002,t),y))*(-1 if back else 1)
 return p,np.cross(y,n),y,n
def stud(p,x,y,z,r=.0056,m=5):
 a,h=np.meshgrid(L(0,pi*2,9),[0,.45,1.])
 # flare the foot, dome the cap
 f=sample(h,[0,.32,1],[1,.92,.09])
 grid(m,p+r*(x*(cos(a)*f)[...,None]+y*(sin(a)*f)[...,None]+z*(.63*h)[...,None]))
def clasp(p,x,y,z,rx,ry):
 a,h=np.meshgrid(L(0,2*pi,25),L(0,2*pi,6))
 wave=1+.068*cos(4*a)-.032*cos(8*a)
 grid(4,p+x*((rx*wave+.0031*cos(h))*cos(a))[...,None]+y*((ry*wave+.0031*cos(h))*sin(a))[...,None]+z*(.0031*sin(h))[...,None])
 for i in [-1,1]:
  stud(p+y*i*ry*1.045,x,y,z,.0044)
 t,v=np.meshgrid(L(0,2*pi,7),[-.99,0.,1.],indexing="ij")
 grid(4,p+x*(v*rx)[...,None]+y*(.0018*cos(t))[...,None]+z*(.003+.0018*sin(t))[...,None])
def buckle(s,y):
 p=at(np.array(pi*.5*s),np.array(y),.010)
 x=np.array([0.,0.,-s]);up=np.array([0.,1.,0.]);z=np.array([s,0.,0.])
 clasp(p,x,up,z,.019,.017)
 for sign in [-1,1]:
  stud(at(np.array(s*(pi/2+.314*sign)),np.array(y),.006),x,up,z,.0042)
  band(2,lambda t,u,h:at(s*(pi/2+.344*(2*t-1)),y+.009*sign*sin(t*4*pi)+.0024*u,h+.0068+.0016*sign*cos(t*4*pi)),25,s<0)
def braid(arc):
 for i in range(3):
  def strand(t,u,h):
   phase=t*16*pi+i*2*pi/3
   return arc(t,.72*sin(phase)+.262*u,.0034+h+.0019*sin(2*phase))
  band(2 if i==1 else 1,strand,82)
# Draw shaped flanges and knotwork in each panel's local coordinates.
def ornament():
 for s in [-1,1]:
  def ribbon(mat,path,w,height,n=35):
   def ribbon_fn(t,u,h):
    a,b=path(t)
    dx=np.gradient(a,axis=0)*.203
    dy=np.gradient(b,axis=0)*.35
    length=np.maximum(np.hypot(dx,dy),.0001)
    return panel(s*(a+u*w*dy/length/.203),b-u*w*dx/length/.35,h+height)
   band(mat,ribbon_fn,n,(s<0)!=back)
  def rail(t):return .48-.102*sin(t*pi)+.045*t,t*.938+.029
  ribbon(3,rail,.015,.003)
  ribbon(1,rail,.012,.005)
  for i in [-1,1]:
   ribbon(2,lambda t:(rail(t)[0]+.048*i,rail(t)[1]),.001,.0065)
  # Paired swept feathers with a hooked return at the waist.
  def line(mat,points,w,h,n=36):
   knots=np.array(points)
   def curve(t):
    q=t*(len(knots)-1)
    j=np.minimum(q.astype(int),len(knots)-2)
    u=(q-j)[...,None]
    a,b,c,d=(knots[np.clip(j+i,0,len(knots)-1)] for i in [-1,0,1,2])
    val=.5*(2*b+(c-a)*u+(2*a-5*b+4*c-d)*u*u+(3*b-a-3*c+d)*u**3)
    return val[...,0],val[...,1]
   ribbon(mat,curve,w,h,n)
  line(1,[(.04,.088),(.27,.108),(.46,.212),(.73,.297),(.818,.22),(.699,.186),(.644,.41),(.76,.681),(.925,.793)],.009,.0035,55)
  line(1,[(.154,.722),(.334,.756),(.541,.827),(.758,.816),(.846,.70),(.73,.648),(.624,.72),(.688,.757)],.008,.0043,45)
  line(2,[(.795,.832),(.872,.762),(.857,.648),(.725,.55)],.0032,.003,23)
  line(1,[(.373,.687),(.292,.538),(.318,.405),(.4,.289)],.007,.0032,24)
  line(2,[(.15,.094),(.31,.154),(.437,.294)],.002,.0054,17)
  for i in L(.005,.981,13):
   u,t=rail(i)
   p,x,y,z=frame(s*u,t)
   stud(p+z*.001,x,y,z,.0061,5)
  if not back:
   p,x,y,z=frame(s*.523,.947)
   clasp(p+z*.005,x,y,z,.019,.021)
  # Contrast binding on the perimeter, rest on top of the oxblood turn.
  for edge in [.047,.951]:
   ribbon(2,lambda t:(t,0*t+edge),.00145,.0037,40)
  def plait(t,u,h):
   q=t*3*pi
   return panel(s*.164*sin(q+1.46)+u*.032,.132+.735*t,.0085+.0043*s*sin(q)+h)
  band(2,plait,54)
  # Punched dots and a leaf-shaped return around each end of the aperture.
  for edge in [0,1]:
   def leaf(t,u,h):
    a=pi*.5*t
    return panel(s*(.199+.033*u)*cos(a),(.756 if edge else .225)+(1 if edge else -1)*(.126+.019*u)*sin(a),.009+h)
   band(1,leaf,16,(s<0)!=(back!=bool(edge)))
  for uu,tt in [( .7,.253),(.753,.73)]:
   p,x,y,z=frame(s*uu,tt)
   stud(p,x,y,z,.0039,4)
def emit(name):
 idx=len(g['meshes'])
 g['nodes'][50]['children'].append(49 if not idx else len(g['nodes']))
 if idx:g['nodes'].append({})
 g['nodes'][g['nodes'][50]['children'][-1]]=dict(mesh=idx,name=name,skin=0)
 out=[]
 g['meshes'].append(dict(name=name,primitives=out))
 total=0
 for mat,seq in enumerate(streams):
  if not seq:continue
  points=[];faces=[];uv=[];tint=[];offset=0
  for v,f,tex,luma in seq:
   tint.append(luma)
   points.append(v);faces.append(f+offset);uv.append(tex);offset+=len(v)
  assert offset<65535
  p=np.vstack(points);f=np.vstack(faces)
  normals=np.zeros_like(p)
  face=np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]])
  for col in f.T:np.add.at(normals,col,face)
  normals=norm(normals)
  normals[np.linalg.norm(normals,axis=1)<.1]=[0,1,0]
  # Continuous weights across seams, buckles and rivets on the four torso joints.
  rows=[(.99,1,0,0,0),(1.062,.537,.463,0,0),(1.094,.34,.66,0,0),(1.126,.173,.768,.059,0),(1.155,.061,.75,.189,0),(1.189,0,.548,.452,0),(1.271,0,.04,.96,0),(1.328,0,0,.869,.131),(1.377,0,0,.477,.523),(1.417,0,0,.154,.846),(1.45,0,0,0,1)]
  rows=np.array(rows)
  weights=vec(*(sample(p[:,1],rows[:,0],row) for row in rows.T[1:]))
  joints=np.tile([names.index(x) for x in ('Hips','Spine_01','Spine_02','Spine_03')],(len(p),1))
  # Transfer clavicle-area influence to strap edges as the sleeve swings.
  top=p[:,1]>1.452
  arm=smooth((p[top,1]-1.452)/.065)*np.clip((abs(p[top,0])-.091)/.048,0,1)*.21
  joints[top,0]=np.where(p[top,0]>0,names.index('Shoulder_L'),names.index('Shoulder_R'))
  weights[top,0]=arm
  weights[top,3]-=arm
  assert weights.min()>-1e-6 and np.allclose(weights.sum(axis=1),1)
  luma=np.concatenate(tint)
  attr=dict(COLOR_0=buf(vec(luma,luma,luma,1),'VEC4'),POSITION=buf(p,'VEC3'),NORMAL=buf(normals,'VEC3'),TEXCOORD_0=buf(np.vstack(uv),'VEC2'),JOINTS_0=buf(joints,'VEC4',True),WEIGHTS_0=buf(weights,'VEC4'))
  out.append(dict(attributes=attr,material=mat,indices=buf(f.ravel(),'SCALAR',True)))
  total+=len(f)
 print(name,total,'triangles')
streams=[[] for i in range(6)]
fit();harness();emit('Kestrel')
binary.extend(bytes(-len(binary)%4))
g['buffers']=[dict(byteLength=len(binary))]
g['asset']=dict(version='2.0',generator='Adventure Party Kestrel')
s=json.dumps(g,separators=(',',':')).encode()
s+=b' '*(-len(s)%4)
data=struct.pack('<4sIII4s',b'glTF',2,28+len(s)+len(binary),len(s),b'JSON')+s+struct.pack('<I4s',len(binary),b'BIN\0')+binary
(root/'Kestrel.bin').write_bytes(data)

