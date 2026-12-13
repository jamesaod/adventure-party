extends SceneTree
const SCALE=preload("res://render_scale.gd").AUTHORED_TO_WORLD
func _initialize()->void:call_deferred("run")
func frame()->void:
 await process_frame
 if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func run()->void:
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false;view.set_process_unhandled_input(false);view.set_process(false)
 var fx=view.outdoor_view.stream_sediment.splashes
 fx.rng.seed=83001
 var Field=load("res://outdoor_field.gd")
 var wet:=Vector3.ZERO;var depth:=0.
 for x in range(-120,121):
  var sample:Vector2=Field.sample(x*.1,0)
  if sample.y>.05 and (depth==0. or absf(sample.y-.12)<absf(depth-.12)):depth=sample.y;wet=Vector3(x*.1,0,0)
 assert(depth>.05);wet.y=fx.surface(Vector2(wet.x,wet.z))
 view.camera.size=7.;view.camera.position=wet+Vector3(0,8,9);view.camera.look_at(wet)
 var before:int=fx.vat.emitted
 fx.emit_impact(Vector3(30,0,30),1.,.02,Vector3.FORWARD)
 assert(fx.vat.emitted==before,"Dry ground emitted VAT")
 # Deterministic posed-foot crossing exercises entry, exit and teleport guards.
 fx.track_foot("fixture",wet+Vector3.UP*.05,.02,.05)
 fx.track_foot("fixture",wet-Vector3.UP*.02,.02,.05)
 assert(fx.vat.emitted==before+1 and fx.entry_events>0)
 fx.track_foot("fixture",wet+Vector3.UP*.03,.02,.05)
 assert(fx.vat.emitted==before+1 and fx.exit_events>0 and not fx.drops.is_empty())
 before=fx.vat.emitted
 fx.track_foot("fixture",wet+Vector3.UP*4.,.02,.05)
 assert(fx.vat.emitted==before,"Teleport emitted splash")
 var cutoffs:Vector2=fx.particles.material_override.get_shader_parameter("refraction_radius")
 var under_cutoff:=0;var partial:=0;var full:=0;var largest:=0.0
 for drop in fx.drops:
  var radius:float=float(drop.size)*.5/SCALE;largest=maxf(largest,radius)
  if radius<cutoffs.x:under_cutoff+=1
  elif radius<cutoffs.y:partial+=1
  else:full+=1
 print("WATER_DROPLET_CUTOFF_MEASURE ",JSON.stringify({"white":under_cutoff,"partial":partial,"full_refraction":full,"largest_authored_radius":largest}))
 assert(full>0 and under_cutoff>0,"Actual game droplets must include both fine spray and refracting large drops")
 assert(fx.impulses.events.size()>0)
 assert(fx.particles.multimesh.mesh is SphereMesh,"Droplets lost their 3D lens geometry")
 assert(fx.particles.material_override.get_shader_parameter("refraction_enabled")==true,"Droplet refraction disabled")
 # Submerged grounded steps must use new effects, with no legacy crescent or duplicate.
 var grounded_before:int=fx.vat.emitted
 var wave_before:int=fx.impulses.emitted
 var contact:Dictionary={"id":"grounded-fixture","x":wet.x,"z":wet.z,"length":.2,"width":.1,"movement_velocity":Vector3.FORWARD}
 fx.emit_step(contact)
 assert(fx.vat.emitted==grounded_before+1 and fx.impulses.emitted==wave_before+1,"Submerged ground contact lost new effects")
 assert(fx.sheets.is_empty(),"Grounded foot still emitted legacy crescent")
 fx.emit_step(contact)
 assert(fx.vat.emitted==grounded_before+1,"Duplicate ground contact emitted twice")
 for actor in view.actors:
  actor.set_process(false);actor.set_action("idle")
 var crowd:Array=[]
 var definition:Dictionary=app.catalog["orc-warrior"]
 var scene=preload("res://workshop_assets.gd").load_scene(definition.asset_root+definition.id+".glb",definition.generatedSha256) if definition.has("asset_root") else load("res://generated/orc-warrior.glb")
 for i in 40:
  var actor=load("res://actor.gd").new();view.add_child(actor);actor.setup(scene,definition,float(i)/40.)
  actor.set_process(false);actor.set_action("move");actor.ground_sampler=Field.elevation
  crowd.append(actor);view.views["water-crowd-"+str(i)]=actor
 var times:Array[float]=[];var last:int=Time.get_ticks_usec();var entries_before:int=fx.entry_events
 for tick in 180:
  for i in crowd.size():
   var actor=crowd[i]
   actor.position=view.grounded_position(Vector3(wet.x+(i%5-2)*.2,0,wet.z+(i/5-4)*.3+float(tick)*.006))
   actor._process(1./60.)
  fx.update_actors(crowd,1./60.)
  await frame()
  var now:int=Time.get_ticks_usec()
  if tick>30:times.append(float(now-last)/1000.)
  last=now
  assert(fx.vat.active.size()<=48 and fx.impulses.events.size()<=24 and fx.drops.size()<=768)
  if tick==75 and DisplayServer.get_name()!="headless":root.get_texture().get_image().save_png("user://water-vat-crowd.png")
 assert(fx.entry_events>entries_before and fx.exit_events>1,"Animated crowd did not enter and leave water")
 # Close inspection of the shared lab VAT on the actual stream.
 for actor in crowd:actor.visible=false;actor.set_action("idle")
 fx.vat.active.clear();fx.vat.sync()
 var inspect_point:=Vector3(4.1,fx.surface(Vector2(4.1,0)),0)
 view.camera.size=3.5;view.camera.position=inspect_point+Vector3(0,2,3);view.camera.look_at(inspect_point)
 for i in 5:
  fx.vat.emit_at(inspect_point+Vector3(0,0,(i-2)*.45),Vector3.FORWARD*(.4 if i==4 else 1.3),.02,[.14,.14,.06,.22,.14][i])
 fx.vat._process(.15);fx.vat.set_process(false)
 fx.impulses.emit_at(inspect_point);fx.impulses._process(.3);fx.impulses.set_process(false)
 await frame();await frame()
 if DisplayServer.get_name()!="headless":root.get_texture().get_image().save_png("user://water-vat-variants.png")
 var culled_before:int=fx.vat.culled
 fx.vat.emit_at(Vector3(1000,0,1000),Vector3.FORWARD,.02,.14)
 assert(fx.vat.culled==culled_before+1,"Distance LOD did not reject distant VAT")
 # Saturation and each variant: compare fixed capacity and idle release.
 for i in 120:
  fx.vat.emit_at(wet,Vector3.FORWARD*(.4 if i%5==0 else 1.3),.02,[.14,.06,.22][i%3])
  fx.impulses.emit_at(wet)
 assert(fx.vat.active.size()<=48 and fx.impulses.events.size()==24)
 for item in fx.vat.variants.values():assert(item.view.multimesh.instance_count==48)
 fx.vat._process(3.);fx.impulses._process(3.)
 assert(fx.vat.active.is_empty() and fx.impulses.events.is_empty())
 for item in fx.vat.variants.values():assert(item.view.multimesh.visible_instance_count==0)
 assert(not fx.vat.is_processing() and not fx.impulses.is_processing())
 times.sort()
 print("WATER_VAT_MEASURE ",JSON.stringify({"actors":40,"entries":fx.entry_events,"exits":fx.exit_events,"vat_emissions":fx.vat.emitted,"texture_mib":float(fx.vat.texture_bytes)/1048576.,"median_frame_ms":times[times.size()/2],"p95_frame_ms":times[int(times.size()*.95)],"note":"Real battlefield presentation load, shared Orc assets; not 40 unique models or AI throughput"}))
 var weak:WeakRef=weakref(fx.vat);app.show_setup();await frame();await frame()
 assert(weak.get_ref()==null,"VAT pool survived teardown")
 print("WATER_VAT_GATE_PASS: dry rejection, entry/withdrawal, teleport guard, actual animated 40-actor battlefield, capacity, expiry, idle and teardown")
 quit()
