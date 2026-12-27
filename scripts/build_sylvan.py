"""Build the woodland elf using the creator's matching rigged templates."""
import json,struct,base64,numpy as np
from pathlib import Path
import os
os.chdir(Path(__file__).resolve().parents[1]/"native/godot/creator")
lib=json.loads(Path('portraits.json').read_text())
def read(k):
 global g,b
 d=base64.b64decode(lib[k]) if k in lib else Path(k).read_bytes();i=20+struct.unpack_from('<I',d,12)[0];g=json.loads(d[20:i]);b=bytearray(d[i+8:])
def arr(i):
 a=g['accessors'][i];v=g['bufferViews'][a['bufferView']]
 return np.frombuffer(b,{5126:'f',5123:'H',5125:'I',5121:'B'}[a['componentType']],a['count']*{'VEC3':3,'VEC2':2,'SCALAR':1,'VEC4':4}[a['type']],v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)

def save(name):
 j=json.dumps(g,separators=(',',':')).encode()
 j+=b' '*(-len(j)%4)
 Path(name+'.bin').write_bytes(struct.pack('<4sIII4s',b'glTF',2,28+len(j)+len(b),len(j),b'JSON')+j+struct.pack('<I4s',len(b),b'BIN\0')+b)
def points(p):
 i=p['attributes']['POSITION']
 v=arr(i)
 return v,g['accessors'][i]
def bounds(v,a):
 a.update(min=v.min(0).tolist(),max=v.max(0).tolist())
from math import sin, cos, tau
# Preserve the skeleton, forearms and exposed neckline from the matching body.
def body(k,name):
 read(k)
 n=next(n for n in g['nodes'] if n['name']==name)
 p=g['meshes'][n['mesh']]['primitives'][0]
 v=arr(p['attributes']['POSITION'])
 f=arr(p['indices']).reshape(-1,3)
 # Retain original triangles across the V and neck ring, including a margin
 # under the collar. Preserve skin normals and four weights verbatim.
 forearms=np.min(abs(v[f,0]),axis=1)>.455
 neck=(np.min(abs(v[f,0]),axis=1)<.093)&(np.max(v[f,1],axis=1)>1.449)
 if name=='Part_MaleBaseTorso':
  # Only the front V opens below the neck ring. Omit buried upper-back
  # faces so the shoulder cannot expose their outer corners in motion.
  neck &= (np.mean(v[f,2],axis=1)>-.012) | ((np.max(abs(v[f,0]),axis=1)<.088)&(np.min(v[f,2],axis=1)>-.105))
 f=f[forearms|neck]
 ids,ind=np.unique(f.flatten(),return_inverse=True)
 names=[g['nodes'][i]['name'] for i in g['skins'][n['skin']]['joints']]
 return v[ids],arr(p['attributes']['NORMAL'])[ids],[[names[i] for i in row] for row in arr(p['attributes']['JOINTS_0'])[ids]],arr(p['attributes']['WEIGHTS_0'])[ids],ind.flatten()
arms=[body('BaseTorso.bin','BaseTorso'),body('rowan.glb','Part_MaleBaseTorso')]
read('BaseTorso.bin')
names=[g['nodes'][i]['name'] for i in g['skins'][0]['joints']]
bind=bytes(b[g['bufferViews'][10].get('byteOffset',0):][:64*len(names)])
b=bytearray(bind)
g['accessors']=[dict(bufferView=0,componentType=5126,count=len(names),type='MAT4')]
g['bufferViews']=[dict(buffer=0,byteLength=len(b))]
g['skins'][0]['inverseBindMatrices']=0
g['meshes']=[]
g['nodes'][50]['children']=[48]
g['materials']=g['materials'][:1]
for mat,color in [('Forest','323625'),('Collar','722e26'),('Leather','965e3f'),('Brass','c58c41'),('Cuff','aa704a'),('Sole','281d19'),('Belt','663922')]:
 g['materials'].append(dict(name=mat,doubleSided=True,pbrMetallicRoughness=dict(baseColorFactor=[(c/255)**2.2 for c in bytes.fromhex(color)]+[1],metallicFactor=.6 if mat=='Brass' else 0,roughnessFactor=.38 if mat=='Brass' else .79)))
