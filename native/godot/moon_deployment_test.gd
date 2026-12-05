extends SceneTree
func _initialize():call_deferred("run")
func run():
 create_timer(120).timeout.connect(func():quit(2))
 preload("res://movement_test.gd").run()
 var field=preload("res://outdoor_field.gd").load_field()
 var rules=preload("res://movement_rules.gd")
 for count in [2,12,24]:
  var units:Array=[]
  for team in ["friendly","hostile"]:
   for i in count:units.append({"team":team})
  assert(rules.deploy(field,units))
  var occupied:Dictionary={}
  for unit in units:
   var cell:=Vector2i(unit.x,unit.y);var p:Vector3=rules.world(cell)
   assert(not occupied.has(rules.key(cell)));occupied[rules.key(cell)]=true
   assert(preload("res://outdoor_field.gd").sample(p.x,p.z).y<=.001)
   if unit.team=="hostile":assert(p.x>=6.)
 print("EAST_DRY_DEPLOYMENT_PASS")
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter(true);app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false;var light=view.lighting
 light.set_meadow_reference(false)
 for season in ["Summer","Fall","Winter"]:
  for hour in [0.,5.,6.,12.,18.,19.,23.]:
   light.set_conditions(hour,0.,season)
   assert(light.sun.basis.z.dot(light.moon.basis.z)<-.9999)
   if hour==0.:assert(light.moon.light_energy>0. and light.sun.light_energy==0.)
   if hour==12.:assert(light.moon.light_energy==0.)
 var model=preload("res://daylight.gd")
 assert(model.evaluate(5.75,0.,"Fall").diffuse>model.evaluate(0.,0.,"Fall").diffuse)
 assert(model.evaluate(18.25,0.,"Fall").diffuse>model.evaluate(0.,0.,"Fall").diffuse)
 assert(model.evaluate(0.,1.,"Fall").moon<model.evaluate(0.,0.,"Fall").moon)
 for hour in [5.75,12.,18.25,0.]:
  light.set_conditions(hour,0.,"Fall")
  await create_timer(.5).timeout;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("user://moon-twilight-"+str(hour)+".png")
 light.set_meadow_reference(true);assert(light.moon.light_energy==0.)
 light.set_meadow_reference(false);assert(light.moon.light_energy>0.)
 print("MOON_TWILIGHT_PASS")
 app.show_setup();await process_frame;await process_frame;root.get_node("EvaluationShutdown").shutdown()
