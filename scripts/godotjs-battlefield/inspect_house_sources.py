"""Inspect IRCSS GeometryNodesFrenchHous.blend. Export only source stones,
never evaluated house geometry. Pass repository root after --."""
import bpy,sys,json
from pathlib import Path
root=Path(sys.argv[-1])
g=bpy.data.node_groups['GenerateHouse']
stones=[]
for o in g.nodes['Collection Info'].inputs[0].links[0].from_node.collection.objects:
 m=o.data
 assert not o.modifiers
 stones.append([[round(t,5) for v in m.vertices for t in v.co],[i for t in m.loop_triangles for i in t.vertices]])
(root/'js/ircss-stones.mjs').write_text('// Raw Set collection meshes from IRCSS Blender-Geometry-Node-French-Houses.\nexport default '+json.dumps(stones,separators=(',',':'))+';\n')
print('stone sources',len(stones))
import bpy, collections
o=bpy.data.objects['HouseOne']
mod=o.modifiers[0]
assert mod.node_group.name=='GenerateHouse'
mod['Socket_12']=False
mod['Socket_14']=False
g=mod.node_group
out=next(n for n in g.nodes if n.type=='GROUP_OUTPUT' and n.is_active_output)
r=g.nodes.new('GeometryNodeRealizeInstances')
g.links.new(out.inputs[0].links[0].from_socket,r.inputs[0])
g.links.new(r.outputs[0],out.inputs[0])
def build(w,d):
 for v in o.data.vertices:v.co=(w/2 if v.index%2 else -w/2,d/2 if v.index>=2 else -d/2,0)
 o.data.update()
 o.update_tag()
 bpy.context.view_layer.update()
 obj=o.evaluated_get(bpy.context.evaluated_depsgraph_get())
 return obj.to_mesh()

m=build(6,6)
for i,mat in enumerate(m.materials):
 if not mat:continue
 faces=[p for p in m.polygons if p.material_index==i and p.center.z<2.354]
 if faces:print(mat.name,len(faces),sum(p.area for p in faces))
 if mat.name=='WindowGlass':print('window centers',[(round(p.center.z,3),round(p.area,3)) for p in faces])
 if mat.name=='GroundFloorWalls':
  for p in faces:
   print('wall',[(round(m.vertices[v].co.x,3),round(m.vertices[v].co.z,3))for v in p.vertices][:8])
# Compare against the evaluated ground storey, without writing a mesh.
import mathutils
scene=bpy.data.scenes.new('Ground floor QA')
bpy.context.window.scene=scene
mesh=bpy.data.meshes.new("Reference")
faces=[p for p in m.polygons if min(m.vertices[j].co.z for j in p.vertices)<2.353 and p.center.z<2.354]
mesh.from_pydata([v.co[:] for v in m.vertices],[],[list(p.vertices) for p in faces])
colors={'Beam':(0.16,.07,.03),'GroundFloorWalls':(.72,.58,.34),'Stone':(.36,.29,.24),'WindowGlass':(.13,.3,.38),'VertexColor':(.19,.38,.07)}
for mat in m.materials:
 a=bpy.data.materials.new('QA')
 a.diffuse_color=(*colors.get(mat.name if mat else '',(.5,.5,.5)),1)
 mesh.materials.append(a)
for a,b in zip(mesh.polygons,faces):a.material_index=b.material_index
scene.collection.objects.link(bpy.data.objects.new("Ground",mesh))
cam=bpy.data.objects.new('QA',bpy.data.cameras.new('QA'))
scene.collection.objects.link(cam)
cam.location=(0,15,1.16)
cam.rotation_euler=(mathutils.Vector((0,0,1.16))-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.type='ORTHO'
cam.data.ortho_scale=6.7
scene.camera=cam
scene.render.engine='BLENDER_WORKBENCH'
scene.display.shading.color_type='MATERIAL'
scene.display.shading.show_cavity=True
scene.render.resolution_x=880
scene.render.resolution_y=370
scene.render.resolution_percentage=100
scene.render.filepath=str(root/'.local/house-original.png')
bpy.ops.render.render(write_still=True,scene=scene.name)