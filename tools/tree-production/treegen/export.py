"""Export five deterministic Norway maples; run with Blender 5.1 on tree.blend.
Original generator is preserved. Geometry/UV conversion and shader baking are offline.
"""
import bpy,json,os,hashlib
from pathlib import Path
from mathutils import Vector
SEASON=os.environ.get('TREEGEN_SEASON','Summer')
SEASON_VALUE={'Summer':.5,'Fall':.8,'Winter':1.0}[SEASON]
ROOT=os.getcwd(); OUT=os.path.join(ROOT,'native/godot/treegen_test',SEASON.lower() if SEASON!='Summer' else ''); os.makedirs(OUT,exist_ok=True)
scene=bpy.context.scene; scene.render.engine='CYCLES';scene.cycles.samples=8
source=bpy.data.objects['Maple_Preset']; mod=next(m for m in source.modifiers if m.type=='NODES');preset=mod.node_group
master=next(n for n in preset.nodes if n.type=='GROUP' and n.node_tree.name=='Tree')
next(s for s in master.inputs if 'leaf' in s.name.lower() and 'probab' in s.name.lower()).default_value=float(os.environ.get('TREEGEN_LEAF_PROBABILITY','0.3'))
# The minimum branch-start adjustment is chosen independently per seed below.
seedkey=next(s.identifier for s in preset.interface.items_tree if s.item_type=='SOCKET' and s.in_out=='INPUT' and s.name=='Seed')
g=bpy.data.node_groups.new('RuntimeRealize','GeometryNodeTree');g.interface.new_socket(name='Geometry',in_out='INPUT',socket_type='NodeSocketGeometry');g.interface.new_socket(name='Geometry',in_out='OUTPUT',socket_type='NodeSocketGeometry')
a=g.nodes.new('NodeGroupInput');b=g.nodes.new('GeometryNodeRealizeInstances');c=g.nodes.new('NodeGroupOutput');g.links.new(a.outputs[0],b.inputs['Geometry']);g.links.new(b.outputs[0],c.inputs[0]);source.modifiers.new('RuntimeRealize','NODES').node_group=g
seasonkey=next(s.identifier for s in preset.interface.items_tree if s.item_type=='SOCKET' and s.in_out=='INPUT' and s.name=='Season')
mod[seasonkey]=SEASON_VALUE
# Bake reusable atlas values through the original shader graph, without illumination.
bpy.ops.mesh.primitive_plane_add(); plane=bpy.context.object;plane.name='AtlasBake'
for name,value in [('season_fac',SEASON_VALUE),('season_length',1.2)]:
 attr=plane.data.attributes.new(name,'FLOAT','POINT')
 for v in attr.data:v.value=value

def atlas(kind,channel):
 original=bpy.data.materials['Elm leaf' if kind=='leaf' else 'Elm bark']
 mat=original.copy();plane.data.materials.clear();plane.data.materials.append(mat)
 if channel!='normal':
  group=bpy.data.node_groups['Leaf' if kind=='leaf' else 'Elm bark']
  socketname='Runtime_'+channel
  group.interface.new_socket(name=socketname,in_out='OUTPUT',socket_type='NodeSocketColor')
  output=next(n for n in group.nodes if n.type=='GROUP_OUTPUT')
  value=group.nodes['Principled BSDF'].inputs['Base Color'].links[0].from_socket if channel=='color' else group.nodes['ColorRamp'].outputs['Color']
  group.links.new(value,output.inputs[socketname])
  wrapper=next(n for n in mat.node_tree.nodes if n.type=='GROUP')
  emit=mat.node_tree.nodes.new('ShaderNodeEmission');mat.node_tree.links.new(wrapper.outputs[socketname],emit.inputs['Color'])
  for n in mat.node_tree.nodes:
   if n.type=='OUTPUT_MATERIAL':mat.node_tree.links.new(emit.outputs[0],n.inputs['Surface'])
 image=bpy.data.images.new(kind+'-'+channel,width=1024,height=1024,alpha=False)
 if channel!='color':image.colorspace_settings.name='Non-Color'
 node=mat.node_tree.nodes.new('ShaderNodeTexImage');node.image=image;mat.node_tree.nodes.active=node
 for o in bpy.context.selected_objects:o.select_set(False)
 plane.select_set(True);bpy.context.view_layer.objects.active=plane
 bpy.ops.object.bake(type='NORMAL' if channel=='normal' else 'EMIT',margin=0,use_clear=True)
 image.filepath_raw=os.path.join(OUT,kind+'-'+channel+'.png');image.file_format='PNG';image.save()
 return image
maps={kind:{channel:atlas(kind,channel) for channel in (['color','normal','alpha'] if kind=='leaf' else ['color','normal'])} for kind in ['leaf','bark']}
bpy.data.objects.remove(plane,do_unlink=True)
materials={}
for kind in ['leaf','bark']:
 mat=bpy.data.materials.new('TreeGen '+kind);mat.use_nodes=True;nodes=mat.node_tree.nodes;links=mat.node_tree.links;p=nodes.get('Principled BSDF');p.inputs['Roughness'].default_value=.79583335 if kind=='leaf' else .87954545
 for channel in ['color','normal']:
  n=nodes.new('ShaderNodeTexImage');n.image=maps[kind][channel]
  if channel=='color':links.new(n.outputs['Color'],p.inputs['Base Color'])
  else:
   nm=nodes.new('ShaderNodeNormalMap');links.new(n.outputs['Color'],nm.inputs['Color']);links.new(nm.outputs['Normal'],p.inputs['Normal'])
 if kind=='leaf':
  n=nodes.new('ShaderNodeTexImage');n.image=maps[kind]['alpha'];links.new(n.outputs['Color'],p.inputs['Alpha']);mat.use_backface_culling=False
 materials[kind]=mat
