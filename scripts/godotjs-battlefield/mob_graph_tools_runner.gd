extends Node
var failed:=false
func check(ok:bool,message:String):
 if not ok:failed=true;push_error("MOB_GRAPH_TOOLS_FAIL "+message)
func close(a:Transform3D,b:Transform3D)->bool:return a.origin.distance_to(b.origin)<.00001 and a.basis.x.distance_to(b.basis.x)<.00001 and a.basis.y.distance_to(b.basis.y)<.00001 and a.basis.z.distance_to(b.basis.z)<.00001
func _ready():call_deferred("run")
func run():
 var timeout:=Timer.new();timeout.one_shot=true;timeout.wait_time=420;add_child(timeout);timeout.timeout.connect(func():push_error("MOB_GRAPH_TOOLS_TIMEOUT");get_node("/root/EvaluationShutdown").shutdown());timeout.start()
 var e=load("res://mob_graph_editor.gd").new();add_child(e)
 while e.client.busy:await get_tree().process_frame
 e.client.library=ProjectSettings.globalize_path("user://graph-tools-test-"+str(Time.get_ticks_usec()));e.layout_path=e.client.library+"-layout.json"
 await e.open_project("orc-warrior")
 var t=e.editing_tools
 for slot in ["main","off","shield","back"]:
  if slot=="off":await e.equip(slot,"dagger")
  if slot=="shield":
   for item in e.catalogs.shields:
    if item.id!="none":await e.equip(slot,item.id);break
  if slot=="back":await e.equip(slot,"auto")
  if not e.actor.equipment.has(slot):continue
  e.show_fit(slot);t.snapshot_fit();var original:Dictionary=t.active_fit().duplicate(true)
  t.active_fit().position[0]+=.015;t.active_fit().rotation[1]+=7;t.active_fit().sizePercent=105;e.dirty=true
  var id:int=e.actor.get_instance_id();var begin:=Time.get_ticks_usec();t.apply_live_fit()
  print("GRAPH_LIVE_FIT_US ",slot," ",Time.get_ticks_usec()-begin)
  check(e.actor.get_instance_id()==id,"live fit retains actor "+slot)
  var live:Transform3D=e.actor.equipment[slot].fit
  await e.build_preview();check(close(live,e.actor.equipment[slot].fit),"live/source rebuild parity "+slot)
  t.restore_fit();check(t.active_fit()==original,"fit undo "+slot)
  await e.build_preview()
 e.show_fit("main");var before_numeric:Dictionary=t.active_fit().duplicate(true)
 t.fit_controls["position0"].value=float(before_numeric.position[0])+.02
 check(absf(float(t.active_fit().position[0])-float(t.fit_controls["position0"].value))<.00001 and absf(float(t.active_fit().position[0])-float(before_numeric.position[0])-.02)<=.00251,"numeric fitting control at 0.005 m precision")
 t.restore_fit();check(t.active_fit()==before_numeric,"numeric fitting undo")
 await t.calibrate("capture")
 check(e.document.equipment.get("handCalibrations",{}).has("main"),"original reusable calibration")
 t.show_hand();var id:int=e.actor.get_instance_id()
 e.edit_value(["equipment","primaryHandPose","curl"],[45,55,60,65,30])
 await get_tree().process_frame
 while t.hand_client.busy:await get_tree().process_frame
 await get_tree().process_frame
 check(e.actor.get_instance_id()==id and not t.hand_deltas.is_empty(),"live original hand deltas")
 e.show_fit("main");t.update_axes();e.camera_focus=t.fit_axes.global_position;e.camera_zoom=.35;e.update_camera()
 await get_tree().process_frame;t.update_axes()
 var origin:Vector2=e.camera.unproject_position(t.fit_axes.global_position)
 var end:Vector2=e.camera.unproject_position(t.fit_axes.global_position+t.fit_axes.global_basis.x)
 var down:=InputEventMouseButton.new();down.button_index=MOUSE_BUTTON_LEFT;down.pressed=true;down.position=origin.lerp(end,.8)
 var old:Dictionary=t.active_fit().duplicate(true);t.fit_input(down)
 check(not t.fit_drag.is_empty(),"gizmo axis picked")
 var motion:=InputEventMouseMotion.new();motion.position=down.position+Vector2(12,4);motion.button_mask=MOUSE_BUTTON_MASK_LEFT;t.fit_input(motion)
 check(t.active_fit()!=old,"gizmo moves attachment")
 var escape:=InputEventKey.new();escape.keycode=KEY_ESCAPE;escape.pressed=true;t._input(escape)
 check(t.active_fit()==old,"escape restores gizmo drag")
 await e.save_project();var saved:Dictionary=e.fits.duplicate(true);await e.open_project("orc-warrior");check(saved==e.fits,"fits save/reopen")
 await e.open_project("wood-elf-archer")
 await t.refresh_quiver(true);check(not is_instance_valid(t.quiver_view),"unsupported bow remains unsupported")
 await e.equip("main","longbow-1")
 var a:Dictionary=e.document.assignments.bow[0]
 e.reveal(["assignments","bow",0]);t.show_assignment(["assignments","bow",0])
 check(e.timeline.model.segments.size()==1,"original trim timeline")
 e.timeline.edit("clip:start",float(a.start)+.02,true)
 check(absf(e.document.assignments.bow[0].start-float(a.start)-.02)<.001,"timeline updates assignment")
 await t.refresh_quiver(true);print("GRAPH_QUIVER_STATUS ",e.status.text);check(is_instance_valid(t.quiver_view),"original quiver pickup preview")
 if is_instance_valid(t.quiver_view):
  e.show_fit("quiverArrows");t.active_fit().position[0]+=.005;t.apply_live_fit();check(t.quiver_view.settings==t.active_fit(),"quiver live bundle fit")
 t.show_sequence()
 await t.compose_sequence(false)
 check(not t.sequence_owner.is_empty(),"original sequence composer")
 check(e.timeline.model.segments.size()==2,"two-part original timeline")
 var owner:String=t.sequence_owner;var sequence:Dictionary={}
 for clip in e.document.clips:
  if clip.id==owner:sequence=clip
 check(sequence.has("bowSequence"),"recipe retained in source clip")
 var node=e.graph.get_node("clip_"+str(e.document.clips.find(sequence)))
 check(node.get_input_port_count()==2,"sequence has two connected source inputs")
 t.recipe.blend=.04
 await t.compose_sequence(true)
 check(e.document.assignments.bow[0].clipId==t.sequence_owner,"composed sequence assigned to Bow")
 check(e.document.assignments.bow[0].has("bowTiming"),"original bow event timing")
 var start:float=e.clock;await get_tree().create_timer(.15).timeout
 check(e.clock!=start,"sequence advances")
 var expected:Dictionary=e.document.duplicate(true);await e.save_project();await e.open_project("wood-elf-archer")
 FileAccess.open("user://graph-tools-expected.json",FileAccess.WRITE).store_string(JSON.stringify(expected))
 FileAccess.open("user://graph-tools-actual.json",FileAccess.WRITE).store_string(JSON.stringify(e.document))
 check(JSON.parse_string(JSON.stringify(e.document))==JSON.parse_string(JSON.stringify(expected)),"sequence serialized save/reopen")
 e.fit_canvas();t.show_sequence(e.document.clips[-1].bowSequence,e.document.clips[-1].id)
 e.controls["Blend (s)"].value=.06
 check(t.sequence_dirty,"sequence inspector edits tracked")
 await e.save_project()
 check(not t.sequence_dirty and not e.dirty,"Save composes pending sequence")
 var persisted:Dictionary=e.document.duplicate(true);await e.open_project("wood-elf-archer")
 check(JSON.parse_string(JSON.stringify(e.document))==JSON.parse_string(JSON.stringify(persisted)),"pending sequence persisted")
 e.fit_canvas();t.show_sequence(e.document.clips[-1].bowSequence,e.document.clips[-1].id)
 await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("user://graph-tools-sequence.png")
 print("MOB_GRAPH_TOOLS_RESULT ","FAIL" if failed else "PASS")
 while t.hand_client.busy or e.client.busy:await get_tree().process_frame
 e.free();get_node("/root/EvaluationShutdown").shutdown()
