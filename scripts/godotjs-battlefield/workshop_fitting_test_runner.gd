extends Node
func _ready():
 var editor:=preload("res://workshop_layout.gd").new();add_child(editor)
 while editor.client.busy:await get_tree().process_frame
 editor.client.library=ProjectSettings.globalize_path("user://workshop-fitting-test-"+str(Time.get_ticks_usec()))
 for i in editor.list.item_count:
  if editor.list.get_item_metadata(i)=="orc-warrior":editor.list.select(i)
 await editor.open_selected()
 if not is_instance_valid(editor.actor):fail(editor.status.text);return
 editor.show_stage(1);editor.fit_enabled=true;editor.fit_slot="main";editor.focus_hand()
 if editor.camera_focus==null:fail("Hand focus unavailable");return
 editor.nudge_fit(0,.015,false);editor.nudge_fit(1,7,true)
 var live:Transform3D=editor.actor.equipment.main.fit
 await editor.perform("preview")
 if not close(live,editor.actor.equipment.main.fit):fail("Main live fit differs from source rebuild");return
 await editor.calibrate_hand("capture")
 if not editor.document.equipment.get("handCalibrations",{}).has("main"):fail(editor.status.text);return
 await editor.change_equipment("off","dagger");await editor.perform("preview")
 if not editor.actor.equipment.has("off"):fail(editor.status.text);return
 editor.fit_slot="off";editor.nudge_fit(2,.01,false);editor.nudge_fit(0,-5,true)
 live=editor.actor.equipment.off.fit
 await editor.perform("preview")
 if not close(live,editor.actor.equipment.off.fit):fail("Off-hand live fit differs from source rebuild");return
 var bone:String=editor.actor.skeleton.get_bone_name(editor.actor.equipment.off.bone)
 if not bone.contains("L_Hand"):fail("Off-hand on wrong bone");return
 print("WORKSHOP_FITTING_PASS: main/off live edits equal original source rebuild, reusable calibration, correct left hand")
 while editor.hand_client.busy or editor.quiver_client.busy or editor.client.busy or editor.model_gallery.rendering:await get_tree().process_frame
 editor.free();get_tree().quit()
func close(a:Transform3D,b:Transform3D)->bool:
 return a.origin.distance_to(b.origin)<0.00001 and a.basis.x.distance_to(b.basis.x)<0.00001 and a.basis.y.distance_to(b.basis.y)<0.00001 and a.basis.z.distance_to(b.basis.z)<0.00001
func fail(reason:String):push_error("WORKSHOP_FITTING_FAIL: "+reason);get_tree().quit(1)
