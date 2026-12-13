extends SceneTree
class ContactActor extends Node3D:
 var action:="idle"
 var contacts:Array=[]
 var ground_sampler:Callable=func(x,z):return sin(x*.2)*.03+cos(z*.3)*.04
 func grass_contacts()->Array:return contacts
func _initialize():call_deferred("run")
func run():
 var fast=preload("res://grass_contact_mask.gd").new()
 var reference=preload("res://grass_contact_mask_reference.gd").new()
 var actors:Array=[]
 for i in 6:
  var actor=ContactActor.new();root.add_child(actor);actors.append(actor)
 var rng:=RandomNumberGenerator.new();rng.seed=8276
 for frame in 180:
  for i in actors.size():
   var actor=actors[i];var scale:=4. if i==5 else .6
   actor.action="death" if frame>100 else "move"
   actor.position=Vector3((i%3)*.35+minf(frame,125)*.025,0,(i/3)*.3)
   actor.contacts=[]
   if frame%19<15 and frame<160:
    for j in 3:
     actor.contacts.append(Vector4(actor.position.x+j*.1,actor.position.z,scale*.25,.3+.7*absf(sin(frame*.06+i))))
  fast.update_actors(actors);reference.update_actors(actors)
  assert(fast.image.get_data()==reference.image.get_data(),"Contact/trail byte mismatch frame "+str(frame))
  assert(fast.tiles.size()==reference.tiles.size())
 var revision:int=fast.revision
 fast.update_actors(actors);assert(fast.revision==revision)
 fast.update_actors([]);reference.update_actors([])
 assert(fast.image.get_data()==reference.image.get_data())
 assert(not fast.tiles.is_empty(),"Persistent trail disappeared")
 # Expansion to every map edge retains prior trails and never drops texel resolution.
 for at in [Vector2(-63.95,-63.95),Vector2(63.95,-63.95),Vector2(63.95,63.95),Vector2(-63.95,63.95)]:
  actors[0].position=Vector3(at.x,0,at.y);actors[0].contacts=[Vector4(at.x,at.y,.8,.9)]
  fast.update_actors([actors[0]]);reference.update_actors([actors[0]])
  assert(fast.image.get_data()==reference.image.get_data(),"Map-edge history changed")
  assert(fast.texture.get_width()==fast.texture_rect.size.x and fast.texture.get_height()==fast.texture_rect.size.y)
 assert(fast.texture_rect==Rect2i(0,0,1024,1024),"Full-map expansion failed")
 fast.update_actors([]);reference.update_actors([])
 assert(fast.image.get_data()==reference.image.get_data(),"Edge trails disappeared after removal")
 # Analytical shape projection agrees with old eight-corner method, including giant scaling and tilted equipment.
 var shape_actor=actors[0]
 for i in 2000:
  var lo:=Vector3(-.2,-.1,-.4);var hi:=Vector3(.3,.2,.5);var points:PackedVector3Array=[]
  for x in [lo.x,hi.x]:
   for y in [lo.y,hi.y]:
    for z in [lo.z,hi.z]:points.append(Vector3(x,y,z))
  var basis:=Basis.from_euler(Vector3(rng.randf_range(-PI,PI),rng.randf_range(-PI,PI),rng.randf_range(-PI,PI))).scaled(Vector3.ONE*rng.randf_range(.2,5.))
  var transform:=Transform3D(basis,Vector3(rng.randf_range(-5,5),rng.randf_range(-.2,1),rng.randf_range(-5,5)))
  var a:Array=[];var b:Array=[]
  preload("res://grass_shape_contacts.gd").append_box(shape_actor,transform,points,a)
  preload("res://grass_shape_contacts_reference.gd").append_box(shape_actor,transform,points,b)
  assert(a.size()==b.size(),"Shape contact count changed")
  for j in a.size():assert(a[j].distance_to(b[j])<.0001,"Shape projection changed")
 for actor in actors:actor.free()
 fast.free();reference.free()
 print("GRASS_OPTIMIZATION_PASS: 180 byte-identical frames; overlap, giant contacts, moving/fallen/raised/removed actors, persistent history; 2000 shape projections")
 quit()
