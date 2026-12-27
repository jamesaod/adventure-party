from pathlib import Path
import struct,json,numpy as np
root=Path(__file__).resolve().parents[1]/'native'/'godot'
raw=(root/'storm_people.bin').read_bytes()
rig=json.loads(raw[-4-struct.unpack('<I',raw[-4:])[0]:-4])
def part(name):
    return [np.frombuffer(raw,dtype='i4' if j in (3,5) else 'f4',count=n//4,offset=ofs).reshape(-1,[3,3,2,4,4,3][j]) for j,(ofs,n) in enumerate(rig['parts'][name])]

# The pack combines the clothed body and boots. Keep each original rigged
# face and fit a low-poly nightshirt, sleeves, hands and bare feet to the rig.
from math import sin,cos,tau
skin=(.024,.834)
linen=(14/64,39.5/64)
hem=(14/64,43/64)
cream=(25/64,32/64)
def loft(rows,axis=1,s=1,count=12):
    # Rings: position along axis, center, radii and bone index.
    def ring(r):
        x,u,v,ru,rv,b=r[:6]
        for i in range(count):
            a=tau*i/count
            j=u+ru*cos(a)
            k=v+rv*sin(a)
            p=[j,x,k] if axis==1 else [x*s,j,k]
            yield p,b
    for r,q in zip(rows,rows[1:]):
        low=list(ring(r));high=list(ring(q))
        for i in range(count):
            f=[low[i-1],low[i],high[i],high[i-1]]
            if axis==1 or s<0:f=f[::-1]
            x,y,z=[np.array(k[0]) for k in f[:3]]
            n=np.cross(y-x,z-x)
            n=n/max(np.linalg.norm(n),1e-9)
            start=len(points)
            for p,b in f:
                points.append(p);norms.append(n);uv.append(r[6])
                groups.append([b,0,0,0]);weights.append([1.,0.,0.,0.])
            faces.extend([[start,start+2,start+1],[start,start+3,start+2]])
out=bytearray()
def write(a,dtype='f4'):
    buf=np.array(a,dtype=dtype).tobytes()
    pair=(len(out),len(buf));out.extend(buf)
    return pair
parts={}
for name in sorted(rig['parts']):
    if not name.startswith(('Leader','Peasant','Warrior')):continue
    p,n,t,g,w,idx=part(name)
    head=np.isin(g[:,0],[6,7,8,9])
    mask=head[idx].sum(axis=1)>=2
    keep,ix=np.unique(idx[mask],return_inverse=True)
    points,norms,uv,groups,weights=[a[keep].tolist() for a in (p,n,t,g,w)]
    faces=ix.reshape(-1,3).tolist()
    # The shirt collar overlaps the original jaw seam.
    loft([(1.36,0,-.024,.093,.089,4,skin),(1.48,0,-.013,.084,.078,5,skin),
          (1.56,0,0,.083,.078,6,skin)])
    b=.95 if 'Female' in name else 1.
    loft([(.57,0,0,.244,.17,1,hem),(.59,0,0,.244,.17,1,linen),
          (.617,0,0,.24,.167,1,hem),(.628,0,0,.24,.167,1,linen),
          (.87,0,-.014,.205,.14,1,linen),(1.06,0,-.015,.178*b,.132,2,linen),
          (1.22,0,-.006,.194*b,.145,3,linen),(1.365,0,-.026,.219*b,.133,4,linen),
          (1.43,0,-.035,.2*b,.103,4,linen),(1.46,0,-.021,.105,.096,4,hem),
          (1.477,0,-.021,.106,.094,5,cream),(1.4775,0,-.021,.073,.062,5,cream)])
    for s in [-1,1]:
        leg=45 if s>0 else 40
        arm=11 if s>0 else 26
        hand=arm+2
        loft([(.001,.113*s,.024,.001,.001,leg+2,skin),(.002,.113*s,.024,.053,.126,leg+2,skin),(.043,.113*s,.024,.06,.128,leg+2,skin),
              (.077,.113*s,-.016,.055,.081,leg+2,skin),(.123,.113*s,-.034,.047,.054,leg+1,skin),
              (.29,.11*s,-.036,.079,.082,leg+1,skin),(.43,.11*s,-.024,.074,.074,leg+1,skin),
              (.50,.106*s,-.019,.085,.084,leg,skin),(.75,.098*s,0,.09,.1,leg,skin)],count=10)
        loft([(.115,1.37,-.043,.092,.091,4,linen),(.215,1.39,-.049,.094,.094,arm,linen),
              (.37,1.371,-.046,.079,.085,arm,linen),(.51,1.355,-.046,.072,.075,arm,linen),
              (.55,1.355,-.044,.073,.076,arm+1,linen),(.72,1.36,-.039,.062,.066,arm+1,hem),
              (.759,1.36,-.039,.061,.063,arm+1,cream),(.76,1.36,-.039,.043,.042,arm+1,skin),
              (.81,1.36,-.035,.038,.049,hand,skin),(.89,1.36,-.024,.038,.062,hand,skin),
              (.971,1.35,-.025,.026,.05,hand,skin),(.985,1.35,-.02,.001,.001,hand,skin)],0,s,10)
        loft([(.826,1.356,.006,.023,.022,hand,skin),(.895,1.336,.048,.022,.019,hand,skin),
              (.92,1.336,.052,.002,.002,hand,skin)],0,s,7)
    parts['Linen_'+name]=[write(points),write(norms),write(uv),write(groups,'i4'),write(weights),write(faces,'i4')]
    # When the cover has been pulled up, omit triangles fully under it.
    # The underlap extends to the waist, well below the turned-down edge.
    v=np.asarray(points)
    covered=np.asarray(faces)
    exposed=(v[:,1]>.995)&(np.abs(v[:,0])<.4)
    covered=covered[exposed[covered].all(axis=1)]
    parts['Tucked_'+name]=parts['Linen_'+name][:5]+[write(covered,'i4')]
assert len(parts)==20

from storm_foley import compile_sounds, compile_voices, RATE
sounds,sources=compile_sounds(write)
voices,voice_sources=compile_voices(write)
sources.update(voice_sources)
meta=json.dumps(dict(parts=parts,sounds=sounds,voices=voices,sources=sources,rate=RATE),separators=(',',':')).encode()
out.extend(meta);out.extend(struct.pack('<I',len(meta)))
(root/'storm_night.bin').write_bytes(out)
print('Nightwear',len(parts),'Pack cues',len(sounds),'Speech',len(voice_sources),'Bytes',len(out))
