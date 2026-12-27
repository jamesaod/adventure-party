"""Evaluate Shahriar Shahrabi's CreateGate in memory for the exploration host."""
import bpy, sys, array, base64, json
from pathlib import Path
o=bpy.data.objects['Gate']
mod=o.modifiers[0]
assert mod.node_group.name=='CreateGate'
mod['Socket_2'][:]=[9.,3.]
mod['Socket_14']=.78
o.update_tag()
bpy.context.view_layer.update()
e=o.evaluated_get(bpy.context.evaluated_depsgraph_get())
m=e.data
assert not e.ray_cast((0,-5,1),(0,1,0))[0]
# Pack indexed geometry, separating the upper gallery for the combat cutaway.
parts={}
for t in m.loop_triangles:
    mat=m.materials[t.material_index]
    kind=mat.name if mat else 'Stone'
    key=kind, t.center.z>4.15
    lookup,xyz,indices=parts.setdefault(key,({},array.array('f'),array.array('I')))
    for j in t.vertices:
        if j not in lookup:
            lookup[j]=len(lookup)
            x,y,z=m.vertices[j].co
            xyz.extend((x,z,-y-1.5))
        indices.append(lookup[j])
def enc(a):return base64.b64encode(a.tobytes()).decode()
Path(sys.argv[-1]).write_text(json.dumps([[k,u,enc(v),enc(i)] for (k,u),(_,v,i) in parts.items()]))
