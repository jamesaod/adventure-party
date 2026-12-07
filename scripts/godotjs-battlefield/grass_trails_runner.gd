extends Node
func _ready():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate();add_child(app);await get_tree().process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 var view=app.preview
 view.process_mode=Node.PROCESS_MODE_DISABLED
 for actor in view.actors:actor.hide()
 var actor=view.actors[0]
 var field=preload("res://outdoor_field.gd")
 var at:=Vector3(-7,0,0)
 actor.show();actor.death_placement.clear();actor.set_action("move")
 var mask=view.outdoor_view.grass_contacts
 for i in 70:
  actor.position=Vector3(at.x+float(i)*.045,0,at.z)
  actor.position.y=field.elevation(actor.position.x,actor.position.z)
  actor.clock+=.05;actor.sample()
  mask.update_actors([actor])
 actor.hide();mask.update_actors([])
 view.camera.size=5.;view.camera.position=at+Vector3(1.5,6,5);view.camera.look_at(at+Vector3(1.5,0,0))
 for i in 8:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 view.camera.get_viewport().get_texture().get_image().save_png("user://grass-trails.png")
 if mask.tiles.is_empty():push_error("No persistent grass history");get_tree().quit(1);return
 # Compile all modified grass shader variants in a visible test mesh.
 for shader_name in ["grass_construction_card","grass_construction_blade","grass_construction_shell","fresh_grass","restored_cover"]:
  var test_mesh:=MeshInstance3D.new();test_mesh.mesh=PlaneMesh.new()
  var mat:=ShaderMaterial.new();mat.shader=load("res://"+shader_name+".gdshader")
  mat.set_shader_parameter("unit_clearance",mask.texture)
  test_mesh.material_override=mat;test_mesh.position=at+Vector3(1.5,.2,0);view.add_child(test_mesh)
  for i in 2:await get_tree().process_frame
  await RenderingServer.frame_post_draw
  test_mesh.queue_free()
 print("GRASS_TRAILS_RENDER_PASS tiles=",mask.tiles.size())
 app.show_setup();await get_tree().process_frame
 get_tree().root.get_node("EvaluationShutdown").shutdown()
