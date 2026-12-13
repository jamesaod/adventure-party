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
 var recipe=e.map_data();var revision=e.build_revision;var identity=e.get_instance_id()
 var package=preload("res://world_maps/bake.gd").build(e)
 check(not package.has("error"),"bake succeeds "+str(package.get("error","")))
 if package.has("error"):finish();return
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
 await get_tree().create_timer(1).timeout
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
