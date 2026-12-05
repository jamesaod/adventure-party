extends SceneTree
func _initialize():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false
 view.combat_camera.manual()
 view.lighting.set_meadow_reference(false)
 var actor=view.views.values()[0]
 actor.set_action("death");view.outlines.sync()
 var count:=0
 for record in view.outlines.proxies:
  if record.actor.get_ref()==actor:
   assert(not record.proxy.visible,"Corpse outline remained visible");count+=1
 assert(count>0)
 var quad:=QuadMesh.new();quad.size=Vector2(1,1)
 var material:=ShaderMaterial.new();material.shader=load("res://snow_flake.gdshader")
 # A fixed representative flake, with custom data supplied by MultiMesh.
 var flakes:=MultiMeshInstance3D.new();var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true;mm.mesh=quad;mm.instance_count=1
 mm.set_instance_transform(0,Transform3D(Basis.IDENTITY,Vector3(0,3,0)))
 mm.set_instance_custom_data(0,Color(0,10,0,1));flakes.multimesh=mm;flakes.material_override=material;view.add_child(flakes)
 view.camera.position=Vector3(0,3,10);view.camera.look_at(Vector3(0,3,0));view.camera.size=3
 view.outdoor_view.snow_system.set_process(false);RenderingServer.global_shader_parameter_set("snow_clock",9.99)
 var brightness:Array=[]
 for hour in [12.0,0.0]:
  view.lighting.set_conditions(hour,0,"Summer")
  for frame in 45:await process_frame
  await RenderingServer.frame_post_draw
  var image=view.get_viewport().get_texture().get_image();var color=image.get_pixel(image.get_width()/2,image.get_height()/2)
  brightness.append(color.r+color.g+color.b)
 print("SNOW_LIGHTING_VALUES ",brightness)
 assert(brightness[0]>brightness[1]*3,"Flakes did not darken at night")
 print("SNOW_LIGHTING_PASS corpse proxies=",count," day/night=",brightness)
 app.show_setup();await process_frame;await process_frame;root.get_node("EvaluationShutdown").shutdown()
