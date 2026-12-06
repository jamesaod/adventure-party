extends Node
var failed:=false
var recording_import:=false
var import_frames:Array=[]
func _process(delta:float):
 if recording_import:import_frames.append(delta*1000.0)
func check(ok:bool,message:String):
 if not ok:failed=true;push_error("GRAPH_BEHAVIOR_FAIL "+message)
func same(a,b):return JSON.parse_string(JSON.stringify(a))==JSON.parse_string(JSON.stringify(b))
func _ready():call_deferred("run")
func run():
 var timeout:=Timer.new();timeout.one_shot=true;timeout.wait_time=240;add_child(timeout);timeout.timeout.connect(func():push_error("GRAPH_BEHAVIOR_TIMEOUT");get_node("/root/EvaluationShutdown").shutdown());timeout.start()
 var e=load("res://mob_graph_editor.gd").new();add_child(e)
 while e.client.busy:await get_tree().process_frame
 e.client.library=ProjectSettings.globalize_path("user://graph-behavior-test-"+str(Time.get_ticks_usec()));e.layout_path=e.client.library+"-layout.json";e.positions={}
 if OS.get_cmdline_user_args().has("--only-grip"):
  for id in ["orc-warrior","wood-elf-archer"]:
   while e.client.busy:await get_tree().process_frame
   e.dirty=false
   await e.open_project(id);e.equipment_fitting.open();e.editing_tools.show_hand();e.playing=false
   check(e.mob_id==id,"grip test selected unit")
   for preset in [["shaft",[45,55,60,65,30]],["tight",[65,75,80,85,45]]]:
    var control:OptionButton=e.controls["Grip"]
    control.item_selected.emit(3 if preset[0]=="shaft" else 4)
    await get_tree().create_timer(.5).timeout
    while e.editing_tools.hand_client.busy or e.client.busy:await get_tree().process_frame
    await get_tree().process_frame
    check(e.editing_tools.hand_deltas.size()==15,"grip changes only fifteen finger joints")
    print("GRIP_DIAGNOSTIC ",id," ",e.document.equipment.primaryHandPose," ",e.editing_tools.hand_deltas.size())
    var hand:int=e.actor.skeleton.find_bone("CC_Base_R_Hand")
    e.camera_focus=e.actor.skeleton.global_transform*e.actor.skeleton.get_bone_global_pose(hand).origin;e.camera_zoom=.22;e.orbit=.3;e.elevation=.4;e.update_camera()
    await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_png("user://grip-"+id+"-"+preset[0]+".png")
   e.equipment_fitting.close()
  print("GRAPH_GRIP_RESULT ","FAIL" if failed else "PASS")
  e.free();get_node("/root/EvaluationShutdown").shutdown();return
 if OS.get_cmdline_user_args().has("--only-fitting"):
  await test_fitting(e)
  print("GRAPH_FITTING_RESULT ","FAIL" if failed else "PASS")
  while e.editing_tools.hand_client.busy:await get_tree().process_frame
  e.free();get_node("/root/EvaluationShutdown").shutdown();return
 if OS.get_cmdline_user_args().has("--only-flail"):
  await test_flail(e)
  print("GRAPH_FLAIL_RESULT ","FAIL" if failed else "PASS")
  e.free();get_node("/root/EvaluationShutdown").shutdown();return
 if OS.get_cmdline_user_args().has("--only-weapons"):
  await test_weapons(e)
  print("GRAPH_WEAPONS_RESULT ","FAIL" if failed else "PASS")
  e.free();get_node("/root/EvaluationShutdown").shutdown();return
 if OS.get_cmdline_user_args().has("--only-library"):
  await test_library(e)
  print("GRAPH_BEHAVIOR_RESULT ","FAIL" if failed else "PASS")
  e.free();get_node("/root/EvaluationShutdown").shutdown();return
 for mob in ["orc-warrior","wood-elf-archer"]:
  await e.open_project(mob)
  if not e.graph.has_node("group_6"):
   push_error("GRAPH_OPEN_FAILED "+e.status.text);get_node("/root/EvaluationShutdown").shutdown();return
  var original:Dictionary=e.document.duplicate(true);var fits:Dictionary=e.fits.duplicate(true);var actor_id:int=e.actor.get_instance_id();var b=e.behavior_tools
  var animations=e.animation_tools
  check(animations.weapon_ids.size()>=14,"weapon cards from original catalog")
  check(animations.grid.columns==3,"three initial columns")
  var animation_node:GraphNode=e.graph.get_node("group_2")
  animation_node.resize_request.emit(Vector2(1500,760));await get_tree().process_frame
  check(animations.grid.columns==4,"four columns when widened")
  animation_node.resize_request.emit(Vector2(1120,700));await get_tree().process_frame
  check(animations.grid.columns==3,"three columns when narrowed")
  for key in animations.slots:
   check(animations.slots[key].size()==e.document.assignments.get(key,[]).size(),"explicit assignments only: "+key)
  if animations.slots.get("one-handed-swing",[]).size()>0:
   animations.slots["one-handed-swing"][0].pressed.emit()
   check(e.playing and not e.action.is_empty(),"assigned card starts playback")
  check(same(original,e.document),"animation grid does not change saved assignments")
  e.find_node("Animations");e.graph.zoom=0.4
  e.graph.scroll_offset=animation_node.position_offset*e.graph.zoom-e.graph.size*0.5+animation_node.size*e.graph.zoom*0.5
  if mob=="wood-elf-archer":
   await get_tree().process_frame
   animation_node.get_child(0).ensure_control_visible(animations.slots.move[0].get_parent())
  await get_tree().create_timer(3.0).timeout
  var previews=e.animation_previews
  check(previews.active_count>=2,"multiple live animations visible")
  check(previews.pool.size()<previews.tiles.size(),"duplicate assignments share viewport resources")
  var poses:Dictionary={}
  for key in previews.pool:poses[key]=previews.pool[key].actor.pose_signature()
  await get_tree().create_timer(0.25).timeout
  var changed:=0
  for key in poses:
   if previews.pool.has(key) and poses[key]!=previews.pool[key].actor.pose_signature():changed+=1
  check(changed>=2,"multiple skeleton poses advance independently")
  var costs:Array=[];var times:Array=[];var last:=Time.get_ticks_usec()
  for frame in 90:
   await get_tree().process_frame
   costs.append(previews.sample_us);var now:=Time.get_ticks_usec();times.append(now-last);last=now
  costs.sort();times.sort()
  print("LIVE_GRID_PERF ",mob," active=",previews.active_count," pooled=",previews.pool.size()," sample_p95_us=",costs[85]," frame_p95_us=",times[85]," max_setup_us=",previews.peak_setup_us)
  var scroll_offset:Vector2=e.graph.scroll_offset;e.graph.scroll_offset+=Vector2(100000,100000)
  await get_tree().create_timer(0.2).timeout
  check(previews.active_count==0,"off-screen previews stop sampling")
  e.graph.scroll_offset=scroll_offset
  await get_tree().create_timer(0.2).timeout
  check(previews.active_count>=2,"visible previews resume")
  await RenderingServer.frame_post_draw
  get_viewport().get_texture().get_image().save_png("user://graph-animation-grid-"+mob+".png")
  e.reveal(["creature"]);await get_tree().process_frame
  check(e.graph.get_node("group_6").title=="AI Behavior","node renamed")
  check(e.graph.get_node("group_6").get_child(0) is ScrollContainer,"fields live in node")
  var card:GraphNode=e.graph.get_node("group_6");var before:=card.size
  check(card.resizable,"corner resizing enabled")
  card.resize_request.emit(before+Vector2(180,220));await get_tree().process_frame
  check(card.size.x>=before.x+179 and card.size.y>=before.y+219,"node grows in both dimensions")
  check(b.scroll.size.y>440,"inline scroll area expands with node")
  check(same(original,e.document),"render preserves all saved settings")
  var c=e.characteristics_tools
  check(not c.fields.has("species") and not c.fields.has("morale"),"no duplicate root fields")
  for hidden in ["subtype","description","languages"]:check(not b.fields.has(JSON.stringify(["creature","identity",hidden])),"identity cleanup "+hidden)
  var alignment:OptionButton=b.fields[JSON.stringify(["creature","identity","alignment"])]
  alignment.select(0);alignment.item_selected.emit(0)
  check(e.document.creature.identity.alignment=="lawful good","alignment dropdown")
  var saved_classes:Array=e.document.classes.duplicate(true)
  e.identity_tools.set_type("character");await get_tree().process_frame
  check(c.fields.has("hp") and c.fields.has("class_choice"),"character HP and classes")
  check(not e.combat_fields.fields.has(JSON.stringify(["creature","combat","hitDice"])),"character hides HD")
  for key in ["str","dex","con","int","wis","cha"]:
   check(c.fields[key].min_value==3 and c.fields[key].max_value==25 and not c.fields[key].allow_greater and not c.fields[key].allow_lesser,"ability input bounds "+key)
   c.fields[key].value=25;check(e.document.stats[key]==25,"ability accepts 25 "+key)
   c.fields[key].value=original.stats[key]
  c.fields.hp.value=27
  c.fields.str.value=18
  e.rules_tools.percentile.value=100
  e.rules_tools.modifiers.dex.value=2
  check(e.document.characteristicRules.exceptionalStrength==100,"percentile saved")
  check(e.document.characteristicRules.modifiers.dex==2,"adjacent modifier saved")
  check(e.rules_tools.result.text.contains("damage +6"),"exceptional strength live calculation")
  var cp:Dictionary=e.payload("save").draft
  check(cp.creature.combat.hpMode=="fixed" and cp.stats.hp==27,"character fixed HP payload")
  e.identity_tools.set_type("mob");await get_tree().process_frame
  check(not c.fields.has("hp") and not c.fields.has("class_choice"),"MOB hides HP and classes")
  var dice:LineEdit=e.combat_fields.fields[JSON.stringify(["creature","combat","hitDice"])]
  dice.text="2d8+1";dice.text_changed.emit(dice.text)
  check(c.fields.hp_summary.text.begins_with("3–17"),"live HP range from original rules")
  check(e.document.stats.hp==27 and same(e.document.classes,saved_classes),"inactive character values preserved")
  check(e.payload("save").draft.creature.combat.hpMode=="roll","MOB roll payload")
  while not e.undo_stack.is_empty():e.undo_edit(false)
  check(same(original,e.document),"undo restores original data")
  for mode in ["character","mob"]:
   e.identity_tools.set_type(mode);await get_tree().process_frame
   await get_tree().process_frame
   await get_tree().process_frame
   e.find_node("Characteristics");await RenderingServer.frame_post_draw
   get_viewport().get_texture().get_image().save_png("user://graph-rules-"+mob+"-"+mode+".png")
   var expected:Dictionary=e.payload("save").draft
   await e.save_project();await e.open_project(mob)
   check(same(expected,e.document) and same(fits,e.fits),"save/reopen "+mode)
   check(e.document.creature.combat.hpMode==("fixed" if mode=="character" else "roll"),"exclusive persisted policy")
  e.find_node("AI Behavior");await RenderingServer.frame_post_draw
  get_viewport().get_texture().get_image().save_png("user://graph-behavior-"+mob+".png")
  print("GRAPH_BEHAVIOR_FIXTURE ",mob)
 await test_library(e)
 print("GRAPH_BEHAVIOR_RESULT ","FAIL" if failed else "PASS")
 e.free();get_node("/root/EvaluationShutdown").shutdown()

