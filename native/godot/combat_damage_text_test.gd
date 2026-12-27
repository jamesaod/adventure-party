extends SceneTree
func _initialize():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate()
 root.add_child(app)
 await process_frame
 app.launch_encounter()
 var v=app.preview
 v.ai_enabled=false
 while not v.ready_for_test:await process_frame
 v.ai.enabled=false
 v.start_combat()
 v.combat_camera.manual()
 v.combat_camera.set_process(false)
 var display=v.get_children().filter(func(n):return n.get_script()==preload("res://combat_damage_text.gd"))[0]
 var target=v.controller.state.units[0]
 var actor=v.views[target.id]
 v.camera.size=7
 v.camera.position=actor.position+Vector3(0,14,12)
 v.camera.look_at(actor.position)
 for i in 10:await process_frame
 var event={"outcome":{"target_id":target.id,"damage":7,"hit":true}}
 display.on_event("impact","test",{"outcome":{"target_id":target.id,"damage":0,"hit":false}})
 assert(display.entries.is_empty())
 actor.hide()
 display.on_event("impact","hidden",event)
 assert(display.entries.is_empty())
 actor.show()
 v.combat_event.emit("impact","test",{"outcome":event.outcome,"ranged":false,"definition_id":target.definition_id})
 assert(display.entries.size()==1 and display.entries[0].text=="-7 dmg")
 await RenderingServer.frame_post_draw
 v.camera.get_viewport().get_texture().get_image().save_png("user://damage-check.png")
 await create_timer(1.2).timeout
 assert(display.entries.is_empty())
 print("DAMAGE_TEXT_PASS")
 root.get_node("EvaluationShutdown").shutdown()
