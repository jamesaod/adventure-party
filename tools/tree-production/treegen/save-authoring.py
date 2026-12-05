import bpy,json,os
from pathlib import Path
root=Path.cwd();rows=json.loads((root/'native/godot/treegen_test/manifest.json').read_text())['seeds'];source=bpy.data.objects['Maple_Preset']
collection=bpy.data.collections.new('Adventure Party - Five Norway Maples');bpy.context.scene.collection.children.link(collection)
for index,row in enumerate(rows):
 obj=source.copy();obj.data=source.data.copy();collection.objects.link(obj);obj.name='NorwayMaple_seed_'+str(row['seed']);obj.location.x=index*18
 mod=next(m for m in obj.modifiers if m.type=='NODES');mod.node_group=mod.node_group.copy();mod.node_group.name=obj.name+' generator'
 key=next(s.identifier for s in mod.node_group.interface.items_tree if s.item_type=='SOCKET' and s.in_out=='INPUT' and s.name=='Seed');mod[key]=row['seed']
 master=next(n for n in mod.node_group.nodes if n.type=='GROUP' and n.node_tree.name=='Tree');master.inputs['Branches start'].default_value=row['branch_start']
 next(s for s in master.inputs if 'leaf' in s.name.lower() and 'probab' in s.name.lower()).default_value=row.get('leaf_probability',.2)
 obj['runtime_seed']=row['seed'];obj['branch_clearance_source']=row['branch_clearance_source']
 bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=str(root/'.local/treegen-audit/five-norway-maples-detailed.blend'))
