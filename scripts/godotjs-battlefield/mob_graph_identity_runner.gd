extends Node
var failed:=false
func check(ok:bool,message:String):
 if not ok:failed=true;push_error("GRAPH_IDENTITY_FAIL "+message)
func same(a,b)->bool:return JSON.parse_string(JSON.stringify(a))==JSON.parse_string(JSON.stringify(b))
func _ready():call_deferred("run")
func run():
 var timer:=Timer.new();timer.wait_time=180;timer.one_shot=true;add_child(timer);timer.timeout.connect(func():push_error("GRAPH_IDENTITY_TIMEOUT");get_node("/root/EvaluationShutdown").shutdown());timer.start()
 var e=load("res://mob_graph_editor.gd").new();add_child(e)
 while e.client.busy:await get_tree().process_frame
 e.client.library=ProjectSettings.globalize_path("user://graph-identity-test-"+str(Time.get_ticks_usec()));e.layout_path=e.client.library+"-layout.json";e.positions={}
 for mob in ["orc-warrior","wood-elf-archer"]:
  await e.open_project(mob)
  check(not e.nodes.has("group_0") and not e.nodes.has("group_1"),"root replaces redundant identity/model nodes")
  check(not e.nodes.has("extensions"),"internal step/version are hidden")
  var original:Dictionary=e.document.duplicate(true);var fits:Dictionary=e.fits.duplicate(true);var actor_id:int=e.actor.get_instance_id()
  e.select_node("mob");e.find_node(e.document.name)
  await get_tree().process_frame
  var card=e.graph.get_node("mob")
  check(card.get_child_count()==1 and card.get_child(0) is GridContainer,"compact inline form without Expand/Properties")
  check(e.identity_tools.fields.size()>=15,"all Identity controls present")
  check(same(original,e.document),"view preserves saved data "+mob)
  var input:LineEdit=e.identity_tools.fields.name
  input.grab_focus();input.caret_column=input.text.length()
  for letter in " QA":
   var event:=InputEventKey.new();event.pressed=true;event.unicode=letter.unicode_at(0);get_viewport().push_input(event,true)
   await get_tree().create_timer(.25).timeout
  check(e.document.name==original.name+" QA","real keyboard edit reaches document")
  check(is_instance_valid(input) and input.has_focus() and input.caret_column==input.text.length(),"debounce preserves input focus and caret")
  var pick:OptionButton=e.identity_tools.fields.gender;var next:=(pick.selected+1)%pick.item_count;pick.select(next);pick.item_selected.emit(next)
  check(e.document.gender==pick.get_item_metadata(next),"inline gender edit")
  pick=e.identity_tools.fields.templateType;next=(pick.selected+1)%pick.item_count;pick.select(next);pick.item_selected.emit(next)
  check(e.document.templateType==pick.get_item_metadata(next),"inline type edit")
  e.identity_tools.fields.moraleOverride.button_pressed=true;e.identity_tools.fields.morale.value=17
  check(e.document.moraleOverride==17 and e.document.stats.morale==17,"override uses original morale rule")
  pick=e.identity_tools.fields.raceId
  for i in pick.item_count:
   if pick.get_item_metadata(i)=="elf":pick.select(i);pick.item_selected.emit(i);break
  check(e.document.raceId=="elf" and e.document.moraleOverride==null and e.document.stats.morale==13 and not e.identity_tools.fields.morale.editable,"race resets override and inherits original default")
  e.undo_edit(false);check(e.document.moraleOverride==17 and e.document.stats.morale==17,"race transaction undo")
  e.undo_edit(true);check(e.document.stats.morale==13,"race transaction redo")
  e.set_fields_editable(false);check(not e.identity_tools.fields.name.editable and e.identity_tools.fields.raceId.disabled,"inline controls locked during operations")
  e.set_fields_editable(true);check(not e.identity_tools.fields.morale.editable,"inherited morale remains read only")
  e.identity_tools.fields.feet.value=7
  check(abs(e.document.height-(7*12+e.identity_tools.fields.inches.value)*.0254)<.0001,"imperial height stores original metres")
  e.identity_tools.fields.brightness.value=115
  check(is_equal_approx(e.document.modelAppearance.brightness,1.15),"appearance percentage conversion")
  # Full undo returns every field, including incidental species changes, exactly.
  while not e.undo_stack.is_empty():e.undo_edit(false)
  check(same(original,e.document),"complete undo preserves original saved MOB "+mob)
  e.identity_tools.fields.name.text=original.name+" Inline QA";e.identity_tools.fields.name.text_changed.emit(e.identity_tools.fields.name.text)
  e.find_node(e.document.name);await get_tree().process_frame
  card=e.graph.get_node("mob")
  var initial:Vector2=card.position_offset;var point:Vector2=card.global_position+Vector2(50,14)
  var down:=InputEventMouseButton.new();down.position=point;down.button_index=MOUSE_BUTTON_LEFT;down.button_mask=MOUSE_BUTTON_MASK_LEFT;down.pressed=true;get_viewport().push_input(down,true)
  await get_tree().process_frame
  var move:=InputEventMouseMotion.new();move.position=point+Vector2(-40,25);move.relative=Vector2(-40,25);move.button_mask=MOUSE_BUTTON_MASK_LEFT;get_viewport().push_input(move,true)
  await get_tree().process_frame
  down.position=move.position;down.pressed=false;down.button_mask=0;get_viewport().push_input(down,true)
  await get_tree().process_frame
  check(card.position_offset.distance_to(initial)>20,"inline node remains draggable by header")
  var moved:Vector2=card.position_offset;e.store_positions();e.render_graph()
  check(e.graph.get_node("mob").position_offset==moved,"node position survives rebuild")
  var expected:Dictionary=e.document.duplicate(true)
  check(e.actor.get_instance_id()==actor_id,"inline edits retain preview actor")
  await e.save_project();check(not e.dirty,"save succeeds")
  await e.open_project(mob);check(same(expected,e.document) and same(fits,e.fits),"save/reopen preserves complete document and equipment fits")
  e.find_node(e.document.name);await RenderingServer.frame_post_draw
  get_viewport().get_texture().get_image().save_png("user://graph-identity-"+mob+".png")
  var before_replace:Dictionary=e.document.duplicate(true)
  e.identity_tools.confirm_model({"op":"repository-model","modelId":e.catalogs.models[0].id})
  for child in e.identity_tools.get_children():
   if child is ConfirmationDialog:child.canceled.emit();break
  check(same(before_replace,e.document),"cancel model replacement leaves draft untouched")
  var target:String=""
  for item in e.catalogs.models:
   if str(item.label).contains("Elf" if mob=="orc-warrior" else "Orc Warrior"):target=item.id;break
  await e.identity_tools.replace_model({"op":"repository-model","modelId":target})
  check(e.document.name==before_replace.name and same(e.document.stats,before_replace.stats),"model replacement keeps identity and stats")
  check(e.document.assignments.is_empty() and e.actor.get_instance_id()!=actor_id,"model replacement resets original rig bindings and builds preview")
  print("GRAPH_IDENTITY_FIXTURE ",mob)
 print("GRAPH_IDENTITY_RESULT ","FAIL" if failed else "PASS")
 e.free();get_node("/root/EvaluationShutdown").shutdown()
