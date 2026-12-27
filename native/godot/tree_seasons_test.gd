extends SceneTree
func _initialize() -> void:call_deferred("run")
func run() -> void:
 var outdoor=preload("res://outdoor_view.gd").new();root.add_child(outdoor)
 outdoor.map_data=preload("res://outdoor_field.gd").load_field()
 var blocked=outdoor.map_data.blocked.duplicate()
 var baseline:Array=[]
 var counts:Array=[]
 for cycle in 3:
  for season in ["Summer","Fall","Winter"]:
   assert(outdoor.set_season(season))
   var trees=outdoor.get_node("Trees")
   assert(trees.get_child_count()==outdoor.map_data.trees.size())
   var transforms:Array=[]
   var cutouts:=0
   for tree in trees.get_children():
    transforms.append(tree.transform)
    for mesh in tree.find_children("*","MeshInstance3D",true,false):
     if mesh.name=="OutlineCover":continue
     for surface in mesh.mesh.get_surface_count():
      var original=mesh.mesh.surface_get_material(surface)
      if original is StandardMaterial3D and original.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
       cutouts+=1
       var material=mesh.get_surface_override_material(surface)
       if original.resource_name.begins_with("TreeGen leaf"):
        assert(material is StandardMaterial3D and material.albedo_texture==original.albedo_texture)
        continue
       assert(material is ShaderMaterial)
       assert(is_equal_approx(material.get_shader_parameter("alpha_cutoff"),original.alpha_scissor_threshold))
       assert(material.get_shader_parameter("albedo_tint")==original.albedo_color)
       assert(material.get_shader_parameter("normal_map")==original.normal_texture)
   assert(cutouts>0)
   if baseline.is_empty():baseline=transforms
   assert(transforms==baseline,"Season changed source placement/scale")
   assert(outdoor.map_data.blocked==blocked,"Season changed movement rules")
   var count=outdoor.tree_materials.materials.size()
   if cycle==0:counts.append(count)
   else:assert(count==counts[["Summer","Fall","Winter"].find(season)],"Season cache grew")
   assert(outdoor.get_child_count()==2 and outdoor.get_node("CoanGround").get_child_count()==3)
   await process_frame
 assert(not outdoor.set_season("Invalid"))
 outdoor.queue_free();await process_frame
 print("TREE_SEASONS_GATE_PASS: outdoor forest, half density, nine switches, identical transforms/navigation, winter alpha cutouts, bounded material caches")
 quit()
