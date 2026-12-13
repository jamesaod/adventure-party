import bpy,json,math,hashlib
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree
root=Path.cwd();out=root/'experiments/rock-column-lab'
src=Path(r'H:/Downloads/Meshy_AI_Single_Hex_Stone_Tile_3k_20261208_generate_remesh_tri.fbx')
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.fbx(filepath=str(src))
o=next(o for o in bpy.context.scene.objects if o.type=='MESH');bpy.context.view_layer.objects.active=o
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
v=o.data.vertices;lo=min(p.co.z for p in v);hi=max(p.co.z for p in v);cx=(min(p.co.x for p in v)+max(p.co.x for p in v))/2;cy=(min(p.co.y for p in v)+max(p.co.y for p in v))/2
for p in v:p.co=Vector((p.co.x-cx,p.co.y-cy,(p.co.z-lo)/(hi-lo)))
bvh=BVHTree.FromPolygons([p.co for p in v],[list(p.vertices) for p in o.data.polygons])
w=33;h=65;faces=[];misses=0
for face in range(6):
 angle=math.radians(-face*60);normal=Vector((math.cos(angle),math.sin(angle),0));tangent=Vector((-normal.y,normal.x,0));samples=[]
 for j in range(h):
  row=[]
  for i in range(w):
   origin=normal*2+tangent*((i/(w-1)-.5)*.94)+Vector((0,0,.015+j/(h-1)*.97))
   hit=bvh.ray_cast(origin,-normal,3)
   if hit[0] is None: misses+=1;radius=.80
   else: radius=hit[0].dot(normal)
   row.append(radius)
  samples.append(row)
 # Carve the original relief into the tile envelope. Preserve cracks, not arbitrary noise.
 peak=max(x for row in samples for x in row)
 faces.append([[round(max(-.17,min(0,x-peak)),6) for x in row] for row in samples])
if misses: raise RuntimeError(f'Missing source wall samples: {misses}')
(out/'rock-wall-profiles.json').write_text(json.dumps({'width':w,'height':h,'faces':faces,'sourceSHA256':hashlib.sha256(src.read_bytes()).hexdigest(),'method':'Six side-ray profiles from original sculpt; inward relief, max 0.17m'},separators=(',',':')),encoding='utf-8')
print('ROCK_PROFILES_PASS',w*h*6,'source samples')
