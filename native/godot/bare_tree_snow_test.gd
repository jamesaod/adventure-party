extends SceneTree
func _initialize():call_deferred("run")
func run():
 create_timer(120).timeout.connect(func():quit(2))
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter(true);app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var v=app.preview;v.ai.enabled=false;var snow=v.outdoor_view.snow_system
 while not snow.ready_field:await process_frame
 v.outdoor_view.set_season("Winter");await process_frame
 var tree=v.outdoor_view.get_node("Trees").get_child(0)
 var caps=v.outdoor_view.bare_snow_trial
 assert(caps!=null and caps.triangles>0)
 print("CAP_TRIANGLES ",caps.triangles)
 assert(v.outdoor_view.bare_snow_caps.size()==v.outdoor_view.get_node("Trees").get_child_count())
 var cap_count:=0
 for branch_cap in v.outdoor_view.bare_snow_caps:
  assert(branch_cap.triangles>0)
  for mesh in branch_cap.get_parent().find_children("PillowSnow*","MeshInstance3D",true,false):
   var data=mesh.mesh.surface_get_arrays(0);var ps=data[Mesh.ARRAY_VERTEX]
   for i in range(0,ps.size(),3):
    var a:Vector3=mesh.global_basis*ps[i];var b:Vector3=mesh.global_basis*ps[i+1];var c:Vector3=mesh.global_basis*ps[i+2]
    assert((c-a).cross(b-a).normalized().y>.14)
   cap_count+=1
 print("UPPER_FACE_AND_FOREST_PASS meshes=",cap_count)
 var overlay=load("res://combat_stats_overlay.gd").new();root.add_child(overlay)
 var key:=InputEventKey.new();key.physical_keycode=KEY_F2;key.pressed=true
 overlay._input(key);assert(overlay.held)
 key.pressed=false;overlay._input(key);assert(overlay.held)
 key.pressed=true;key.echo=true;overlay._input(key);assert(overlay.held)
 key.echo=false;overlay._input(key);assert(not overlay.held);overlay.queue_free()
 print("F2_LATCH_PASS")
 v.combat_camera.manual();v.combat_camera.set_process(false)
 var target:Vector3=tree.global_position+Vector3(0,2.5,0)
 v.camera.size=8.;v.camera.global_position=target+Vector3(6,5,8);v.camera.look_at(target)
 v.camera.near=.05;v.camera.far=100.
 print("TREE_POSITION ",tree.global_position," CAMERA ",v.camera.global_position)
 for inches in [0.,3.,6.,12.]:
  snow.command("clear");snow.command("depth",inches/6.)
  await create_timer(1).timeout;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("user://bare-tree-snow-"+str(inches)+".png")
  for cap in v.outdoor_view.bare_snow_caps:
   assert(is_equal_approx(float(cap.material.get_shader_parameter("snow_depth")),inches*.0254*.4921259843))
 v.camera.size=3.;await create_timer(.5).timeout;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("user://bare-tree-close.png")
 v.camera.size=17.
 for enabled in ([] if OS.get_cmdline_user_args().has("--snow-smoke") else [false,true,false,true]):
  for mesh in v.outdoor_view.get_node("Trees").find_children("PillowSnow*","MeshInstance3D",true,false):mesh.visible=enabled
  await create_timer(.5).timeout
  var frames:Array=[]
  for frame in 120:
   var start=Time.get_ticks_usec();await process_frame;frames.append((Time.get_ticks_usec()-start)/1000.)
  frames.sort();print("CAP_FRAME_MS enabled=",enabled," median=",frames[60]," p95=",frames[114])
 v.lighting.set_meadow_reference(false)
 for hour in [6.,12.,0.]:
  v.lighting.set_conditions(hour,0.,"Winter")
  await create_timer(.5).timeout;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("user://bare-tree-light-"+str(hour)+".png")
 snow.command("clear");await create_timer(.3).timeout
 assert(float(caps.material.get_shader_parameter("snow_depth"))<.0005)
 v.outdoor_view.set_season("Summer");await process_frame
 assert(not is_instance_valid(caps))
 v.outdoor_view.set_season("Winter");await process_frame
 assert(is_instance_valid(v.outdoor_view.bare_snow_trial))
 snow.command("clear");snow.intensity=3.;snow.paused=false
 await create_timer(3.).timeout
 assert(snow.branch_depth()>.001)
 for cap in v.outdoor_view.bare_snow_caps:assert(float(cap.material.get_shader_parameter("snow_depth"))>.0005)
 snow.paused=true;await process_frame;await process_frame
 var before:float=snow.branch_depth();await create_timer(.4).timeout
 assert(absf(snow.branch_depth()-before)<.0001)
 print("BARE_TREE_SNOW_PASS: depths, natural snowfall, pause, clear, seasonal lifecycle")
 app.show_setup();await process_frame;await process_frame;root.get_node("EvaluationShutdown").shutdown()
