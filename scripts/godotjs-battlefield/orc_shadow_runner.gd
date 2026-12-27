extends Node
func _ready():call_deferred("run")
func frame():
 await get_tree().process_frame
 await RenderingServer.frame_post_draw
func settle():
 for i in 25:await frame()
func run():
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 var view=app.preview;view.ai.enabled=false;view.combat_camera.manual();view.combat_camera.set_process(false)
 await settle()
 var elf=OS.get_cmdline_user_args().has("--elf-matte-test")
 var prefix="wood-elf-archer" if elf else "orc-warrior"
 var actor=view.views.values()[0]
 for candidate in view.views.values():
  if str(candidate.definition.get("id")).begins_with(prefix):
   actor=candidate
   break
 if not str(actor.definition.get("id")).begins_with(prefix):push_error("Missing "+prefix)
 var cam=view.camera
 var center=actor.position+Vector3.UP*.4
 cam.position=center+Vector3(14,14,0)
 cam.look_at(center)
 view.process_mode=Node.PROCESS_MODE_DISABLED
 var bodies=[]
 print("MODEL ",actor.definition.id," ",actor.model.scene_file_path)
 for part in actor.model.find_children("*","MeshInstance3D",true,false):
  if part.skin!=null and part.cast_shadow:bodies.append(part)
 if bodies.is_empty():push_error("No skinned caster")
 for size in [4,7,9,11,13,15,17,20,24,30,36,42]:
  cam.size=size
  view.combat_camera.shadow_fit.update(cam)
  var images=[]
  for mode in ["off","auto","full","full_off"]:
   for part in bodies:
    part.cast_shadow=0 if mode.ends_with("off") else 1
    part.lod_bias=128.0 if mode.begins_with("full") else 1.0
   for j in 3:await frame()
   var img=view.get_viewport().get_texture().get_image()
   var middle=img.get_size()/2
   images.append(img.get_region(Rect2(middle-Vector2i(150,150),Vector2i(300,300))))
  var counts=[0,0]
  for y in 300:
   for x in 300:
    for k in 2:
     if images[k*3].get_pixel(x,y).g-images[k+1].get_pixel(x,y).g>0.1:counts[k]+=1
  print("CAST ",size," ",counts)
  if counts[0]==0 or counts[0]<counts[1]*0.9:push_error("Body shadow loss at size "+str(size))
  if size in [11,30,36]:
   images[1].save_png("user://shadow-auto"+str(size)+".png")
   images[2].save_png("user://shadow-full"+str(size)+".png")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
