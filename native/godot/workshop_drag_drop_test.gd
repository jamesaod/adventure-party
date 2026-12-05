extends SceneTree
var received:=""
func _initialize():call_deferred("run")
func run():
 var host:=Control.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var clip=preload("res://workshop_clip_button.gd").new();host.add_child(clip);clip.position=Vector2(30,30);clip.size=Vector2(200,60);clip.text="Original source clip";clip.clip_id="test-clip";clip.loaded=true
 var slot=preload("res://workshop_assignment_slot.gd").new();host.add_child(slot);slot.position=Vector2(330,30);slot.size=Vector2(220,150)
 slot.valid_clip=func(id):return id=="test-clip"
 slot.clip_dropped.connect(on_drop)
 var label:=Label.new();label.text="Drop Idle here";slot.add_child(label)
 for i in 4:await process_frame
 move(Vector2(60,50),false);button(Vector2(60,50),true)
 move(Vector2(100,50),true)
 if not root.gui_is_dragging():fail("Loaded clip did not start native pointer drag");return
 var target:Vector2=label.get_global_rect().get_center()
 move(target,true)
 button(target,false)
 if received!="test-clip":fail("Pointer drop over assignment content did not reach slot");return
 clip.loaded=false;received=""
 move(Vector2(60,50),false);button(Vector2(60,50),true);move(Vector2(100,50),true)
 if root.gui_is_dragging():fail("Unloaded library clip started a drag");return
 button(Vector2(100,50),false);host.free();await process_frame
 print("PASS native pointer animation drag/drop, child content hit and unloaded-clip guard")
 quit()
func move(p:Vector2,held:bool):
 var event:=InputEventMouseMotion.new();event.position=p;event.global_position=p;event.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0;event.relative=Vector2(40,0);root.push_input(event,true)
func button(p:Vector2,pressed:bool):
 var event:=InputEventMouseButton.new();event.position=p;event.global_position=p;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed;root.push_input(event,true)
func fail(reason:String):push_error(reason);quit(1)
func on_drop(id:String):received=id
