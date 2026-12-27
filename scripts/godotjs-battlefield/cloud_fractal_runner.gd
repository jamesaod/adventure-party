extends Node
func _ready():call_deferred("run")
func frame():
 await get_tree().process_frame
 await RenderingServer.frame_post_draw
func settle():
 for i in 25:await frame()
func stats(img:Image)->Dictionary:
 var dark:=0;var bright:=0;var middle:=0;var gradient:=0.0
 for y in range(1,img.get_height()-1):
  for x in range(1,img.get_width()-1):
   var v:=img.get_pixel(x,y).r
   if v<0.05:dark+=1
   elif v>0.95:bright+=1
   else:middle+=1
   gradient+=absf(v-img.get_pixel(x+1,y).r)
 return {"dark":dark,"bright":bright,"middle":middle,"gradient":gradient}
func run():
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 var view=app.preview;view.ai.enabled=false;view.combat_camera.manual();view.combat_camera.set_process(false)
 var clouds=view.lighting.cloud_shadows
 app.find_child("WeatherWIND",true,false).value=0.
 app.find_child("DaylightClouds",true,false).value=50.
 for i in 180:await frame()
 assert(clouds.fractal_mask and not clouds.shafts.active)
 var mask=clouds.viewport.get_texture().get_image();var hard=stats(mask)
 print("FRACTAL_MASK_HARD ",JSON.stringify(hard));mask.save_png("user://cloud-fractal-mask.png")
 assert(hard.dark>10000 and hard.bright>10000,"Require substantial fully shaded and fully clear regions")
 assert(hard.middle<hard.dark+hard.bright,"Transition must not dominate")
 view.get_viewport().get_texture().get_image().save_png("user://cloud-fractal-terrain.png")
 var bakes=clouds.bake_count;await settle();assert(clouds.bake_count==bakes)
 app.find_child("CloudSharpness",true,false).value=0.;await settle()
 var soft=stats(clouds.viewport.get_texture().get_image());print("FRACTAL_MASK_SOFT ",JSON.stringify(soft));assert(soft.middle>hard.middle*2)
 app.find_child("CloudOpacity",true,false).value=0.;await settle()
 var transparent=stats(clouds.viewport.get_texture().get_image());assert(transparent.dark==0 and transparent.middle==0)
 app.find_child("CloudOpacity",true,false).value=100.
 app.find_child("DaylightClouds",true,false).value=100.;await settle()
 var full=stats(clouds.viewport.get_texture().get_image());assert(full.bright==0)
 app.find_child("DaylightClouds",true,false).value=0.;await settle();assert(not clouds.materials.active)
 app.find_child("DaylightClouds",true,false).value=50.;await settle()
 clouds.set_fractal_mask(false);await settle();assert(clouds.viewport.size.x==256)
 clouds.set_fractal_mask(true);await settle();assert(clouds.viewport.size.x==512)
 print("CLOUD_FRACTAL_PASS mask contrast, sharp/soft, opacity, coverage endpoints, cache and generator switch")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
