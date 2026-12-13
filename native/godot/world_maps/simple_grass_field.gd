extends Node3D
const Grass=preload("res://addons/simplegrasstextured/grass.gd")
var enabled=false
var count=0
func rebuild(editor):
 for child in get_children():
  remove_child(child);child.queue_free()
 count=0
 if not enabled:return
 var groups={}
 for c in editor.map_coords():
  var rng=RandomNumberGenerator.new();rng.seed=hash([c.x,c.y,editor.gen.seed,1623])
  var group=Vector2i(floori(c.x/4.),floori(c.y/4.))
  if not groups.has(group):groups[group]=[]
  for i in range(48):
   var p=editor.gen.center(c)
   while true:
    p=editor.gen.center(c)+Vector3(rng.randf_range(-.70,.70),0,rng.randf_range(-.80,.80))
    if editor.gen.contains(c,p):break
   p.y=editor.gen.height(c,p) if editor.gen.cells.has(editor.gen.key(c)) else 0.
   var n=editor.gen.normal(c) if editor.gen.cells.has(editor.gen.key(c)) else Vector3.UP
   var basis=Basis(Quaternion(Vector3.UP,n))*Basis(Vector3.UP,rng.randf_range(0,TAU))
   groups[group].append(Transform3D(basis.scaled(Vector3.ONE*rng.randf_range(.22,.32)),p))
   count+=1
 for key in groups:
  var node=Grass.new();node.name="SimpleGrass_%d_%d"%[key.x,key.y]
  node.interactive=false
  add_child(node)
  node.multimesh.instance_count=groups[key].size()
  for i in range(groups[key].size()):node.multimesh.set_instance_transform(i,groups[key][i])
  node.recalculate_custom_aabb()
func export_into(root):
 for node in get_children():
  # Preserve the plugin node and material on export.
  var field=node.duplicate()
  root.add_child(field);field.owner=root