func test_library(e):
 await e.open_project("orc-warrior")
 var original_sheet_height:float=e.graph.get_node("group_2").size.y
 check(original_sheet_height>2000,"full sheet initially expanded")
 var book=e.animation_library
 await book.open()
 check(book.visible and not e.library.is_empty(),"library opens catalog")
 for name in ["Run01_Backward","Run01_ForwardLeft","StrafeWalk01_Left","Walk01_Right","Idle01 [RM]"]:
  check(book.optional_movement(name),"isolated optional movement "+name)
 for name in ["Run01_Forward","Walk01","Turn01_Left","Attack_Left","CombatDamage01"]:
  check(not book.optional_movement(name),"main animations retained "+name)
 book.source.select(1);book.refresh()
 check(book.get_theme_default_font_size()==9,"smaller library text")
 check(not e.inspector.is_visible_in_tree() and not e.timeline.is_visible_in_tree(),"right dock removed from view")
 var all_count:int=book.filtered.size()
 for index in [1,2]:
  book.sex.select(index);book.refresh()
  check(not book.filtered.is_empty() and book.filtered.size()<all_count,"sex narrows library")
  for entry in book.filtered:check(entry.sex==(["","M","F"][index]),"sex filter exact")
 book.attack.select(1);book.refresh()
 check(not book.filtered.is_empty(),"combined female and one-handed results")
 for entry in book.filtered:check(entry.sex=="F" and entry.attackType=="one-hand","combined filters")
 book.sex.select(0);book.attack.select(0);book.refresh()
 check(book.filtered.size()==all_count,"reset filters restores catalog")
 for choice in [["idle","one-hand"],["walk","other"],["run","shield"],["run","polearm"],["sprint","other"]]:
  for i in book.movement.item_count:
   if book.movement.get_item_metadata(i)==choice[0]:book.movement.select(i)
  for i in book.attack.item_count:
   if book.attack.get_item_metadata(i)==choice[1]:book.attack.select(i)
  book.refresh();check(not book.filtered.is_empty(),"movement plus weapon matches "+str(choice))
  for entry in book.filtered:check(entry.movementType==choice[0] and entry.attackType==choice[1],"movement/weapon combination exact")
 book.source.select(2);book.attack.select(0)
 for i in book.movement.item_count:
  if book.movement.get_item_metadata(i)=="jog":book.movement.select(i)
 book.refresh();check(not book.filtered.is_empty(),"shared jogging uses label metadata")
 book.source.select(1);book.movement.select(0);book.attack.select(0);book.refresh()
 var primary_count:int=book.filtered.size()
 print("LIBRARY_FILTER_DEBUG ",book.source.selected," ",book.section.selected," entries=",book.entries.size()," filtered=",primary_count," rows=",book.rows.get_child_count()," catalog=",e.library.kevin.size())
 check(primary_count>100 and book.rows.get_child_count()==12,"library pagination")
 for entry in book.filtered:check(not book.optional_movement(entry.title),"main excludes optional")
 book.section.select(1);book.refresh()
 print("LIBRARY_OPTIONAL_DEBUG ",book.filtered.size())
 check(book.filtered.size()>50,"optional clips retained")
 for entry in book.filtered:check(book.optional_movement(entry.title),"optional isolation")
 book.section.select(0);book.search.text="CombatDamage01";book.refresh()
 check(not book.filtered.is_empty(),"search damage clips")
 var data:Dictionary={}
 for entry in book.filtered:
  var existing:=false
  for clip in e.document.clips:
   if clip.get("sourceKey","")==entry.key:existing=true
  if not existing:data=entry.duplicate();break
 check(not data.is_empty(),"unimported source available")
 if data.is_empty():return
 check(book.can_drop(data) and not book.can_drop({"type":"other"}),"typed drop validation")
 var before:Array=e.document.assignments.get("unarmed",[]).duplicate(true)
 var actor_id:int=e.actor.get_instance_id()
 var start:=Time.get_ticks_msec()
 recording_import=true
 await book.assign("unarmed",data)
 recording_import=false;import_frames.sort()
 print("LIBRARY_IMPORT_FRAME_MS p95=",import_frames[int(import_frames.size()*.95)]," max=",import_frames.back())
 print("LIBRARY_IMPORT_MS ",Time.get_ticks_msec()-start)
 check(e.actor.get_instance_id()==actor_id,"incremental import keeps model")
 var id:String=e.document.assignments.unarmed[0].clipId
 check(not id.is_empty() and e.playing,"drop assigns and autoplays")
 var cached_start:=Time.get_ticks_usec()
 check(await book.resolve_clip(data)==id,"repeated library selection reuses imported clip")
 print("LIBRARY_CACHED_US ",Time.get_ticks_usec()-cached_start)
 var entry:Dictionary=e.animation_previews.create_preview(e.document.assignments.unarmed[0])
 check(not entry.is_empty(),"new imported clip available to card previews")
 if not entry.is_empty():
  var pose=entry.actor.pose_signature();entry.actor.clock+=.25;entry.actor.sample()
  check(pose!=entry.actor.pose_signature(),"incremental card animation advances")
  entry.viewport.queue_free()
 e.undo_edit(false);check(same(e.document.assignments.get("unarmed",[]),before),"drop undo restores assignment")
 e.undo_edit(true);check(e.document.assignments.unarmed[0].clipId==id,"drop redo")
 await e.save_project();await e.open_project("orc-warrior")
 check(e.document.assignments.unarmed[0].clipId==id,"drop save reopen")
 var expanded_height:float=e.graph.get_node("group_2").size.y
 var clip_count:int=e.document.clips.size()
 e.animation_tools.remove_buttons.unarmed[0].pressed.emit()
 check(e.document.assignments.unarmed.is_empty(),"red remove clears only selected slot")
 check(e.document.clips.size()==clip_count,"remove retains source clip")
 await get_tree().create_timer(.2).timeout
 check(e.graph.get_node("group_2").size.y>=expanded_height-1,"removal preserves expanded sheet height")
 e.undo_edit(false);check(e.document.assignments.unarmed[0].clipId==id,"remove undo")
 e.undo_edit(true);check(e.document.assignments.unarmed.is_empty(),"remove redo")
 await e.save_project();await e.open_project("orc-warrior")
 check(e.document.assignments.unarmed.is_empty(),"removed assignment stays empty on reopen")
 book.source.select(0);book.search.text="";book.refresh()
 var local:Dictionary={}
 for clip in book.entries:
  if clip.clipId==id:local=clip
 check(not local.is_empty(),"imported clip in current unit library")
 if not local.is_empty():
  var count:int=e.document.clips.size()
  await book.assign("unarmed-idle",local)
  check(e.document.clips.size()==count and e.document.assignments["unarmed-idle"][0].clipId==id,"local drop reuses clip")
 await get_tree().create_timer(.3).timeout
 e.find_node("Animations");e.graph.zoom=.65
 var node:GraphNode=e.graph.get_node("group_2")
 e.graph.scroll_offset=node.position_offset*e.graph.zoom-Vector2(470,30)
 book.source.select(0);book.search.text="";book.refresh();book.position=Vector2(15,105)
 await get_tree().process_frame
 node.move_to_front()
 var drop_target:Control=e.animation_tools.drop_targets["unarmed-move"]
 node.get_child(0).ensure_control_visible(drop_target)
 await get_tree().process_frame
 e.graph.scroll_offset+=drop_target.get_global_rect().get_center()-Vector2(700,400)
 await get_tree().process_frame
 print("LIBRARY_GUI_TARGET ",drop_target)
 var row:Control=book.rows.get_child(0)
 var dragged_id:String=row.clip_data.clipId
 await drag_between(row.get_global_rect().get_center(),drop_target.get_global_rect().get_center())
 check(e.document.assignments.get("unarmed-move",[]).size()==1 and e.document.assignments["unarmed-move"][0].clipId==dragged_id,"real GUI drag assigns moving slot")
 book.source.select(1);book.refresh()
 await get_tree().create_timer(2).timeout
 await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("user://graph-animation-library.png")
 check(e.graph.get_node("group_2").size.y>=original_sheet_height-1,"rapid edits retain original full sheet")
 book.hide();check(not book.visible,"library closes");await book.open();check(book.visible,"library reopens")
 print("LIBRARY_COUNTS primary=",primary_count," total=",e.library.kevin.size())

