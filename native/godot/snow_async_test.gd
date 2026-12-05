extends SceneTree
func _initialize():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false;var snow=view.outdoor_view.snow_system
 while not snow.ready_field:await process_frame
 snow.show_flakes=false;snow.intensity=1
 var frames:Array[float]=[];var last:=Time.get_ticks_usec();var start:=last;var next_report:=5.0
 while Time.get_ticks_usec()-start<30000000:
  await process_frame
  var now:=Time.get_ticks_usec();frames.append((now-last)/1000.0);last=now
  var elapsed:float=(now-start)/1000000.0
  if elapsed>=next_report:print("SNOW_THROUGHPUT t=",elapsed," stats=",snow.last_stats);next_report+=5
 snow.intensity=0
 var drain:=Time.get_ticks_usec();var deadline:=drain+120000000
 while Time.get_ticks_usec()<deadline:
  await process_frame
  if not snow.busy and snow.kernel.grain_credit<1 and snow.earned_snow==0:break
 frames.sort()
 print("SNOW_ASYNC_FRAMES median=",frames[frames.size()/2]," p95=",frames[int(frames.size()*.95)]," drain_seconds=",(Time.get_ticks_usec()-drain)/1000000.0," pending=",snow.kernel.grain_credit)
 assert(snow.kernel.grain_credit<1,"Earned snowfall did not drain")
 app.show_setup();await process_frame;print("SNOW_ASYNC_PASS retained accumulation drained after stopping snowfall");quit()
