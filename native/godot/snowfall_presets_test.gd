extends SceneTree
func _initialize():call_deferred("run")
func run():
 create_timer(120).timeout.connect(func():quit(2))
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter(true);app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var snow=app.preview.outdoor_view.snow_system
 while not snow.ready_field:await process_frame
 var slider=root.find_child("WeatherSNOW",true,false)
 var gauge=root.find_child("WorldSnowGauge",true,false)
 assert(slider!=null and gauge!=null);assert(slider.max_value==300)
 slider.value=300.;assert(snow.intensity==3.)
 var selector=root.find_child("SnowfallAppearance",true,false)
 assert(selector!=null)
 var initial_depth:float=snow.gpu_trial.stats.get("baseline_inches",0.)
 for style in range(4):
  selector.select(style);selector.item_selected.emit(style)
  assert(snow.snowfall_style==style and snow.intensity==3.)
  for zoom in [3.5,12.,25.]:
   app.preview.combat_camera.manual();app.preview.camera.size=zoom
   var times:Array=[]
   var sample_start:=Time.get_ticks_usec()
   while Time.get_ticks_usec()-sample_start<2000000:
    var tick:=Time.get_ticks_usec();await process_frame;times.append((Time.get_ticks_usec()-tick)/1000.)
   times.sort()
   print("SNOW_STYLE_TIMING style=",style," zoom=",zoom," median_ms=",times[times.size()/2]," p95_ms=",times[int(times.size()*.95)])
   await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_png("user://snowfall-style-"+str(style)+"-"+str(zoom)+".png")
 snow.command("clear");await create_timer(.5).timeout
 var before:int=snow.cursor;var start:=Time.get_ticks_usec()
 await create_timer(10.).timeout
 snow.paused=true;await create_timer(.3).timeout
 var elapsed:float=(Time.get_ticks_usec()-start)/1000000.-.3
 var depth:float=snow.gpu_trial.stats.baseline_inches
 assert(absf(depth-.3)<.015,"300% accumulation rate incorrect")
 assert(snow.cursor-before>300000,"Visual particles were capped below tripled base rate")
 assert(gauge.depth_label.text.contains("inches") and gauge.rate_label.text.contains("PAUSED"))
 var rect:Rect2=gauge.get_rect();assert(rect.end.x<=gauge.get_parent().size.x and rect.end.y<=gauge.get_parent().size.y)
 assert(gauge.mouse_filter==Control.MOUSE_FILTER_IGNORE)
 await RenderingServer.frame_post_draw;root.get_texture().get_image().save_png("user://snow-gauge.png")
 print("SNOW_GAUGE_PASS depth=",depth," seconds=",elapsed," spawned=",snow.cursor-before," gauge=",gauge.depth_label.text)
 snow.command("clear");await create_timer(.3).timeout
 assert(gauge.gauge.value==0.)
 app.show_setup();await process_frame;await process_frame;root.get_node("EvaluationShutdown").shutdown()
