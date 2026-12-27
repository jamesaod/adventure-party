extends Node
func _ready():call_deferred("run")
func frame():
 await get_tree().process_frame
 await RenderingServer.frame_post_draw
func settle():
 for i in 25:await frame()
func run():
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 var view=app.preview;view.ai.enabled=false;view.combat_camera.manual();view.combat_camera.set_process(false)
 var rules=preload("res://movement_rules.gd")
 var field=preload("res://outdoor_field.gd")
 var map=view.controller.field
 var unit={"height":1.8,"id":-1}
 var ok=field.sample(4.5,0).y>0 and field.walk_depth(4.5,0)==0
 for q in range(1,5):
  var a=Vector2i(q,0);var b=a+Vector2i.RIGHT
  ok=ok and not rules.blocked(map,[],unit,a,b) and rules.step_cost(map,unit,a,b)==1 and rules.step_cost(map,unit,b,a)==1
  if q>1:ok=ok and rules.blocked(map,[],unit,a,a+Vector2i.DOWN)
 unit.merge({"move":4,"spent":0,"y":0})
 for start in [1,5]:
  unit.x=start
  var route=rules.reachable(map,[],unit).get(rules.key(Vector2i(6-start,0)),{})
  ok=ok and route.get("cost",99)==4 and route.path.size()==5
 var cam=view.get_viewport().get_camera_3d()
 var mid=Vector3(4.5,.2,0)
 cam.size=7
 cam.position=mid+Vector3(4,10,13)
 cam.look_at(mid)
 await settle()
 var space=cam.get_world_3d().direct_space_state
 for i in 96:
  var x=1.5+(i+.5)/16.
  var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x,2,0),Vector3(x,-2,0)))
  if hit.is_empty() or absf(hit.position.y-view.grounded_position(Vector3(x,0,0)).y)>.001:ok=false

 view.get_viewport().get_texture().get_image().save_png("user://combat-bridge.png")
 var road=preload("res://bridge_road.gd")
 for tree in map.trees:
  if road.contains(tree.x,tree.z,.5):ok=false
 for i in range(80,2385):
  var x=i/32.-40.
  if x>1.5 and x<7.5:continue
  var z=(road.edges[i*2]+road.edges[i*2+1])*.5
  if field.sample(x,z).y>.001:ok=false
 cam.size=15
 cam.position=mid+Vector3(0,19,13)
 cam.look_at(mid)
 await settle()
 view.get_viewport().get_texture().get_image().save_png("user://bridge-road.png")
 cam.size=51
 cam.position=Vector3(0,62,15)
 cam.look_at(Vector3.ZERO)
 await settle()
 view.get_viewport().get_texture().get_image().save_png("user://bridge-road-map.png")
 cam.size=7
 cam.position=mid+Vector3(4,10,13)
 cam.look_at(mid)
 var weather=view.outdoor_view.snow_system
 while not weather.ready_field:await get_tree().process_frame
 var grid=weather.kernel
 var cell=int(-grid.bounds.y/grid.bounds.w*grid.size)*grid.size+int((4.5-grid.bounds.x)/grid.bounds.z*grid.size)
 print("DECK_MASK ",grid.base_allowed[cell]," ",grid.heights[cell])
 ok=ok and grid.base_allowed[cell]==2 and absf(grid.heights[cell]-field.bridge.height(4.5))<.01
 var cover=view.outdoor_view.get_node("MillbrookFootbridge/BridgeSnow")
 weather.paused=true
 weather.command("clear")
 await settle()
 ok=ok and not cover.visible
 weather.command("depth",1.)
 await settle()
 ok=ok and cover.visible and absf(cover.last_depth-.075)<.001
 view.get_viewport().get_texture().get_image().save_png("user://combat-bridge-snow.png")
 cam.size=3.6
 cam.position=mid+Vector3(9,6,7)
 cam.look_at(mid)
 await settle()
 var before=view.get_viewport().get_texture().get_image()
 before.save_png("user://bridge-before.png")
 weather.paused=false
 weather.intensity=0.
 for i in 10:
  weather.contact_queue.append({"id":9000+i,"time":1.,"x":3.15+i*.30,"z":.12 if i%2 else -.12,"length":.18,"width":.09,"angle":0.,"clearance":0.})
 await settle()
 var after=view.get_viewport().get_texture().get_image()
 after.save_png("user://bridge-tracks.png")
 # Force the flood threshold for a frame sequence. Only the deck should stay dry.
 for side in [-1,1]:
  var end=Vector3(4.5+side*2.8,.12,0)
  cam.position=end+Vector3(side*8,5,7)
  cam.look_at(end)
  cam.size=1.8
  await settle()
  view.get_viewport().get_texture().get_image().save_png("user://bridge-end%d.png"%side)
 cam.position=mid+Vector3(9,6,7)
 cam.look_at(mid)
 cam.size=3.6
 # Inject the test level directly so the rain update cannot clamp it mid-frame.
 weather.set_process(false)
 while weather.gpu_trial.busy:await frame()
 weather.gpu_trial.submit(0.,[],[],weather.tree_shelters(),.18)
 while weather.gpu_trial.busy:await frame()
 await settle()
 var flooded=view.get_viewport().get_texture().get_image()
 flooded.save_png("user://bridge-water-test.png")
 var center=cam.unproject_position(mid)
 var pixel=flooded.get_pixelv(Vector2i(center))
 print("FLOOD TEST ",weather.gpu_trial.water_level," ",pixel)
 ok=ok and weather.gpu_trial.water_level>.155 and pixel.b>.60 and pixel.b>pixel.r-.08
 weather.set_process(true)
 weather.command("clear")
 await settle()
 ok=ok and not cover.visible
 var actor=view.views.values()[0]
 actor.position=view.grounded_position(Vector3(4.5,0,0))
 cam.position=mid+Vector3(-6,9,13)
 cam.look_at(mid)
 await settle()
 ok=ok and absf(actor.position.y-field.walk_height(4.5,0))<.001
 print("BRIDGE_TEST ",ok)
 view.get_viewport().get_texture().get_image().save_png("user://combat-bridge-unit.png")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
