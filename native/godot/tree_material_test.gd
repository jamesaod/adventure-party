extends SceneTree
func _initialize() -> void:call_deferred("run")
func run() -> void:
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false;view.set_process_unhandled_input(false)
 var outdoor=view.outdoor_view;var shared: Dictionary={};var leaf_count:=0
 for tree in outdoor.get_node("Trees").get_children():
  for mesh in tree.find_children("*","MeshInstance3D",true,false):
   if mesh.name=="OutlineCover":continue
   for surface in mesh.mesh.get_surface_count():
    var original: Material=mesh.mesh.surface_get_material(surface)
    var material: Material=mesh.get_active_material(surface)
    var key:=str(mesh.mesh.get_instance_id())+":"+str(surface)
    if shared.has(key):assert(shared[key]==material,"Identical tree surfaces have duplicated materials")
    shared[key]=material
    if material is ShaderMaterial:
     assert(material.get_shader_parameter("albedo_tint")==original.albedo_color)
     assert(material.get_shader_parameter("albedo_map")==original.albedo_texture)
     assert(is_equal_approx(material.get_shader_parameter("alpha_cutoff"),original.alpha_scissor_threshold))
     assert(is_equal_approx(material.get_shader_parameter("normal_strength"),original.normal_scale))
     assert(is_equal_approx(material.get_shader_parameter("roughness"),original.roughness))
     var colors: PackedColorArray=mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_COLOR]
     assert(not colors.is_empty())
     for color in colors:assert(color.r>=0 and color.r<=1)
     leaf_count+=1
    elif material is StandardMaterial3D:
     assert(material.albedo_color==original.albedo_color and material.albedo_texture==original.albedo_texture)
     assert(material.normal_texture==original.normal_texture and material.roughness==original.roughness)
     if original.resource_name.begins_with("TreeGen leaf"):
      assert(material.cull_mode==BaseMaterial3D.CULL_DISABLED and material.normal_enabled)
      assert(material.alpha_scissor_threshold==original.alpha_scissor_threshold)
      leaf_count+=1
 assert(leaf_count>=outdoor.get_node("Trees").get_child_count())
 var tree=outdoor.get_node("Trees").get_child(0)
 view.camera.size=11;view.camera.position=tree.position+Vector3(0,8,10);view.camera.look_at(tree.position+Vector3.UP*1.5)
 for i in 30:
  await process_frame
  if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
 if DisplayServer.get_name()!="headless":root.get_texture().get_image().save_png("user://g053-tree-close.png")
 app.show_setup();await process_frame;await process_frame
 # The fixture's local references intentionally retain its audit objects until return.
 print("TREE_MATERIAL_GATE_PASS: exported color/normal/roughness/cutoff fidelity, shared material identity, live close-up render; leaves ",leaf_count," materials ",shared.size())
 quit()

