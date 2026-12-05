extends SceneTree
func _initialize():call_deferred("run")
func run():
 var editor=preload("res://workshop_layout.gd").new();root.add_child(editor)
 while editor.client.busy:await process_frame
 editor.client.library=ProjectSettings.globalize_path("user://workshop-final-animation-"+str(Time.get_ticks_usec()))
 var opened:Dictionary=await editor.service_request({"op":"open","id":"wood-elf-archer"});editor.accept(opened)
 await editor.change_equipment("main","longbow-1")
 var key:=""
 for entry in editor.animation_library.kevin:
  if entry.has("referenceBowTiming"):key=entry.sourceKey;break
 if key.is_empty():fail("Reference bow library entry missing");return
 await editor.load_library_animations("kevin",[key],true)
 var before:Dictionary={"fit":editor.fits.main.duplicate(true),"back":editor.document.equipment.back,"backFit":editor.fits.get("back",{}).duplicate(true),"bow":editor.document.assignments.get("bow",[]).duplicate(true)}
 await editor.apply_reference_bow()
 if editor.bow_undo.is_empty():fail(editor.status.text);return
 await editor.undo_reference_bow()
 if editor.fits.main!=before.fit or editor.document.equipment.back!=before.back or editor.fits.get("back",{})!=before.backFit or editor.document.assignments.bow!=before.bow:fail("Reference bow undo differs from original snapshot");return
 print("PASS native reference bow setup and full fit/assignment/back undo")
 while editor.quiver_client.busy or editor.hand_client.busy:await process_frame
 opened=await editor.service_request({"op":"open","id":"orc-warrior"});editor.accept(opened)
 await editor.change_equipment("main","flail");await editor.perform("preview");await editor.refresh_flail(true)
 var status:Dictionary=await editor.service_request({"op":"flail-status","id":editor.mob_id,"revision":editor.revision,"draft":editor.document,"fits":editor.fits})
 if status.is_empty() or status.rows.is_empty():fail("Flail bakes missing");return
 var row:Dictionary=status.rows[0];await editor.preview_flail_row(row);editor.playing=false
 if editor.actor.flails.is_empty() or editor.flail_preview_originals.is_empty():fail("Native flail preview not connected");return
 var record:Dictionary=editor.document.flailPhysics.bakes[row.id]
 for index in [0,int(record.frames.size()/2),record.frames.size()-1]:
  var sample:Dictionary=record.frames[index];editor.scrub(float(sample.t));editor.actor.sample()
  var flail=editor.actor.flails[0]
  var delta:=Vector3(sample.ball[0]-sample.tip[0],sample.ball[1]-sample.tip[1],sample.ball[2]-sample.tip[2])*preload("res://render_scale.gd").AUTHORED_TO_WORLD
  if flail.head.global_position.distance_to(flail.visual.to_global(Vector3(0,.47,0))+delta)>.002:fail("Native flail offset differs from original bake");return
 print("PASS native saved flail playback matches original baked offsets")
 while editor.client.busy or editor.hand_client.busy or editor.quiver_client.busy or editor.model_gallery.rendering:await process_frame
 editor.free();quit()
func fail(message:String):push_error(message);quit(1)
