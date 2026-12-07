extends Node
func _ready():call_deferred("run")
func check(ok:bool,message:String)->bool:
 if not ok:push_error(message);get_tree().quit(1)
 return ok
func run():
 var catalog:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json"))
 var mask=preload("res://grass_contact_mask.gd").new();add_child(mask)
 for d in catalog.units:
  var actor=preload("res://actor.gd").new();add_child(actor)
  actor.setup(load("res://generated/"+d.id+".glb"),d,0.);actor.paused=true
  actor.ground_sampler=func(_x,_z):return 0.
  if not check(not actor.grass_contacts().is_empty(),"Standing feet missing: "+d.id):return
  actor.set_action("death");actor.clock=100.;actor.sample()
  if not check(not actor.grass_contacts().is_empty(),"Corpse missing: "+d.id):return
  mask.update_actors([actor]);var revision:int=mask.revision;mask.update_actors([actor])
  if not check(revision==mask.revision,"Unchanged corpse rebuilt mask"):return
  actor.queue_free();await get_tree().process_frame
 var actor=preload("res://actor.gd").new();add_child(actor);actor.set_process(false)
 actor.skeleton=Skeleton3D.new();actor.add_child(actor.skeleton);actor.skeleton.add_bone("Foot");actor.skeleton.force_update_all_bone_transforms()
 var points:PackedVector3Array=[]
 for x in [-.1,.1]:
  for y in [0.,.1]:
   for z in [-.3,.3]:points.append(Vector3(x,y,z))
 actor.snow_foot_shapes={0:points};actor.ground_sampler=func(_x,_z):return 0.
 var small:Array=actor.grass_contacts();actor.scale=Vector3.ONE*4.;actor.force_update_transform();actor.skeleton.force_update_transform();var giant:Array=actor.grass_contacts()
 if not check(not small.is_empty() and giant[0].z>small[0].z*3.9,"Foot bounds did not scale for giant"):return
 actor.position.y=2.
 if not check(actor.grass_contacts().is_empty(),"Raised giant foot flattened grass"):return
 actor.position.y=0.;actor.action="death";actor.snow_body_shapes={0:{"lo":Vector3(-.6,0.,-1.5),"hi":Vector3(.6,.4,1.5)}}
 mask.update_actors([actor])
 if not check(mask.image.get_pixel(512,512).r>.9,"Large corpse center not flattened"):return
 if not check(mask.image.get_pixel(512,540).r>.9,"Large corpse length not covered"):return
 mask.update_actors([])
 if not check(mask.image.get_pixel(512,512).r==0.,"Removed corpse left stale clearance"):return
 # Persistent channel survives live-contact removal and repeated empty updates.
 if not check(mask.image.get_pixel(512,512).g>.6,"Corpse left no persistent flattening"):return
 var retained:PackedByteArray=mask.image.get_data()
 var history_revision:int=mask.revision
 for i in 1200:mask.update_actors([])
 if not check(mask.image.get_data()==retained and mask.revision==history_revision,"Grass trail faded or uploaded without changes"):return
 var trail=preload("res://grass_contact_mask.gd").new();add_child(trail)
 actor.action="move";actor.snow_body_shapes={};actor.snow_foot_shapes={0:points}
 actor.scale=Vector3.ONE;actor.position=Vector3(10,0,10);actor.force_update_transform();actor.skeleton.force_update_transform()
 trail.update_actors([actor])
 var first:float=trail.image.get_pixel(592,592).g
 actor.position.x=11.;actor.force_update_transform();actor.skeleton.force_update_transform();trail.update_actors([actor])
 actor.position.x=10.;actor.force_update_transform();actor.skeleton.force_update_transform();trail.update_actors([actor])
 if not check(trail.image.get_pixel(592,592).g>first,"Repeated traffic did not deepen trail"):return
 if not check(trail.image.get_pixel(592,592).b<.2,"Trail bend did not follow return direction"):return
 var normal_pixels:=0
 for y in range(580,605):
  for x in range(580,601):
   if trail.image.get_pixel(x,y).g>.1:normal_pixels+=1
 actor.position=Vector3(20,0,20);actor.scale=Vector3.ONE*4.;actor.force_update_transform();actor.skeleton.force_update_transform();trail.update_actors([actor])
 var giant_pixels:=0
 for y in range(650,695):
  for x in range(650,695):
   if trail.image.get_pixel(x,y).g>.1:giant_pixels+=1
 if not check(giant_pixels>normal_pixels*3,"Giant persistent trail did not scale"):return
 if not check(trail.tiles.size()>0 and trail.tiles.size()<32,"History was not allocated sparsely"):return
 trail.update_actors([]);trail.queue_free()
 actor.position=Vector3.ZERO
 actor.action="idle";actor.snow_foot_shapes={};actor.snow_body_shapes={};actor.scale=Vector3.ONE
 var weapon:=Node3D.new();actor.add_child(weapon)
 var blade:=MeshInstance3D.new();blade.mesh=BoxMesh.new();blade.mesh.size=Vector3(.08,.08,1.);weapon.add_child(blade)
 weapon.set_meta("grass_parts",preload("res://grass_shape_contacts.gd").prepare_equipment(weapon))
 actor.equipment={"main":{"root":weapon}}
 if not check(not actor.grass_contacts().is_empty(),"Grounded weapon missing"):return
 weapon.position.y=1.
 if not check(actor.grass_contacts().is_empty(),"Raised weapon still flattened grass"):return
 weapon.position.y=0.;weapon.hide()
 if not check(actor.grass_contacts().is_empty(),"Hidden weapon flattened grass"):return
 weapon.show();actor.equipment={"shield":{"root":weapon}}
 if not check(not actor.grass_contacts().is_empty(),"Grounded shield missing"):return
 actor.queue_free();mask.queue_free();await get_tree().process_frame
 print("GRASS_TRAILS_PASS persistence, no idle uploads, repeated traffic, directional bend, giant coverage, sparse tiles")
 print("GRASS_SHAPES_PASS native feet/corpses, giant scale/coverage, raised feet, unchanged cache, removal, grounded/raised/hidden equipment")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
