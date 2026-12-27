import bpy, json,os
D=bpy.data
g=D.node_groups.new('Export','GeometryNodeTree')
for k in ['INPUT','OUTPUT']:g.interface.new_socket(name='Geometry',in_out=k,socket_type='NodeSocketGeometry')
n=g.nodes.new('GeometryNodeRealizeInstances')
g.links.new(g.nodes.new('NodeGroupInput').outputs[0],n.inputs[0]);g.links.new(n.outputs[0],g.nodes.new('NodeGroupOutput').inputs[0])
out=[]
for name in ['Stall','Cover','Cover.001','Cover.002','RoofPavalion','RoofPavalion2','Banners Type Three']:
 o=D.objects[name]
 o.modifiers.new('real','NODES').node_group=g
 bpy.context.view_layer.update()
 m=D.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
 m.transform(o.matrix_world)
 v=[tuple(p.co) for p in m.vertices]
 cx,cy,base=[(min(c)+max(c))/2 if i<2 else min(c) for i,c in enumerate(zip(*v))]
 lift=[1.12,.99,.35,1.06,.77,.84,0][len(out)]
 pts=[]
 for x,y,z in v:
  h=z-base
  pts.extend(round(t,4) for t in (x-cx,h+min(1,h/.65)*lift,cy-y))
 faces=[[],[]]
 m.calc_loop_triangles()
 for t in m.loop_triangles:
  faces[int(m.materials[t.material_index].name.startswith('Beam'))].extend(t.vertices)
 out.append([name,pts,*faces])
open(os.path.abspath('js/alderwick-props.mjs'),'w').write('// Shahriar / IRCSS GeometryNodesFrenchHous, exported by scripts/export-market.py\nexport default '+json.dumps(out,separators=(',',':'))+';\n')

