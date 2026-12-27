extends Node
func _ready():call_deferred("run")
func check(ok:bool,message:String)->bool:
 if not ok:push_error(message);get_tree().quit(1)
 return ok
func run():
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 var v=app.preview;v.ai.enabled=false;var c=v.combat_camera
 if not check(absf(c.elevation_degrees()-25.)<.001,"Cinematic startup failed"):return
 var slider=app.find_child("CameraElevation",true,false)
 var initial:Transform3D=v.camera.transform
 var initial_zoom:float=v.camera.size
 var pivot:Vector3=c.center()
 for preset in {"Cinematic":25.,"Adventure":35.264,"Combat":45.,"Tactical":60.}:
  var btn=app.find_child("Elevation"+preset,true,false)
  btn.pressed.emit()
  if not check(absf(c.elevation_degrees()-slider.value)<.001 and btn.text.contains(str(slider.value)),"Preset failed "+preset):return
 for degrees in [15.,90.]:
  slider.value=degrees
  if not check(absf(c.elevation_degrees()-degrees)<.001 and pivot.distance_to(c.center())<.001,"Elevation pivot failed"):return
 v.rotate_view(1)
 await get_tree().create_timer(.55).timeout
 if not check(absf(c.elevation_degrees()-90.)<.001 and v.camera.basis.x.dot(initial.basis.x)<.6,"Overhead rotation failed"):return
 v.camera.transform=initial
 v.camera.size=initial_zoom
 print("ELEVATION_PASS")
 var unit:Dictionary=v.controller.selected();var id:String=unit.id
 var other:String=""
 for candidate in v.controller.state.units:
  if candidate.id!=id:other=candidate.id;break
 var a:Node3D=v.views[id];var b:Node3D=v.views[other]
 a.position=Vector3(-6,0,0);b.position=Vector3(6,0,0);a.visible=true;b.visible=true
 # Ordinary turns must interpolate instead of immediately focusing the next unit.
 c.manual();c.focus(a.position);c.active_id=id;v.controller.selected_id=other
 var turn_start:Vector3=v.camera.position;var turn_zoom:float=v.camera.size
 c.turn_changed()
 if not check(c.framing and v.camera.position.distance_to(turn_start)<0.001,"Ordinary turn snapped on selection"):return
 await get_tree().create_timer(0.2).timeout
 var progress:float=c.center().x
 if not check(progress>-6 and progress<6,"Ordinary turn lacks an intermediate position"):return
 var turn_generation:int=c.generation;c.turn_changed()
 if not check(c.generation==turn_generation,"Same-unit update restarted turn transition"):return
 while c.framing:await get_tree().process_frame
 if not check(c.center().distance_to(b.position)<0.001 and absf(v.camera.size-turn_zoom)<0.001,"Ordinary turn failed to arrive or changed zoom"):return
 c.active_id=other;v.controller.selected_id=id;c.turn_changed()
 await get_tree().process_frame;c.manual();var cancelled_position:Vector3=v.camera.position
 await get_tree().create_timer(0.5).timeout
 if not check(v.camera.position.is_equal_approx(cancelled_position),"Manual input did not cancel turn transition"):return
 var button=app.find_child("RangedFraming",true,false)
 if not check(button!=null and not button.disabled and c.enabled,"Toggle not live/default ON"):return
 for angle in [0.0,PI/3,PI*2/3]:
  c.manual();v.camera.position=Vector3(0,30,32).rotated(Vector3.UP,angle);v.camera.look_at(Vector3.ZERO);v.camera.size=2
  await c.frame_attack(id,other)
  var rect:Rect2=v.get_viewport().get_visible_rect()
  for point in [a.position,b.position,a.position+Vector3.UP*2,b.position+Vector3.UP*2]:
   if not check(rect.has_point(v.camera.unproject_position(point)),"Ranged frame clips actor at rotated view"):return
  var before:=Time.get_ticks_msec();await c.frame_attack(id,other)
  if not check(Time.get_ticks_msec()-before<100,"Repeated shot unnecessarily reframes"):return
 a.position=Vector3(-30,0,0);b.position=Vector3(30,0,0)
 c.manual();v.camera.size=2;await c.frame_attack(id,other)
 if not check(absf(v.camera.size-c.maximum_zoom_size(v.camera))<0.001,"Long shot bypassed 18-hex zoom cap"):return
 c.active_id=id;v.controller.selected_id=other;c.turn_changed()
 var deadline:=Time.get_ticks_msec()+3000
 while c.framing and Time.get_ticks_msec()<deadline:await get_tree().process_frame
 if not check(absf(v.camera.size-2)<0.001,"Prior zoom not restored on actor change"):return
 button.button_pressed=false
 var zoom:float=v.camera.size;await c.frame_attack(id,other)
 if not check(not c.enabled and v.camera.size==zoom,"Disabled ranged toggle changed zoom"):return
 button.button_pressed=true
 c.frame_attack(id,other);await get_tree().process_frame;c.manual();var position:Vector3=v.camera.position
 await get_tree().create_timer(0.1).timeout
 if not check(v.camera.position.is_equal_approx(position) and not c.framing,"Manual camera did not cancel tween"):return
 c.set_process(false);c.manual();v.controller.selected_id=id;v.ai.quick_units[id]=true
 a.set_action("move");a.position=Vector3(10,0,0);c.focus(Vector3.ZERO);c.sample_id=""
 c._process(1.0/60)
 if not check(absf(c.center().x-10*(1-exp(-12.0/60)))<0.0001,"Source follow integration differs"):return
 # A manually controlled friendly must move the camera continuously, not jump at a margin.
 v.ai.quick_units.clear();unit.team="friendly"
 a.position=Vector3.ZERO;c.focus(Vector3.ZERO);c.sample_id=""
 var previous_center:Vector3=c.center()
 for frame in 180:
  a.position.x+=.05
  c._process(1.0/60)
  var current_center:Vector3=c.center()
  if not check(current_center.x>previous_center.x and current_center.x-previous_center.x<.051,"Manual follow stalled or snapped"):return
  previous_center=current_center
 if not check(a.position.x-c.center().x<.3,"Manual follow accumulated lag"):return
 var held:Vector3=v.camera.position;a.visible=false;c._process(1.0/60)
 if not check(v.camera.position==held,"Hidden actor moved camera"):return
 a.visible=true;a.set_action("idle");v.ai.quick_units.clear();c.set_process(true)
 c.cancel()
 await get_tree().process_frame
 await get_tree().process_frame
 print("COMBAT_CAMERA_PASS smooth ordinary turn, same-unit stability, turn cancellation, rotated fit, no repeat delay, next-actor zoom restore, HUD toggle, manual cancellation, source follow, continuous manual follow, hidden actor")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
