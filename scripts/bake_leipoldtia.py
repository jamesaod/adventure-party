"""Blender background bake. Low-cost rosettes using Poly Haven Leipoldtia schultzei's 1K UV atlas."""
import bpy, math, random
from mathutils import Vector
from pathlib import Path
folder=Path(__file__).resolve().parents[1]/'native/godot/leipoldtia'
bpy.ops.wm.read_factory_settings(use_empty=True)
rng=random.Random(810)
def direction(a):return Vector((math.cos(a),math.sin(a),0))
up=Vector((0,0,1))
for variant in range(3):
    verts,faces,uv=[],[],[]
    for i in range(16):
        angle=i*2.4+variant
        d=direction(angle)
        w=direction(angle+math.pi/2)*.013
        tip=d*rng.uniform(.052,.11)+up*rng.uniform(.04,.082)
        n=len(verts)
        verts.extend([-w,tip-w,tip+w,w])
        uv.extend([(87,76),(18,83),(18,94),(87,86)])
        faces.append((n,n+1,n+2,n+3))
    for i in range(2+variant):
        angle=variant+i*2.4
        head=direction(angle)*rng.uniform(.036,.086)+up*rng.uniform(.085,.136)
        w=direction(angle+math.pi/2)*.004
        n=len(verts)
        verts.extend([-w,head-w,head+w,w])
        uv.extend([(86,79),(18,83),(18,87),(86,82)])
        faces.append((n,n+1,n+2,n+3))
        for k in range(10):
            n=len(verts)
            verts.append(head)
            uv.append((43,214))
            for j in (k,k+1):
                d=direction(j*math.tau/10)
                verts.append(head+d*.034+up*.009)
                uv.append((43+d.x*39,214-d.y*39))
            faces.append((n,n+1,n+2))
    mesh=bpy.data.meshes.new('Rosette'+str(variant))
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    assert all(face.normal.z>0 for face in list(mesh.polygons)[:14])
    layer=mesh.uv_layers.new()
    for loop in mesh.loops:
        x,y=uv[loop.vertex_index]
        layer.data[loop.index].uv=(x/320,1-y/320)
    obj=bpy.data.objects.new(mesh.name,mesh)
    bpy.context.collection.objects.link(obj)
bpy.ops.export_scene.gltf(filepath=str(folder/'rosettes.glb'),export_format='GLB',export_tangents=True)
