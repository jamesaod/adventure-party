import json
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree
p=Path(r'C:/Users/james/AppData/Roaming/Godot/app_userdata/Rock Columns - Standalone Lab 01/original-rock-proof.json')
d=json.loads(p.read_text(encoding='utf-8'));v=[Vector(p) for p in d['source']];b=BVHTree.FromPolygons(v,[(i,i+1,i+2) for i in range(0,len(v),3)],all_triangles=True)
r=[Vector(p) for p in d['rock']]
if len(r)<300:raise RuntimeError('Missing original rock surfaces')
worst=0;bad=0
for i in range(0,len(r),3):
 center=(r[i]+r[i+1]+r[i+2])/3
 distance=b.find_nearest(center)[3];worst=max(worst,distance)
 if distance>.0001:bad+=1
result={'rockTriangles':len(r)//3,'originalTriangles':len(v)//3,'maximumSurfaceErrorMetres':worst,'mismatchedTriangles':bad,'pass':bad==0}
Path(r'C:/Users/james/Documents/Codex/2026-10-26/continue-development-of-adventure-party-using/work/repo/.local/original-rock-surface-proof.json').write_text(json.dumps(result,indent=2),encoding='utf-8')
print('ORIGINAL_SURFACE_PROOF',result)
if bad:raise RuntimeError('Rock geometry does not match original surfaces')
