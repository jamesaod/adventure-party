extends Node
func _ready():call_deferred("run")
func frame():
 await get_tree().process_frame
 await RenderingServer.frame_post_draw
func settle():
 for i in 25:await frame()
func run():
 var settings=preload("res://world_maps/ground_texture_controls.gd").new()
 for shader in [preload("res://world_maps/terrain.gdshader"),preload("res://world_maps/streams/bed.gdshader")]:
  var params=shader.get_shader_uniform_list().map(func(item):return str(item.name))
  for key in settings.values:
   if key.begins_with("grass_soil_") and not params.has(key):push_error("Missing soil slider uniform "+key)
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 var view=app.preview;view.ai.enabled=false;view.combat_camera.manual();view.combat_camera.set_process(false)
 var cam=view.camera
 cam.far=maxf(cam.far,180.)
 var blades=view.outdoor_view.get_node("Grass")
 print("Grass visible ",blades.visible," shader height ",blades.get_child(0).multimesh.mesh.surface_get_material(0).get_shader_parameter("grass_height"))
 var patch=view.outdoor_view.get_node("CoanGround")
 var trees=view.outdoor_view.get_node("Trees")
 var models:Dictionary={}
 for tree in trees.get_children():
  models[tree.get_meta("species")]=true
  if tree.get_meta("species")=="fir":push_error("Unexpected fir")
 print("Trees ",trees.get_child_count()," ",models.keys()," elevation ",view.combat_camera.elevation_degrees())
 var prefix="coan-ground-" if view.outdoor_view.treegen_test_enabled else "speedtree-turf-"
 for layer in patch.get_children():print(layer.name," ",layer.multimesh.instance_count)
 if not patch.has_node("Fern") or not patch.has_node("Blueberry") or patch.has_node("Forest-floor"):push_error("Unexpected ground cover")
 var target=trees.get_child(0).position+Vector3.UP*1.5
 var flowers=view.outdoor_view.get_node("Dandelions")
 var count=0
 var after=0
 for group in flowers.get_children():
  if not group is MultiMeshInstance3D:continue
  var mm=group.multimesh
  count+=mm.instance_count
  var triangles=int(mm.mesh.get_faces().size()/3)
  after+=triangles*mm.instance_count
 print("Dandelion triangles ",after," batches ",flowers.get_child_count())
 print("Dandelions ",count," focus ",flowers.focus)
 cam.position=flowers.focus+Vector3(0,14.922,32)
 cam.look_at(flowers.focus)
 var slider=app.find_child("GrassColorVariation",true,false)
 cam.size=13.
 view.combat_camera.shadow_fit.update(cam)
 print("Startup slider ",slider.value)
 for amount in [slider.value,0,slider.value]:
  slider.value=amount
  await settle()
  print("Grass variation ",view.outdoor_view.ground_material.get_shader_parameter("meadow_amount")," blades ",view.outdoor_view.blade_material.get_shader_parameter("meadow_amount"))
  view.get_viewport().get_texture().get_image().save_png("user://meadow-"+str(amount)+".png")
 for size in [2,7]:
  cam.size=size
  view.combat_camera.shadow_fit.update(cam)
  await settle()
  view.get_viewport().get_texture().get_image().save_png("user://dandelions-"+str(size)+".png")
 for angle in [0,90,180,270,360]:
  cam.size=69. if angle==360 else (6. if angle==180 else 15.)
  if angle==360:target=Vector3.ZERO
  cam.position=target+Vector3(0,32*tan(deg_to_rad(25.)) if angle!=360 else 90,32).rotated(Vector3.UP,deg_to_rad(angle))
  cam.look_at(target)
  view.combat_camera.shadow_fit.update(cam)
  await settle()
  view.get_viewport().get_texture().get_image().save_png("user://"+prefix+str(angle)+".png")
  if angle==180:
   var mat=view.outdoor_view.ground_material
   var original={}
   for key in ["grass_soil_hue","grass_soil_saturation","grass_soil_brightness"]:
    original[key]=mat.get_shader_parameter(key)
    mat.set_shader_parameter(key,0. if key=="grass_soil_hue" else 100.)
   await settle()
   view.get_viewport().get_texture().get_image().save_png("user://soil-before.png")
   for key in original:mat.set_shader_parameter(key,original[key])
   print("Soil settings ",original)
 var sorrel=flowers.get_node("ShrubSorrel")
 var instances=0
 var tris=0
 for group in sorrel.get_children():
  var mm=group.multimesh
  instances+=mm.instance_count
  tris+=mm.instance_count*int(mm.mesh.get_faces().size()/3)
 print("ShrubSorrel ",instances," plants ",tris," triangles")
 cam.position=sorrel.focus+Vector3(0,20,32)
 cam.look_at(sorrel.focus)
 cam.size=1.7
 view.combat_camera.shadow_fit.update(cam)
 await settle()
 view.get_viewport().get_texture().get_image().save_png("user://sorrel.png")
 for season in ["Fall","Winter","Summer"]:
  print(season," ",view.outdoor_view.set_season(season))
  await frame()
 var snow=view.outdoor_view.snow_system
 while not snow.ready_field:await frame()
 snow.paused=true
 view.outdoor_view.set_season("Winter")
 var center=Vector3(-15,0,7.794)
 cam.position=center+Vector3(0,15,32)
 cam.look_at(center)
 cam.size=3.
 view.combat_camera.shadow_fit.update(cam)
 for amount in [0.,.5,1.]:
  snow.command("depth",amount)
  await settle()
  view.get_viewport().get_texture().get_image().save_png("user://powder-%d.png"%int(amount*6))
  print("Snow test ",amount)
 get_tree().root.get_node("EvaluationShutdown").shutdown()
