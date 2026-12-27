extends Node
var failures=[]
func check(value,message):
 if not value:failures.append(message);push_error(message)
func _ready():call_deferred("run")
func idle(e):
 var deadline=Time.get_ticks_msec()+120000
 while e.applied_revision<1 or e.build_requested or e.build_thread or not e.pending.is_empty() or e.streams.busy or e.trails.busy:
  if Time.get_ticks_msec()>deadline:check(false,"editor generation timeout");return
  await get_tree().process_frame
func run():
 var app=load("res://app.tscn").instantiate();add_child(app)
 var menu_button:Button
 for item in app.screen.find_children("*","Button",true,false):
  if item.text=="Map Editor":menu_button=item;break
 check(menu_button!=null,"main menu exposes Map Editor")
 if menu_button==null:finish();return
 menu_button.pressed.emit()
 check(app.screen_id=="map-editor","main menu button opens editor")
 var e=app.map_editor_view;await idle(e)
 check(e.editor_sections.size()==4,"four editor tabs")
 e.show_editor_section(3);check(e.stream_controls.is_visible_in_tree(),"water controls visible without placement")
 e.set_tool(6);check(e.editor_sections[3].visible,"stream tool opens water tab")
 e.set_tool(0)
 e.streams.add_point(Vector2i(-5,3));e.streams.add_point(Vector2i(0,3));e.streams.add_point(Vector2i(3,3))
 check(preload("res://world_maps/bake.gd").build(e).has("error"),"unfinished draft rejected")
 e.streams.finish();await idle(e)
 e.trails.add_point(Vector2i(0,0));e.trails.add_point(Vector2i(5,0));e.trails.finish();await idle(e)
 check(not e.streams.recipe.is_empty(),"stream placed")
 check(e.trails.paths.size()==1,"trail placed")
 e.vegetation.asset.select(5);e.vegetation.place_at(e.gen.center(Vector2i(2,2)))
 var stack=e.stack
 check(e.material.get_shader_parameter("single_ground_material")==true,"base isolated")
 for id in stack.Library.ITEMS:
  e.set_texture_style(stack.Library.ITEMS[id].style)
  check(e.material.get_shader_parameter("combat_grass_texture")==stack.Library.get_map(id,"albedo"),"base "+id)
 e.set_texture_style(6)
 stack.add("mud")
 stack.value_changed(2,"placement");stack.generate(0)
 check(stack.masks[0].get_pixel(2,2).r==1.,"fill")
 stack.value_changed(1,"placement");stack.stamp(Vector3.ZERO,true)
 check(stack.masks[0].get_pixel(512,512).r==0. and stack.masks[0].get_pixel(530,512).r==1.,"hex isolation")
 stack.change("Delete")
 e.undo();await idle(e);check(stack.layers.size()==1,"undo layer deletion")
 e.redo();await idle(e);check(stack.layers.is_empty(),"redo layer deletion")
 stack.add("clover")
 for mode in [4,5,6]:
  stack.value_changed(mode,"placement");stack.generate(0)
 var import_path="user://terrain-mask-test.png"
 var mask_image=Image.create(32,32,false,Image.FORMAT_R8);mask_image.fill(Color.WHITE);mask_image.save_png(import_path)
 stack.value_changed(8,"placement");stack.import_mask(ProjectSettings.globalize_path(import_path))
 check(stack.masks[0].get_pixel(512,512).r==1.,"imported mask")
 for blend in 5:
  stack.value_changed(blend,"blend")
  await RenderingServer.frame_post_draw
  check(e.material.get_shader_parameter("terrain_rules")[0].z==blend,"blend selector")
 stack.change("Delete")
 stack.add("dry");stack.value_changed(3,"placement");stack.generate(0)
 check(stack.masks[0].get_used_rect().has_area(),"noise mask populated")
 stack.add("worn");stack.stamp(Vector3.ZERO,false)
 check(stack.last_pages>0 and stack.last_pages<=4,"brush updates local tiles")
 check(stack.masks[1].get_pixel(512,512).r>0.,"brush coverage")
 stack.change("Down");check(stack.layers[0].id=="worn","reordered")
 stack.change("Show");check(e.material.get_shader_parameter("terrain_count")==1,"hidden layer skipped")
 stack.change("Show");stack.change("Duplicate");stack.change("Lock");stack.change("Delete")
 check(stack.layers.size()==3,"lock prevents delete")
 stack.change("Lock");stack.change("Delete")
 var state=JSON.parse_string(JSON.stringify(stack.data()))
 check(stack.valid(state),"valid layer round trip")
 stack.restore(state)
 check(stack.masks[0].get_pixel(512,512).r>0.,"restored painted pixels")
 stack.add("trail");stack.value_changed(7,"placement")
 check(stack.masks.back().get_used_rect().has_area(),"path mask")
 if DisplayServer.get_name()!="headless":
  e.show_editor_section(1);await RenderingServer.frame_post_draw
  get_viewport().get_texture().get_image().save_png("user://terrain-layers-editor.png")
 print("LAYER_TEST active ",e.material.get_shader_parameter("terrain_count"))
 var recipe=e.map_data();var revision=e.build_revision;var identity=e.get_instance_id()
 var package=preload("res://world_maps/bake.gd").build(e)
 check(not package.has("error"),"bake succeeds "+str(package.get("error","")))
 if package.has("error"):finish();return
 var scene=ResourceLoader.load(package.scene,"",ResourceLoader.CACHE_MODE_IGNORE).instantiate()
 var found=false
 for mesh in scene.find_children("*","MeshInstance3D",true,false):
  var mat=mesh.material_override
  if mat is ShaderMaterial and mat.get_shader_parameter("terrain_count")==3:
   var tiles=mat.get_shader_parameter("terrain_masks")
   check(tiles!=null and tiles.get_layers()==192,"baked pages")
   if tiles:check(tiles.get_layer_data(36).get_pixel(1,1).r>0.,"baked brush sample")
   found=true;break
 check(found,"baked layer material")
 scene.free()
 var repeated=preload("res://world_maps/bake.gd").build(e)
 check(repeated.get("cached",false),"identical map uses cached bake")
 check(e.build_revision==revision,"baking does not regenerate terrain")
 print("MAP_TEST enter combat")
 app.test_authored_map(package)
 var deadline=Time.get_ticks_msec()+120000
 while not app.preview.ready_for_test:
  if Time.get_ticks_msec()>deadline:check(false,"combat startup timeout");finish();return
  await get_tree().process_frame
 print("MAP_TEST combat ready")
 check(app.preview.controller.field.id=="authored-field","combat uses authored field")
 check(is_instance_valid(app.preview.authored_view),"combat loaded baked world")
 check(app.preview.authored_view.recipe==recipe,"combat uses exact recipe")
 check(app.preview.authored_view.get_node("Vegetation").get_child_count()==1,"combat shows placed tree")
 check(app.preview.authored_view.has_node("StreamWater"),"baked water present")
 check(app.preview.authored_view.has_node("StreamBed"),"baked stream bed present")
 check(app.preview.controller.state.units.size()==4,"existing combat roster deployed")
 check(e.get_parent()==null,"editor detached during combat")
 # Exclude loading and shader compilation from the steady-state measurement.
 for i in 60:await get_tree().process_frame
 var samples=[]
 for i in 120:
  var started=Time.get_ticks_usec()
  await get_tree().process_frame
  samples.append((Time.get_ticks_usec()-started)/1000.)
 samples.sort()
 print("AUTHORED_COMBAT_FRAME_MS median=",samples[60]," p95=",samples[114])
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("user://integrated-map-combat.png")
 print("MAP_TEST returning")
 app.return_from_map_test();await get_tree().process_frame
 check(app.map_editor_view.get_instance_id()==identity,"same editor instance restored")
 check(e.map_data()==recipe,"unsaved recipe preserved")
 check(e.build_revision==revision,"return does not rebuild terrain")
 print("MAP_TEST remove tree")
 e.vegetation.select_index(0);e.vegetation.remove_selected();check(e.vegetation.records.is_empty(),"editing still works after return")
 print("MAP_TEST undo tree")
 e.undo();check(e.vegetation.records.size()==1,"undo still works after return")
 await idle(e)
 var changed=preload("res://world_maps/bake.gd").build(e)
 check(changed.get("stamp", "")==package.stamp,"undo restores bake identity")
 app.show_title();await get_tree().process_frame;check(app.screen_id=="title","main menu route")
 app.show_map_editor();check(e.map_data()==recipe,"menu/editor round trip preserves document")
 e.queue_all()
 while e.build_requested:await get_tree().process_frame
 app.show_title();await get_tree().process_frame;app.show_map_editor();await idle(e)
 check(e.applied_revision==e.build_revision,"generation resumes after leaving editor")
 e.streams.request(e.streams.recipe)
 app.show_title();await get_tree().process_frame;app.show_map_editor();await idle(e)
 check(not e.streams.busy and e.streams.water.mesh!=null,"stream work resumes after leaving editor")
 e.show_editor_section(3)
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("user://integrated-map-editor.png")
 finish()
func finish():
 print("INTEGRATED_MAP_TEST ","PASS" if failures.is_empty() else failures)
 if failures.is_empty():get_node("/root/EvaluationShutdown").shutdown()
 else:get_tree().quit(1)