def buf(vals,kind,integer=False):
 raw=np.asarray(vals,dtype='<u2' if integer else '<f4')
 b.extend(bytes(-len(b)%4))
 a=dict(bufferView=len(g['bufferViews']),componentType=5123 if integer else 5126,count=len(raw),type=kind)
 if kind=='VEC3':bounds(raw,a)
 g['accessors'].append(a)
 g['bufferViews'].append(dict(buffer=0,byteOffset=len(b),byteLength=raw.nbytes))
 b.extend(raw.tobytes())
 return len(g['accessors'])-1
def part(name):
 global streams,uv
 uv={}
 streams={}
 idx=len(g['meshes'])
 g['nodes'][50]['children'].append(49 if not idx else len(g['nodes']))
 if idx:g['nodes'].append({})
 g['nodes'][g['nodes'][50]['children'][-1]]=dict(mesh=idx,name=name,skin=0)
 g['meshes'].append(dict(name=name,primitives=[]))
def emit(mat,v,n,j,w,f):
 attrs={} if mat in (1,3,5) else dict(POSITION=buf(v,'VEC3'),NORMAL=buf(n,'VEC3'),JOINTS_0=buf(j,'VEC4',True),WEIGHTS_0=buf(w,'VEC4'))
 if mat in (1,3,5):
  coords=uv[mat]
  # Split only the UV seam, retaining the same smooth normals.
  remap={}
  for k in range(0,len(f),3):
   ids=f[k:k+3]
   if max(coords[i][0] for i in ids)-min(coords[i][0] for i in ids)<.6:continue
   for h,i in enumerate(ids):
    if coords[i][0]>.01:continue
    if i not in remap:
     remap[i]=len(coords);coords.append((1.,coords[i][1]))
    f[k+h]=remap[i]
  # Repack once after duplicating seam vertices.
  used=np.arange(len(coords))
  if mat==1 and not male:
   used,compact=np.unique(f,return_inverse=True)
   f=compact.flatten().tolist()
  for key,src in [('POSITION',v),('NORMAL',n),('JOINTS_0',j),('WEIGHTS_0',w)]:
   data=np.asarray(src)
   attrs[key]=buf(np.vstack([data,data[list(remap)]])[used],'VEC3' if data.shape[1]==3 else 'VEC4',key=='JOINTS_0')
  # Tag sleeves after UV seam splitting for the gravity shader.
  if mat==1:
   source_ids=list(range(len(v)))+list(remap)
   for i,src in enumerate(source_ids):
    if src>=len(hip+upper)*80:
     u,edge=coords[i]
     coords[i]=(u+(2 if v[src][0]<0 else 0),-1-edge)
  attrs['TEXCOORD_0']=buf(np.asarray(coords)[used],'VEC2')
 g['meshes'][-1]['primitives'].append(dict(attributes=attrs,indices=buf(f,'SCALAR',True),material=mat))
def finish():
 for mat,(v,j,w,f) in streams.items():
  v=np.array(v);n=np.zeros_like(v);a,c,d=np.array(f).reshape(-1,3).T
  normal=np.cross(v[c]-v[a],v[d]-v[a])
  for idx in [a,c,d]:np.add.at(n,idx,normal)
  if mat==1 and not male:
   for u0,u1 in seams:n[u0]=n[u1]=n[u0]+n[u1]
  n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-10)
  emit(mat,v,n,j,w,f)
def blend(a,c,t):
 t=min(1,max(0,t))
 return ([names.index(a),names.index(c),0,0],[1-t,t,0,0])
def loft(mat,rows,fn,N=40,rev=False):
 v,j,w,f=streams.setdefault(mat,([],[],[],[]))
 for r,row in enumerate(rows):
  for i in range(N):
   if mat in (1,3,5):
    # UV.y is distance from the cut edge in metres.
    edge=row[0]-.724 if fn==torso else .535-row[0]
    uv.setdefault(mat,[]).append((i/N,edge if mat==1 else (row[0]-.36)/.09 if mat==5 else row[0]/.46))
   pos,(bones,weights)=fn(row,tau*i/N)
   u=len(v);v.append(pos);j.append(bones);w.append(weights)
   if r:
    h=u+1 if i<N-1 else u-N+1
    tri=[u-N,h-N,u,u,h-N,h]
    f.extend(tri[::-1] if rev else tri)
