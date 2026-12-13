extends Node
var upload_verified:=false
func upload_result(matches:bool):
 if not matches:push_error("Grass GPU bytes differ from CPU mask");get_tree().quit(1);return
 upload_verified=true
 print("GRASS_GPU_UPLOAD_BYTES_PASS")
func _ready():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate();add_child(app);await get_tree().process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 var view=app.preview
 while view.outdoor_view.snow_system.gpu_trial==null or not view.outdoor_view.snow_system.gpu_trial.ready or view.outdoor_view.snow_system.gpu_trial.busy:await get_tree().process_frame
 Engine.time_scale=0.0
 view.process_mode=Node.PROCESS_MODE_DISABLED
 var grass_material:ShaderMaterial=view.outdoor_view.get_node("Grass").get_child(0).multimesh.mesh.surface_get_material(0)
 var fixed_shader:=Shader.new();fixed_shader.code=FileAccess.get_file_as_string("res://outdoor_grass.gdshader").replace("TIME","8.0");grass_material.shader=fixed_shader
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
 var expected:PackedByteArray=mask.image.get_region(mask.texture_rect).get_data()
 var target:ImageTexture=mask.texture
 RenderingServer.call_on_render_thread(func():
  var actual:PackedByteArray=RenderingServer.get_rendering_device().texture_get_data(RenderingServer.texture_get_rd_texture(target.get_rid()),0)
  call_deferred("upload_result",actual==expected)
 )
 while not upload_verified:await get_tree().process_frame
 if mask.tiles.is_empty():push_error("No persistent grass history");get_tree().quit(1);return
 var cropped:Image=view.camera.get_viewport().get_texture().get_image()
 cropped.save_png("user://grass-contact-cropped.png")
 mask.texture.set_image(mask.image)
 RenderingServer.global_shader_parameter_set("grass_contact_region",Vector4(0,0,1,1))
 for i in 8:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var full:Image=view.camera.get_viewport().get_texture().get_image()
 full.save_png("user://grass-contact-full.png")
 cropped.convert(Image.FORMAT_RGBA8);full.convert(Image.FORMAT_RGBA8)
 var a:PackedByteArray=cropped.get_data();var b:PackedByteArray=full.get_data();var changed:=0;var total:=0
 for i in range(0,a.size(),4):
  var different:=false
  for c in 3:
   var d:=absi(int(a[i+c])-int(b[i+c]));total+=d;different=different or d>0
  if different:changed+=1
 print("GRASS_CROP_IMAGE_COMPARE ",JSON.stringify({"changed_percent":changed*100./(a.size()/4),"mean_channel_difference":float(total)/(a.size()/4*3),"upload_rect":str(mask.texture_rect)}))
 mask.texture.set_image(mask.image.get_region(mask.texture_rect));mask.set_upload_mapping()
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
