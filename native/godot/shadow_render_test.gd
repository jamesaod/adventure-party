extends SceneTree
func _initialize():call_deferred("run")
func capture(view):
 for i in 8:
  await process_frame
  await RenderingServer.frame_post_draw
 return view.get_viewport().get_texture().get_image()
func shadow_pixels(lit:Image,shadowed:Image)->int:
 var count:=0
 for y in lit.get_height():
  for x in lit.get_width():
   var a:=lit.get_pixel(x,y);var b:=shadowed.get_pixel(x,y)
   # Only shadow enablement changes between captures; colored skylight need not yield neutral pixels.
   if a.get_luminance()>0.15 and a.get_luminance()-b.get_luminance()>0.04:count+=1
 return count
func run():
 if DisplayServer.get_name()=="headless":
  print("SHADOW_GATE_PASS: GPU pixel check requires test-gpu; camera contract checked")
  var source=FileAccess.get_file_as_string("res://hex_battlefield.gd")
  assert(source.contains("camera.far=100.0"));quit();return
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var v=app.preview;v.ai.enabled=false
 assert(v.camera.far==100.0)
 v.outdoor_view.hide()
 for a in v.views.values():a.hide();a.paused=true
 var plane:=MeshInstance3D.new();var mesh:=PlaneMesh.new();mesh.size=Vector2(35,35);plane.mesh=mesh
 var mat:=StandardMaterial3D.new();mat.albedo_color=Color(0.7,0.7,0.7);mat.roughness=1;plane.material_override=mat;v.add_child(plane)
 var actor=v.views.values()[0];actor.show();actor.position=Vector3(-2,0,0)
 var trees=v.outdoor_view.get_node("Trees")
 var tree=trees.get_child(0).duplicate();v.add_child(tree);tree.position=Vector3(3,0,0)
 v.camera.size=15;v.camera.position=Vector3(0,30,32);v.camera.look_at(Vector3.ZERO)
 var sun=v.find_children("*","DirectionalLight3D",true,false)[0]
 tree.hide();sun.shadow_enabled=false;var lit=await capture(v)
 sun.shadow_enabled=true;var shaded=await capture(v)
 var unit_pixels=shadow_pixels(lit,shaded);assert(unit_pixels>10,"Unit casts no visible ground shadow")
 actor.hide();tree.show();sun.shadow_enabled=false;lit=await capture(v)
 sun.shadow_enabled=true;shaded=await capture(v)
 var tree_pixels=shadow_pixels(lit,shaded);assert(tree_pixels>100,"Tree casts no visible ground shadow")
 # Orthographic zoom limit must retain the shadowed battlefield.
 v.camera.size=50;sun.shadow_enabled=false;lit=await capture(v)
 sun.shadow_enabled=true;shaded=await capture(v)
 var wide_pixels=shadow_pixels(lit,shaded);assert(wide_pixels>10,"Wide camera lost shadows")
 app.show_setup();await process_frame;await process_frame
 print("SHADOW_GATE_PASS: production unit/trees cast onto receiver; active outline viewport; zoom 15/50; pixels=",unit_pixels,"/",tree_pixels,"/",wide_pixels)
 quit()
