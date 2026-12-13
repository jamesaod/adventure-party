extends SceneTree
func _initialize()->void:call_deferred("run")
func frame()->void:
 await process_frame
 await RenderingServer.frame_post_draw
func capture(view)->Image:
 await frame();await frame();await frame()
 return view.get_viewport().get_texture().get_image()
func run()->void:
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false
 var fx=view.outdoor_view.stream_sediment.splashes
 var water=view.outdoor_view.get_node("Water").material_override
 var p:=Vector3(4.1,fx.surface(Vector2(4.1,0)),0)
 for actor in view.actors:actor.visible=false
 view.camera.size=2.4;view.camera.position=p+Vector3(0,4,.01);view.camera.look_at(p)
 fx.vat.visible=false;fx.particles.visible=false;fx.sheet_view.visible=false
 water.set_shader_parameter("flow_speed",0.)
 paused=true
 fx.impulses.events.clear();fx.impulses.sync()
 var baseline:Image=await capture(view)
 var center:Vector2=view.camera.unproject_position(p)
 var reports:Array=[]
 for age in [.15,.45,.75]:
  fx.impulses.events.clear();fx.impulses.emit_at(p,1.0);fx.impulses.events[0].age=age;fx.impulses.sync()
  assert(water.get_shader_parameter("impulse_count")==1)
  var uniforms:PackedVector4Array=water.get_shader_parameter("impulses")
  assert(absf(uniforms[0].z-age)<.0001 and absf(uniforms[0].x-p.x)<.0001)
  var picture:Image=await capture(view)
  var changed:=0;var total:=0.;var radial:=0.;var peak:=0.
  for y in range(maxi(0,int(center.y)-220),mini(picture.get_height(),int(center.y)+220)):
   for x in range(maxi(0,int(center.x)-220),mini(picture.get_width(),int(center.x)+220)):
    var a:Color=baseline.get_pixel(x,y);var b:Color=picture.get_pixel(x,y)
    var difference:float=maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b)))
    if difference>1./255.:
     changed+=1;total+=difference;radial+=Vector2(x,y).distance_to(center)*difference;peak=maxf(peak,difference)
  var radius:float=radial/maxf(total,.000001)
  reports.append({"age":age,"changed_pixels":changed,"weighted_radius_px":radius,"peak_rgb_difference":peak})
  picture.save_png("user://water-wave-diagnostic-"+str(age)+".png")
 baseline.save_png("user://water-wave-diagnostic-off.png")
 print("WATER_WAVE_RENDER_MEASURE ",JSON.stringify(reports))
 assert(reports[0].changed_pixels>10,"Wave uniforms reached material but rendered no measurable wave")
 assert(reports[2].weighted_radius_px>reports[0].weighted_radius_px+5.,"Rendered wave does not expand")
 paused=false;app.show_setup();await frame()
 print("WATER_WAVE_RENDER_PASS: actual game water shader, exact uniform propagation, frozen-scene pixel differences and outward expansion")
 quit()
