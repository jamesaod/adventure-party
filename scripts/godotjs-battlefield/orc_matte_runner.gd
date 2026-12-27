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
 var center=actor.position+Vector3.UP*.45
 cam.size=2.2
 cam.position=center+Vector3(0,14,12)
 cam.look_at(center)
 actor.process_mode=Node.PROCESS_MODE_DISABLED
 var tone=actor.definition.get("modelAppearance",{})
 print("TONE ",tone)
 var surfaces=[]
 for mesh in actor.model.find_children("*","MeshInstance3D",true,false):
  for i in mesh.mesh.get_surface_count():
   var mat=mesh.get_active_material(i)
   print("ACTIVE ",mesh.name," ",mat," ",mat.get_meta_list())
   if mat is ShaderMaterial:print("PARAMS ",mat.get_shader_parameter("roughness_value")," ",mat.get_shader_parameter("specular_value"))
   var source=mat.get_meta("workshop_source",mat)
   if source.has_meta("matte_original"):
    print("MATTE ",source.roughness," ",source.metallic_specular)
    surfaces.append([mesh,i,source.get_meta("matte_original")])
 if surfaces.is_empty():push_error("No matte material on "+prefix)
 for version in ["matte","original"]:
  if version=="original":
   for part in surfaces:part[0].set_surface_override_material(part[1],part[2])
   preload("res://workshop_appearance.gd").apply(actor.model,tone)
  await settle()
  view.get_viewport().get_texture().get_image().save_png("user://"+("elf-" if elf else "orc-")+version+".png")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
