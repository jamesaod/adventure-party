extends SceneTree
const OUT="user://"
func _initialize():call_deferred("run")
func ready_grass(grass):
 var deadline=Time.get_ticks_msec()+180000
 while not grass.setup_complete:
  assert(Time.get_ticks_msec()<deadline,"Population timeout")
  await process_frame
func triangles(mesh):
 var total=0
 for s in mesh.get_surface_count():
  var a=mesh.surface_get_arrays(s)
  total+=(a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null and a[Mesh.ARRAY_INDEX].size()>0 else a[Mesh.ARRAY_VERTEX].size())/3
 return total
func run():
 root.gui_disable_input=true;DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 app.preview.ai.enabled=false
 app.find_child("RestoredCoverExample",true,false).pressed.emit()
 var grass=app.preview.outdoor_view.get_node("Grass")
 await ready_grass(grass)
 grass.frozen=true
 var viewport=app.preview.get_viewport();var vp=viewport.get_viewport_rid()
 RenderingServer.viewport_set_measure_render_time(vp,true)
 var results=[];var companions={};var wide=app.preview.camera.size
 for pass_index in 3:
  var modes=[0,3,4] if pass_index!=1 else [4,3,0]
  for mode in modes:
   app.find_child("RestoredCoverRepresentation",true,false).item_selected.emit(mode)
   await ready_grass(grass)
   grass.frozen=true;grass.set_detail(0);grass.set_shadows(1)
   var companion_counts={}
   var triangle_total=0;var shadow_total=0;var grass_instances=0
   for batch in grass.batches:
    var count=batch.node.multimesh.instance_count
    triangle_total+=count*triangles(batch.node.multimesh.mesh)
    if batch.proxy:shadow_total+=count*triangles(batch.proxy.multimesh.mesh)
    if batch.index<8:grass_instances+=count
    else:companion_counts[batch.index]=companion_counts.get(batch.index,0)+count
   if companions.is_empty():companions=companion_counts
   assert(companions==companion_counts,"Companion population changed")
   for i in 60:await process_frame
   var frames=[];var gpu=[];var cpu=[];var last=Time.get_ticks_usec()
   for i in 120:
    await process_frame
    var now=Time.get_ticks_usec();frames.append((now-last)/1000.0);last=now
    gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp));cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp))
   frames.sort();gpu.sort();cpu.sort()
   var row={"pass":pass_index,"mode":mode,"frame_ms":frames[60],"p95_ms":frames[114],"gpu_ms":gpu[60],"cpu_render_ms":cpu[60],"plants":grass.instance_total,"grass_instances":grass_instances,"triangles_entire_region":triangle_total,"shadow_triangles_entire_region":shadow_total,"setup_ms":grass.setup_ms,"camera_size":wide}
   results.append(row);print("BLADE_BENCH ",JSON.stringify(row))
   if pass_index==0:
    await RenderingServer.frame_post_draw
    viewport.get_texture().get_image().save_png(OUT+"clump-reduction-%s-wide.png"%mode)
    app.preview.camera.size=6
    for i in 60:await process_frame
    await RenderingServer.frame_post_draw
    viewport.get_texture().get_image().save_png(OUT+"clump-reduction-%s-close.png"%mode)
    app.preview.camera.size=wide
   var f=FileAccess.open(OUT+"clump-reduction-benchmark.json",FileAccess.WRITE);f.store_string(JSON.stringify(results,"  "));f.close()
 print("BLADE_COMPARISON_PASS")
 app.show_setup();await process_frame;root.get_node("EvaluationShutdown").shutdown()
