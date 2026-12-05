extends SceneTree
func _initialize():call_deferred("run")
func run():
 create_timer(90).timeout.connect(func():root.get_node("EvaluationShutdown").shutdown())
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter(true);app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var v=app.preview;v.ai.enabled=false;var o=v.outdoor_view
 while not o.snow_system.ready_field:await process_frame
 o.snow_system.paused=true;o.set_season("Winter")
 var args=OS.get_cmdline_user_args();var folder=args[0]
 for file in DirAccess.get_files_at(folder):
  if file.ends_with(".res"):o.object_snow.cache[file.get_basename()]=load(folder+"/"+file)
 o.object_snow.calibration["maple-5"]=JSON.parse_string(FileAccess.get_file_as_string(folder+"/maple-5.json")).levels
 o.snow_system.command("depth",.5)
 v.lighting.set_meadow_reference(false);v.lighting.set_conditions(12.,0.,"Winter")
 v.combat_camera.manual();v.combat_camera.set_process(false);v.camera.near=.05;v.camera.far=150.
 for index in [0,3]:
  var id:String=o.object_snow.records[index].snow_id
  o.object_snow.calibration[id]=JSON.parse_string(FileAccess.get_file_as_string(folder+"/"+id+".json")).levels
  var tree=o.get_node("Trees").get_child(index);var target:Vector3=tree.global_position+Vector3(0,3. if index==0 else 1.8,0)
  v.camera.global_position=target+Vector3(0,12,14);v.camera.look_at(target)
  for depth in [1.,3.,12.]:
   o.snow_system.command("clear");o.snow_system.command("depth",depth/6.);await create_timer(.2).timeout
   for method in [0,1]:
    o.object_snow.select(method)
    app.find_child("ObjectSnowMethod",true,false).select(method)
    for zoom in [8.,2.5]:
     v.camera.size=zoom;await create_timer(.3).timeout;await RenderingServer.frame_post_draw
     root.get_texture().get_image().save_png(folder+"/growth-%s-%d-%d-%d.png"%[id,method,int(depth),int(zoom*10)])
 print("TOOLTIPS_EMPTY ",app.find_child("WeatherSNOW",true,false).tooltip_text.is_empty())
 var frames:Array=[]
 for i in 120:
  var start=Time.get_ticks_usec();await process_frame;frames.append((Time.get_ticks_usec()-start)/1000.)
 frames.sort();print("REFINEMENT_FRAME_MS median=",frames[60]," p95=",frames[114])
 print("OBJECT_PREVIEW_PASS")
 app.show_setup();await process_frame;await process_frame;root.get_node("EvaluationShutdown").shutdown()
