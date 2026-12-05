"""Export the six additional purchased presets, preserving native geometry/UVs.
Run Blender against the original tree.blend. Never saves the authoring source.
"""
import bpy,json,os,hashlib
from pathlib import Path
ROOT=Path.cwd()/'native/godot/treegen_pack';ROOT.mkdir(exist_ok=True)
scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.samples=8
realize=bpy.data.node_groups.new('RuntimeRealize','GeometryNodeTree')
for direction in ['INPUT','OUTPUT']:realize.interface.new_socket(name='Geometry',in_out=direction,socket_type='NodeSocketGeometry')
a=realize.nodes.new('NodeGroupInput');b=realize.nodes.new('GeometryNodeRealizeInstances');c=realize.nodes.new('NodeGroupOutput');realize.links.new(a.outputs[0],b.inputs[0]);realize.links.new(b.outputs[0],c.inputs[0])
cache={}
def material(original,season):
 key=(original.name,season if 'bark' not in original.name.lower() else 'summer')
 if key in cache:return cache[key]
 leaf='bark' not in original.name.lower();folder=ROOT/key[0].lower().replace(' ','-')/key[1];folder.mkdir(parents=True,exist_ok=True)
 bpy.ops.mesh.primitive_plane_add();plane=bpy.context.object
 for name,value in [('season_fac',.8 if season=='fall' else .5),('season_length',1.2)]:
  attr=plane.data.attributes.new(name,'FLOAT','POINT')
  for v in attr.data:v.value=value
 maps={}
 for channel in (['color','normal','alpha'] if leaf else ['color','normal']):
  mat=original.copy();plane.data.materials.clear();plane.data.materials.append(mat)
  wrapper=next(n for n in mat.node_tree.nodes if n.type=='GROUP');wrapper.node_tree=wrapper.node_tree.copy();group=wrapper.node_tree
  if channel!='normal':
   group.interface.new_socket(name='RuntimeBake',in_out='OUTPUT',socket_type='NodeSocketColor')
   socket=group.nodes['Principled BSDF'].inputs['Base Color' if channel=='color' else 'Alpha']
   output=next(n for n in group.nodes if n.type=='GROUP_OUTPUT')
   group.links.new(socket.links[0].from_socket,output.inputs['RuntimeBake'])
   emit=mat.node_tree.nodes.new('ShaderNodeEmission');mat.node_tree.links.new(wrapper.outputs['RuntimeBake'],emit.inputs['Color'])
   for n in mat.node_tree.nodes:
    if n.type=='OUTPUT_MATERIAL':mat.node_tree.links.new(emit.outputs[0],n.inputs['Surface'])
  image=bpy.data.images.new(key[0]+'-'+key[1]+'-'+channel,width=1024,height=1024,alpha=False)
  if channel!='color':image.colorspace_settings.name='Non-Color'
  node=mat.node_tree.nodes.new('ShaderNodeTexImage');node.image=image;mat.node_tree.nodes.active=node
  for o in bpy.context.selected_objects:o.select_set(False)
  plane.select_set(True);bpy.context.view_layer.objects.active=plane
  bpy.ops.object.bake(type='NORMAL' if channel=='normal' else 'EMIT',margin=0,use_clear=True)
  image.filepath_raw=str(folder/(channel+'.png'));image.file_format='PNG';image.save();maps[channel]=image
 bpy.data.objects.remove(plane,do_unlink=True)
 mat=bpy.data.materials.new(('TreeGen leaf ' if leaf else 'TreeGen bark ')+original.name+' '+key[1]);mat.use_nodes=True
 p=mat.node_tree.nodes.get('Principled BSDF');p.inputs['Roughness'].default_value=.8 if leaf else .88
 for channel,image in maps.items():
  node=mat.node_tree.nodes.new('ShaderNodeTexImage');node.image=image
  if channel=='normal':
   nm=mat.node_tree.nodes.new('ShaderNodeNormalMap');mat.node_tree.links.new(node.outputs['Color'],nm.inputs['Color']);mat.node_tree.links.new(nm.outputs[0],p.inputs['Normal'])
  else:mat.node_tree.links.new(node.outputs['Color'],p.inputs['Base Color' if channel=='color' else 'Alpha'])
 mat.use_backface_culling=not leaf;cache[key]=mat;return mat
