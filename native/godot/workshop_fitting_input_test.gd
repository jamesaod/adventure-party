extends SceneTree
func _initialize():call_deferred("run")
func run():
 root.size=Vector2i(1600,1000)
 var editor=preload("res://workshop_layout.gd").new();root.add_child(editor)
 while editor.client.busy:await process_frame
 editor.client.library=ProjectSettings.globalize_path("user://workshop-pointer-test-"+str(Time.get_ticks_usec()))
 var result:Dictionary=await editor.service_request({"op":"open","id":"wood-elf-archer"})
 if result.is_empty():fail(editor.status.text);return
 editor.accept(result);await editor.perform("preview");editor.show_stage(1);editor.playing=false
 editor.fit_space="world";editor.focus_hand()
 for i in 4:await process_frame
 editor.update_fit_axes()
 var frame:Control=editor.center_panel.get_child(2)
 var origin:Vector2=editor.camera.unproject_position(editor.fit_axes.global_position)
 var endpoint:Vector2=editor.camera.unproject_position(editor.fit_axes.global_position+editor.fit_axes.global_basis.x)
 var start:Vector2=frame.get_global_transform()*origin.lerp(endpoint,0.75)
 var before:Dictionary=editor.fits.main.duplicate(true)
 pointer(start,false,true);await process_frame
 if editor.fit_drag.is_empty():fail("Real pointer did not capture fitting axis");return
 pointer(start+Vector2(35,0),true,false);await process_frame
 if editor.fits.main.position==before.position:fail("Real pointer drag did not move equipment");return
 var escape:=InputEventKey.new();escape.keycode=KEY_ESCAPE;escape.pressed=true;root.push_input(escape,true)
 await process_frame
 if not editor.fit_drag.is_empty() or editor.fits.main!=before:fail("Escape did not restore the pre-drag fit");return
 var release:=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;release.position=Vector2(2,2);release.pressed=false;root.push_input(release,true)
 editor.controls["grip-sizePercent"].value=125
 await process_frame
 if absf(editor.actor.equipment.main.fit.basis.get_scale().length()/editor.built_mounts.main.basis.get_scale().length()-125.0/float(editor.built_fits.main.sizePercent))>0.001:fail("Scale control did not update live attachment");return
 while editor.hand_client.busy or editor.client.busy:await process_frame
 editor.free();await process_frame
 print("PASS real pointer fitting drag, Escape rollback and immediate numeric scale")
 quit()
func pointer(position:Vector2,drag:bool,press:bool):
 var motion:=InputEventMouseMotion.new();motion.position=position;motion.global_position=position;motion.button_mask=MOUSE_BUTTON_MASK_LEFT if drag else 0;root.push_input(motion,true)
 if press:
  var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.pressed=true;event.position=position;event.global_position=position;root.push_input(event,true)
func fail(reason:String):push_error(reason);quit(1)
