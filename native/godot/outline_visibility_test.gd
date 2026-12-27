extends SceneTree
func _initialize()->void:call_deferred("run")
func count_blue(image:Image)->int:
 var count:=0
 for y in image.get_height():
  for x in image.get_width():
   var c:=image.get_pixel(x,y)
   if c.b>0.65 and c.b>c.r*1.2 and c.g>c.r*1.2:count+=1
 return count
func run()->void:
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.draft.map_id="validation-field"
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false
 var other=view.views[view.controller.state.units[0].id];other.paused=true
 var skinned:=0
 for record in view.outlines.proxies:
  var source=record.source.get_ref()
  assert(record.proxy.mesh==source.mesh)
  if source.skin!=null:
   skinned+=1;assert(record.proxy.skin==source.skin)
   assert(record.proxy.get_node(record.proxy.skeleton)==source.get_node(source.skeleton))
 assert(skinned>0)
 # Isolate a living friendly in the camera and place opaque cover in front.
 await create_timer(1.0).timeout
 view.combat_camera.manual()
 view.combat_camera.set_process(false)
 var target:Vector3=other.position+Vector3.UP*0.5
 view.camera.position=target+Vector3(0,3,4);view.camera.look_at(target);view.camera.size=4
 var box:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=Vector3(1.6,2,0.15);box.mesh=mesh;view.add_child(box)
 box.position=other.position+Vector3(0,0.7,0.7)
 var mat:=StandardMaterial3D.new();mat.albedo_color=Color(0.3,0.3,0.3);box.material_override=mat
 preload("res://unit_outlines.gd").register_cover(box)
 for i in 12:await process_frame
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  var picture=view.get_viewport().get_texture().get_image()
  var blue:=count_blue(picture)
  print("OUTLINE_BLUE_PIXELS ",blue)
  assert(blue>40,"Occluded friendly outline absent")
  box.get_node("OutlineCover").hide()
  for i in 6:await process_frame
  await RenderingServer.frame_post_draw
  var non_cover_blue:=count_blue(view.get_viewport().get_texture().get_image())
  assert(non_cover_blue<blue/2,"Non-cover geometry triggered faction outline")
  box.hide()
  for i in 6:await process_frame
  await RenderingServer.frame_post_draw
  var clear_image=view.get_viewport().get_texture().get_image()
  var clear_blue:=count_blue(clear_image)
  print("VISIBLE_BLUE_PIXELS ",clear_blue)
  assert(clear_blue<blue/2,"Visible body was treated as occluded")
 other.set_action("death");view.outlines.sync()
 for record in view.outlines.proxies:
  if record.actor.get_ref()==other:assert(not record.proxy.visible)
 app.show_setup();await process_frame;await process_frame
 print("OUTLINE_GATE_PASS registered cover only, visible actor and corpse excluded")
 root.get_node("EvaluationShutdown").shutdown()