rows=[]
for species in ['Oak','Elm','Aspen','Birch','Pine','Spruce']:
 source=bpy.data.objects[species+'_Preset'];source.modifiers.new('RuntimeRealize','NODES').node_group=realize
 source.update_tag();bpy.context.view_layer.update();dg=bpy.context.evaluated_depsgraph_get()
 mesh=bpy.data.meshes.new_from_object(source.evaluated_get(dg),preserve_all_data_layers=True,depsgraph=dg)
 coords=[tuple(v.vector)[:2] for v in mesh.attributes['UVMap'].data];mesh.attributes.remove(mesh.attributes['UVMap']);uv=mesh.uv_layers.new(name='UVMap')
 for i,p in enumerate(coords):uv.data[i].uv=p
 originals=list(mesh.materials);base=min(v.co.z for v in mesh.vertices)
 obj=bpy.data.objects.new(species+'_PurchasedPreset',mesh);scene.collection.objects.link(obj);obj.location=(0,0,-base)
 mesh.calc_loop_triangles();rows.append(dict(species=species.lower(),triangles=len(mesh.loop_triangles),materials=[m.name if m else None for m in originals],height=max(v.co.z for v in mesh.vertices)-base))
 for season in ['summer','fall']:
  if season=='fall' and species in ['Pine','Spruce']:continue
  for i,m in enumerate(originals):
   if m:mesh.materials[i]=material(m,season)
  for o in bpy.context.selected_objects:o.select_set(False)
  obj.select_set(True);bpy.context.view_layer.objects.active=obj
  dest=ROOT/species.lower()/season;dest.mkdir(parents=True,exist_ok=True);file=dest/'tree.gltf'
  bpy.ops.export_scene.gltf(filepath=str(file),export_format='GLTF_SEPARATE',use_selection=True,export_animations=False,export_image_format='AUTO')
  doc=json.loads(file.read_text())
  for m in doc.get('materials',[]):
   if m['name'].startswith('TreeGen leaf'):m.update(alphaMode='MASK',alphaCutoff=.5,doubleSided=True)
  file.write_text(json.dumps(doc))
  if season=='summer' and species not in ['Pine','Spruce']:
   for m in doc['meshes']:m['primitives']=[p for p in m['primitives'] if not doc['materials'][p['material']]['name'].startswith('TreeGen leaf')]
   for b in doc['buffers']:b['uri']='../summer/'+b['uri']
   for image in doc['images']:image['uri']='../summer/'+image['uri']
   winter=dest.parent/'winter';winter.mkdir(exist_ok=True);(winter/'tree.gltf').write_text(json.dumps(doc))
 bpy.data.objects.remove(obj,do_unlink=True)
(ROOT/'manifest.json').write_text(json.dumps(dict(source='https://coan.gumroad.com/l/treegen',source_sha256=hashlib.sha256(Path(bpy.data.filepath).read_bytes()).hexdigest(),scope='Original purchased presets, native dimensions; existing accepted maples retained separately',textures=1024,presets=rows),indent=2))
for file in ROOT.rglob('*.png'):
 if not Path(str(file)+'.import').exists():Path(str(file)+'.import').write_text('[remap]\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\nmipmaps/generate=true\n')
for file in ROOT.rglob('*.gltf'):
 Path(str(file)+'.import').write_text('[remap]\nimporter="scene"\ntype="PackedScene"\n\n[params]\nmeshes/generate_lods=false\n')
print('PACK_EXPORT_PASS',json.dumps(rows),flush=True)

