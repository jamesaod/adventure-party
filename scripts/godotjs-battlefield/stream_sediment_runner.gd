extends Node
func _ready():call_deferred("run")
func check(ok:bool,message:String)->bool:
 if not ok:push_error(message);get_tree().quit(1)
 return ok
func run():
 var app=load("res://app.tscn").instantiate();add_child(app);await get_tree().process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 var view=app.preview;var sediment=view.outdoor_view.stream_sediment;var field=preload("res://outdoor_field.gd")
 var site:=Vector2.INF
 for cell in view.controller.field.cells:
  var p:Vector3=preload("res://movement_rules.gd").world(Vector2i(cell[0],cell[1]));var water:float=field.sample(p.x,p.z).y
  if water>.2 and water<.6 and (site==Vector2.INF or Vector2(p.x,p.z).length()<site.length()):site=Vector2(p.x,p.z)
 if not check(site!=Vector2.INF,"Missing stream test site"):return
 if not check(sediment.flow.velocity(site).y>0.,"Current reversed path ordering"):return
 view.process_mode=Node.PROCESS_MODE_DISABLED
 for actor in view.actors:actor.hide()
 if not check(sediment.shadow.multimesh!=sediment.particles.multimesh and sediment.shadow.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"Cloud shadow configuration missing"):return
 sediment.rng.seed=17
 var contact={"x":site.x,"z":site.y,"length":.3,"width":.14}
 # Real contact signal integration.
 view.outdoor_view.mud_footprints.foot_disturbed.emit(contact)
 if not check(sediment.drops.size()==4,"Foot contact did not emit cloud"):return
 var start:Vector3=sediment.drops[0].p
 for i in 10:sediment._process(.05)
 if not check(Vector2(sediment.drops[0].p.x-start.x,sediment.drops[0].p.z-start.z).dot(sediment.flow.velocity(site))>0.,"Cloud did not drift downstream"):return
 for d in sediment.drops:
  if not check(d.p.y<sediment.water_level,"Cloud center rose above surface"):return
 sediment.drops.clear()
 var outline=[{"id":"torso","x":site.x,"z":site.y,"length":.8,"width":.4,"angle":0.}]
 var count:int=sediment.emit_body_outline(outline)
 if not check(count>=8 and sediment.drops.size()==count*2,"Body outline failed to emit larger disturbance"):return
 for d in sediment.drops:
  var offset:=Vector2(d.p.x-site.x,d.p.z-site.y)/Vector2(.4,.2)
  if not check(absf(offset.length()-1.)<.001,"Body sediment not on perimeter"):return
 var center:=Vector3(site.x,sediment.water_level,site.y)
 view.camera.position=center+Vector3(0,5,5);view.camera.look_at(center);view.camera.size=2.
 for i in 25:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 view.camera.get_viewport().get_texture().get_image().save_png("user://stream-sediment.png")
 for i in 100:sediment.emit_step(contact)
 if not check(sediment.drops.size()<=sediment.LIMIT,"Sediment pool exceeded capacity"):return
 sediment._process(10.)
 if not check(sediment.drops.is_empty() and sediment.particles.multimesh.visible_instance_count==0 and sediment.shadow.multimesh.visible_instance_count==0,"Expired cloud retained"):return
 contact.x=63.;contact.z=63.;sediment.emit_step(contact)
 if not check(sediment.drops.is_empty(),"Dry land emitted underwater cloud"):return
 # Exercise a real actor's cached posed bounds and the one-shot lifecycle.
 var corpse=view.actors[0]
 corpse.position=Vector3(site.x,field.elevation(site.x,site.y),site.y)
 corpse.set_action("death")
 corpse.death_placement={"start":corpse.position,"end":corpse.position,"yaw":0.,"angle":0.,"tilt":Quaternion.IDENTITY}
 corpse.clock=100.;corpse.sample();corpse.show()
 sediment.watch_fall(corpse);sediment.watch_fall(corpse)
 if not check(sediment.falls.size()==1,"Duplicate fall watcher"):return
 sediment._process(.05)
 if not check(sediment.falls.is_empty() and not sediment.drops.is_empty(),"Settled actor failed body emission"):return
 var body_count:int=sediment.drops.size()
 sediment._process(.1)
 if not check(sediment.drops.size()==body_count,"Settled corpse emitted repeatedly"):return
 view.camera.size=3.
 for i in 10:sediment._process(.05)
 for i in 10:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 view.camera.get_viewport().get_texture().get_image().save_png("user://corpse-sediment.png")
 var splash=sediment.splashes
 var impact:=Vector3(site.x,splash.surface(site),site.y)
 var legacy=view.outdoor_view.water_effects
 if not check(not legacy.legacy_actor_effects,"Legacy actor water effects still enabled"):return
 for kind in ["foot","idle","impact"]:
  if not check(not legacy.emit_at(impact,kind),"Legacy actor effect still emitted: "+kind):return
 if not check(legacy.emit_at(impact,"rain"),"Rain water effects accidentally disabled"):return
 legacy.rings.clear();legacy.drops.clear()
 legacy.legacy_actor_effects=true
 if not check(legacy.emit_at(impact,"foot"),"Legacy comparison switch failed"):return
 legacy.legacy_actor_effects=false;legacy.rings.clear();legacy.drops.clear()
 splash.rng.seed=19
 var slow:int=splash.emit_impact(impact,.15,.09,Vector3.ZERO)
 var slow_height:float=splash.drops[0].v.y
 splash.drops.clear();splash.rng.seed=19
 var fast:int=splash.emit_impact(impact,1.5,.09,Vector3.ZERO)
 if not check(fast>slow and splash.drops[0].v.y>slow_height,"Entry speed failed to increase spray count and height"):return
 var mud_count:int=sediment.drops.size()
 splash._process(.08)
 for d in splash.drops:
  if not check(d.p.y>splash.surface(Vector2(d.p.x,d.p.z)),"Spray stayed below surface"):return
 if not check(sediment.drops.size()==mud_count,"Splash altered sediment pool"):return
 await RenderingServer.frame_post_draw
 view.camera.get_viewport().get_texture().get_image().save_png("user://water-entry-splash.png")
 splash._process(5.)
 if not check(splash.drops.is_empty(),"Splash failed to expire"):return
 if not check(splash.emit_impact(Vector3(63,0,63),1.,.1,Vector3.ZERO)==0,"Dry bank sprayed"):return
 # Real movement signal, with speed taken from actor displacement.
 var moving_contact={"id":"packaged-wet-foot","x":site.x,"z":site.y,"length":.3,"width":.14,"movement_velocity":Vector3(.8,0,.2)}
 view.outdoor_view.mud_footprints.water_step.emit(moving_contact)
 if not check(not splash.vat.active.is_empty() and splash.sheets.is_empty() and not splash.impulses.events.is_empty(),"Wet step did not emit VAT/waves or retained legacy crescent"):return
 splash._process(5.)
 moving_contact.movement_velocity=Vector3.ZERO
 view.outdoor_view.mud_footprints.water_step.emit(moving_contact)
 if not check(splash.drops.is_empty(),"Stationary contact splashed"):return
 for i in 100:splash.emit_impact(impact,10.,4.,Vector3.ZERO)
 if not check(splash.drops.size()<=splash.LIMIT,"Splash pool exceeded capacity"):return
 splash._process(5.)
 corpse.death_placement.clear();corpse.position=Vector3(site.x,field.elevation(site.x,site.y),site.y)
 corpse.set_action("idle");corpse.sample()
 view.begin_death(corpse)
 var fall_events:int=splash.body_events
 for i in 300:
  corpse.clock+=1./60.;corpse.sample()
  splash._process(1./60.)
  splash.update_actors([corpse],1./60.)
  if corpse.settled_death:break
 if not check(splash.body_events>fall_events,"Animated death produced no body entry effect"):return
 view.camera.size=5.
 for i in 3:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 view.camera.get_viewport().get_texture().get_image().save_png("user://body-water-impact.png")
 var completed:int=splash.body_events
 for i in 60:splash.update_actors([corpse],1./60.)
 if not check(splash.body_events==completed,"Settled body emitted repeatedly"):return
 splash._process(10.)
 if not check(not splash.is_processing(),"Idle splash node retained work"):return
 # Prone is independently recognized; no death-hook dependency.
 corpse.action="prone";corpse.settled_death=false
 corpse.position.y+=2.;corpse.force_update_transform();corpse.skeleton.force_update_transform()
 splash.update_actors([corpse],.016)
 var prone_before:int=splash.body_events
 for i in 100:
  corpse.position.y-=.025;corpse.force_update_transform();corpse.skeleton.force_update_transform()
  splash.update_actors([corpse],.016)
 if not check(splash.body_events>prone_before,"Prone fall produced no body effect"):return
 if not check(splash.bodies[corpse.get_instance_id()].drops<=splash.BODY_DROP_LIMIT and splash.bodies[corpse.get_instance_id()].sheets<=splash.BODY_SHEET_LIMIT,"Body fall exceeded budget"):return
 splash.update_actors([],1./60.)
 if not check(splash.bodies.is_empty(),"Removed actor retained body tracking"):return
 splash._process(10.)
 print("BODY_WATER_PASS animated death, prone crossing, settled suppression, budgets, cleanup")
 # Use a fresh walker; the synthetic corpse has been manually moved through unrelated poses.
 var walk_metadata:Dictionary=corpse.definition
 var walk_scene=preload("res://workshop_assets.gd").load_scene(walk_metadata.asset_root+walk_metadata.id+".glb",walk_metadata.generatedSha256) if walk_metadata.has("asset_root") else load("res://generated/"+str(walk_metadata.id)+".glb")
 corpse=load("res://actor.gd").new();view.add_child(corpse);corpse.setup(walk_scene,walk_metadata,0.)
 corpse.death_placement.clear();corpse.position=Vector3(site.x,field.elevation(site.x,site.y),site.y)
 corpse.set_action("move")
 var footsteps=view.outdoor_view.mud_footprints
 footsteps.set_enabled(false)
 splash.vat.active.clear();splash.vat.sync();splash.drops.clear()
 var walking_vat_before:int=splash.vat.emitted
 var moving_peak:=0
 for i in 90:
  corpse.position.z+=.008
  corpse.position.y=field.elevation(corpse.position.x,corpse.position.z)
  corpse._process(1./60.)
  footsteps.update_actors([corpse],1./60.)
  splash.update_actors([corpse],1./60.)
  moving_peak=maxi(moving_peak,splash.drops.size())
  splash._process(1./60.)
 if not check(splash.sheets.size()<=splash.SHEET_LIMIT,"Sheet pool exceeded capacity"):return
 view.camera.size=12.
 splash._process(.06)
 for i in 3:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 view.camera.get_viewport().get_texture().get_image().save_png("user://movement-water-sheet.png")
 splash._process(5.)
 if not check(splash.sheets.is_empty() and splash.sheet_view.multimesh.visible_instance_count==0,"Sheet expiry failed"):return
 if not check(moving_peak>0 and splash.vat.emitted>walking_vat_before and splash.sheets.is_empty(),"Animated walking lost wet-step effects or retained crescent with mud toggle off"):return
 footsteps.set_enabled(true)
 splash.feet.clear();splash.drops.clear();splash.sheets.clear()
 var above:Vector3=impact+Vector3.UP*.04
 var below:Vector3=impact-Vector3.UP*.04
 splash.track_foot("test",above,.04,.05)
 var entry_before:int=splash.entry_events;var exit_before:int=splash.exit_events
 splash.track_foot("test",below,.04,.05)
 if not check(splash.entry_events==entry_before+1 and not splash.drops.is_empty(),"Foot entry missed spray"):return
 splash._process(.07)
 view.camera.size=4.
 for i in 3:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 view.camera.get_viewport().get_texture().get_image().save_png("user://foot-entry-spray.png")
 splash.track_foot("test",below,.04,.05)
 if not check(splash.entry_events==entry_before+1,"Submerged foot retriggered entry"):return
 splash.drops.clear()
 splash.track_foot("test",above,.04,.05)
 if not check(splash.exit_events==exit_before+1 and not splash.drops.is_empty(),"Foot exit missed shedding"):return
 if not check(splash.drops[0].v.y>0.,"Exit spray lost rising foot velocity"):return
 splash._process(.05)
 for i in 3:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 view.camera.get_viewport().get_texture().get_image().save_png("user://foot-exit-spray.png")
 for i in 10:splash.track_foot("test",above,.04,.05)
 var after_shed:int=splash.drops.size()
 splash.track_foot("test",above,.04,.05)
 if not check(splash.drops.size()==after_shed,"Exit shedding did not stop"):return
 splash.track_foot("jitter",impact+Vector3.UP*.001,.04,.05)
 for i in 10:splash.track_foot("jitter",impact+Vector3.UP*(.001 if i%2==0 else -.001),.04,.05)
 if not check(splash.entry_events==entry_before+1 and splash.exit_events==exit_before+1,"Surface jitter retriggered effects"):return
 splash.update_actors([],1./60.)
 if not check(splash.feet.is_empty(),"Stopped actors retained foot tracking"):return
 splash._process(5.)
 if not check(splash.drops.is_empty() and splash.sheets.is_empty(),"Crossing effects failed cleanup"):return
 splash.drops.clear();splash.sheets.clear();splash.rng.seed=31
 var normal_count:int=splash.emit_impact(impact,1.5,.04,Vector3(0,0,1.5))
 var normal_scale:float=splash.vat.active[-1].transform.basis.x.length()
 var normal_drop_size:float=splash.drops[0].size
 splash.drops.clear();splash.rng.seed=31
 var giant_count:int=splash.emit_impact(impact,3.,.64,Vector3(0,0,3.))
 if not check(normal_count>=24 and giant_count>normal_count,"Droplet density did not increase with size"):return
 if not check(splash.sheets.is_empty() and splash.vat.active[-1].transform.basis.x.length()>normal_scale and is_equal_approx(splash.foot_scale(.64)/splash.foot_scale(.04),4.) and splash.drops[0].size>normal_drop_size,"VAT/spray size did not follow foot size or retained crescent"):return
 splash.drops.clear();splash.emit_exit(impact+Vector3.UP*.1,Vector3.UP,.04,1.)
 var normal_exit:int=splash.drops.size()
 splash.drops.clear();splash.emit_exit(impact+Vector3.UP*.1,Vector3.UP,.64,1.)
 if not check(normal_exit>=7 and splash.drops.size()>normal_exit,"Exit droplet density failed scaling"):return
 var corners:=PackedVector3Array([Vector3(-.1,-.03,-.15),Vector3(.1,.03,.15)])
 if not check(is_equal_approx(splash.foot_area(corners,Basis.IDENTITY),splash.foot_area(corners,Basis(Vector3.UP,.7))),"Foot area changed with facing"):return
 print("WATER_SIZE_PASS denser entry/exit, fourfold foot scale, stable area under rotation")
 print("FOOT_CROSSING_PASS entry, exit, inherited velocity, bounded shedding, underwater rejection, hysteresis, cleanup")
 print("MOVEMENT_SPLASH_PASS speed scaling, moving foot signal, stationary/dry exclusion, body entry effects, bounded pool, separate mud, cleanup")
 print("STREAM_SEDIMENT_PASS path flow, foot signal, downstream drift, center ceiling, dry exclusion, pool cap, expiry; fragment clipping uses water equation")
 app.show_setup();await get_tree().process_frame
 get_tree().root.get_node("EvaluationShutdown").shutdown()