func mouse_move(position:Vector2,relative:Vector2,held:bool):
 var transform:=get_viewport().get_final_transform()
 position=transform*position;relative=transform.basis_xform(relative)
 var event:=InputEventMouseMotion.new();event.position=position;event.global_position=position;event.relative=relative;event.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0;Input.parse_input_event(event)
func mouse_button(position:Vector2,pressed:bool):
 position=get_viewport().get_final_transform()*position
 var event:=InputEventMouseButton.new();event.position=position;event.global_position=position;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed;event.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;Input.parse_input_event(event)
func drag_between(start:Vector2,end:Vector2):
 mouse_move(start,Vector2.ZERO,false);await get_tree().process_frame
 mouse_button(start,true);await get_tree().process_frame
 mouse_move(start+Vector2(20,0),Vector2(20,0),true);await get_tree().process_frame
 mouse_move(end,end-start-Vector2(20,0),true);await get_tree().process_frame
 print("LIBRARY_GUI_DROP target=",end," hovered=",get_viewport().gui_get_hovered_control()," data=",get_viewport().gui_get_drag_data())
 check(get_viewport().gui_is_dragging(),"GUI animation drag started")
 mouse_button(end,false);await get_tree().process_frame;await get_tree().process_frame

func test_weapons(e):
 await e.open_project("orc-warrior")
 await get_tree().create_timer(.2).timeout
 var root_card:GraphNode=e.graph.get_node("mob")
 var ai_card:GraphNode=e.graph.get_node("group_6")
 var encounter_card:GraphNode=e.graph.get_node("encounter_data")
 var stats_card:GraphNode=e.graph.get_node("group_3")
 var animation_card:GraphNode=e.graph.get_node("group_2")
 check(root_card.position_offset.x<ai_card.position_offset.x and ai_card.position_offset.x<animation_card.position_offset.x,"default columns")
 check(encounter_card.position_offset.y>=ai_card.position_offset.y+ai_card.size.y and stats_card.position_offset.y>=encounter_card.position_offset.y+encounter_card.size.y,"stacked nodes without overlap")
 for card in [ai_card,encounter_card,stats_card,animation_card]:
  var scroll:ScrollContainer=card.get_child(0)
  check(scroll.size.y+2>=scroll.get_child(0).get_combined_minimum_size().y,"fully expanded "+card.title)
 e.fit_canvas();await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("user://graph-default-layout.png")
 var original:Dictionary=e.document.equipment.duplicate(true)
 var assignments:Dictionary=e.document.assignments.duplicate(true)
 var book=e.weapon_library
 check(e.catalogs.weaponLibrary.size()==16,"all 15 weapons plus Orc Shield")
 check(book.item("shield-orc").label=="1.0 Orc Shield","shield stable ID and 1.0 name")
 var key:="one-handed-swing"
 var start:=Time.get_ticks_msec()
 await book.assign(key,{"type":"mob-weapon","id":"axe-1","kind":"weapon"})
 check(book.selection(key).get("main")=="axe-1","axe assigned to one set")
 print("WEAPON_FIRST_MS ",Time.get_ticks_msec()-start," status=",e.status.text)
 await book.assign(key,{"type":"mob-weapon","id":"shield-orc","kind":"shield"})
 check(book.selection(key).get("shield")=="shield-orc","shield assigned to set")
 check(same(original,e.document.equipment),"authored unit loadout unchanged")
 check(same(assignments,e.document.assignments),"animation assignments unchanged")
 var selected:Dictionary=book.selection(key).duplicate(true)
 e.undo_edit(false);check(book.selection(key).get("shield")!=selected.shield,"equipment undo")
 e.undo_edit(true);check(same(book.selection(key),selected),"equipment redo")
 var result:Dictionary=book.ready_equipment(key)
 check(result.has("equipment"),"prepared equipment ready")
 var found:=false
 for descriptor in result.get("equipment",[]):
  if descriptor.item=="shield-orc":found=true
  check(FileAccess.file_exists(result.asset_root+descriptor.file),"equipment asset exists")
 check(found,"Orc Shield descriptor")
 var assignment:Dictionary={}
 for list in assignments.values():
  if not list.is_empty():assignment=list[0];break
 check(not assignment.is_empty(),"source animation exists")
 for suffix in ["-idle","-move",""]:
  var entry:Dictionary=e.animation_previews.create_preview(assignment,key)
  check(not entry.is_empty(),"equipped preview "+suffix)
  if not entry.is_empty():
   check(same(entry.actor.definition.equipment,result.equipment),"all three previews use set equipment")
   var pose=entry.actor.pose_signature();entry.actor.clock+=.25;entry.actor.sample()
   check(pose!=entry.actor.pose_signature(),"equipped animation advances")
   entry.viewport.queue_free()
 await book.assign("one-handed-thrust",{"type":"mob-weapon","id":"longsword-1","kind":"weapon"})
 check(book.selection(key).main=="axe-1","other set unchanged")
 await book.assign("two-handed-swing",{"type":"mob-weapon","id":"voulge-guisarme-1","kind":"weapon"})
 check(book.selection("two-handed-swing").shield=="none","two-handed clears shield")
 await e.save_project();await e.open_project("orc-warrior")
 check(same(book.selection(key),selected),"save/reopen equipment selection")
 check(same(original,e.document.equipment),"save preserves authored equipment")
 e.find_node("Animations");e.graph.zoom=.65
 var node:GraphNode=e.graph.get_node("group_2");node.move_to_front()
 book.open();book.position=Vector2(15,105);book.search.text="1.0 Longsword";book.refresh()
 await get_tree().process_frame
 var target:Control=book.targets[key].main
 node.get_child(0).ensure_control_visible(target);await get_tree().process_frame
 e.graph.scroll_offset+=target.get_global_rect().get_center()-Vector2(700,400);await get_tree().process_frame
 check(book.rows.get_child_count()==1,"weapon search")
 if book.rows.get_child_count()==1:
  await drag_between(book.rows.get_child(0).get_global_rect().get_center(),target.get_global_rect().get_center())
  while book.working or e.client.busy:await get_tree().process_frame
  check(book.selection(key).main=="longsword-1","real weapon drag/drop")
 book.search.text="";book.refresh();await get_tree().create_timer(2).timeout
 await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("user://graph-weapon-library.png")
 e.dirty=false;await e.open_project("wood-elf-archer")
 await book.assign("one-handed-swing",{"type":"mob-weapon","id":"axe-1","kind":"weapon"})
 check(book.selection("one-handed-swing").get("main")=="axe-1","elf equipment fitting")

