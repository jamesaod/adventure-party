from pathlib import Path
import bpy,sys,math,os
from mathutils import Vector,Matrix,Quaternion
pack=Path.home()/'Downloads/POLYGON_Viking_Realm_SourceFiles_v3/SourceFiles'
root=Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
def load(file):
    before=set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=str(pack/'FBX'/file),use_anim=False)
    return list(set(bpy.data.objects)-before)
objects=load('VikingRealm_Characters.fbx')
import json,struct
import numpy as np
rig=next(o for o in objects if o.type=='ARMATURE')
def xyz(v):return [v.x,v.z,-v.y]
bones=rig.data.bones
bone_map={b.name:i for i,b in enumerate(bones)}
origin=[xyz(rig.matrix_world@b.head_local) for b in bones]
parents=[bone_map[b.parent.name] if b.parent else -1 for b in bones]
info=dict(names=list(bone_map),joints=origin,parents=parents,parts={},palettes=[])
for i in range(1,6):
    objects+=load('SM_Chr_Attach_Beard_%02d.fbx'%i)
for i in range(6,10):
    objects+=load('SM_Chr_Attach_Hair_%02d.fbx'%i)
for i in [1,3]:
    objects+=load('SM_Chr_Attach_Helmet_%02d.fbx'%i)
for item in ['Table','Basket','Apple','Cabbage','Flatbread','Fish_Pile','Sack','Barrel']:
    objects+=load('SM_Prop_'+item+'_01.fbx')
out=root/'native/godot/storm_people.bin'
with out.open('wb') as f:
    def put(array,typ='f4'):
        raw=np.array(array,dtype=typ).tobytes()
        offset=f.tell()
        f.write(raw)
        return [offset,len(raw)]
    for o in sorted(objects,key=lambda m:m.name):
        if o.type!='MESH' or any(x in o.name.lower() for x in ('fur','bear_','wolf','alt')):continue
        name=o.name.replace('SM_Chr_','').replace('Attach_','')
        source=o.data
        source.calc_loop_triangles()
        matrix=o.matrix_world
        rot=matrix.to_3x3().normalized()
        positions=[];normals=[];uv=[];numbers=[];weights=[];indices=[]
        table={}
        for tri in source.loop_triangles:
            for li in reversed(tri.loops):
                loop=source.loops[li]
                vert=source.vertices[loop.vertex_index]
                normal=source.corner_normals[li].vector
                tu,tv=source.uv_layers.active.data[li].uv
                key=(vert.index,round(tu,6),round(tv,6),*(round(v,4) for v in normal))
                if key not in table:
                    table[key]=len(positions)
                    positions.append(xyz(matrix@vert.co))
                    normals.append(xyz(rot@normal))
                    uv.append([tu,1-tv])
                    groups=sorted([(g.weight,bone_map[o.vertex_groups[g.group].name]) for g in vert.groups if g.weight>.0001],reverse=True)[:4]
                    if not groups:
                        assert 'Peasant' not in name
                        groups=[(1,bone_map['Head'])]
                    groups+=[(0,0)]*(4-len(groups))
                    total=sum(w for w,n in groups)
                    numbers.append([n for w,n in groups])
                    weights.append([w/total for w,n in groups])
                indices.append(table[key])
        lo,hi=np.min(positions,axis=0),np.max(positions,axis=0)
        print(name,len(positions),lo.round(2),hi.round(2))
        if name.startswith(('Hair','Beard','Helmet')) and lo[1]<1.0:
            positions=np.array(positions)+np.array(origin[bone_map['Head']])
            numbers=[[bone_map['Head'],0,0,0]]*len(numbers)
            weights=[[1,0,0,0]]*len(weights)
        if name.startswith('SM_Prop_'):
            positions=np.array(positions)-np.array([(lo[0]+hi[0])/2,lo[1],(lo[2]+hi[2])/2])
        info['parts'][name]=[put(positions),put(normals),put(uv),put(numbers,'i4'),put(weights),put(indices,'i4')]
    for i in range(1,6):
        for shade in 'ABC':
            atlas=bpy.data.images.load(str(pack/'Textures/Alts'/f'PolygonVikingRealm_Texture_{i:02d}_{shade}.png'))
            # Read as raw sRGB bytes. Godot samples the diffuse map in linear space.
            atlas.colorspace_settings.name='Non-Color'
            atlas.scale(512,512)
            pixels=np.empty(512*512*4,dtype='f4')
            atlas.pixels.foreach_get(pixels)
            rgb=pixels.reshape(512,512,4)[::-1,:,:3]
            info['palettes'].append(put((np.clip(rgb,0,1)*255+.5),'u1'))
            bpy.data.images.remove(atlas)
    meta=json.dumps(info,separators=(',',':')).encode()
    f.write(meta)
    f.write(struct.pack('<I',len(meta)))
print('Assembled',len(info['parts']),'POLYGON meshes',len(info['palettes']),'atlases',out.stat().st_size)

