extends SceneTree
func _initialize():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 app.preview.ai.enabled=false
 var snow=app.preview.outdoor_view.snow_system
 while not snow.ready_field:await process_frame
 assert(snow.kernel.v8_bridge!=null)
 var slider=app.find_child("WeatherSNOW",true,false)
 snow.show_flakes=true;slider.value=100
 var frames:Array[float]=[];var edits:Array[float]=[];var max_pending:=0.0;var last:=Time.get_ticks_usec();var start:=last;var next_report:=10.0;var next_edit:=1.0
 while Time.get_ticks_usec()-start<120000000:
  await process_frame
  var now:=Time.get_ticks_usec();frames.append((now-last)/1000.0);last=now
  var elapsed:float=(now-start)/1000000.0
  max_pending=maxf(max_pending,snow.last_stats.get("pending_grains",0))
  if elapsed>=next_edit:
   var edit:=Time.get_ticks_usec();slider.value=0;assert(snow.intensity==0);slider.value=100
   snow.command("depth",0.5);snow.command("depth",-0.5)
   assert(snow.intensity==1 and snow.depth_offset==0)
   edits.append((Time.get_ticks_usec()-edit)/1000.0);next_edit+=1
  if elapsed>=next_report:print("SNOW_V8_SUSTAINED t=",elapsed," stats=",snow.last_stats);next_report+=10
 slider.value=0
 var stop:=Time.get_ticks_usec()
 while Time.get_ticks_usec()-stop<10000000:
  await process_frame
  if not snow.busy and snow.kernel.grain_credit<1 and snow.earned_snow==0:break
 var drain:float=(Time.get_ticks_usec()-stop)/1000000.0
 assert(snow.kernel.grain_credit<1,"Helper did not keep up")
 frames.sort();edits.sort()
 print("SNOW_V8_SUSTAINED_PASS setup_ms=",snow.setup_ms," median_ms=",frames[frames.size()/2]," p95_ms=",frames[int(frames.size()*.95)]," p99_ms=",frames[int(frames.size()*.99)]," max_ms=",frames[-1]," control_max_ms=",edits[-1]," max_pending=",max_pending," drain_seconds=",drain)
 app.show_setup();await process_frame;quit()
