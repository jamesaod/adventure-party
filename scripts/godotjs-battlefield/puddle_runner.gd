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
 var mat=view.outdoor_view.ground_material
 var floor_batch=view.outdoor_view.get_node("CoanGround/Forest-floor").multimesh
 var wear=mat.get_shader_parameter("wear_map").get_image()
 var best=0.
 var grove=Vector3.ZERO
 for i in floor_batch.instance_count:
  var pos=floor_batch.get_instance_transform(i).origin
  var depth=wear.get_pixel(int((pos.x+64)*8),int((pos.z+64)*8)).g
  if depth>best:
   grove=pos
   best=depth
 print("Flooded litter test ",grove," basin ",best)
 await settle()
 var screen=app.preview.get_viewport().get_texture()
 var cam=view.get_viewport().get_camera_3d()
 view.outdoor_view.set_process(false)
 cam.size=4.
 for center in [Vector3(-19,0,10.5),grove]:
  cam.position=center+Vector3(0,14,9)
  cam.look_at(center)
  for level in [0.,.105,.1524]:
   view.outdoor_view.set_basin_level(level)
   await settle()
   var shot=screen.get_image()
   shot.save_png("user://puddle-%d-%d.png"%[int(-center.x),int(level*1000)])
 get_tree().root.get_node("EvaluationShutdown").shutdown()
