extends SceneTree
func _initialize():call_deferred("run")
func run():
 create_timer(120).timeout.connect(func():push_error("LIVE_SNOW_TIMEOUT");quit(2))
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var v=app.preview;v.ai.enabled=false
 var snow=v.outdoor_view.snow_system
 while not snow.ready_field:await process_frame
 snow.paused=true;v.outdoor_view.set_season("Winter");snow.intensity=0.01
 while snow.kernel.shelter_key!="[]":await process_frame
 snow.intensity=0
 v.set_process(false);v.outdoor_view.get_node("Trees").visible=false
 snow.command("depth",2)
 while snow.last_stats.get("depth_revision",0)<1:await process_frame
 var actor=v.views.values()[0]
 actor.position=Vector3(-10,0,0);actor.set_action("move")
 v.camera.size=4;v.camera.position=Vector3(-9,5,5);v.camera.look_at(Vector3(-9,0,0))
 var start:=Time.get_ticks_msec()
 while Time.get_ticks_msec()-start<3000:
  actor.position.x=-10+(Time.get_ticks_msec()-start)*0.0006
  actor.position.y=preload("res://outdoor_field.gd").elevation(actor.position.x,actor.position.z)
  await process_frame
 actor.set_action("idle");await create_timer(1).timeout
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("user://snow-live-tracks.png")
 snow.set_process(false)
 while snow.busy:
  snow._process(0);await process_frame
 var bytes:PackedByteArray=snow.texture.get_image().get_data()
 var cuts:=0;var mismatch:=0
 for i in snow.kernel.track_pixels:
  if bytes[i*4+3]>0:cuts+=1
  if bytes[i*4+3]!=snow.kernel.coats[i*4+3]:mismatch+=1
 assert(cuts>20,"Live movement produced no GPU tracks")
 assert(mismatch==0,"CPU/GPU cuts diverged")
 print("LIVE_SNOW_TRACKS cuts=",cuts," records=",snow.kernel.track_records.size())
 snow.set_process(true);v.begin_death(actor)
 while not actor.settled_death:await process_frame
 snow.paused=false;snow.intensity=1
 await create_timer(20).timeout
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("user://snow-live-corpse.png")
 assert(not snow.kernel.occupied_contacts.is_empty(),"Corpse missing from occupied field")
 print("LIVE_SNOW_PASS occupied=",snow.kernel.occupied_contacts.size()," worker_ms=",snow.last_stats.worker_ms)
 app.show_setup();await process_frame;await process_frame
 root.get_node("EvaluationShutdown").shutdown()
