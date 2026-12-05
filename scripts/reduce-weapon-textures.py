"""Create 128px GLBs, preserving every non-image buffer view byte-for-byte."""
from pathlib import Path
import json,struct,io,hashlib
from PIL import Image
root=Path(__file__).resolve().parents[1]
paths=list((root/'assets/models/weapons/meshy-1').glob('*.glb'))+[root/'assets/models/weapons/flail-pieces'/n for n in ['flail.glb','handle.glb','head.glb']]
report={}
for p in paths:
 if p.stem.endswith('-128'):continue
 raw=p.read_bytes();n=struct.unpack_from('<I',raw,12)[0];doc=json.loads(raw[20:20+n]);binary=raw[28+n:];oldviews=[dict(v) for v in doc['bufferViews']];images={i['bufferView']:i for i in doc.get('images',[]) if 'bufferView' in i};out=bytearray();sizes=[]
 for index,v in enumerate(doc['bufferViews']):
  chunk=binary[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']]
  if index in images:
   im=Image.open(io.BytesIO(chunk));before=im.size;im.thumbnail((128,128),Image.Resampling.LANCZOS);buf=io.BytesIO();im.save(buf,format='PNG');chunk=buf.getvalue();images[index]['mimeType']='image/png';sizes.append({'original':before,'reduced':im.size})
  while len(out)%4:out.append(0)
  v['byteOffset']=len(out);v['byteLength']=len(chunk);out.extend(chunk)
  if index not in images:
   old=oldviews[index];assert bytes(out[v['byteOffset']:v['byteOffset']+v['byteLength']])==binary[old.get('byteOffset',0):old.get('byteOffset',0)+old['byteLength']]
 doc['buffers'][0]['byteLength']=len(out)
 while len(out)%4:out.append(0)
 j=json.dumps(doc,separators=(',',':')).encode();j+=b' '*((-len(j))%4)
 result=struct.pack('<III',0x46546c67,2,28+len(j)+len(out))+struct.pack('<II',len(j),0x4e4f534a)+j+struct.pack('<II',len(out),0x004e4942)+out
 dest=p.with_name(p.stem+'-128.glb');dest.write_bytes(result);report[str(p.relative_to(root)).replace('\\','/') ]={'asset':str(dest.relative_to(root)).replace('\\','/'),'bytes':len(result),'originalBytes':len(raw),'sha256':hashlib.sha256(result).hexdigest(),'textureResolution':128,'images':sizes}
(root/'data/weapon-texture-reduction.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
