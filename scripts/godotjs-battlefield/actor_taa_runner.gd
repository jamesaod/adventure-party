extends Node
func _ready():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 var view=app.preview;view.ai.enabled=false
 var button=app.find_child("CombatTAA",true,false)
 var hud=button.get_parent()
 while not hud.has_method("set_actor_taa"):hud=hud.get_parent()
 assert(not hud.world.use_taa and hud.world.msaa_3d==Viewport.MSAA_8X)
 button.button_pressed=true
 for i in 30:await get_tree().process_frame
 assert(hud.world.use_taa and hud.world.msaa_3d==Viewport.MSAA_DISABLED)
 assert(hud.taa_cleanup.frames>0,"Cleanup compositor did not run")
 var actor=view.actors[0];actor.set_action("move")
 var origin=actor.position
 for i in 15:
  actor.position=origin+Vector3(float(i)*.035,0,0);actor.clock+=.05;actor.sample();await get_tree().process_frame
 hud.taa_cleanup.capture_mask=true
 for i in 3:await get_tree().process_frame
 var data:PackedByteArray=hud.taa_cleanup.captured
 assert(not data.is_empty())
 var marked=0
 for value in data:
  if value>32:marked+=1
 assert(marked>0 and marked<data.size()/2,"Actor mask must be localized")
 var image=Image.create_from_data(hud.taa_cleanup.last_size.x,hud.taa_cleanup.last_size.y,false,Image.FORMAT_R8,data);image.save_png("user://actor-taa-mask.png")
 await RenderingServer.frame_post_draw
 hud.world.get_texture().get_image().save_png("user://actor-taa.png")
 actor.set_action("death");actor.settled_death=false;view.outlines.sync()
 var falling_visible=false
 for record in view.outlines.proxies:
  if record.actor.get_ref()==actor and record.proxy.visible:
   falling_visible=true;assert(record.cleanup_only)
 assert(falling_visible)
 actor.settled_death=true;view.outlines.sync()
 for record in view.outlines.proxies:
  if record.actor.get_ref()==actor:assert(not record.proxy.visible)
 actor.set_action("idle")
 var old_size=hud.world.size
 hud.frame.size+=Vector2(16,16)
 for i in 3:await get_tree().process_frame
 assert(hud.world.size!=old_size and hud.taa_cleanup.last_size==hud.world.size)
 button.button_pressed=false
 assert(not hud.world.use_taa and hud.world.msaa_3d==Viewport.MSAA_8X and not hud.taa_cleanup.enabled)
 var count=hud.taa_cleanup.frames
 for i in 4:await get_tree().process_frame
 assert(hud.taa_cleanup.frames==count)
 button.button_pressed=true
 for i in 4:await get_tree().process_frame
 assert(hud.taa_cleanup.frames>count)
 app.find_child("CombatMSAA",true,false).pressed.emit()
 assert(not button.button_pressed and not hud.world.use_taa and hud.world.msaa_3d==Viewport.MSAA_2X)
 print("ACTOR_TAA_PASS switch, MSAA restore/cycle, localized mask pixels=",marked," total=",data.size()," frames=",count)
 get_tree().root.get_node("EvaluationShutdown").shutdown()
