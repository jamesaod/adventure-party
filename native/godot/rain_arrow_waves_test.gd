extends SceneTree
func _initialize():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 app.preview.ai.enabled=false
 var outdoor=app.preview.outdoor_view
 var effects=outdoor.water_effects
 var waves=outdoor.stream_sediment.splashes.impulses
 assert(effects.circular_waves==waves)
 var point:=Vector3(4.1,0.,0.)
 assert(effects.water_hit(point)!=null)
 waves.events.clear();effects.rings.clear();effects.drops.clear()
 assert(effects.emit_at(point,"rain"))
 assert(effects.emit_at(point,"arrow"))
 assert(waves.events.size()==2 and effects.rings.is_empty() and effects.drops.is_empty())
 assert(waves.events[0].size<waves.events[1].size)
 var origin:Vector2=waves.events[1].p
 var velocity:Vector2=waves.events[1].velocity
 assert(velocity.length()>0.)
 waves._process(.1)
 assert(waves.events[1].p.distance_to(origin+velocity*.1)<.00001)
 for i in 100:effects.emit_at(point,"rain")
 assert(waves.events.size()<=24)
 assert(waves.events.filter(func(e):return e.kind=="rain").size()<=16)
 assert(waves.events.filter(func(e):return e.kind=="arrow").size()==1)
 var dry:=Vector3(30,0,30)
 assert(not effects.emit_at(dry,"arrow"))
 waves.events.clear();effects.rain_intensity=1.
 for i in 20:effects._process(.1);waves._process(.1)
 assert(not waves.events.is_empty() and effects.rings.is_empty())
 effects.rain_intensity=0.;waves._process(2.)
 assert(waves.events.is_empty() and not waves.is_processing())
 print("RAIN_ARROW_WAVES_PASS routing, sizes, downstream drift, dry rejection, rain scheduling, priority, bounds, expiry")
 root.get_node("EvaluationShutdown").shutdown()
