extends SceneTree
func _initialize():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var v=app.preview;v.ai.enabled=false
 var trees=v.outdoor_view.get_node("Trees");var index=-1
 for i in v.outdoor_view.map_data.trees.size():
  if v.outdoor_view.map_data.trees[i].species=="beech":index=i;break
 assert(index>=0)
 var original=trees.get_child(index);var candidate=load("res://foliage_review/revision02-verified.gltf").instantiate()
 trees.add_child(candidate);candidate.transform=original.transform;original.hide()
 var helper=preload("res://tree_materials.gd").new()
 for mesh in candidate.find_children("*","MeshInstance3D",true,false):helper.prepare(mesh,"beech")
 var target=candidate.global_position+Vector3(0,3,0)
 v.camera.size=15;v.camera.far=100
 for angle in [0.0,1.0472,2.0944]:
  v.camera.position=target+Vector3(sin(angle)*25,25,cos(angle)*25);v.camera.look_at(target)
  for i in 12:await process_frame;await RenderingServer.frame_post_draw
  v.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../../.local/beech-foliage-r02/battlefield-%s.png"%str(angle)))
 assert(candidate.transform==original.transform)
 print("BEECH_BATTLEFIELD_PASS: original placement/scale, production materials, three viewing angles")
 app.show_setup();await process_frame;await process_frame;quit()
