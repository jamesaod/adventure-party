"""Blender background bake. Low-cost rosettes using Poly Haven Dandelion 01's 1K UV atlas."""
import bpy, math, random
from mathutils import Vector
from pathlib import Path
folder=Path(__file__).resolve().parents[1]/'native/godot/dandelion'
bpy.ops.wm.read_factory_settings(use_empty=True)
rng=random.Random(810)
def quad(points,rect):
    n=len(verts)
    verts.extend(points)
    faces.append(tuple(range(n,n+4)))
    x,y,X,Y=rect
    uv.extend([(x,y),(X,y),(X,Y),(x,Y)])
def direction(a):return Vector((math.cos(a),math.sin(a),0))
up=Vector((0,0,1))
for variant in range(5):
    verts,faces,uv=[],[],[]
    for i in range(7):
        angle=i*2.4+variant
        d=direction(angle)
        w=direction(angle+math.pi/2)*.019
        mid=d*.05+up*rng.uniform(.02,.05)
        tip=d*rng.uniform(.077,.119)+up*rng.uniform(.018,.065)
        quad([-w,w,mid+w,mid-w],(6,268,53,165))
        quad([mid-w,mid+w,tip+w,tip-w],(6,165,53,70))
    # Reverse only the leaf faces so their normals point upward.
    faces=[face[::-1] for face in faces]
    for i in range([2,2,1,1,1][variant]):
        angle=variant+math.pi*i
        head=direction(angle)*rng.uniform(.022,.055)+up*rng.uniform(.116,.165)
        for a in [0,math.pi/2]:
            w=direction(a)*.002
            quad([-w,head-w,head+w,w],(176,181,220,178))
        # Shallow, upward-facing fan with a raised centre, readable from every azimuth.
        radius=rng.uniform(.021,.028)
        for k in range(10):
            start=len(verts)
            verts.append(head+up*.009)
            uv.append((218,43))
            for j in (k,k+1):
                d=direction(j*math.tau/10)
                verts.append(head+d*radius)
                uv.append((218+d.x*32,43-d.y*36))
            faces.append((start,start+1,start+2))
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
