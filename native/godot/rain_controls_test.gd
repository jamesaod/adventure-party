extends SceneTree
func _initialize():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 app.preview.ai.enabled=false
 var slider=root.find_child("WeatherRAIN",true,false)
 assert(slider!=null)
 var effects=app.preview.outdoor_view.water_effects
 var waves=effects.circular_waves
 var reports=[]
 for amount in [25.,100.,0.]:
  slider.value=amount
  assert(is_equal_approx(effects.rain_intensity,amount/100.))
  var before:int=waves.emitted
  var started:=Time.get_ticks_msec()
  while Time.get_ticks_msec()-started<2500:await process_frame
  var count:int=waves.emitted-before
  reports.append({"slider":amount,"generated":count,"active":waves.events.size()})
  print("RAIN_UI_SAMPLE ",reports[-1]," processing=",effects.is_processing()," can=",effects.can_process()," paused=",paused," sites=",effects.visible_rain_points.size()," credit=",effects.rain_credit," elapsed=",effects.elapsed)
  if amount>0.:assert(count>=1 and waves.events.size()>0)
  else:assert(count==0 and waves.events.is_empty())
 print("RAIN_UI_PASS ",JSON.stringify(reports))
 root.get_node("EvaluationShutdown").shutdown()
