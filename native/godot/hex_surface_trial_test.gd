extends SceneTree
const OUT="user://"
func _initialize():call_deferred("run")
func run():
 root.gui_disable_input=true
 DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var v=app.preview;v.ai.enabled=false;v.combat_camera.manual();v.camera.size=20;v.camera.position=Vector3(-15,30,39.7942286);v.camera.look_at(Vector3(-15,0,7.7942286))
 var o=v.outdoor_view;var tree=o.get_node("Trees").get_instance_id();var camera=v.camera.transform
 var toggle=app.find_child("HexSurfaceTrial",true,false)
 var rows=[]
 for enabled in [false,true,false]:
  toggle.button_pressed=enabled;o.set_hex_trial(enabled)
  assert(o.grass_construction==2 and o.get_node("Trees").get_instance_id()==tree and v.camera.transform==camera)
  print("TRIAL_STATE ",enabled," ground=",o.ground_material.get_shader_parameter("hex_trial")," mask=",o.hex_trial.texture.get_image().get_pixel(128,128))
  o.hex_trial.texture.get_image().save_png(OUT+"hex-weights.png")
  assert(not v.get_viewport().use_taa and v.lighting.world.environment.ssao_enabled)
  for i in 60:await process_frame
  var times:Array[float]=[];var stamp=Time.get_ticks_usec()
  for i in 120:
   await process_frame
   var now=Time.get_ticks_usec();times.append((now-stamp)/1000.0);stamp=now
  times.sort();rows.append({"enabled":enabled,"median_ms":times[60],"fps":1000.0/times[60]})
  await RenderingServer.frame_post_draw
  v.get_viewport().get_texture().get_image().save_png(OUT+"hex-transition-"+str(enabled)+".png")
 var im=o.hex_trial.texture.get_image()
 for y in range(0,256,7):
  for x in range(0,256,7):
   var c=im.get_pixel(x,y);assert(absf(c.r+c.g+c.b-1.0)<0.015)
 print("HEX_TRANSITIONS_PASS ",JSON.stringify(rows))
 app.show_setup();await process_frame;root.get_node("EvaluationShutdown").shutdown()