func test_flail(e):
 await e.open_project("orc-warrior")
 var before:Dictionary=e.document.duplicate(true)
 var simulator=e.flail_simulator;simulator.open()
 check(simulator.visible and not simulator.choices.is_empty(),"simulator opens with assignments")
 for i in simulator.choices.size():
  if simulator.choices[i].slot=="one-handed-swing":simulator.motions.select(i);break
 var started:=Time.get_ticks_msec();await simulator.simulate()
 print("FLAIL_SIM_MS ",Time.get_ticks_msec()-started," status=",simulator.status.text)
 check(not simulator.entry.is_empty(),"simulation creates preview")
 check(same(before,e.document),"simulation leaves draft and equipment unchanged")
 if simulator.entry.is_empty():return
 var actor=simulator.entry.actor
 check(actor.flails.size()==1,"original articulated flail visual")
 if actor.flails.is_empty():return
 var first_frames:Dictionary=actor.flails[0].data.frames.duplicate(true)
 simulator.playing=false;simulator.seek(simulator.duration*.2);var p:Vector3=actor.flails[0].head.global_position
 simulator.seek(simulator.duration*.7);check(p.distance_to(actor.flails[0].head.global_position)>.01,"baked flail moves with animation")
 check(actor.flails[0].head.global_position.is_finite(),"finite flail position")
 var camera:Camera3D=simulator.entry.viewport.get_camera_3d();var camera_before:=camera.position
 var frames_before:Dictionary=actor.flails[0].data.frames.duplicate(true)
 var motion:=InputEventMouseMotion.new();motion.button_mask=MOUSE_BUTTON_MASK_LEFT;motion.relative=Vector2(60,20);simulator.orbit_input(motion)
 check(camera.position.distance_to(camera_before)>.1,"drag rotates preview camera")
 check(same(frames_before,actor.flails[0].data.frames),"camera orbit preserves simulation")
 check(simulator.envelope.global_position.distance_to(actor.flails[0].head.global_position)<.0001,"envelope follows head")
 var old_radius:float=simulator.envelope.scale.x
 simulator.show_envelope.button_pressed=false;check(not simulator.envelope.visible,"envelope visibility toggle")
 simulator.show_envelope.button_pressed=true
 simulator.radius.value=30;await simulator.simulate()
 check(not simulator.entry.is_empty(),"radius-only simulation")
 if simulator.entry.is_empty():return
 check(is_equal_approx(simulator.envelope.scale.x,old_radius*2),"envelope displays exact doubled collision radius")
 check(simulator.entry.actor.flails[0].data.radius==.3,"radius reaches collision bake")
 check(not same(first_frames,simulator.entry.actor.flails[0].data.frames),"radius alone changes collision output")
 simulator.length.value=.8;simulator.mass.value=3.0
 check(simulator.entry.is_empty(),"tuning clears stale preview")
 await simulator.simulate();check(not simulator.entry.is_empty(),"tuned simulation")
 if simulator.entry.is_empty():return
 check(not same(first_frames,simulator.entry.actor.flails[0].data.frames),"tuning changes original physics output")
 check(same(before,e.document),"local tuning is not implicitly saved")
 var flail_data=simulator.entry.actor.flails[0].data
 var body_frames:Array=flail_data.frames.values()[0]
 check(body_frames[0].get("capsules",[]).size()>10,"body collision envelopes returned from original solver")
 check(simulator.body_overlay.mesh.get_surface_count()==1,"body envelopes rendered")
 simulator.show_body.button_pressed=false;check(not simulator.body_overlay.visible,"body envelope toggle")
 simulator.show_body.button_pressed=true
 var torso_radius:float=body_frames[0].capsules[0].radius
 simulator.body_part.select(0);simulator.body_size.value=50
 await simulator.simulate()
 check(not simulator.entry.is_empty(),"body-size simulation")
 if simulator.entry.is_empty():return
 var reduced:Array=simulator.entry.actor.flails[0].data.frames.values()[0]
 check(is_equal_approx(float(reduced[0].capsules[0].radius),torso_radius*.5),"body percentage changes true collision radius")
 check(is_equal_approx(float(reduced[0].capsules[1].radius),float(body_frames[0].capsules[1].radius)),"other body envelope unchanged")
 var motion_before:Dictionary=simulator.entry.actor.flails[0].data.frames.duplicate(true)
 simulator.damping.value=5;await simulator.simulate()
 check(not simulator.entry.is_empty(),"damped simulation")
 if simulator.entry.is_empty():return
 check(not same(motion_before,simulator.entry.actor.flails[0].data.frames),"damping alone changes motion")
 check(not e.document.has("_flailDebug"),"diagnostic geometry not saved into draft")
 simulator.apply_tuning();check(e.document.flailPhysics.tuning.length==.8 and e.document.flailPhysics.tuning.mass==3 and e.document.flailPhysics.tuning.radius==.3,"apply stores tuning")
 check(e.document.flailPhysics.tuning.damping==5 and e.document.flailPhysics.tuning.bodyScales.get("hips:chest")==.5,"body and damping applied")
 e.undo_edit(false);check(same(before,e.document),"tuning undo restores document")
 e.undo_edit(true);await e.save_project();await e.open_project("orc-warrior")
 simulator.open();check(simulator.length.value==.8 and simulator.mass.value==3 and simulator.radius.value==30,"tuning save and reopen")
 check(simulator.damping.value==5 and simulator.body_scales.get("hips:chest")==.5,"body and damping save/reopen")
 for i in simulator.choices.size():
  if simulator.choices[i].slot=="one-handed-swing":simulator.motions.select(i);break
 await simulator.simulate();await get_tree().create_timer(.25).timeout
 simulator.playing=false;await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("user://graph-flail-simulator.png")
 simulator.close();check(simulator.entry.is_empty() and not simulator.visible,"closing frees preview")
 simulator.open();check(simulator.visible,"panel reopens");simulator.close()

