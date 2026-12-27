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
 var cam=view.camera
 var forest=view.outdoor_view.get_node("Trees")
 var tree=null
 for t in forest.get_children():
  if tree==null and t.get_meta("species")=="birch" and t.position.length()<30:tree=t
 if tree==null:tree=forest.get_child(0)
 view.outdoor_view.set_wind(0.)
 var sun=view.lighting.sun
 var mode=sun.directional_shadow_mode
 var fit=view.combat_camera.shadow_fit
 if not fit.initialized:fit.prepare(view.outdoor_view)
 var screen=view.get_viewport().get_texture()
 for trial in ["old","detail","fixed"]:
  sun.directional_shadow_mode=mode if trial=="fixed" else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
  for mesh in tree.find_children("*","MeshInstance3D",true,false):
   mesh.lod_bias=1. if trial=="old" else 128.
  for zoom in [17,37]:
   cam.size=zoom
   for row in [50,88]:
    cam.position=tree.position+Vector3(0,30,32)
    cam.look_at(tree.position)
    var pos=Vector2(.5,row*.01)*view.get_viewport().get_visible_rect().size
    var ray=cam.project_ray_origin(pos)
    cam.position+=tree.position-Plane(Vector3.UP,tree.position.y).intersects_ray(ray,cam.project_ray_normal(pos))
    fit.update(cam)
    for i in 9:await frame()
    var shot=screen.get_image()
    shot.save_png("user://pan-%s-%d-%d.png"%[trial,zoom,row])
 print("PAN TEST ",tree.get_meta("species")," mode ",mode)
 get_tree().root.get_node("EvaluationShutdown").shutdown()
