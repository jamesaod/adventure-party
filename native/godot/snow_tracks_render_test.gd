extends SceneTree
func _initialize():call_deferred("run")
func run():
 var k=preload("res://snow_kernel.gd").new()
 var stream:=PackedFloat32Array();stream.resize(8*8*4);stream.fill(0)
 var wear:=PackedByteArray();wear.resize(8*8*4);wear.fill(0)
 var shore:=PackedFloat32Array();shore.resize(64);shore.fill(1)
 k.configure({"size":8,"bounds":Vector4(0,0,8,8),"rect":Rect2(0,0,8,8),"stream":stream,"wear":wear,"shore":shore,"brushes":JSON.parse_string(FileAccess.get_file_as_string("res://generated/outdoor/snow-brushes.json"))})
 for j in 2000:
  k.deposit(j%64,true)
  if k.missing_counts[0]>0:
   for i in 64:assert(k.coats[i*4+1]==0 and k.coats[i*4+2]==0)
  elif k.missing_counts[1]>0:
   for i in 64:assert(k.coats[i*4+2]==0)
 assert(k.missing_counts[0]==0 and k.missing_counts[1]==0)
 k.execute({"commands":[{"type":"clear"}]})
 k.adjust(0.5);assert(abs(k.effective_depth(0)/0.1524-0.5)<0.03)
 k.adjust(-0.5);assert(k.effective_depth(0)==0)

 # Resolve boot-sized features in a small physical test field.
 k.configure({"size":8,"bounds":Vector4(-0.08,-0.08,0.16,0.16),"rect":Rect2(-0.08,-0.08,0.16,0.16),"stream":stream,"wear":wear,"shore":shore,"brushes":JSON.parse_string(FileAccess.get_file_as_string("res://generated/outdoor/snow-brushes.json"))})
 k.adjust(2)
 var before:PackedByteArray=k.coats.duplicate()
 var foot:Dictionary={"id":"boot","x":0.01,"z":0.01,"length":0.133,"width":0.054,"angle":0.0,"time":0.1,"clearance":0.4}
 k.stamp_foot(foot);assert(k.coats==before,"Airborne foot carved snow")
 foot.time=0.2;foot.clearance=0.0;k.stamp_foot(foot)
 assert(k.coats[(4*8+4)*4+3]>0 and k.coats[(1*8+4)*4+3]==0,"Boot width not respected")
 for i in 64:
  for c in 3:assert(k.coats[i*4+c]==before[i*4+c],"Footsteps removed accumulated load")
 var history:PackedByteArray=k.coats.duplicate()
 k.update_shelter([{"x":0.01,"y":0.01,"radius":0.1,"core":0.26,"irregular":true}])
 assert(k.exposure[4*8+4]==0 and k.coats==history,"Shelter erased retained snow")
 k.update_shelter([]);assert(k.exposure[4*8+4]==255 and k.coats==history,"Winter changed retained snow")
 var body:=PackedVector2Array([Vector2(-0.03,-0.03),Vector2(0.06,-0.03),Vector2(0.0,0.06)])
 k.stamp_body(body)
 var body_before:PackedByteArray=k.coats.duplicate()
 k.execute({"paused":true})
 assert(not k.corpse_pixels.is_empty())
 for i in k.corpse_pixels:
  assert(k.coats[i*4+3]==255)
  for c in 3:assert(k.coats[i*4+c]==body_before[i*4+c],"Body erased snow coating")
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false;view.set_process_unhandled_input(false)
 var system=view.outdoor_view.snow_system
 var deadline:=Time.get_ticks_msec()+120000
 while not system.ready_field and Time.get_ticks_msec()<deadline:await process_frame
 assert(system.ready_field,"Snow worker initialization timed out")
 var slider=app.find_children("WeatherSNOW","HSlider",true,false)[0];slider.value=100
 var start:=Time.get_ticks_msec()
 while Time.get_ticks_msec()-start<4000:await process_frame
 print("SNOW_ACTIVE_STATS ",system.last_stats)
 assert(system.last_stats.flakes>0 and system.last_stats.flakes<=20480)
 assert(system.last_stats.first_missing<system.last_stats.eligible)
 system.paused=true
 while system.busy:await process_frame
 system.command("clear")
 while not system.commands.is_empty() or system.busy:await process_frame
 assert(system.texture.get_image().get_data().count(0)==system.SIZE*system.SIZE*4)
 system.command("depth",2.5)
 while not system.commands.is_empty() or system.busy:await process_frame
 assert(system.depth_offset==2.5)
 system.command("clear")
 view.outdoor_view.set_season("Winter")
 system.command("depth",2.0)
 while not system.commands.is_empty() or system.busy:await process_frame
 var actor:Node3D=view.views.values()[0]
 assert(not actor.snow_foot_shapes.is_empty())
 actor.position=Vector3(-10,preload("res://outdoor_field.gd").elevation(-10,0),0)
 view.outdoor_view.get_node("Trees").visible=false
 actor.set_action("move")
 view.camera.size=3.5;view.camera.position=Vector3(-9,5,5);view.camera.look_at(Vector3(-9,0,0))
 var walk_start:=Time.get_ticks_msec()
 while Time.get_ticks_msec()-walk_start<2500:
  actor.position.x=-10+float(Time.get_ticks_msec()-walk_start)*0.0008
  actor.position.y=preload("res://outdoor_field.gd").elevation(actor.position.x,actor.position.z)
  await process_frame
 actor.set_action("idle")
 for enabled in [false,true]:
  view.camera.size=3.5
  view.outdoor_view.ground_material.set_shader_parameter("per_pixel_tracks",enabled)
  await process_frame;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("res://../../.local/g077-walk-"+str(enabled)+".png")
  for zoom in [3.5,10.0,40.0]:
   view.camera.size=zoom
   for warm in 10:await process_frame
   var samples:Array[float]=[];var last:=Time.get_ticks_usec();var deadline_frames:=last+1000000
   while Time.get_ticks_usec()<deadline_frames:
    await process_frame
    var now:=Time.get_ticks_usec();samples.append((now-last)/1000.0);last=now
   samples.sort();print("TRACK_RENDER_PROFILE enabled=",enabled," zoom=",zoom," median_ms=",samples[samples.size()/2]," p95_ms=",samples[int(samples.size()*.95)])
 view.camera.size=3.5

 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://../../.local/g069-tracks.png")
 print("SNOW_FOOT_SHAPES ",actor.snow_contacts())
 system.command("depth",2.0)
 while not system.commands.is_empty() or system.busy:await process_frame
 view.begin_death(actor)
 var settle_deadline:=Time.get_ticks_msec()+10000
 while not actor.settled_death and Time.get_ticks_msec()<settle_deadline:await process_frame
 assert(actor.settled_death,"Corpse did not settle within 10 seconds")
 var corpse_deadline:=Time.get_ticks_msec()+1500
 while Time.get_ticks_msec()<corpse_deadline:await process_frame
 assert(system.corpse_sent.has(actor.get_instance_id()))
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://../../.local/g070-corpse.png")
 while system.busy:await process_frame
 await process_frame;await RenderingServer.frame_post_draw
 assert(system.texture.get_image().get_data()==system.kernel.coats,"GPU lost snow or compaction updates")
 for enabled in [false,true]:
  view.outdoor_view.ground_material.set_shader_parameter("per_pixel_tracks",enabled)
  await process_frame;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("res://../../.local/g077-body-"+str(enabled)+".png")
 print("SNOW_STATS ",system.last_stats)
 app.show_setup();await process_frame;await process_frame
 assert(not is_instance_valid(system))
 print("SNOW_PASS worker gates, manual depth, falling flakes, clear ordering, teardown");quit()


