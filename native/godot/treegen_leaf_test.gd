extends SceneTree
func _initialize():call_deferred("run")
func run():
 root.msaa_3d=Viewport.MSAA_4X
 var world:=Node3D.new();root.add_child(world)
 var daylight=preload("res://daylight.gd").new();world.add_child(daylight)
 var helper=preload("res://tree_materials.gd").new()
 var first:Node3D
 for i in 5:
  var tree=load(preload("res://treegen_forest.gd").asset_path(i)).instantiate();world.add_child(tree);tree.scale=Vector3.ONE*preload("res://treegen_forest.gd").WORLD_SCALE;tree.position.x=i*10
  if i==0:first=tree
  var leaves:=0
  for m in tree.find_children("*","MeshInstance3D",true,false):
   helper.prepare(m,"norway-maple")
   if m.name=='OutlineCover':continue
   for s in m.mesh.get_surface_count():
    var original=m.mesh.surface_get_material(s)
    if original.resource_name.begins_with('TreeGen leaf'):
     leaves+=1
     var leaf=m.get_surface_override_material(s)
     assert(leaf is StandardMaterial3D)
     assert(leaf.albedo_texture==original.albedo_texture and leaf.normal_texture==original.normal_texture)
     assert(leaf.backlight_enabled and leaf.backlight_texture==original.albedo_texture)
     assert(leaf.normal_enabled and leaf.cull_mode==BaseMaterial3D.CULL_DISABLED)
     assert(leaf.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR)
     assert(leaf.alpha_antialiasing_mode==BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE)
     assert(is_equal_approx(leaf.metallic_specular,0.3))
  assert(leaves>0)
 var camera:=Camera3D.new();world.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.cull_mask &= ~preload("res://unit_outlines.gd").COVER_LAYER;camera.size=7;camera.far=100;camera.position=Vector3(7,9,12);camera.look_at(Vector3(0,3,0));camera.current=true
 for hour in [5.5,11.0]:
  daylight.set_conditions(hour,0.0)
  for i in 60:
   await process_frame
   if DisplayServer.get_name()!='headless':await RenderingServer.frame_post_draw
  if DisplayServer.get_name()!='headless':root.get_texture().get_image().save_png(ProjectSettings.globalize_path('res://../../.local/treegen-audit/leaf-fixed-%s.png'%str(hour)))
 print('TREEGEN_LEAF_PASS: five variants, native two-sided normals, original texture/normal maps, alpha coverage, source specular, sunrise/noon renders');quit()
