"""Prepare the local licensed Viking Realm cart components for Stormbloom."""
import bpy, numpy as np, json, struct
from pathlib import Path
from mathutils import Vector
pack=Path.home()/'Downloads/POLYGON_Viking_Realm_SourceFiles_v3/SourceFiles/FBX'
bpy.ops.wm.read_factory_settings(use_empty=True)
for key in ('Cart','Wagon'):
    bpy.ops.import_scene.fbx(filepath=str(pack/f'SM_Veh_{key}_01.fbx'),use_anim=False)
def xyz(v):return [v.x,v.z,-v.y]
out=bytearray()
parts={}
def put(data,dtype='<f4'):
    start=len(out)
    out.extend(np.array(data,dtype=dtype).tobytes())
    return [start,len(out)-start]
for o in bpy.data.objects:
    print(o.name,o.type,xyz(o.matrix_world.translation))
    if o.type!='MESH':continue
    pos=np.array([xyz(o.matrix_world@v.co) for v in o.data.vertices])
    print(len(pos),pos.min(0).round(3),pos.max(0).round(3),[m.name for m in o.data.materials])

    wheel='Wheel' in o.name
    # Remove parking legs and shorten the fixed drawbars for the articulated shafts.
    omit=set()
    if 'Wheel' not in o.name:
        parent=list(range(len(pos)))
        def find(u):
            while parent[u]!=u:u=parent[u]
            return u
        same={}
        for i,p in enumerate(pos):
            k=tuple(np.round(p,4))
            parent[i]=same.setdefault(k,i)
        for edge in o.data.edges:
            a,b=edge.vertices
            parent[find(b)]=find(a)
        islands={}
        for i in range(len(pos)):islands.setdefault(find(i),[]).append(i)
        for ids in islands.values():
            if pos[ids,1].min()<.15:omit.update(ids)
            if pos[ids,2].max()>1.7:
                limit=1.12 if 'Cart' in o.name else .55
                pos[ids,2]=np.minimum(pos[ids,2],limit)
    mesh=o.data
    mesh.calc_loop_triangles()
    center=(pos.min(0)+pos.max(0))/2 if wheel else np.zeros(3)
    v=[];n=[];uv=[]
    for tri in mesh.loop_triangles:
        if any(j in omit for j in tri.vertices):continue
        for i in reversed(tri.loops):
            v.append(pos[mesh.loops[i].vertex_index]-center)
            n.append(xyz(o.matrix_world.to_3x3().normalized() @ mesh.corner_normals[i].vector))
            u,t=mesh.uv_layers.active.data[i].uv
            uv.append([u,1-t])
    name='SM_Prop_'+o.name.removeprefix('SM_Veh_')
    parts[name]=[put(v),put(n),put(uv),None,None,put(range(len(v)),'<i4')]
    if wheel:print(name,center.round(3))
meta=json.dumps(parts).encode()
target=Path(__file__).resolve().parents[1]/'native/godot/storm_cart.bin'
target.write_bytes(out+meta+struct.pack('<I',len(meta)))