def set_in_sleeves():
 # Cut two 48-edge armholes in the body loft. The first sleeve ring
 # shares positions, normals and skin weights across its entire UV seam.
 v,j,w,f=streams[1]
 first=len(hip+upper)*80
 rows=len(sleeve_rows)
 lower=len(hip)+5 # chest at 1.38 m
 upper_row=lower+3
 seams=[]
 faces=np.asarray(f).reshape(-1,3)
 keep=np.ones(len(faces),dtype=bool)
 for hand,sign in enumerate((1,-1)):
  at=lambda row,col:row*80+(col*sign)%80
  ring=[at(upper_row,col) for col in range(22,12,-1)]
  ring.extend(at(row,12) for row in range(upper_row,lower,-1))
  ring.extend(at(lower,col) for col in range(12,33))
  ring.extend(at(row,33) for row in range(lower,upper_row))
  ring.extend(at(upper_row,col) for col in range(33,22,-1))
  assert len(ring)==48
  body=faces.max(1)<first
  # Test all corners. Averaging columns 79, 0, 0 would cut the center seam.
  cols=faces*sign%80
  inside=np.all((cols>=12)&(cols<=33),axis=1)
  row=(faces//80).mean(1)
  keep &= ~(body & (row>lower)&(row<upper_row)&inside)
  start=first+hand*rows*48
  for i,src in enumerate(ring):
   a=i*tau/48
   # Front of armhole slopes out over the chest. Drop the underside
   # into the armpit, keeping the seam inside the outer deltoid.
   target=[sign*(.141-.019*cos(a)),1.443+.078*cos(a),-.019+.102*sin(a)]
   v[src]=(.24*np.asarray(v[src])+.76*np.asarray(target)).tolist()
   j[src],w[src]=blend('Spine_03','Shoulder_L' if sign>0 else 'Shoulder_R',.12+.11*cos(a))
   seams.append((src,start+i))
 # Smooth the joined surface before splitting the UVs. Retain the neckline
 # and front opening, and keep the lower sleeve rings on the measured arm.
 weld=np.arange(len(v))
 for src,dup in seams:weld[dup]=src
 linked=weld[faces[keep]]
 # Only the neckline, hem and two cuffs may be open.
 edges=np.vstack([linked[:,[0,1]],linked[:,[1,2]],linked[:,[2,0]]])
 _,counts=np.unique(np.sort(edges,axis=1),axis=0,return_counts=True)
 assert np.all(counts<=2) and np.count_nonzero(counts==1)==2*80+2*48, np.unique(counts,return_counts=True)
 near=[set() for _ in v]
 for a,b0,c in linked:
  near[a].update((b0,c));near[b0].update((a,c));near[c].update((a,b0))
 seam={k for k,_ in seams}
 p=np.array(v)
 region=[i for i in range(len(p)) if near[i] and (i in seam or
   (i<first and lower<=i//80<=upper_row and .087<abs(p[i,0])) or
   (i>=first and abs(p[i,0])<.212))]
 for _ in range(4):
  p[region]=.56*p[region]+.44*np.array([p[list(near[i])].mean(0) for i in region])
 for src,dup in seams:
  p[dup]=p[src];j[dup]=j[src];w[dup]=w[src]
 # Discard the buried faces. Compact vertex data after splitting UVs.
 v[:]=p.tolist()
 f[:]=faces[keep].flatten().tolist()
 return seams

for male in range(2):
 prefix='Male' if male else ''
 part(prefix+'SylvanTunic')
 v,n,j,w,f=arms[male]
 emit(0,v,n,[[names.index(x) for x in row] for row in j],w,f)
 def torso(row,a):
  y,width,front,rear=row
  t=max(0,(1.08-y)/.35)
  wave=cos(12*a)
  x=sin(a)*(width+.006*t*wave)
  z=(front-rear)/2+cos(a)*((front+rear)/2+.006*t*wave)
  if y<1.02:
   z+=min(1,(1.02-y)*7)*(.028 if z>0 else -.025)*abs(sin(2*a))**2
   x*=1+.04*t
   if cos(a)<0:
    # Clear the seat at full depth, then fall vertically below contact.
    depth=np.interp(y,[.724,.80,.862,.90,.93,.97,.994,1.02],
                    [.199,.198,.197,.196,.192,.174,.152,.138] if not male else
                    [.161,.159,.156,.155,.151,.142,.132,.122])
    z=(front-rear)/2*(1+cos(a))+depth*cos(a)+.003*t*wave*cos(a)
    z-=(.023 if male else .044)*sin(2*a)**2*min(1,(1.02-y)*9)
  side='_L' if x>0 else '_R'
  if y<1.02:wt=blend('Hips','UpperLeg'+side,min(.97,(1.02-y)*4.8)*min(1,abs(x)*13)*(min(1,max(.06,(.95-y)*5)) if z<-.07 else 1))
  elif y<1.16:wt=blend('Hips','Spine_01',(y-1.02)/.14)
  elif y<1.31:wt=blend('Spine_01','Spine_02',(y-1.16)/.15)
  else:wt=blend('Spine_02','Spine_03',(y-1.31)/.105)
  if y>=upper[-2][0]:
   v=max(0,1-abs(x)/.075)*max(0,cos(a))
   deep=.072 if y==upper[-1][0] else .047
   y-=deep*v
   z+=v*deep*(.50 if male else (.37 if y+deep*v>=1.54 else .89))
  return [x,y-.002*cos(10*a)*t**3,z],wt
 # Each row gives height, lateral radius, front and rear depth in metres.
 hip=[(.724,.224,.156,.196),(.762,.206,.144,.185),(.804,.205,.14,.18),(.862,.205,.136,.17),(.9,.202,.13,.167),(.928,.197,.125,.162),(.97,.188,.121,.152),(.994,.179,.12,.145)] if not male else [(.724,.212,.149,.174),(.762,.207,.143,.169),(.804,.2,.138,.163),(.862,.195,.133,.16),(.9,.192,.131,.157),(.928,.19,.13,.155),(.97,.185,.13,.15),(.994,.181,.129,.148)]
 upper=[(1.054,.161,.115,.14),(1.11,.15,.11,.13),(1.19,.148,.103,.11),(1.255,.16,.14,.13),(1.32,.181,.188,.14),(1.38,.19,.201,.143),(1.43,.199,.176,.129),(1.49,.18,.116,.121),(1.514,.141,.08,.106),(1.55,.081,.069,.092)] if not male else [(1.054,.166,.122,.118),(1.11,.157,.119,.11),(1.19,.161,.126,.112),(1.255,.182,.131,.133),(1.32,.199,.135,.15),(1.38,.213,.135,.165),(1.43,.224,.115,.17),(1.49,.205,.088,.16),(1.53,.158,.065,.135),(1.565,.086,.064,.106)]
 if not male:
  # Add intermediate rings from hem to high hip, retaining the belt anchors.
  hip=[tuple(np.array(a0)*(1-t)+np.array(a1)*t) for a0,a1 in zip(hip,hip[1:]) for t in (0.,.5)]+[hip[-1]]
 loft(1,hip+upper,torso,80)
 # Lay the collar against the upper tunic rings with a small rolled edge.
 for sign in [-1,1]:
  vv,jj,ww,ff=streams.setdefault(2,([],[],[],[]))
  base=len(vv)
  for i in range(15):
   a=sign*i*.123
   p,wt=torso(upper[-1],a)
   wing=sin(i*tau/28)**2
   for k in range(5):
    u=k/4
    x=p[0]+sign*u*.009*wing
    y=p[1]-u*(.006+.028*wing**3)
    rings=[torso(row,np.arcsin(np.clip(x/row[1],-1,1)))[0] for row in upper[-4:]]
    z=np.interp(y,[r[1] for r in rings],[r[2] for r in rings])
    vv.append([x,y+.001,z+.004+.002*sin(u*3.14)])
    jj.append(wt[0]);ww.append(wt[1])
    h=base+i*5+k
    if i and k:ff.extend([h-6,h-5,h,h-6,h,h-1][::sign])
 # Leather band with bevels on both edges and an inner wall.
 def belt(row,a):
  y,d=row
  w,f,r=[np.interp(y,np.array(upper)[:,0],np.array(upper)[:,k]) for k in (1,2,3)]
  return torso((y,w+d,f+d,r+d),a)
 loft(7,[(1.073,.003),(1.073,.011),(1.075,.014),(1.112,.014),(1.114,.011),(1.114,.003),(1.073,.003)],belt,64)
 # Round brass stock bent into a rounded rectangle, plus tongue and keeper.
 z0=belt((1.094,.014),0)[0][2]
 def frame(t,a):
  x,z=cos(a),sin(a)
  return [np.sign(x)*abs(x)**.36*(.034+.004*cos(t)),1.094+np.sign(z)*abs(z)**.36*(.024+.004*cos(t)),z0+.006+.004*sin(t)],blend('Hips','Spine_01',.074/.14)
 loft(4,np.linspace(0,tau,9),frame,40)
 def rod(row,a):
  x,r=row
  return [x,1.094+r*cos(a),z0+.009+r*sin(a)],blend('Hips','Spine_01',.074/.14)
 loft(4,[(-.035,.0002),(-.034,.003),(.021,.003),(.024,.0002)],rod,10)
 for sign in [-1,1]:
  def keeper(y,a):
   return [sign*.052+.007*cos(a),y,z0-.006+.006*sin(a)],blend('Hips','Spine_01',.074/.14)
  loft(7,[1.07,1.117],keeper,12)
 for sign,side in [(1,'_L'),(-1,'_R')]:
  def sleeve(row,a):
   if not male:
    x,y,z,ry,rz=row
    loose=max(0.,(x-.34)/.195)
    ripple=.0015*loose*cos(6*a)
    t=np.interp(x,[.115,.157,.169,.181,.198,.218,.24],[0,.29,.42,.55,.71,.89,1.])
    arm='Shoulder'+side
    skin=blend('Spine_03',arm,t) if x<.395 else blend(arm,'Elbow'+side,(x-.47)/.109)
    return [sign*x,y+(ry+ripple)*cos(a),z+(rz+ripple)*sin(a)],skin
   x,r=row
   t=max(0,(x-.29)/.24)
   r+=.0015*t*cos(6*a)
   return [sign*(x),1.435+.011*max(0,(.4-x)/.24)-.009*t+r*cos(a),-.037-.019*male+r*sin(a)],blend('Spine_03' if x<.35 else 'Shoulder'+side,'Shoulder'+side if x<.35 else 'Elbow'+side,(x-.114)/.156 if x<.35 else (x-.395)/.149)
  sleeve_rows=[(.115,.069),(.17,.078),(.214,.077),(.267,.077),(.32,.077),(.4,.072),(.47,.069),(.535,.067)]
  if not male:
   # x, centre height, centre depth, vertical and sagittal radii.
   # Sampled on the female base arm, plus room for the wool and a bell cuff.
   sleeve_rows=[(.115,1.446,-.019,.079,.098),(.157,1.45,-.022,.074,.079),
    (.169,1.454,-.027,.073,.072),(.181,1.458,-.03,.071,.069),
    (.198,1.457,-.034,.069,.068),(.218,1.455,-.037,.068,.067),
    (.24,1.452,-.039,.068,.067),(.268,1.45,-.039,.067,.065),
    (.30,1.448,-.039,.066,.064),(.34,1.443,-.039,.065,.064),
    (.385,1.44,-.039,.064,.063),(.425,1.436,-.039,.062,.062),
    (.462,1.434,-.039,.061,.062),(.486,1.432,-.039,.062,.063),
    (.51,1.431,-.039,.065,.066),(.535,1.43,-.039,.067,.067)]
  loft(1,sleeve_rows,sleeve,48,sign<0)
 seams=[] if male else set_in_sleeves()

 finish()
 part(prefix+'SylvanBoots')
 for sign,side in [(1,'_L'),(-1,'_R')]:
  def boot(row,a):
   y,width,front,back=row
   cx=.112 if male else .118
   crease=.0048*sin(157*y+2*sin(2*a)+.8*cos(3*a))*np.exp(-((y-.171)/.083)**2)
   width+=crease
   front+=crease
   back+=crease
   return [sign*cx+width*sin(a),y-.032*max(0,cos(a))**8*max(0,(y-.37)/.07),(front-back)/2+(front+back)*cos(a)/2],blend('Ankle'+side,'LowerLeg'+side,(y-.07)/.084)
  loft(6,[(.002,.059,.204,.104),(.022,.061,.207,.107),(.029,.059,.201,.106)],boot)
  shaft=[(.024,.059,.204,.105),(.052,.058,.199,.102),(.073,.055,.16,.094),(.102,.049,.072,.088),(.136,.047,.04,.082),(.155,.052,.042,.087),(.177,.048,.04,.083),(.242,.061,.046,.098),(.319,.072,.053,.112),(.39,.071,.061,.101),(.435,.064,.064,.09)]
  loft(3,[tuple([y]+[np.interp(y,np.array(shaft)[:,0],np.array(shaft)[:,k]) for k in (1,2,3)]) for y in sorted(set([r[0] for r in shaft]+list(np.arange(.093,.29,.007))))],boot)
  loft(5,[(.36,.084,.075,.122),(.374,.083,.073,.121),(.444,.073,.073,.105),(.447,.062,.062,.089)],boot)
  loft(3,[(.355,.085,.076,.123),(.365,.085,.076,.123)],boot)
 finish()
g['buffers'][0]['byteLength']=len(b)
b.extend(bytes(-len(b)%4))
save('SylvanTunic')
if '--tunic-only' in __import__('sys').argv:raise SystemExit(0)
read('FHead')
v,a=points(g['meshes'][0]['primitives'][0])
x,y,z=v.T
ear=np.clip((abs(x)-70)/14,0,1)**1.6*np.clip((y+25)/31,0,1)
x+=np.sign(x)*41*ear
y+=40*ear
z-=26*ear
x*=1-.095*np.exp(-((y+78)/27)**2)*np.clip((z+32)/60,0,1)
z+=3*np.exp(-((y+27)/15)**2-((abs(x)-42)/14)**2)*np.clip(z/40,0,1)
bounds(v,a)
save('SylvanHead')
# Sculpt the waves clear of the ear tips and layer a swept fringe.
hair=lib['FH13']
v=np.array(hair[0],float).reshape(-1,3)
x,y,z=v.T
t=np.clip((-y-23)/155,0,1)
x+=np.sign(x)*t*(7+10*np.sin(y*.066+z*.028))
z+=t*9*np.sin(y*.058+x*.038)
z-=np.exp(-((y+5)/36)**2)*np.clip((abs(x)-66)/24,0,1)*21
y+=t*12
verts=v.tolist()
for k in range(6):
 start=len(verts)
 for j in range(15):
  u=j/14
  center=[39-118*u+2*k,95-56*u+11*u*u+5*k,-1+97*np.sin(.42+1.92*u)-4*k]
  for l in range(6):
   q=l*np.pi/3
   r=(.08+np.sin(np.pi*u)**.6)*8
   verts.append((np.array(center)+np.array([-.35*np.cos(q),np.cos(q),np.sin(q)])*r).tolist())
   if j:
    a=start+(j-1)*6+l;b0=start+(j-1)*6+(l+1)%6
    hair[1][k%len(hair[1])].extend([a,b0,a+6,b0,b0+6,a+6])
hair[0]=np.array(verts).round(2).flatten().tolist()
Path('SylvanHair.json').write_text(json.dumps(hair,separators=(',',':')))

# Periodic leather grain, stress creases, welt and sewn grain-side seams.
from PIL import Image
rng=np.random.default_rng(43)
def texture(name,data):
 Image.fromarray(np.uint8(np.clip(data,0,1)*255)).save('Sylvan'+name+'.bin',format='PNG')
def noise(n):
 grid=rng.normal(size=(n,n))
 return np.asarray(Image.fromarray(grid.astype('f')).resize((512,512),Image.Resampling.BICUBIC))
y,x=np.mgrid[:512,:512]/512
grain=noise(384)
mottle=.43*noise(9)+.26*noise(24)+.2*noise(64)+.12*noise(132)
for label in ['Leather','Cuff']:
 cuff=label=='Cuff'
 seam=np.minimum(abs(x-.25),abs(x-.75))
 if cuff:seam=np.minimum(seam,np.minimum(abs(y-.11),abs(y-.88))*.2)
 stitch=np.exp(-((seam-.009)/.0027)**2)*(np.cos(tau*(x*48 if cuff else y*54))>-.38)
 groove=np.exp(-(seam/.004)**2)
 wrinkle=np.sin(tau*(y*14+.27*np.sin(4*tau*x+12*y)+.07*mottle))*np.exp(-((y-.39)/.24)**2)*(0 if cuff else 1)
 h=.04*grain+.13*mottle+.3*wrinkle-.62*groove+.44*stitch
 dy,dx=np.gradient(h)
 normal=np.stack([-dx,dy,np.full_like(h,.52)],-1)
 normal/=np.linalg.norm(normal,axis=2,keepdims=True)
 value=.72+.14*mottle+.048*grain+.105*wrinkle-.23*groove+.22*stitch
 texture(label+'Fiber',np.stack([value,value*.976,value*.94],-1))
 texture(label+'Normal',.5+.5*normal)
 texture(label+'Rough',.58-.085*mottle+.04*grain+.105*groove-.085*wrinkle)
texture('Wool',.79+.056*grain+.047*mottle+.037*np.sin(tau*110*(x+y)))

