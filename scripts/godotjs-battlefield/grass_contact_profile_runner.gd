extends Node
var view
var hud
func _ready():call_deferred("run")
func measure(label:String)->void:
 for i in 180:await get_tree().process_frame
 print("GRASS_CONTACT_PROFILE ",label," ",JSON.stringify(hud.stats_overlay.cpu_details))
func run():
 DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
 DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.draft.groups=[{"unit_id":"wood-elf-archer","team":"friendly","count":6},{"unit_id":"orc-warrior","team":"hostile","count":18}]
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 view=app.preview;view.ai.enabled=false
 hud=app.find_child("CombatFSR",true,false).get_parent()
 while not hud.has_method("show_attack_log"):hud=hud.get_parent()
 hud.set_process_input(false);view.set_process_input(false);view.set_process_unhandled_input(false);get_tree().root.gui_disable_input=true
 # Compare production contacts with the old full projection for live equipment and falling bodies.
 var checked:=0
 for actor in view.actors:
  var saved_action:String=actor.action;var saved_clock:float=actor.clock
  for action in ["idle","move","death"]:
   if not actor.definition.assignments.has(action):continue
   actor.set_action(action)
   for clock in [0.,.2,.5,1.,2.,4.]:
    actor.clock=clock;actor.sample()
    var actual:Array=actor.grass_contacts()
    var expected:Array=preload("res://grass_shape_contacts_reference.gd").build(actor)+preload("res://grass_shape_contacts_reference.gd").equipment(actor)
    if actual.size()!=expected.size():push_error("Live contact count mismatch");get_tree().quit(1);return
    for i in actual.size():
     if actual[i].distance_to(expected[i])>.0001:push_error("Live contact shape mismatch");get_tree().quit(1);return
    checked+=1
  actor.set_action(saved_action);actor.clock=saved_clock;actor.sample()
 print("GRASS_LIVE_PARITY_PASS ",checked," idle/move/death samples including weapons and shields")
 hud.stats_overlay.set_held(true)
 await measure("optimized")
 var fast=view.outdoor_view.grass_contacts
 var reference=preload("res://grass_contact_mask_24_99_reference.gd").new()
 reference.texture=fast.texture
 reference.texture.set_image(reference.image)
 reference.texture_rect=Rect2i(0,0,reference.SIZE,reference.SIZE)
 RenderingServer.global_shader_parameter_set("grass_contact_region",Vector4(0,0,1,1))
 view.outdoor_view.grass_contacts=reference
 await measure("reference_mask_same_shapes")
 view.outdoor_view.grass_contacts=fast;reference.free()
 fast.texture.set_image(fast.image.get_region(fast.texture_rect));fast.set_upload_mapping()
 await measure("optimized_repeat")
 print("GRASS_CONTACT_PROFILE_PASS")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
