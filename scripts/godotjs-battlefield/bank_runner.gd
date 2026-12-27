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
 await settle()
 var screen=app.preview.get_viewport().get_texture()
 var camera=view.camera
 var road=OS.get_cmdline_user_args().has("--road-test")
 for size in [4,13]:
  var center=Vector3(.65,0,-4)
  if road:center=Vector3(-6,0,-.7) if size==4 else Vector3(4.5,0,0)
  camera.position=center+(Vector3(0,14,10) if road else Vector3(11,14,3))
  camera.look_at(center)
  camera.size=size
  for active in [false,true]:
   mat.set_shader_parameter("road_height_dissolve" if road else "bank_height_dissolve",active)
   await settle()
   screen.get_image().save_png("user://%s-%d-%d.png"%["road" if road else "bank",size,int(active)])
 get_tree().root.get_node("EvaluationShutdown").shutdown()
