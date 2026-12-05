extends Node
var validation_failed:=false
func verify(ok:bool,message:String="Sustained snowfall assertion")->void:
 if not ok:
  validation_failed=true;push_error(message);get_tree().quit(1)
var sampling:=false
var frame_times:Array[float]=[]
var last_frame:=0
func _ready():call_deferred("run")
func _process(_delta):
 if sampling:
  var now:=Time.get_ticks_usec();frame_times.append((now-last_frame)/1000.0);last_frame=now
 return
func click(control:Control,fraction:float=0.5):
 var point:=control.get_global_rect().position+Vector2(control.size.x*fraction,control.size.y*0.5)
 var motion:=InputEventMouseMotion.new();motion.position=point;get_tree().root.push_input(motion,true)
 for down in [true,false]:
  var event:=InputEventMouseButton.new();event.position=point;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=down
  get_tree().root.push_input(event,true);await get_tree().process_frame
func run():
 get_tree().create_timer(300).timeout.connect(func():push_error("SUSTAINED_TIMEOUT");get_tree().quit(2))
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 var view=app.preview;view.ai.enabled=false
 var snow=view.outdoor_view.snow_system
 var deadline:=Time.get_ticks_msec()+120000
 while not snow.ready_field and Time.get_ticks_msec()<deadline:await get_tree().process_frame
 verify(snow.ready_field)
 var slider=app.find_child("WeatherSNOW",true,false)
 var add=app.find_child("SnowAdd",true,false)
 var scroll=app.find_child("EnvironmentScroll",true,false)
 var actor:Node3D=view.views.values()[0]
 actor.set_action("move")
 slider.value=100
 var edits:Array[float]=[];var mouse:Array[float]=[];var max_pending:=0.0;var start:=Time.get_ticks_usec();var next_edit:=1.0;var next_report:=10.0;var next_mouse:=15.0
 last_frame=start;sampling=true
 var duration:=120.0
 for argument in OS.get_cmdline_user_args():
  if argument.begins_with("--sustained-seconds="):duration=maxf(20.0,float(argument.get_slice("=",1)))
 while Time.get_ticks_usec()-start<duration*1000000:
  await get_tree().process_frame
  var elapsed:float=(Time.get_ticks_usec()-start)/1000000.0
  if elapsed<30:
   actor.position.x=-10+sin(elapsed*0.2)*2
   actor.position.z=cos(elapsed*0.2)*1.5
   actor.position.y=preload("res://outdoor_field.gd").elevation(actor.position.x,actor.position.z)
  elif actor.get_meta("eval_stopped",false)==false:
   actor.set_action("idle");actor.set_meta("eval_stopped",true)
  max_pending=maxf(max_pending,snow.last_stats.get("pending_grains",0))
  verify(snow.last_stats.get("helper_error","").is_empty())
  if elapsed>=next_edit:
   var t:=Time.get_ticks_usec();slider.value=0;verify(snow.intensity==0);slider.value=100
   snow.command("depth",0.5);snow.command("depth",-0.5)
   verify(snow.intensity==1 and snow.depth_offset==0)
   edits.append((Time.get_ticks_usec()-t)/1000.0);next_edit+=1
  if elapsed>=next_mouse:
   scroll.ensure_control_visible(add);await get_tree().process_frame;await get_tree().process_frame
   var t:=Time.get_ticks_usec();await click(add)
   if snow.depth_offset!=0.5:
    print("MOUSE_FAILURE depth=",snow.depth_offset," rect=",add.get_global_rect()," viewport=",get_tree().root.size," disabled=",add.disabled," elapsed=",elapsed)
    get_tree().root.get_texture().get_image().save_png("user://mouse-failure.png")
    get_tree().quit(1);return
   mouse.append((Time.get_ticks_usec()-t)/1000.0);snow.command("depth",-0.5)
   scroll.ensure_control_visible(slider);await get_tree().process_frame;await get_tree().process_frame
   await click(slider,0.3);verify(snow.intensity<0.5);slider.value=100
   next_mouse+=15
  if elapsed>=next_report:
   print("JS_BATTLEFIELD_PROGRESS t=",elapsed," stats=",snow.last_stats);next_report+=10
 sampling=false;slider.value=0
 var stop:=Time.get_ticks_usec()
 while Time.get_ticks_usec()-stop<15000000:
  await get_tree().process_frame
  if not snow.busy and snow.kernel.grain_credit<1 and snow.earned_snow==0:break
 var drain:float=(Time.get_ticks_usec()-stop)/1000000.0
 verify(snow.kernel.grain_credit<1,"Accumulation backlog did not drain")
 snow.paused=true
 while snow.busy:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 verify(snow.texture.get_image().get_data()==snow.kernel.coats,"Snow/track CPU GPU mismatch")
 frame_times.sort();edits.sort();mouse.sort()
 var result:Dictionary={"setup_ms":snow.setup_ms,"cached":snow.setup_cached,"frames":frame_times.size(),"median_ms":frame_times[frame_times.size()/2],"p95_ms":frame_times[int(frame_times.size()*.95)],"p99_ms":frame_times[int(frame_times.size()*.99)],"max_ms":frame_times[-1],"direct_control_max_ms":edits[-1],"mouse_two_frames_max_ms":mouse[-1],"max_pending":max_pending,"drain_seconds":drain,"gpu_cpu_exact":true}
 var file:=FileAccess.open("user://js-battlefield-results.json",FileAccess.WRITE);file.store_string(JSON.stringify(result,"  "));file.close()
 if validation_failed:get_tree().quit(1);return
 print("JS_BATTLEFIELD_SUSTAINED_PASS ",JSON.stringify(result))
 app.show_setup();await get_tree().process_frame;await get_tree().process_frame
 verify(not is_instance_valid(snow))
 var host=get_tree().root.get_node('SnowJS')
 var until:=Time.get_ticks_msec()+10000
 while int(host.call('active_sessions'))>0 and Time.get_ticks_msec()<until:await get_tree().process_frame
 verify(int(host.call('active_sessions'))==0)
 if validation_failed:get_tree().quit(1);return
 print("JS_BATTLEFIELD_TEARDOWN_PASS");get_tree().quit()
