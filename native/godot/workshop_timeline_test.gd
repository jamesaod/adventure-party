extends SceneTree
func _initialize():call_deferred("run")
func run():
 var host:Node=root.get_node("WorkshopLogic")
 var fixtures:Array=JSON.parse_string(FileAccess.get_file_as_string("res://workshop-timeline-fixtures.json"))
 for fixture in fixtures:
  var actual=JSON.parse_string(host.call("query",JSON.stringify(fixture.q)))
  if not same(actual,fixture.expected):fail("Embedded JS differs from browser for "+JSON.stringify(fixture.q));return
 var rail=preload("res://workshop_timeline.gd").new();root.add_child(rail);rail.size=Vector2(600,90);rail.set_model(fixtures[0].q.model)
 var extent:float=rail.layout.extent
 var key:=InputEventKey.new();key.pressed=true;key.keycode=KEY_END
 rail.marker_input("draw",key)
 if float(rail.handle("draw").value)>=float(rail.handle("release").value):fail("Bow events crossed");return
 key.keycode=KEY_RIGHT;key.shift_pressed=true;rail.marker_input("clip:start",key)
 if absf(rail.model.segments[0].start-0.6)>0.00001:fail("Shift-arrow did not move trim by .1 source seconds");return
 if rail.layout.extent!=extent:fail("Trimming changed full source ruler");return
 if absf(rail.value)>0.00001:fail("Editing trim start did not seek the edited source handle");return
 var interactions:=[0];rail.interaction_started.connect(func():interactions[0]+=1)
 key.keycode=KEY_END;rail._gui_input(key)
 if interactions[0]!=1 or rail.value!=rail.max_value:fail("Keyboard seek did not pause and seek playback");return
 rail.set_model(fixtures[0].q.model);await process_frame
 var marker:Button=rail.markers["clip:start"]
 var from:Vector2=marker.get_global_rect().get_center()
 var motion:=InputEventMouseMotion.new();motion.position=from;motion.global_position=from;root.push_input(motion,true)
 var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;press.position=from;press.global_position=from;root.push_input(press,true)
 await process_frame
 if rail.dragging!="clip:start":fail("Pointer press did not capture trim handle");return
 var destination:=Vector2(rail.size.x*0.25,from.y)
 motion=InputEventMouseMotion.new();motion.position=destination;motion.global_position=destination;motion.button_mask=MOUSE_BUTTON_MASK_LEFT;root.push_input(motion,true)
 press=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=false;press.position=destination;press.global_position=destination;root.push_input(press,true)
 await process_frame
 if not rail.dragging.is_empty() or absf(rail.model.segments[0].start-1.0)>0.02:fail("Pointer drag did not preserve full-source coordinates: "+str(rail.model.segments[0].start));return
 rail.free();await process_frame
 print("PASS ",fixtures.size()," embedded-V8/browser timeline cases plus native keyboard handles and source-ruler stability")
 quit()
func same(a:Variant,b:Variant)->bool:
 if (a is float or a is int) and (b is float or b is int):return absf(float(a)-float(b))<0.000001
 if a is Dictionary and b is Dictionary:
  if a.size()!=b.size():return false
  for key in a:
   if not b.has(key) or not same(a[key],b[key]):return false
  return true
 if a is Array and b is Array:
  if a.size()!=b.size():return false
  for i in a.size():
   if not same(a[i],b[i]):return false
  return true
 return a==b
func fail(reason:String):push_error(reason);quit(1)