func test_fitting(e):
 for id in ["orc-warrior","wood-elf-archer"]:
  await e.open_project(id)
  var panel=e.equipment_fitting;var tools=e.editing_tools
  panel.open();await get_tree().process_frame
  check(panel.visible and e.preview.get_parent()==panel.frame,"standalone fitting viewport")
  await panel.change_item("main","axe-1")
  check(e.actor.equipment.has("main"),"equipped weapon preview")
  e.playing=false;tools.update_axes()
  var base_fit:Dictionary=e.fits.main.duplicate(true)
  var origin:Vector2=e.camera.unproject_position(tools.fit_axes.global_position)
  var endpoint:Vector2=e.camera.unproject_position(tools.fit_axes.global_position+tools.fit_axes.global_basis.x)
  var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;press.position=origin.lerp(endpoint,.75)
  check(tools.fit_input(press),"fit gizmo axis picks in preview")
  var drag:=InputEventMouseMotion.new();drag.position=press.position+Vector2(20,5);drag.button_mask=MOUSE_BUTTON_MASK_LEFT
  tools.fit_input(drag)
  check(not same(base_fit,e.fits.main),"gizmo drag edits fit")
  var release:=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;tools.fit_input(release)
  tools.restore_fit();check(same(base_fit,e.fits.main),"gizmo undo")
  tools.restore_fit(true);check(not same(base_fit,e.fits.main),"gizmo redo")
  tools.restore_fit(false);check(same(base_fit,e.fits.main),"gizmo undo after redo")
  await test_fit_controls(e)
  tools.fit_mode="move";tools.update_axes()
  var original:Dictionary=e.fits.main.duplicate(true)
  tools.fit_controls.position0.value=float(original.position[0])+.015
  tools.fit_controls.rotation1.value=float(original.rotation[1])+7
  var live:Transform3D=e.actor.equipment.main.fit
  await e.build_preview()
  check(transform_near(live,e.actor.equipment.main.fit),"live transform matches original source rebuild")
  tools.show_fit("main")
  var operation:Dictionary=e.payload("reference-fit");operation.slot="main"
  var expected:Dictionary=await e.request(operation)
  await tools.reference_fit()
  check(same(e.fits.main,expected.get("fit",{})),"Kevin reference grip exactly reused")
  tools.restore_fit();check(not same(e.fits.main,expected.fit),"reference fit undo")
  await tools.reference_fit()
  await tools.calibrate("capture")
  check(e.document.equipment.get("handCalibrations",{}).has("main"),"reusable hand calibration")
  await panel.change_item("off","dagger")
  check(e.actor.equipment.has("off"),"off-hand equipped")
  check(e.actor.skeleton.get_bone_name(e.actor.equipment.off.bone).contains("L_Hand"),"off-hand mounted on left hand")
  tools.show_fit("off");tools.fit_controls.position2.value+=.01
  var off:Dictionary=e.fits.off.duplicate(true)
  await e.save_project();panel.close()
  check(e.preview.get_parent()==panel.preview_parent and not tools.fit_enabled,"close restores source viewport and hides gizmo")
  await e.open_project(id);panel.open("off")
  check(same(off,e.fits.off),"fit save/reopen")
  check(e.document.equipment.get("handCalibrations",{}).has("main"),"calibration survives reopen")
  await panel.change_item("main","longsword-1")
  check(same(off,e.fits.off),"main weapon change preserves off-hand fit")
  await panel.change_item("main","axe-1")
  check(same(e.fits.main,expected.fit),"returning weapon restores per-item reference fit")
  if id=="wood-elf-archer":
   tools.show_hand();check(e.controls.has("Thumb opposition"),"hand pose editor available in fitting panel")
   tools.show_fit("main");e.frame_actor();await get_tree().create_timer(.25).timeout
   await RenderingServer.frame_post_draw
   check(panel.get_global_rect().end.y<=get_viewport().get_visible_rect().size.y,"fitting panel stays on screen")
   get_viewport().get_texture().get_image().save_png("user://graph-equipment-fitting.png")
  panel.close();panel.open();check(panel.visible,"fitting panel reopens");panel.close()