rows=[]
for seed in [int(v) for v in os.environ.get('TREEGEN_SEEDS','5,12,23,37,51').split(',')]:
 branch_start=.1
 while True:
  mod[seedkey]=seed;master.inputs['Branches start'].default_value=branch_start;source.update_tag();bpy.context.view_layer.update();dg=bpy.context.evaluated_depsgraph_get()
  mesh=bpy.data.meshes.new_from_object(source.evaluated_get(dg),preserve_all_data_layers=True,depsgraph=dg)
  coords=[tuple(v.vector)[:2] for v in mesh.attributes['UVMap'].data];mesh.attributes.remove(mesh.attributes['UVMap']);uv=mesh.uv_layers.new(name='UVMap')
  for i,p in enumerate(coords):uv.data[i].uv=p
  # Connected wood components distinguish trunk from independently generated branches.
  wood_indices={i for i,m in enumerate(mesh.materials) if m and 'bark' in m.name.lower()};parent=list(range(len(mesh.vertices)))
  def find(a):
   while parent[a]!=a:parent[a]=parent[parent[a]];a=parent[a]
   return a
  for p in mesh.polygons:
   if p.material_index in wood_indices:
    for v in p.vertices:parent[find(v)]=find(p.vertices[0])
  groups={}
  for p in mesh.polygons:
   if p.material_index in wood_indices:
    for v in p.vertices:groups.setdefault(find(v),set()).add(v)
  base=min(v.co.z for v in mesh.vertices)
  branches=[vs for vs in groups.values() if min(mesh.vertices[i].co.z for i in vs)>base+.01]
  clearance=min((mesh.vertices[i].co.z-base for vs in branches for i in vs),default=0)
  if clearance>=3.048:break
  bpy.data.meshes.remove(mesh);branch_start=round(branch_start+.025,3)
  if branch_start>.6:raise RuntimeError('Unable to meet clearance')
 # Clearance adjustment changes branch emergence only; keep native size and seed.
 for i,m in enumerate(mesh.materials):mesh.materials[i]=materials['bark' if i in wood_indices else 'leaf']
 obj=bpy.data.objects.new('NorwayMaple_seed_'+str(seed),mesh);scene.collection.objects.link(obj)
 obj.location=(0,0,-base)
 mesh.calc_loop_triangles();dimensions=[max(v.co[i] for v in mesh.vertices)-min(v.co[i] for v in mesh.vertices) for i in range(3)]
 for o in bpy.context.selected_objects:o.select_set(False)
 obj.select_set(True);bpy.context.view_layer.objects.active=obj
 file=os.path.join(OUT,'maple-'+str(seed)+'.gltf')
 bpy.ops.export_scene.gltf(filepath=file,export_format='GLTF_SEPARATE',use_selection=True,export_animations=False,export_image_format='AUTO')
 doc=json.load(open(file));
 for material in doc.get('materials',[]):
  if 'leaf' in material['name'].lower():material['alphaMode']='MASK';material['alphaCutoff']=.5;material['doubleSided']=True
 json.dump(doc,open(file,'w'))
 rows.append(dict(leaf_probability=float(next(s for s in master.inputs if 'leaf' in s.name.lower() and 'probab' in s.name.lower()).default_value),seed=seed,branch_start=branch_start,triangles=len(mesh.loop_triangles),dimensions_source=dimensions,branch_clearance_source=clearance,clearance_pass=clearance>=3.048,sha256=hashlib.sha256(open(file,'rb').read()).hexdigest()))
 bpy.data.objects.remove(obj,do_unlink=True)
json.dump(dict(species='Norway maple',seeds=rows,source_unit='Blender metric scale 1',world_scale=1.5/3.048,source_sha256=hashlib.sha256(open(bpy.data.filepath,'rb').read()).hexdigest(),season=SEASON,season_value=SEASON_VALUE,scope='seasonal import; native scale and measured branch clearance'),open(os.path.join(OUT,'manifest.json'),'w'),indent=2)
print('TREEGEN_EXPORT_PASS',json.dumps(rows),flush=True)


# Shader-loaded 3D textures require explicit mipmap imports.
for file in Path(OUT).glob('*.png'):
 sidecar=Path(str(file)+'.import')
 text=sidecar.read_text() if sidecar.exists() else '[remap]\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\nmipmaps/generate=false\n'
 sidecar.write_text(text.replace('mipmaps/generate=false','mipmaps/generate=true'))

for file in Path(OUT).glob('maple-*.gltf'):
 sidecar=Path(str(file)+'.import')
 text=sidecar.read_text() if sidecar.exists() else '[remap]\nimporter="scene"\ntype="PackedScene"\n\n[params]\nmeshes/generate_lods=true\n'
 sidecar.write_text(text.replace('meshes/generate_lods=true','meshes/generate_lods=false'))

