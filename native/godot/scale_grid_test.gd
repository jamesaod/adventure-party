extends SceneTree
func _initialize() -> void:call_deferred("run")
func run() -> void:
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false
 var scale_factor: float=preload("res://render_scale.gd").AUTHORED_TO_WORLD
 for actor in view.actors:
  var height: float=actor.model.scale.y*float(actor.definition.bindBounds.size[1])
  assert(absf(height/1.5-float(actor.definition.height)/3.048)<0.00001,"Unit hex calibration")
 var a=view.actors[0];var b=view.actors[1]
 a.paused=true;b.paused=true;a.set_action("move",0.1);b.set_action("move",0.5)
 var before=b.pose_signature();a.set_action("death",0.8)
 assert(before==b.pose_signature(),"Shared animation state")
 var Field=preload("res://outdoor_field.gd")
 for probe in view.controller.field.probes:
  assert(absf(Field.elevation(probe.x,probe.z)-probe.ground*scale_factor)<0.00001)
  assert(absf(Field.sample(probe.x,probe.z).y-probe.water)<0.00001,"Gameplay depth changed")
 var grid=view.inspection_grid
 assert(not grid.visible and grid.edges.size()>0 and grid.line_width==0.5)
 grid.set_process(false);grid.set_held(true);assert(grid.visible)
 var edge_count=grid.edges.size()
 view.rotate_view(1)
 while view.orbit_tween.is_running():await process_frame
 assert(grid.edges.size()==edge_count)
 for frame in 60:await process_frame
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("user://g031-scale-grid.png")
 grid.set_held(false);assert(not grid.visible)
 var weak=weakref(grid);app.show_setup();await process_frame;await process_frame
 assert(weak.get_ref()==null)
 print("SCALE_GRID_GATE_PASS: two production units calibrated, independent death, unchanged gameplay depths, held grid, rotation, teardown")
 quit()
