extends Node
var failed:=false
func check(ok:bool,message:String):
 if not ok:failed=true;push_error("MOB_GRAPH_FAIL "+message)
func _ready():call_deferred("run")
func run():
 var timeout:=Timer.new();timeout.wait_time=240;timeout.one_shot=true;add_child(timeout);timeout.timeout.connect(func():push_error("MOB_GRAPH_TIMEOUT");get_node("/root/EvaluationShutdown").shutdown());timeout.start()
 var editor=load("res://mob_graph_editor.gd").new();add_child(editor)
 while editor.client.busy:await get_tree().process_frame
 editor.client.library=ProjectSettings.globalize_path("user://standalone-graph-test-"+str(Time.get_ticks_usec()))
 editor.layout_path=editor.client.library+"-layout.json";editor.positions={}
 for mob in ["wood-elf-archer","orc-warrior"]:
  await editor.open_project(mob)
  check(not editor.document.is_empty(),"open "+mob)
  var original:Dictionary=editor.document.duplicate(true)
  var actor_id:int=editor.actor.get_instance_id()
  check(editor.find_children("*","TabContainer",true,false).is_empty(),"standalone graph, no Workshop tabs")
  check(editor.nodes.size()>=8,"configuration root nodes")
  for i in editor.GROUPS.size():editor.toggle_node("group_"+str(i))
  check(editor.document==original,"expansion does not edit authored data")
  editor.reveal(["stats"])
  var key:String=JSON.stringify(["stats","str"])
  var old:float=editor.document.stats.str
  editor.characteristics_tools.fields.str.value=old+1
  check(editor.document.stats.str==old+1,"dedicated inspector edit")
  editor.undo_edit(false);check(editor.document.stats.str==old,"undo property")
  editor.undo_edit(true);check(editor.document.stats.str==old+1,"redo property")
  editor.undo_edit(false)
  editor.add_record(3);check(editor.document.creature.spells.size()==original.creature.spells.size()+1,"add spell node")
  editor.undo_edit(false)
  editor.reveal(["assignments","move",0])
  var source_index:=0
  if editor.document.clips[0].id==editor.document.assignments.move[0].clipId:source_index=1
  editor.visible_clips[editor.document.clips[source_index].id]=true;editor.render_graph()
  editor.connect_nodes("clip_"+str(source_index),0,editor.node_id(["assignments","move",0]),0)
  check(editor.document.assignments.move[0].clipId==editor.document.clips[source_index].id,"typed animation connection")
  editor.undo_edit(false);check(editor.document==original,"complete edit roundtrip")
  check(editor.actor.get_instance_id()==actor_id,"graph operations retain preview actor")
  editor.expanded.clear();editor.visible_clips.clear();editor.render_graph()
  editor.graph.zoom=1;editor.graph.scroll_offset=Vector2.ZERO
  var dragged:GraphNode=editor.graph.get_node("mob");dragged.position_offset=Vector2(100,100)
  await get_tree().process_frame;await get_tree().process_frame
  var point:Vector2=dragged.global_position+Vector2(50,14)
  print("MOB_GRAPH_INPUT_TRANSFORM ",get_viewport().get_screen_transform()," viewport=",get_viewport().get_visible_rect())
  var down:=InputEventMouseButton.new();down.position=point;down.global_position=point;down.button_index=MOUSE_BUTTON_LEFT;down.button_mask=MOUSE_BUTTON_MASK_LEFT;down.pressed=true;get_viewport().push_input(down,true)
  await get_tree().process_frame
  var move:=InputEventMouseMotion.new();move.position=point+Vector2(80,40);move.global_position=move.position;move.relative=Vector2(80,40);move.button_mask=MOUSE_BUTTON_MASK_LEFT;get_viewport().push_input(move,true)
  await get_tree().process_frame
  var up:=InputEventMouseButton.new();up.position=move.position;up.global_position=up.position;up.button_index=MOUSE_BUTTON_LEFT;up.pressed=false;get_viewport().push_input(up,true)
  await get_tree().process_frame
  check(dragged.position_offset.distance_to(Vector2(100,100))>40,"pointer drag moves node")
  check(editor.selected.get("identity",false),"pointer selects node inspector")
  var pan_start:Vector2=editor.graph.scroll_offset
  var pan_point:Vector2=editor.graph.global_position+Vector2(50,250)
  var middle:=InputEventMouseButton.new();middle.position=pan_point;middle.global_position=pan_point;middle.button_index=MOUSE_BUTTON_MIDDLE;middle.button_mask=MOUSE_BUTTON_MASK_MIDDLE;middle.pressed=true;get_viewport().push_input(middle,true)
  await get_tree().process_frame
  var pan:=InputEventMouseMotion.new();pan.position=pan_point+Vector2(50,30);pan.global_position=pan.position;pan.relative=Vector2(50,30);pan.button_mask=MOUSE_BUTTON_MASK_MIDDLE;get_viewport().push_input(pan,true)
  await get_tree().process_frame
  middle.pressed=false;middle.button_mask=0;middle.position=pan.position;get_viewport().push_input(middle,true)
  await get_tree().process_frame
  check(editor.graph.scroll_offset.distance_to(pan_start)>20,"middle-drag pans canvas")
  var previous_zoom:float=editor.graph.zoom
  var wheel:=InputEventMouseButton.new();wheel.position=pan_point;wheel.global_position=pan_point;wheel.button_index=MOUSE_BUTTON_WHEEL_UP;wheel.pressed=true;get_viewport().push_input(wheel,true)
  await get_tree().process_frame
  check(not is_equal_approx(editor.graph.zoom,previous_zoom),"wheel zooms canvas")
  var node:GraphNode=editor.graph.get_node("mob");node.position_offset=Vector2(215,375);editor.store_positions();editor.render_graph()
  check(editor.graph.get_node("mob").position_offset==Vector2(215,375),"dragged layout persists")
  check(FileAccess.file_exists(editor.layout_path),"layout stored separately")
  editor.play_assignment(editor.document.assignments.move[0]);await get_tree().create_timer(.15).timeout
  check(editor.clock>0.05,"live animation")
  await editor.save_project()
  var saved:Dictionary=editor.document.duplicate(true)
  var result:Dictionary=await editor.request({"op":"open","id":mob})
  check(result.pack.draft==saved,"saved draft reopen")
  var archive:String=editor.client.library.path_join(mob+".zip")
  await editor.archive_operation("export",archive)
  check(FileAccess.file_exists(archive),"ZIP export")
  var library:String=editor.client.library;editor.client.library=library+"-import"
  var imported:Dictionary=await editor.request({"op":"import","id":mob,"file":archive})
  check(imported.pack.draft==saved,"ZIP draft roundtrip")
  check(imported.pack.model.sha256==result.pack.model.sha256,"model hash preserved")
  editor.client.library=library
  if mob=="wood-elf-archer":
   var catalog:Dictionary=await editor.request({"op":"animation-catalog"})
   var source_key:=""
   for entry in catalog.get("kevin",[]):
    if entry.name=="IdleWounded01":source_key=entry.sourceKey;break
   check(not source_key.is_empty(),"Kevin source available")
   if not source_key.is_empty():
    var started:=Time.get_ticks_msec();await editor.import_library("kevin",source_key)
    print("MOB_GRAPH_LIBRARY_MS ",Time.get_ticks_msec()-started)
    check(editor.actor.get_instance_id()==actor_id,"incremental library import retains actor")
    check(editor.playing and editor.timeline.max_value>0.1,"imported animation plays")
  editor.expanded.clear();editor.render_graph();editor.fit_canvas.call_deferred()
  await get_tree().process_frame;await get_tree().process_frame;await RenderingServer.frame_post_draw
  get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("user://standalone-mob-graph-"+mob+".png"))
  print("MOB_GRAPH_FIXTURE ",mob)
 editor.dirty=false;editor.queue_free();await get_tree().process_frame;await get_tree().process_frame
 var app=load("res://app.tscn").instantiate();add_child(app)
 for i in 2:
  app.show_mob_graph();var graph_editor=app.screen.get_child(0)
  while graph_editor.client.busy:await get_tree().process_frame
  check(graph_editor.get_script().resource_path=="res://mob_graph_editor.gd","separate title route")
  graph_editor.leave();await get_tree().process_frame;await get_tree().process_frame
  check(app.screen_id=="title","returns to title")
 app.queue_free();await get_tree().process_frame
 print("MOB_GRAPH_FAIL" if failed else "MOB_GRAPH_PASS")
 get_node("/root/EvaluationShutdown").shutdown()
