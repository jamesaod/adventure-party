extends SceneTree
func _initialize():call_deferred("run")
func run():
 create_timer(100).timeout.connect(func():root.get_node("EvaluationShutdown").shutdown())
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter(true);app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var v=app.preview;v.ai.enabled=false;await process_frame
 var f=v.outdoor_view.snow_methods
 while f==null:await process_frame;f=v.outdoor_view.snow_methods
 while f.busy:await process_frame
 v.combat_camera.manual();v.combat_camera.set_process(false);v.camera.near=.05;v.camera.far=100.
 var target:Vector3=f.global_position+Vector3(0,1.,0)
 v.camera.global_position=target+Vector3(0,12,14);v.camera.look_at(target)
 await create_timer(1.).timeout
 for level in [1,2,3]:
  await f.set_stage(level)
  for method in 4:
   f.select(method)
   for zoom in [10.,5.]:
    v.camera.size=zoom;await create_timer(.15).timeout;await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png("user://snow-method-"+str(method)+"-"+str(level)+"-"+str(zoom)+".png")
 f.sky.get_texture().get_image().save_png("user://snow-method-depth.png")
 # GPU persistent-history test: occluder removal never creates past deposits.
 f.select(3);f.set_shelter(true);await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
 await f.set_stage(0);await f.advance_history(.08)
 var before=f.maps[f.current_map].get_texture().get_image()
 var x:=int((-.8/5.5+.5)*221);var y:=110
 var sheltered:float=before.get_pixel(x,y).r;var exposed:float=before.get_pixel(150,94).r
 print("HISTORY_SAMPLE ",sheltered," ",exposed," depth=",f.sky.get_texture().get_image().get_pixel(int((-.8/5.5+.5)*512),256))
 assert(sheltered<.005,"Shelter must block actual deposits")
 f.set_shelter(false);await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
 var after=f.maps[f.current_map].get_texture().get_image();assert(absf(after.get_pixel(x,y).r-sheltered)<.00001,"Removing shelter must preserve history")
 await f.advance_history(.02);var grown=f.maps[f.current_map].get_texture().get_image().get_pixel(x,y).r
 assert(grown>sheltered+.002,"New snowfall must reach the revealed branch")
 print("SNOW_HISTORY_PASS sheltered=",sheltered," exposed=",exposed," new=",grown)
 await f.set_stage(2);v.camera.size=10.
 for m in [0,1,2,3,0,1,2,3]:
  f.select(m);await create_timer(.2).timeout
  var frames:Array=[]
  for i in 90:
   var start:=Time.get_ticks_usec();await process_frame;frames.append((Time.get_ticks_usec()-start)/1000.)
  frames.sort();print("SNOW_METHOD_FRAME_MS ",m," median=",frames[45]," p95=",frames[85])
 # Active GPU accumulation, not just a static display benchmark.
 f.select(3)
 var updates:Array=[]
 for i in 120:
  var start:=Time.get_ticks_usec();await f.tick_history(.0001);updates.append((Time.get_ticks_usec()-start)/1000.)
 updates.sort();print("SNOW_METHOD_D_ACTIVE_MS median=",updates[60]," p95=",updates[114])
 for m in 4:
  f.select(m)
  for hour in [6.,12.,0.]:
   v.lighting.set_meadow_reference(false);v.lighting.set_conditions(hour,0.,"Winter")
   await create_timer(.12).timeout;await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_png("user://snow-light-"+str(m)+"-"+str(hour)+".png")
 # Actual UI buttons switch prototypes; all other snow meshes must hide.
 for i in 4:
  f.select(i)
  for j in 4:assert(f.views[j].visible==(i==j))
 f.rotate_view();await process_frame
 print("SNOW_METHODS_PASS")
 app.show_setup();await process_frame;await process_frame;root.get_node("EvaluationShutdown").shutdown()
