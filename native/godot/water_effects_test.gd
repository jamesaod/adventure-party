extends SceneTree
func _initialize() -> void:call_deferred("run")
func frames(count: int) -> void:
 for i in count:
  await process_frame
  if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func run() -> void:
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false;view.set_process_unhandled_input(false)
 var fx=view.outdoor_view.water_effects
 # This fixture covers the retained legacy comparison implementation.
 fx.legacy_actor_effects=true
 assert(view.outdoor_view.get_node("Water").material_override.get_shader_parameter("fringe_opacity")==0.5,"Fringe opacity override")
 view.outdoor_view.get_node("Trees").visible=false
 view.outdoor_view.get_node("Grass").visible=false
 assert(fx.tracked.size()==view.actors.size())
 var Field=load("res://outdoor_field.gd")
 var wet:=Vector3.ZERO;var depth:=0.0
 for x in range(-120,121):
  var sample: Vector2=Field.sample(x*0.1,0)
  if sample.y>depth:depth=sample.y;wet=Vector3(x*0.1,0,0)
 assert(depth>0.1)
 var dry:=Vector3(30,0,30)
 assert(not fx.emit_at(dry,"impact"))
 var a=view.actors[2];var b=view.actors[3]
 a.position=view.grounded_position(wet);b.position=view.grounded_position(wet+Vector3(1.0,0,2.5))
 a.set_action("idle");b.rotation.y+=PI/2;b.set_action("death");b.clock=(float(b.definition.assignments.death.end)-float(b.definition.assignments.death.start))/float(b.definition.assignments.death.speed);b.sample();b.paused=true
 # Controlled partial-submersion fixture to exercise the actual intersection mask.
 b.position.y+=0.35*preload("res://render_scale.gd").AUTHORED_TO_WORLD
 var pose=b.pose_signature()
 view.camera.size=9;view.camera.position=wet+Vector3(0,10,12);view.camera.look_at(wet+Vector3(0,0,1))
 print("WATER_TEST_CENTER ",wet," actor ",a.position," corpse ",b.position," lift ",b.death_lift)
 await frames(12)
 assert(b.pose_signature()==pose,"Water presentation changed independent death pose")
 for point in b.get_meta("death_support"):
  var world: Vector3=b.global_transform*point+Vector3.UP*b.death_lift
  assert(world.y>=Field.elevation(world.x,world.z)-0.001,"Corpse support below bed")
 var leg_record: Dictionary=fx.tracked[a.get_instance_id()]
 var leg_points: Array=fx.leg_contacts(a,leg_record)
 assert(not leg_points.is_empty(),"Animated legs do not intersect water")
 for point in leg_points:
  var sample: Vector2=Field.sample(point.x,point.z)
  assert(absf(point.y-(sample.y-sample.x+0.012)*preload("res://render_scale.gd").AUTHORED_TO_WORLD)<0.00001)
 var saved_position: Vector3=a.position
 a.position.y+=3.0
 assert(fx.leg_contacts(a,leg_record).is_empty(),"Raised legs retained water contacts")
 a.position=saved_position
 var before:int=fx.emissions
 for record in fx.tracked.values(): record.idle_at=fx.elapsed
 fx._process(0.01)
 assert(fx.emissions>before,"Standing water contacts absent")
 before=fx.emissions
 a.set_action("move")
 for i in 30:
  a.position=view.grounded_position(wet+Vector3(0,0,i*0.04));await process_frame
 a.set_action("idle")
 assert(fx.emissions>before,"Movement emitted no water contacts")
 fx.emit_at(wet,"impact")
 await frames(5)
 if DisplayServer.get_name()!="headless":root.get_texture().get_image().save_png("user://g020-water-close.png")
 await create_timer(2.0).timeout
 await frames(3)
 assert(fx.tracked[b.get_instance_id()].contour_ready,"Settled contour was not prepared")
 assert(not fx.contact_mask.records[b.get_instance_id()].is_empty(),"Partial-submersion fixture produced no contour")
 var mask_revision:int=fx.contact_mask.revision
 var contour_count:int=fx.get_child_count()
 var signature=b.pose_signature()
 var material_count:int=fx.material_cache.size()
 for heading in [-1,1]:
  view.rotate_view(heading);await frames(4)
  assert(fx.contact_mask.revision==mask_revision and fx.get_child_count()==contour_count and b.pose_signature()==signature and fx.material_cache.size()==material_count,"Camera changed corpse pose/material ownership")
 view.camera.size=5;view.camera.position=wet+Vector3(0,10,12);view.camera.look_at(wet+Vector3(0,0,1))
 await frames(3)
 if DisplayServer.get_name()!="headless":root.get_texture().get_image().save_png("user://g033-water-settled.png")
 view.outdoor_view.get_node("Water").visible=false
 await frames(3)
 if DisplayServer.get_name()!="headless":root.get_texture().get_image().save_png("user://g020-water-bed-check.png")
 view.outdoor_view.get_node("Water").visible=true
 for i in 40:fx.emit_at(wet,"impact")
 assert(fx.rings.size()<=96 and fx.drops.size()<=384)
 assert(fx.ring_view.multimesh.instance_count==96 and fx.drop_view.multimesh.instance_count==384)
 fx.tracked.clear();fx.rain_intensity=0
 for i in 200:fx._process(0.02)
 assert(fx.rings.is_empty() and fx.drops.is_empty())
 assert(fx.ring_view.multimesh.visible_instance_count==0 and fx.drop_view.multimesh.visible_instance_count==0)
 fx.rain_intensity=1
 for i in 10:fx._process(0.1)
 assert(not fx.rings.is_empty(),"Rain water contact adapter emitted no rings")
 assert(fx.tracked.is_empty())
 var weak: WeakRef=weakref(fx);app.show_setup();await frames(3)
 assert(weak.get_ref()==null,"Water effects survived encounter teardown")
 print("WATER_EFFECTS_GATE_PASS: dry rejection, moving contacts, independent corpse pose, bounded impacts, expiry, rain contacts, teardown")
 quit()


