extends SceneTree
func _initialize():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false;view.set_process_unhandled_input(false)
 var outdoor=view.outdoor_view;var trees=outdoor.get_node("Trees");var blocked=outdoor.map_data.blocked.duplicate(true)
 var picker=app.find_children("GrassConstruction","OptionButton",true,false)[0];assert(picker.item_count==8)
 DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 var rows:Array=[]
 for mode in [1,2,3,4,5,0]:
  picker.select(mode);picker.item_selected.emit(mode)
  assert(outdoor.grass_construction==mode and outdoor.ground_profile==0)
  assert(outdoor.get_node("Trees")==trees and outdoor.map_data.blocked==blocked)
  var grass=outdoor.get_node("Grass")
  if mode==0:
   var total:=0
   for chunk in grass.get_children():total+=chunk.multimesh.instance_count
   assert(total==outdoor.map_data.grass_count)
  var identity=grass.get_instance_id()
  var height_control=app.find_children("GrassHeight","HSlider",true,false)[0]
  for percent in [25,200,100]:
   height_control.value=percent
   assert(is_equal_approx(outdoor.grass_height,percent/100.0))
   assert(outdoor.get_node("Grass").get_instance_id()==identity,"Height rebuilt grass")
   for child in grass.get_children():
    if not child is GeometryInstance3D:continue
    var mat=child.material_override
    if mat==null and child is MultiMeshInstance3D:mat=child.multimesh.mesh.surface_get_material(0)
    if mat is ShaderMaterial:assert(is_equal_approx(mat.get_shader_parameter("grass_height"),percent/100.0))
  for zoom in [8.0,50.0]:
   view.camera.size=zoom
   for i in 20:await process_frame
   var times:Array[float]=[];var last:=Time.get_ticks_usec()
   for i in 45:
    await process_frame
    await RenderingServer.frame_post_draw
    var now:=Time.get_ticks_usec();times.append((now-last)/1000.0);last=now
   times.sort();rows.append({"mode":mode,"zoom":zoom,"median_ms":times[22],"p95_ms":times[42],"setup_ms":grass.setup_ms if mode>0 else 0,"triangles":grass.triangle_total if mode>0 else 14427440,"video_bytes":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)})
   if zoom==8:root.get_texture().get_image().save_png('res://../../.local/g064-'+str(mode)+'.png')
 assert(not outdoor.set_grass_construction(8))
 app.show_setup();await process_frame
 var f:=FileAccess.open('res://../../.local/g064-results.json',FileAccess.WRITE);f.store_string(JSON.stringify(rows,'  '));f.close()
 print('GRASS_CONSTRUCTIONS_PASS ',JSON.stringify(rows));quit()
