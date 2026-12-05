extends SceneTree
func _initialize():call_deferred("run")
func ready_grass(grass):
 var deadline=Time.get_ticks_msec()+60000
 while not grass.setup_complete:
  assert(Time.get_ticks_msec()<deadline)
  await process_frame
func run():
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 app.preview.ai.enabled=false
 var field=preload("res://outdoor_field.gd")
 var original=FileAccess.get_file_as_bytes("res://generated/outdoor/wear.bin")
 var removed=0
 for i in range(0,original.size(),4):
  assert(field.wear[i]==0)
  if original[i]>0:removed+=1
  for c in range(1,4):assert(field.wear[i+c]==original[i+c])
 assert(removed>1000)
 app.find_child("RestoredCoverExample",true,false).pressed.emit()
 var grass=app.preview.outdoor_view.get_node("Grass")
 await ready_grass(grass)
 var companions=grass.instance_total-grass.species[0]
 var clumps=grass.species[0]
 app.preview.outdoor_view.set_grass_height(0.75)
 var original_ids=[]
 for batch in grass.batches:original_ids.append(batch.node.get_instance_id())
 for mode in [3,4,0]:
  app.find_child("RestoredCoverRepresentation",true,false).item_selected.emit(mode)
  assert(grass.setup_complete and grass.representation==mode)
  assert(grass.species[0]==clumps and grass.instance_total==clumps+companions)
  assert(is_equal_approx(grass.material.get_shader_parameter("grass_height"),0.75))
  var ids=[]
  for batch in grass.batches:ids.append(batch.node.get_instance_id())
  assert(ids==original_ids,"Clump switch rebuilt population")
  for level in 3:
   grass.set_detail(level)
   for batch in grass.batches:
    assert(batch.node.multimesh.mesh==grass.mesh_for(batch.index,level))
    if batch.proxy:assert(batch.proxy.multimesh.mesh==grass.mesh_for(batch.index,2))
 grass.set_detail(0)
 for variant in 4:
  for level in 3:
   var full=grass.meshes[variant][level].surface_get_arrays(0)
   var full_counts=tag_counts(full)
   for mode in [3,4]:
    var reduced=grass.reduced_meshes[mode][variant][level].surface_get_arrays(0)
    var counts=tag_counts(reduced)
    assert(counts.y==full_counts.y,"Seed head geometry lost")
    assert(counts.x*11==full_counts.x*(7 if mode==3 else 5),"Incorrect blade count")
    for attribute in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
     var error=0.0
     for i in full[attribute].size():error=maxf(error,full[attribute][i].distance_to(reduced[attribute][i]))
     print("ATTRIBUTE_ERROR ",variant," ",level," ",mode," ",attribute," ",error)
     assert(error<0.001,"Mesh attribute error")
 app.find_child("RestoredCoverRepresentation",true,false).item_selected.emit(1)
 await ready_grass(grass)
 assert(grass.species[1]==clumps*5)
 assert(grass.instance_total-grass.species[1]==companions)
 assert(is_equal_approx(grass.material.get_shader_parameter("grass_height"),0.75))
 await create_timer(0.7).timeout
 assert(app.find_child("RestoredCoverRepresentation",true,false).selected==1)
 app.find_child("RestoredCoverExample",true,false).pressed.emit()
 await ready_grass(grass)
 assert(grass.representation==0 and grass.species[0]==clumps)
 assert(is_equal_approx(grass.material.get_shader_parameter("grass_height"),1.0))
 app.preview.outdoor_view.set_grass_construction(0)
 await create_timer(0.7).timeout
 assert(app.find_child("RestoredCoverRepresentation",true,false).disabled)
 assert(not app.preview.outdoor_view.ground_material.get_shader_parameter("restored_cover"))
 print("COVER_COMPARISON_UI_PASS bare removal, preserved basin channels, counts, height, reset and restoration")
 app.show_setup();await process_frame;root.get_node("EvaluationShutdown").shutdown()

func tag_counts(arrays)->Vector2i:
 var indices=arrays[Mesh.ARRAY_INDEX]
 if indices==null or indices.is_empty():indices=range(arrays[Mesh.ARRAY_VERTEX].size())
 var counts=Vector2i.ZERO
 for i in range(0,indices.size(),3):
  if arrays[Mesh.ARRAY_TEX_UV2][indices[i]].x<1.5:counts.x+=1
  else:counts.y+=1
 return counts
