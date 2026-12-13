extends Node
func _ready():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 var view=app.preview;view.ai.enabled=false
 var fsr=app.find_child("CombatFSR",true,false)
 var taa=app.find_child("CombatTAA",true,false)
 var hud=fsr.get_parent()
 while not hud.has_method("set_native_fsr"):hud=hud.get_parent()
 assert(not fsr.disabled and app.find_child("CombatDLAA",true,false).disabled)
 assert(hud.world.msaa_3d==Viewport.MSAA_8X and not hud.world.use_taa)
 # FSR must not even allocate the rejected cleanup effect on first use.
 fsr.button_pressed=true
 assert(hud.taa_cleanup==null)
 assert(hud.world.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR2 and hud.world.scaling_3d_scale==1.0)
 assert(hud.world.msaa_3d==Viewport.MSAA_DISABLED and not hud.world.use_taa and not taa.button_pressed)
 var actor=view.actors[0];actor.set_action("move")
 var origin=actor.position
 for i in 90:
  actor.position=origin+Vector3(sin(float(i)*.05)*.8,0,0);actor.clock+=.016;actor.sample()
  await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var image=hud.world.get_texture().get_image()
 assert(not image.is_empty())
 image.save_png("user://fsr-native-aa.png")
 var old_size=hud.world.size;hud.frame.size+=Vector2(16,16)
 for i in 5:await get_tree().process_frame
 assert(old_size!=hud.world.size and hud.world.scaling_3d_scale==1.0)
 taa.button_pressed=true
 for i in 6:await get_tree().process_frame
 assert(not fsr.button_pressed and hud.world.use_taa and hud.taa_cleanup.enabled)
 assert(hud.world.scaling_3d_mode==Viewport.SCALING_3D_MODE_BILINEAR)
 fsr.button_pressed=true
 assert(not taa.button_pressed and not hud.world.use_taa and not hud.taa_cleanup.enabled)
 var count=hud.taa_cleanup.frames
 for i in 8:await get_tree().process_frame
 assert(count==hud.taa_cleanup.frames)
 fsr.button_pressed=false
 assert(hud.world.msaa_3d==Viewport.MSAA_8X and hud.world.scaling_3d_mode==Viewport.SCALING_3D_MODE_BILINEAR)
 fsr.button_pressed=true
 app.find_child("CombatMSAA",true,false).pressed.emit()
 assert(not fsr.button_pressed and not taa.button_pressed and hud.world.msaa_3d==Viewport.MSAA_2X)
 assert(hud.world.scaling_3d_mode==Viewport.SCALING_3D_MODE_BILINEAR)
 app.show_setup();await get_tree().process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 assert(app.preview.get_viewport().msaa_3d==Viewport.MSAA_2X)
 assert(not app.find_child("CombatFSR",true,false).button_pressed)
 print("NATIVE_AA_PASS native FSR rendering, resize, TAA exclusion, cleanup stopped, MSAA restore/cycle, next encounter")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
