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

m=build(6,6)

# Orthographic front is viewed from Blender +Y, so screen X is -X.
import json
windows=[]
for p in m.polygons:
 if m.materials[p.material_index].name!='WindowGlass' or not 2.4<p.center.z<5.6:continue
 x,y,z=p.center
 face,u=(0,-x) if y>3 else (2,x) if y<-3 else (1,y) if x>3 else (3,-y)
 windows.append([face,u,z,p.area])
(root/'.local/upper-windows.json').write_text(json.dumps(windows))
import mathutils
scene=bpy.data.scenes.new('Upper floor QA')
bpy.context.window.scene=scene
mesh=bpy.data.meshes.new("Reference")
faces=[p for p in m.polygons if 2.353 < p.center.z < 5.683]
mesh.from_pydata([v.co[:] for v in m.vertices],[],[list(p.vertices) for p in faces])
colors={'Beam':(0.16,.07,.03),'UpperFloorsPaint':(.9,.66,.38),'GroundFloorWalls':(.72,.58,.34),'Stone':(.36,.29,.24),'WindowGlass':(.13,.3,.38),'VertexColor':(.19,.38,.07)}
for mat in m.materials:
 a=bpy.data.materials.new('QA')
 a.diffuse_color=(*colors.get(mat.name if mat else '',(.5,.5,.5)),1)
 mesh.materials.append(a)
for a,b in zip(mesh.polygons,faces):a.material_index=b.material_index
scene.collection.objects.link(bpy.data.objects.new("Upper",mesh))
cam=bpy.data.objects.new('QA',bpy.data.cameras.new('QA'))
scene.collection.objects.link(cam)
cam.location=(0,15,4.018)
cam.rotation_euler=(mathutils.Vector((0,0,4.018))-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.type='ORTHO'
cam.data.ortho_scale=6.7
scene.camera=cam
scene.render.engine='BLENDER_WORKBENCH'
scene.display.shading.color_type='MATERIAL'
scene.display.shading.show_cavity=True
scene.render.resolution_x=880
scene.render.resolution_y=500
scene.render.resolution_percentage=100
scene.render.filepath=str(root/'.local/upper-original.png')
bpy.ops.render.render(write_still=True,scene=scene.name)