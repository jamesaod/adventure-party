extends Node
var failed:=false
func check(ok:bool,message:String):
 if not ok:failed=true;push_error("GRAPH_BEHAVIOR_FAIL "+message)
func same(a,b):return JSON.parse_string(JSON.stringify(a))==JSON.parse_string(JSON.stringify(b))
func _ready():call_deferred("run")
func run():
 var timeout:=Timer.new();timeout.one_shot=true;timeout.wait_time=180;add_child(timeout);timeout.timeout.connect(func():push_error("GRAPH_BEHAVIOR_TIMEOUT");get_node("/root/EvaluationShutdown").shutdown());timeout.start()
 var e=load("res://mob_graph_editor.gd").new();add_child(e)
 while e.client.busy:await get_tree().process_frame
 e.client.library=ProjectSettings.globalize_path("user://graph-behavior-test-"+str(Time.get_ticks_usec()));e.layout_path=e.client.library+"-layout.json";e.positions={}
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
 print("GRAPH_BEHAVIOR_RESULT ","FAIL" if failed else "PASS")
 e.free();get_node("/root/EvaluationShutdown").shutdown()
