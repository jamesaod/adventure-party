extends SceneTree
func _initialize():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false;view.set_process_unhandled_input(false)
 var outdoor=view.outdoor_view;var baseline:Array=[];var blocked=outdoor.map_data.blocked.duplicate(true)
 for season in ['Summer','Fall','Winter','Summer','Fall','Winter']:
  var picker=app.find_children("TreeSeason","OptionButton",true,false)[0]
  var index=["Summer","Fall","Winter"].find(season)
  picker.select(index);picker.item_selected.emit(index)
  assert(outdoor.season==season and view.lighting.season==season)
  var trees=outdoor.get_node('Trees');assert(trees.get_child_count()==40)
  var transforms:Array=[];var leaves:=0
  for tree in trees.get_children():
   transforms.append(tree.transform)
   var path:String=tree.get_meta('tree_asset');assert(path.contains('/'+season.to_lower()+'/') or season=='Summer')
   for mesh in tree.find_children('*','MeshInstance3D',true,false):
    if mesh.name=='OutlineCover':continue
    for i in mesh.mesh.get_surface_count():
     var mat=mesh.get_active_material(i)
     if mat is StandardMaterial3D and mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
      leaves+=1;assert(mat.normal_enabled)
      if season=='Fall':assert(mat.albedo_texture.resource_path.contains('/fall/'))
  assert(leaves==0 if season=='Winter' else leaves==40)
  if baseline.is_empty():baseline=transforms
  assert(transforms==baseline and outdoor.map_data.blocked==blocked)
  for i in 12:
   await process_frame
   if DisplayServer.get_name()!='headless':await RenderingServer.frame_post_draw
  if DisplayServer.get_name()!='headless':root.get_texture().get_image().save_png(ProjectSettings.globalize_path('res://../../.local/treegen-audit/season-'+season+'.png'))
 app.show_setup();await process_frame
 print('TREEGEN_SEASONS_PASS: six switches, 40 trees, foliage present in summer/fall and absent in winter, unchanged transforms/navigation, teardown');quit()

