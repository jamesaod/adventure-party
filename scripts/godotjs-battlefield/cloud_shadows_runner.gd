extends Node
func _ready():call_deferred("run")
func frame():
 await get_tree().process_frame
 await RenderingServer.frame_post_draw
func run():
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 app.preview.ai.enabled=false
 for i in 30:await frame()
 var view=app.preview;var clouds=view.lighting.cloud_shadows
 assert(clouds!=null)
 var slider=app.find_child("DaylightClouds",true,false)
 slider.value=50.
 app.find_child("WeatherWIND",true,false).value=0.
 for i in 90:await frame()
 assert(clouds.coverage==.5 and clouds.materials.active and clouds.wind==0.)
 var water:Material=view.outdoor_view.get_node("Water").material_override
 assert(water.has_meta("cloud_original_shader"))
 var tree_count:=0;var unit_count:=0
 for tree_mesh in view.outdoor_view.get_node("Trees").find_children("*","MeshInstance3D",true,false):
  for surface in tree_mesh.mesh.get_surface_count():
   var m:Material=tree_mesh.get_active_material(surface)
   if m!=null and (m.has_meta("cloud_original_shader") or m.has_meta("cloud_original")):tree_count+=1
 for actor in view.views.values():
  for mesh in actor.find_children("*","MeshInstance3D",true,false):
   for surface in mesh.mesh.get_surface_count():
    var m:Material=mesh.get_active_material(surface)
    if m!=null and (m.has_meta("cloud_original_shader") or m.has_meta("cloud_original")):unit_count+=1
 assert(tree_count>0 and unit_count>0)
 water.set_shader_parameter("fringe_opacity",.43)
 clouds.materials.refresh()
 assert(is_equal_approx(float(water.get_shader_parameter("fringe_opacity")),.43))
 var bakes:int=clouds.bake_count
 for i in 5:await frame()
 assert(clouds.bake_count==bakes)
 clouds.set_process(false)
 get_tree().paused=true
 for tween in get_tree().get_processed_tweens():tween.kill()
 RenderingServer.global_shader_parameter_set("combat_cloud_enabled",false)
 for i in 5:await frame()
 var clear=view.get_viewport().get_texture().get_image()
 RenderingServer.global_shader_parameter_set("combat_cloud_enabled",true)
 for i in 5:await frame()
 var shade=view.get_viewport().get_texture().get_image()
 clear.save_png("user://cloud-native-off.png");shade.save_png("user://cloud-native-on.png");clouds.viewport.get_texture().get_image().save_png("user://cloud-native-mask.png")
 var changed:=0
 for y in shade.get_height():
  for x in shade.get_width():
   if clear.get_pixel(x,y).get_luminance()-shade.get_pixel(x,y).get_luminance()>.02:changed+=1
 print("CLOUD_SMOOTH_PIXELS ",changed," unit_surfaces=",unit_count," tree_surfaces=",tree_count)
 assert(changed>1000)
 get_tree().paused=false
 clouds.set_process(true)
 app.find_child("WeatherWIND",true,false).value=100.
 var before:Vector2=clouds.drift
 for i in 10:await frame()
 assert(clouds.drift.distance_to(before)>0.)
 app.find_child("WeatherWIND",true,false).value=0.
 before=clouds.drift
 for i in 5:await frame()
 assert(clouds.drift==before)
 slider.value=0.
 for i in 3:await frame()
 assert(not clouds.materials.active and not water.has_meta("cloud_original_shader"))
 slider.value=39.
 for i in 4:await frame()
 assert(clouds.materials.active and water.has_meta("cloud_original_shader"))
 var opacity=app.find_child("CloudOpacity",true,false)
 assert(opacity!=null and opacity.value==100.)
 for i in 20:await frame()
 var covered:float=clouds.coverage
 var opacity_masks=[]
 for value in [0.,50.,100.]:
  opacity.value=value
  var deadline=Time.get_ticks_msec()+350
  while Time.get_ticks_msec()<deadline:await frame()
  opacity_masks.append(clouds.viewport.get_texture().get_image())
  assert(is_equal_approx(view.lighting.cloud_opacity,value/100.))
  assert(clouds.coverage==covered)
 var zero_min=1.;var density_error=0.;var samples=0;var fade_difference=0.
 for y in range(0,256,2):
  for x in range(0,256,2):
   zero_min=minf(zero_min,opacity_masks[0].get_pixel(x,y).r)
   var full=opacity_masks[2].get_pixel(x,y).r
   var half=opacity_masks[1].get_pixel(x,y).r
   if full>.03 and full<.90:
    density_error+=abs(half-sqrt(full));fade_difference+=abs(half-(1.+full)*.5);samples+=1
 assert(zero_min>.99 and samples>100)
 assert(density_error/samples<.015 and fade_difference/samples>.01)
 print("CLOUD_OPACITY_DENSITY_PASS clear gaps, Beer-Lambert half-density error=",density_error/samples," differs from whole-mask fade=",fade_difference/samples)
 var menu=app.find_child("EnvironmentMenu",true,false)
 assert(menu!=null and not menu.visible)
 for control_name in ["WeatherSNOW","WeatherRAIN","WeatherWIND","DaylightTime","DaylightClouds","CloudOpacity","CloudSharpness","TreeSeason","GrassHeight","GrassConstruction","ObjectSnowMethod"]:
  assert(menu.is_ancestor_of(app.find_child(control_name,true,false)),control_name)
 var key=InputEventKey.new();key.keycode=KEY_F3;key.pressed=true
 get_tree().root.push_input(key,true);await frame();assert(menu.visible)
 key.echo=true;get_tree().root.push_input(key,true);await frame();assert(menu.visible)
 key.echo=false;get_tree().root.push_input(key,true);await frame();assert(not menu.visible)
 get_tree().root.push_input(key,true);await frame();assert(menu.visible)
 var sharp=app.find_child("CloudSharpness",true,false)
 var masks=[]
 for value in [0.,50.,100.]:
  sharp.value=value
  var deadline=Time.get_ticks_msec()+350
  while Time.get_ticks_msec()<deadline:await frame()
  masks.append(clouds.viewport.get_texture().get_image())
  assert(is_equal_approx(view.lighting.cloud_sharpness,value/100.) and clouds.coverage==covered)
 var gradients=[]
 for i in masks.size():
  masks[i].save_png("user://cloud-density-sharpness-%d.png"%i)
  var gradient=0.
  for y in range(1,255):
   for x in range(1,255):
    var center=masks[i].get_pixel(x,y).r
    gradient+=abs(center-masks[i].get_pixel(x+1,y).r)+abs(center-masks[i].get_pixel(x,y+1).r)
  gradients.append(gradient)
 assert(gradients[2]>gradients[0],"Sharp edges must have greater spatial contrast than soft edges")
 print("CLOUD_EDGE_GRADIENTS soft/original/hard ",gradients)
 var edge_difference=0.
 for y in range(0,256,4):
  for x in range(0,256,4):edge_difference+=abs(masks[0].get_pixel(x,y).r-masks[2].get_pixel(x,y).r)
 assert(edge_difference>1.)
 var stable_bakes=clouds.bake_count
 for i in 8:await frame()
 assert(clouds.bake_count==stable_bakes)
 sharp.value=50.
 await frame();await frame()
 get_tree().root.get_texture().get_image().save_png("user://environment-menu.png")
 key.keycode=KEY_ESCAPE;get_tree().root.push_input(key,true);await frame();assert(not menu.visible and is_instance_valid(view))
 print("ENVIRONMENT_MENU_PASS F3/echo/Escape, all environment controls, sharpness difference=",edge_difference," cached idle")
 print("CLOUD_GAME_PASS real sliders, smooth solar attenuation, units/trees/water, live parameters, wind start/stop, clear restore, reenable, cached map")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
