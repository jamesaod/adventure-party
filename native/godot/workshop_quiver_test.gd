extends SceneTree
func _initialize():call_deferred("run")
func run():
 var editor=preload("res://workshop_layout.gd").new();root.add_child(editor)
 while editor.client.busy:await process_frame
 editor.client.library=ProjectSettings.globalize_path("user://workshop-quiver-test-"+str(Time.get_ticks_usec()))
 var result:Dictionary=await editor.service_request({"op":"open","id":"wood-elf-archer"});editor.accept(result)
 await editor.change_equipment("main","longbow-1");await editor.change_equipment("back","auto");await editor.perform("preview")
 for i in editor.document.clips.size():
  if editor.document.clips[i].id==editor.document.assignments.bow[0].clipId:editor.clip_picker.select(i);editor.select_clip(i);break
 editor.show_stage(1)
 await editor.refresh_quiver(true)
 if not is_instance_valid(editor.quiver_view):fail(editor.status.text);return
 await process_frame
 if not editor.quiver_view.marker.visible or not editor.quiver_view.palm.visible:fail("Pickup/contact markers missing");return
 if not is_instance_valid(editor.quiver_view.body):fail("Original automatic quiver model missing");return
 editor.fit_slot="quiverArrows";editor.fit_space="world";editor.update_fit_axes()
 if not editor.fit_axes.visible:fail("Bundle handles missing");return
 var preview_frame:Control=editor.center_panel.get_child(2)
 var origin:Vector2=editor.camera.unproject_position(editor.fit_axes.global_position)
 var endpoint:Vector2=editor.camera.unproject_position(editor.fit_axes.global_position+editor.fit_axes.global_basis.x)
 var pointer:Vector2=preview_frame.get_global_transform()*origin.lerp(endpoint,.75)
 var before:Dictionary=editor.fits.back.arrows.duplicate(true)
 var motion:=InputEventMouseMotion.new();motion.position=pointer;root.push_input(motion,true)
 var press:=InputEventMouseButton.new();press.position=pointer;press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;root.push_input(press,true)
 if editor.fit_drag.is_empty():fail("Pointer failed to capture bundle handle");return
 motion=InputEventMouseMotion.new();motion.position=pointer+Vector2(25,0);motion.button_mask=MOUSE_BUTTON_MASK_LEFT;root.push_input(motion,true)
 if editor.fits.back.arrows.position==before.position:fail("Bundle handle did not move original Back arrow settings");return
 var escape:=InputEventKey.new();escape.keycode=KEY_ESCAPE;escape.pressed=true;root.push_input(escape,true)
 if editor.fits.back.arrows!=before:fail("Bundle handle rollback failed");return
 press.pressed=false;root.push_input(press,true)
 var old_position:Vector3=editor.quiver_view.marker.global_position
 var expected_delta:Vector3=editor.quiver_view.bundle_parent.basis.x*.005
 editor.nudge_fit(0,.005,false);await process_frame
 if (editor.quiver_view.marker.global_position-old_position).distance_to(expected_delta)>.0001:fail("Immediate bundle translation differs from original physical units");return
 editor.nudge_fit(1,5,true);await process_frame
 var deadline:=Time.get_ticks_msec()+15000
 while editor.quiver_state!=JSON.stringify([editor.fits,editor.document.equipment,editor.range_fields,editor.selected_clip_id]) and Time.get_ticks_msec()<deadline:await process_frame
 if editor.quiver_state!=JSON.stringify([editor.fits,editor.document.equipment,editor.range_fields,editor.selected_clip_id]):fail("Bundle edits did not refresh source animation");return
 var data:Array=editor.quiver_view.frames
 for time in [0.0,0.21875,1.0,2.6]:
  editor.quiver_view.sample(time,true,true)
  var frame:Dictionary=data[mini(int(time*60),data.size()-1)]
  if editor.quiver_view.arrows[0].visible!=(frame.arrow is Array):fail("Selected arrow phase differs from source sampler");return
  for arrow in editor.quiver_view.arrows:
   if arrow.visible and not arrow.global_transform.is_finite():fail("Non-finite original arrow pose");return
 while editor.client.busy or editor.hand_client.busy or editor.quiver_client.busy:await process_frame
 editor.free();await process_frame
 print("PASS original bow/quiver sampled geometry, automatic quiver asset, pickup/palm markers and release visibility")
 quit()
func fail(reason:String):push_error(reason);quit(1)
