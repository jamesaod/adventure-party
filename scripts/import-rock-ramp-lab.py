import bpy, bmesh, json, hashlib
from pathlib import Path
from mathutils import Vector
root=Path(r'C:/Users/james/Documents/Codex/2026-10-26/continue-development-of-adventure-party-using/work/repo')
out=root/'experiments/rock-column-lab';out.mkdir(parents=True,exist_ok=True)
src=Path(r'C:/Users/james/OneDrive/Documents/Meshy/Projects/project_4dd0fb04-8053-4477-ae31-8cfc0c1af12d/hex-ramp-2hex.fbx')
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=str(src))
o=next(o for o in bpy.context.scene.objects if o.type=='MESH')
bpy.context.view_layer.objects.active=o;o.select_set(True)
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
verts=o.data.vertices;bottom=min(v.co.z for v in verts);top=max(v.co.z for v in verts)
cx=(max(v.co.x for v in verts)+min(v.co.x for v in verts))*.5;cy=(max(v.co.y for v in verts)+min(v.co.y for v in verts))*.5
width=max(v.co.x for v in verts)-min(v.co.x for v in verts)
for v in verts:v.co=Vector(((v.co.x-cx)*(1.74817729+3**.5*.78)/width,v.co.y-cy,(v.co.z-bottom)/(top-bottom)))
o.data.materials.clear()
bm=bmesh.new();bm.from_mesh(o.data);bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=0.00001);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(o.data);bad=sum(not e.is_manifold for e in bm.edges)
if bad:raise RuntimeError(f'Non-manifold edges: {bad}')
volume=bm.calc_volume(signed=True)
if volume<0:bmesh.ops.reverse_faces(bm,faces=list(bm.faces));bm.to_mesh(o.data)
bm.free();o.data.update()
# Bake reusable source-space occlusion/cavity into one linear RG texture.
from math import sqrt
neighbors=[set() for _ in o.data.vertices]
for e in o.data.edges:
 a,b=e.vertices;neighbors[a].add(b);neighbors[b].add(a)
attr=o.data.color_attributes.new(name='Cavity',type='FLOAT_COLOR',domain='POINT')
values=[]
for v in o.data.vertices:
 ns=neighbors[v.index]
 delta=sum((o.data.vertices[j].co-v.co for j in ns),Vector())/max(1,len(ns))
 radius=sum((o.data.vertices[j].co-v.co).length for j in ns)/max(1,len(ns))
 cavity=max(0,min(1,delta.dot(v.normal)/max(radius,.0001)*3.0))
 attr.data[v.index].color=(cavity,cavity,cavity,1);values.append(cavity)
mat=bpy.data.materials.new('BakeCrevices');mat.use_nodes=True;o.data.materials.append(mat)
n=mat.node_tree.nodes;n.clear();links=mat.node_tree.links
output=n.new('ShaderNodeOutputMaterial');emit=n.new('ShaderNodeEmission');links.new(emit.outputs[0],output.inputs['Surface'])
ao=n.new('ShaderNodeAmbientOcclusion');ao.inputs['Distance'].default_value=.22;ao.samples=32
inv=n.new('ShaderNodeMath');inv.operation='SUBTRACT';inv.inputs[0].default_value=1;links.new(ao.outputs['AO'],inv.inputs[1])
color=n.new('ShaderNodeVertexColor');color.layer_name='Cavity'
combine=n.new('ShaderNodeCombineXYZ');links.new(inv.outputs[0],combine.inputs['X']);links.new(color.outputs['Color'],combine.inputs['Y']);links.new(combine.outputs[0],emit.inputs['Color'])
image=bpy.data.images.new('Crevices',width=1024,height=1024);image.colorspace_settings.name='Non-Color'
tex=n.new('ShaderNodeTexImage');tex.image=image;n.active=tex
scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.samples=16;scene.render.bake.margin=8
bpy.ops.object.bake(type='EMIT')
image.filepath_raw=str(out/'ramp-crevices.png');image.file_format='PNG';image.save()
o.data.materials.clear()
print('CAVITY_RANGE',min(values),max(values))
bpy.ops.export_scene.gltf(filepath=str(out/'ramp.glb'),export_format='GLB',use_selection=True,export_materials='NONE',export_animations=False)
o.data.calc_loop_triangles()
(out/'ramp-source.json').write_text(json.dumps({'source':str(src),'sha256':hashlib.sha256(src.read_bytes()).hexdigest(),'triangles':len(o.data.loop_triangles),'polygons':len(o.data.polygons),'nonManifoldEdges':bad,'normalization':'Bottom at 0; top at 1 meter. Length fitted to two adjacent lab hexes; width retained; uphill is +X.','sourceHeight':top-bottom},indent=2),encoding='utf-8')
print('ROCK_IMPORT_PASS',len(o.data.polygons),'triangles; closed manifold')
