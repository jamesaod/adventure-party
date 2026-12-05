extends Node
var failed:=false
var max_frame:=0.0
var last_frame:=0
func _process(_delta):
 var now:=Time.get_ticks_usec()
 if last_frame>0:max_frame=maxf(max_frame,(now-last_frame)/1000000.0)
 last_frame=now
func check(ok:bool,message:String):
 if not ok:failed=true;push_error("WORKSHOP_PLAYBACK_FAIL "+message)
func _ready():call_deferred("run")
func run():
 var timeout:=Timer.new();timeout.wait_time=240;timeout.one_shot=true;add_child(timeout);timeout.timeout.connect(func():print("WORKSHOP_PLAYBACK_TIMEOUT");get_node("/root/EvaluationShutdown").shutdown());timeout.start()
 var editor=load("res://workshop_layout.gd").new();add_child(editor)
 while editor.client.busy:await get_tree().process_frame
 editor.client.library=ProjectSettings.globalize_path("user://workshop-playback-test-"+str(Time.get_ticks_usec()))
 var result:Dictionary=await editor.service_request({"op":"open","id":"orc-warrior"})
 check(not result.is_empty(),"open elf");editor.accept(result)
 var start:=Time.get_ticks_msec();await editor.perform("preview");print("WORKSHOP_PREVIEW_BUILD_MS ",Time.get_ticks_msec()-start)
 check(is_instance_valid(editor.actor),"actor built")
 var original:String=JSON.stringify(editor.document);var actor_id:int=editor.actor.get_instance_id()
 editor.selected_clip_id="";editor.refresh_timeline()
 var slot=editor.assignment_slots.move
 for button in slot.find_children("*","Button",true,false):check(button.text!="Remove","unsafe remove control")
 start=Time.get_ticks_msec();editor.preview_assignment("move",0)
 check(editor.playing,"assignment autoplay")
 check(editor.timeline.max_value>0.1 and editor.timeline.layout.duration>0.1,"nonzero timeline")
 check(editor.selected_clip_id==editor.document.assignments.move[0].clipId,"selected clip sync")
 var bone:int=editor.actor.skeleton.find_bone("CC_Base_L_Foot")
 check(bone>=0,"foot bone")
 var before:Transform3D=editor.actor.skeleton.get_bone_pose(bone)
 await get_tree().create_timer(.2).timeout
 check(editor.clock>0.05,"clock advances")
 check(not before.is_equal_approx(editor.actor.skeleton.get_bone_pose(bone)),"visible skeletal motion")
 var samples:Array=[]
 for i in 12:
  var tick:=Time.get_ticks_usec();editor.preview_assignment("move",0);samples.append((Time.get_ticks_usec()-tick)/1000.)
  await get_tree().process_frame
 check(editor.actor.get_instance_id()==actor_id and not editor.client.busy,"cached selection must not rebuild actor/service")
 check(JSON.stringify(editor.document)==original,"browsing changed authored data")
 editor.playing=false;var paused:float=editor.clock;await get_tree().create_timer(.1).timeout
 check(is_equal_approx(paused,editor.clock),"pause")
 editor.playing=true;await get_tree().create_timer(.1).timeout;check(editor.clock>paused,"resume")
 samples.sort();print("WORKSHOP_SELECTION_MS median=",samples[6]," max=",samples[-1])

 var poses:Array=[]
 for wanted in ["CombatIdle01","IdleWounded01","Idle01","Run01_Backward"]:
  var source:="kevin"
  max_frame=0.0
  editor.animation_filters.source=source;editor.animation_filters.category="";editor.clip_search="";editor.filter_clips()
  var source_key:=""
  for entry in editor.animation_library.kevin:
   if entry.pack=="melee" and entry.sex=="M" and entry.name==wanted:source_key=entry.sourceKey;break
  var chosen:Dictionary={}
  for clip in editor.visible_clips:
   if clip.get("libraryKey","")==source_key:chosen=clip;break
  check(not chosen.is_empty(),"lazy library entry "+source)
  if chosen.is_empty():continue
  await get_tree().process_frame;await get_tree().process_frame
  max_frame=0.0;last_frame=Time.get_ticks_usec()
  var existing_actor:int=editor.actor.get_instance_id()
  var tick:=Time.get_ticks_msec();await editor.browse_animation(chosen.id)
  check(editor.actor.get_instance_id()==existing_actor,"incremental import replaced actor")
  var elapsed:int=Time.get_ticks_msec()-tick
  await get_tree().process_frame;await get_tree().process_frame
  check(max_frame<0.5,"selection stalled UI for over 500ms")
  print("WORKSHOP_FIRST_LIBRARY_MS ",source," ",elapsed," frame_ms=",max_frame*1000.," clip=",chosen.name)
  check(editor.playing and editor.timeline.layout.duration>0.1,"library autoplay "+source)
  tick=Time.get_ticks_msec();await editor.browse_animation(editor.selected_clip_id)
  print("WORKSHOP_REPEAT_LIBRARY_MS ",source," ",Time.get_ticks_msec()-tick)
  var expected_id:String=editor.selected_clip_id
  editor.clip_search=wanted;editor.filter_clips();editor.clip_search="";editor.filter_clips()
  var clicked:=false
  for button in editor.clip_rows.get_children():
   if button is Button and button.clip_id==expected_id:button.pressed.emit();clicked=true;break
  check(clicked and editor.selected_clip_id==expected_id,"reused library button selected wrong clip")
  editor.playing=false;editor.actor.clock=.35;editor.actor.sample()
  var pose:Array=[]
  for b in editor.actor.skeleton.get_bone_count():pose.append(editor.actor.skeleton.get_bone_pose(b))
  poses.append({"id":editor.selected_clip_id,"bones":pose})
 await editor.perform("preview")
 for record in poses:
  await editor.browse_animation(record.id);editor.playing=false;editor.actor.clock=.35;editor.actor.sample()
  for b in editor.actor.skeleton.get_bone_count():check(record.bones[b].is_equal_approx(editor.actor.skeleton.get_bone_pose(b)),"incremental/full pose parity bone "+str(b)+" clip "+record.id)
 print("WORKSHOP_PLAYBACK_FAIL" if failed else "WORKSHOP_PLAYBACK_PASS")
 editor.closing_hand_preview=true
 while editor.model_gallery.rendering or editor.client.busy or editor.hand_client.busy or editor.quiver_client.busy:await get_tree().process_frame
 editor.dirty=false;editor.queue_free();await get_tree().process_frame;await get_tree().process_frame
 get_node("/root/EvaluationShutdown").shutdown()
