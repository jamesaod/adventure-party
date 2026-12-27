from pathlib import Path
root=Path.cwd()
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
g.links.remove(g.nodes['Set Position.005'].inputs['Offset'].links[0])
def build(w,d):
 for v in o.data.vertices:v.co=(w/2 if v.index%2 else -w/2,d/2 if v.index>=2 else -d/2,0)
 o.data.update()
 o.update_tag()
 bpy.context.view_layer.update()
 obj=o.evaluated_get(bpy.context.evaluated_depsgraph_get())
 return obj.to_mesh()

import json
refs=[]
for w,d in [(4,4),(10,6),(6,10),(6,6)]:
 m=build(w,d)
 def faces_of(name):
  return [p for p in m.polygons if m.materials[p.material_index].name==name and p.center.z>5.6825]
 roof=faces_of('Roof')
 glass=faces_of('WindowGlass')
 refs.append(dict(w=w,d=d,windows=[list(p.center) for p in glass],
  bounds=[max(abs(m.vertices[i].co[k]) for p in roof for i in p.vertices) for k in range(3)],
  ridge=max(m.vertices[i].co.z for p in faces_of('UpperFloorsPaint') for i in p.vertices),
  tiles=len(roof)))
 if (w,d)!=(6,6):o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh_clear()
(root/'.local/roof-ref.json').write_text(json.dumps(refs))
import mathutils
scene=bpy.data.scenes.new('Roof QA')
bpy.context.window.scene=scene
mesh=bpy.data.meshes.new("Reference")
faces=[p for p in m.polygons if p.center.z>5.6825]
mesh.from_pydata([v.co[:] for v in m.vertices],[],[list(p.vertices) for p in faces])
colors={'Roof':(.36,.085,.045),'Beam':(0.16,.07,.03),'UpperFloorsPaint':(.9,.66,.38),'GroundFloorWalls':(.72,.58,.34),'Stone':(.36,.29,.24),'WindowGlass':(.13,.3,.38),'VertexColor':(.19,.38,.07)}
for mat in m.materials:
 a=bpy.data.materials.new('QA')
 a.diffuse_color=(*colors.get(mat.name if mat else '',(.5,.5,.5)),1)
 mesh.materials.append(a)
for a,b in zip(mesh.polygons,faces):a.material_index=b.material_index
scene.collection.objects.link(bpy.data.objects.new("Upper",mesh))
cam=bpy.data.objects.new('QA',bpy.data.cameras.new('QA'))
scene.collection.objects.link(cam)
cam.location=(15,9,12.6)
cam.rotation_euler=(mathutils.Vector((0,0,6.6))-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.type='ORTHO'
cam.data.ortho_scale=10.6
scene.camera=cam
scene.render.engine='BLENDER_WORKBENCH'
scene.display.shading.color_type='MATERIAL'
scene.display.shading.show_cavity=True
scene.render.resolution_x=880
scene.render.resolution_y=500
scene.render.resolution_percentage=100
scene.render.filepath=str(root/'.local/roof-original.png')
bpy.ops.render.render(write_still=True,scene=scene.name)