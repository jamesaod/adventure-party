"""Bake IRCSS GenerateHouse upper floors only from GeometryNodesFrenchHous.blend.
Blender 5.1, background only, pass output directory after --. Never saves the blend.
Source https://github.com/IRCSS/Blender-Geometry-Node-French-Houses
"""
import bpy, sys, struct, gzip
from pathlib import Path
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
# Disable the lateral offset inside the story repeat, leaving the
# original first-floor extrusion and roof overhang in place.
offset=g.nodes['Set Position.005'].inputs['Offset']
assert offset.links[0].from_node.name=='Vector Math.024'
g.links.remove(offset.links[0])
offset.default_value=(0,0,0)
def build(w,d):
 for v in o.data.vertices:v.co=(w/2 if v.index%2 else -w/2,d/2 if v.index>=2 else -d/2,0)
 o.data.update()
 o.update_tag()
 bpy.context.view_layer.update()
 obj=o.evaluated_get(bpy.context.evaluated_depsgraph_get())
 return obj.to_mesh()

dest=Path(sys.argv[-1])
materials=['Roof','Beam','UpperFloorsPaint','WindowGlass','GroundFloorWalls','VertexColor','Stone']
for w,d in [(3,3),(5,3),(3,5),(6,6),(8,4),(4,8)]:
 m=build(w*2,d*2)
 coords=[tuple(v.co) for v in m.vertices]
 base=min(coords[j][2] for p in m.polygons if m.materials[p.material_index].name=='UpperFloorsPaint' for j in p.vertices)

 walls=[p for p in m.polygons if m.materials[p.material_index].name=='UpperFloorsPaint' and p.area>5 and abs(p.normal.z)<.5]
 assert len(walls)>=8
 for p in walls:
  axis=0 if abs(p.normal.x)>.5 else 1
  values=[abs(coords[i][axis]) for i in p.vertices]
  assert max(values)-min(values)<.001 and min(values)>(w,d)[axis],values
 data=bytearray()
 for tri in m.loop_triangles:
  name=m.materials[tri.material_index].name
  if name not in materials or name=="Stone":continue
  points=[coords[i] for i in tri.vertices]
  if min(p[2] for p in points)<base-.14:continue
  for x,y,z in points:
   data.extend(struct.pack('<hhhBB',round(x*1000),round((z-base)*1000),round(-y*1000),materials.index(name),(tri.polygon_index*37)%21))
 assert len(data)>24000
 (dest/f'house-{w}x{d}.bin').write_bytes(gzip.compress(data,compresslevel=5,mtime=0))
 print(w,d,base,len(data)//24)
 o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh_clear()

