extends SceneTree
func _initialize():call_deferred("run")
func run():
 create_timer(180).timeout.connect(func():root.get_node("EvaluationShutdown").shutdown())
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter(true);app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var v=app.preview;v.ai.enabled=false;var outdoor=v.outdoor_view;var snow=outdoor.snow_system
 while not snow.ready_field:await process_frame
 snow.paused=true;outdoor.set_season("Winter")
 var objects=outdoor.object_snow
 assert(objects.records.size()==outdoor.map_data.trees.size())
 var selector=app.find_child("ObjectSnowMethod",true,false);assert(selector!=null and selector.item_count==2)
 snow.command("clear");snow.command("depth",.5);await create_timer(.5).timeout
 var dose:float=objects.total_dose();assert(is_equal_approx(dose,objects.records.size()*3.))
 for method in [0,1,0,1]:
  selector.select(method);selector.item_selected.emit(method);await process_frame
  assert(objects.method==method and is_equal_approx(dose,objects.total_dose()))
  for record in objects.records.values():assert(is_instance_valid(record.mesh) and record.mesh.visible and record.mesh.mesh.get_surface_count()==1)
 print("OBJECT_SNOW_SWITCH_HISTORY_PASS ",dose)
 var fir_count:=0;var fir_ids:Dictionary={}
 for tree in outdoor.get_node("Trees").get_children():
  if tree.get_meta("evergreen",false):fir_count+=1
 for record in objects.records.values():
  if record.snow_id.begins_with("fir-"):fir_ids[record.snow_id]=true
 assert(fir_count==10 and fir_ids.size()==5)
 assert(snow.tree_shelters().size()==10)
 var first_fir=outdoor.get_node("Trees").get_child(3)
 first_fir.visible=false;assert(snow.tree_shelters().size()==9)
 first_fir.visible=true;assert(snow.tree_shelters().size()==10)
 print("FIR_VARIANTS_SHELTER_PASS ",fir_ids.keys())
 # Incident snowfall is shared; each method has its own retained-volume curve.
 for seed in [5,12,23,37,51,"fir-1","fir-2","fir-3","fir-4","fir-5"]:
  for depth in [1.,3.,6.,12.]:
   assert(absf(objects.volume_at(seed,depth-.0001)-objects.volume_at(seed,depth+.0001))<.00001)
 v.combat_camera.manual();v.combat_camera.set_process(false);v.camera.near=.05;v.camera.far=150.
 var tree=outdoor.get_node("Trees").get_child(3);var target:Vector3=tree.global_position+Vector3(0,1.8,0)
 v.camera.global_position=target+Vector3(0,12,14);v.camera.look_at(target)
 for depth in [3.,12.]:
  snow.command("clear");snow.command("depth",depth/6.);await create_timer(.2).timeout
  for method in [0,1]:
   objects.select(method)
   for zoom in [12.,5.]:
    v.camera.size=zoom;await create_timer(.2).timeout;await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png("user://fir-snow-%d-%d-%d.png"%[method,int(depth),int(zoom)])
   var frames:Array=[]
   for i in 90:
    var start:=Time.get_ticks_usec();await process_frame;frames.append((Time.get_ticks_usec()-start)/1000.)
   frames.sort();print("OBJECT_SNOW_FRAME_MS ",method," ",depth," median=",frames[45]," p95=",frames[85])
 var before:float=objects.total_dose();outdoor.set_season("Summer");await create_timer(.2).timeout;assert(is_equal_approx(before,objects.total_dose()))
 assert(snow.tree_shelters().size()==40)
 var summer_meshes:=0
 for record in objects.records.values():
  if is_instance_valid(record.mesh):summer_meshes+=1
 assert(summer_meshes==10)
 outdoor.set_season("Winter");assert(is_equal_approx(before,objects.total_dose()))
 snow.command("clear");assert(objects.total_dose()==0.)
 for record in objects.records.values():assert(not record.mesh.visible)
 snow.intensity=3.;snow.paused=false;var start:=Time.get_ticks_msec();await create_timer(10.).timeout;snow.paused=true
 var elapsed:float=(Time.get_ticks_msec()-start)/1000.;var inches:float=objects.records[0].inches
 assert(absf(inches-elapsed*.03)<.02);print("OBJECT_SNOW_ACTIVE_PASS inches=",inches," seconds=",elapsed)
 for hour in [6.,12.,0.]:
  v.lighting.set_meadow_reference(false);v.lighting.set_conditions(hour,0.,"Winter");await create_timer(.1).timeout
 print("OBJECT_SNOW_PASS")
 app.show_setup();await process_frame;await process_frame;root.get_node("EvaluationShutdown").shutdown()
