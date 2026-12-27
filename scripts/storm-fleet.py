"""Blender 5.1 background export for Stormbloom's POLYGON fleet.
Read original FBX and Unity packages from Downloads, keep textures embedded.
"""
import bpy, json, numpy as np, re, struct, tarfile, tempfile
from pathlib import Path
from mathutils import Matrix
downloads=Path.home()/'Downloads'
vr=downloads/'POLYGON_Viking_Realm_SourceFiles_v3/SourceFiles'
out=bytearray()
parts,boats,images={},{},{}
def put(data):
    start=len(out)
    out.extend(data)
    return [start,len(data)]
def array(a,fmt='<f4'):
    return put(np.array(a,dtype=fmt).tobytes())
def extract(directory,pattern,files):
    # Unity saves asset payloads and paths as distinct members in GUID folders.
    package=next((downloads/'Telegram Desktop').glob(pattern))
    with tarfile.open(package) as tar:
        members={f.name.strip('./'):f for f in tar if f.isfile()}
        for name,m in members.items():
            if not name.endswith('/pathname'):continue
            asset=Path(tar.extractfile(m).read().decode().strip('\0\r\n')).name
            if asset in files:
                (directory/asset).write_bytes(tar.extractfile(members[name[:-8]+'asset']).read())
    for f in files:assert (directory/f).is_file(),f
def export(key,path,palette,scale=1.,furled=False):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(path),use_image_search=False,use_anim=False)
    hull=next(o for o in bpy.context.selected_objects if o.name==path.stem)
    def convert(obj):
        mesh=obj.data.copy()
        mesh.transform(Matrix.Scale(scale,4)@obj.matrix_world)
        return mesh
    pts=np.array([v.co[:] for v in convert(hull).vertices])
    center=(pts.max(0)+pts.min(0))*.5
    center[2]=0
    boats[key]=[]
    for o in bpy.context.selected_objects:
        if o.type!='MESH' or re.search('BoatHead_0[23]|Sail_Open_0[234]|_Closed_|_Tent_|_Folded_',o.name):continue
        if ('SailUp' in o.name or 'Sails_Up' in o.name) and not furled:continue
        if furled and o.name.endswith('_Sails'):continue
        mesh=convert(o)
        mesh.calc_loop_triangles()
        coords=np.array([v.co[:] for v in mesh.vertices])-center
        pos=coords[:,[0,2,1]]*[1,1,-1]
        if o==hull:
            print(key,'hull',pos.min(0).round(2),pos.max(0).round(2),'central y',
                  np.unique(pos[abs(pos[:,2])<np.ptp(pos[:,2])*.32,1].round(1))[:24],flush=True)
        uvs=mesh.uv_layers[0].data
        for slot in range(len(mesh.materials)):
            texture=palette
            if '_Shields_' in o.name:texture=vr/'Textures/Shield_Optimised_01.png'
            if '_Sail_01' in o.name and slot==0:
                texture=vr/'Textures/Boat_Sails'/('Boat_Deer.png' if key=='Deer' else 'Boat_Dragon_01.png')
            tex=texture.stem
            if tex not in images:images[tex]=put(texture.read_bytes())
            v,n,uv=[],[],[]
            for tri in mesh.loop_triangles:
                if tri.material_index!=slot:continue
                for i in reversed(tri.loops):
                    v.append(pos[mesh.loops[i].vertex_index])
                    a,b,c=mesh.corner_normals[i].vector
                    n.append([a,c,-b])
                    u,t=uvs[i].uv
                    uv.append([u,1-t])
            if not v:continue
            part='SM_Prop_Sea_'+key+'_'+str(len(boats[key]))
            parts[part]=[array(v),array(n),array(uv),None,None,array(range(len(v)),'<i4')]
            boats[key].append([part,tex])
with tempfile.TemporaryDirectory() as temp:
    d=Path(temp)
    for pattern,tex,items in [
        ('Pirate Pack*POLYGON.unitypackage','Texture_01_A.png',dict(Row='Boat_Rowing_01_Hull',Work='Boat_Small_01_Hull',Cutter='Boat_Medium_01_Hull',Trader='Veh_Boat_Large_01_Hull',Guard='Boat_Warship_01_Hull')),
        ('POLYGON Vikings*unitypackage','Texture_01.png',dict(Stripe='Boat_01',Fishing='FishingBoat_01')),
        ('POLYGON - Fantasy Kingdom*unitypackage','PolygonFantasyKingdom_Texture_01_A.png',dict(Tender='Boat_Dinghy_01'))]:
        files={k:'SM_Veh_'+v+'.fbx' for k,v in items.items()}
        extract(d,pattern,[tex,*files.values()])
        for k,f in files.items():export(k,d/f,d/tex,100 if pattern.startswith('Pirate') else 1,k=='Cutter')
    for k,size in [('Longboat','Small'),('Deer','Medium'),('Dragon','Large')]:
        export(k,vr/'FBX'/('SM_Veh_Boat_'+size+'_01.fbx'),vr/'Textures/Alts/PolygonVikingRealm_Texture_01_A.png')
meta=json.dumps(dict(boats=boats,parts=parts,images=images)).encode()
target=Path(__file__).resolve().parents[1]/'native/godot/storm_fleet.bin'
target.write_bytes(out+meta+struct.pack('<I',len(meta)))
print('Fleet bytes',target.stat().st_size)