func transform_near(a:Transform3D,b:Transform3D)->bool:
 return a.origin.distance_to(b.origin)<.00001 and a.basis.x.distance_to(b.basis.x)<.00001 and a.basis.y.distance_to(b.basis.y)<.00001 and a.basis.z.distance_to(b.basis.z)<.00001

func test_fit_controls(e):
 var tools=e.editing_tools;var panel=e.equipment_fitting
 await get_tree().process_frame
 check(e.preview.size.x>=int(panel.frame.size.x*1.99) and e.preview.msaa_3d==Viewport.MSAA_4X,"full resolution antialiased preview")
 var old_fit:Dictionary=e.fits.main.duplicate(true)
 var old_camera:Vector3=e.camera.position
 var pan:=InputEventMouseMotion.new();pan.button_mask=MOUSE_BUTTON_MASK_MIDDLE;pan.relative=Vector2(30,20);pan.position=Vector2(200,200)
 panel.preview_input(pan)
 check(e.camera.position.distance_to(old_camera)>.001 and same(old_fit,e.fits.main),"middle button pans without fitting edits")
 e.frame_actor();tools.fit_mode="rotate";tools.update_axes()
 check(tools.fit_axes.get_child_count()==4,"three full axis rings plus view ring")
 var picked:=false
 for shape in tools.gizmo.shapes:
  if picked:break
  for i in range(8,100,9):
   var point:Vector2=e.camera.unproject_position(tools.fit_axes.to_global(shape.points[i]))
   var hit:Dictionary=tools.gizmo.pick(tools,point)
   if hit.get("kind","")!="ring" or hit.axis!=shape.axis:continue
   var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;press.position=point
   check(tools.fit_input(press),"rotation ring pick")
   var drag:=InputEventMouseMotion.new();drag.button_mask=MOUSE_BUTTON_MASK_LEFT;drag.position=e.camera.unproject_position(tools.fit_axes.to_global(shape.points[i+8]));tools.fit_input(drag)
   var release:=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;tools.fit_input(release)
   check(not same(old_fit,e.fits.main),"ring rotation changes fit")
   tools.restore_fit();check(same(old_fit,e.fits.main),"rotation undo")
   tools.restore_fit(true);check(not same(old_fit,e.fits.main),"rotation redo");tools.restore_fit();picked=true;break
 check(picked,"rotation ring test found a visible arc")
 tools.fit_mode="none";tools.update_axes();check(not tools.fit_axes.visible,"None hides all handles")
 var snapshot:Dictionary=e.document.duplicate(true)
 await panel.cycle_reference()
 check(panel.reference_mode==1 and is_instance_valid(panel.reference_root),"original Kevin mesh loaded")
 if is_instance_valid(panel.reference_root):
  var bounds:=AABB();var first:=true
  for mesh in panel.reference_root.find_children("*","MeshInstance3D",true,false):
   check(mesh.material_override!=null and mesh.material_override.get_meta("workshop_noon",false),"reference uses Workshop lighting")
   var mesh_bounds:AABB=mesh.global_transform*mesh.get_aabb()
   bounds=mesh_bounds if first else bounds.merge(mesh_bounds);first=false
  check(bounds.size.length()>.25*preload("res://render_scale.gd").AUTHORED_TO_WORLD,"reference has visible physical dimensions")
  await RenderingServer.frame_post_draw
  get_viewport().get_texture().get_image().save_png("user://reference-debug-"+e.mob_id+".png")
  check(panel.reference_data.name=="Kevin Warhammer","original one-hand prop identified")
  check(not panel.reference_target.visible and panel.reference_root.visible,"reference-only mode")
  await panel.cycle_reference();check(panel.reference_target.visible and panel.reference_root.visible,"overlapping mode")
  await RenderingServer.frame_post_draw
  get_viewport().get_texture().get_image().save_png("user://reference-both-"+e.mob_id+".png")
  await panel.cycle_reference();check(panel.reference_target.visible and not panel.reference_root.visible,"equipped-only mode")
 check(same(snapshot,e.document) and same(old_fit,e.fits.main),"reference comparison never edits fit or draft")
