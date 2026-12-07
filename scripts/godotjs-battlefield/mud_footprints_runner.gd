extends Node
func _ready():call_deferred("run")
func check(ok:bool,message:String)->bool:
 if not ok:push_error(message);get_tree().quit(1)
 return ok
func run():
 var app=load("res://app.tscn").instantiate();add_child(app);await get_tree().process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 var field=preload("res://outdoor_field.gd");var mud=app.preview.outdoor_view.mud_footprints
 if not check(mud.ground_material.shader.get_shader_uniform_list().any(func(u):return u.name=="mud_patch"),"Runtime terrain shader lacks mud support"):return
 if not check(mud.tiles.is_empty(),"Untouched map allocated footprint tiles"):return
 var bank:=Vector2.INF;var bed:=Vector2.INF;var dry:=Vector2.INF
 for z in range(-25,26):
  for x in range(-25,26):
   var state:Vector2=field.sample(x,z)
   if state.x>.01 and state.y<=.001:bank=Vector2(x,z)
   if state.y>.01 and state.y<.25:bed=Vector2(x,z)
   if not mud.eligible(x,z):dry=Vector2(x,z)
 if not check(bank!=Vector2.INF and bed!=Vector2.INF and dry!=Vector2.INF,"Missing test terrain"):return
 var contact={"x":dry.x,"z":dry.y,"angle":.7,"length":.30,"width":.14}
 mud.stamp(contact)
 if not check(mud.tiles.is_empty(),"Dry grass allocated tiles"):return
 for at in [bank,bed]:
  contact.x=at.x;contact.z=at.y;mud.stamp(contact)
 mud.flush()
 if not check(mud.tiles.size()>0 and mud.uploads>0,"Mud stamps missing"):return
 var saved:Dictionary={}
 for key in mud.tiles:saved[key]=mud.tiles[key].image.get_data()
 for minute in 20:mud.update_actors([],60.)
 for key in saved:
  if not check(mud.tiles.has(key) and mud.tiles[key].image.get_data()==saved[key],"Persistent impressions changed with elapsed time"):return
 var tile=mud.tiles.values()[0]
 if not check(tile.node.material_override.get_shader_parameter("mud_patch")==true and tile.node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()==16641,"High-resolution deformation tile missing"):return
 var count:int=mud.tiles.size();var uploads:int=mud.uploads;mud.flush()
 if not check(uploads==mud.uploads,"Unchanged tile uploaded"):return
 mud.set_enabled(false);contact.x=bed.x+8;mud.stamp(contact)
 if not check(mud.tiles.size()==count,"Disabled system stamped"):return
 mud.set_enabled(true);mud.clear()
 var actor=app.preview.actors[0];actor.paused=true;actor.position=app.preview.grounded_position(Vector3(bed.x,0,bed.y));actor.set_action("move")
 for i in 30:
  actor.clock=i*.05;actor.sample();mud.update_actors([actor],.05)
 if not check(not mud.tiles.is_empty(),"Actual animated feet left no prints"):return
 # Inspect visible pixels in a known interior stream location, after real walking.
 mud.clear();app.preview.process_mode=Node.PROCESS_MODE_DISABLED
 var site:=Vector2.INF
 for cell in app.preview.controller.field.cells:
  var pos:Vector3=preload("res://movement_rules.gd").world(Vector2i(cell[0],cell[1]))
  var water:Vector2=field.sample(pos.x,pos.z)
  if water.y>.01 and water.y<.25 and (site==Vector2.INF or Vector2(pos.x,pos.z).length()<site.length()):site=Vector2(pos.x,pos.z)
 if not check(site!=Vector2.INF,"No interior stream render site"):return
 for unit in app.preview.actors:unit.hide()
 var center:=Vector3(site.x,field.elevation(site.x,site.y),site.y)
 app.preview.camera.position=center+Vector3(0,8,8);app.preview.camera.look_at(center);app.preview.camera.size=4.
 mud.new_tile(Vector2i(floori(site.x/4.),floori(site.y/4.)))
 for frame in 25:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var before:Image=app.preview.camera.get_viewport().get_texture().get_image()
 for step in 5:
  contact.x=site.x+(step-2)*.3;contact.z=site.y+(.09 if step%2 else -.09);contact.angle=0.;mud.stamp(contact)
 mud.flush()
 for frame in 25:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var after:Image=app.preview.camera.get_viewport().get_texture().get_image()
 before.save_png("user://mud-before.png");after.save_png("user://mud-after.png")
 var changed:=0
 var darker:=0
 var pixel:Vector2i=Vector2i(app.preview.camera.unproject_position(center))
 for y in range(maxi(0,pixel.y-80),mini(after.get_height(),pixel.y+80)):
  for x in range(maxi(0,pixel.x-200),mini(after.get_width(),pixel.x+200)):
   var a:Color=before.get_pixel(x,y);var b:Color=after.get_pixel(x,y)
   if absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)>.06:changed+=1
 for step in 5:
  var at:=Vector3(site.x+(step-2)*.3,0.,site.y+(.09 if step%2 else -.09));at.y=field.elevation(at.x,at.z)
  var pixel_at:Vector2i=Vector2i(app.preview.camera.unproject_position(at))
  for y in range(maxi(0,pixel_at.y-5),mini(after.get_height(),pixel_at.y+6)):
   for x in range(maxi(0,pixel_at.x-9),mini(after.get_width(),pixel_at.x+10)):
    if before.get_pixel(x,y).get_luminance()-after.get_pixel(x,y).get_luminance()>.02:darker+=1
 if not check(darker>40,"Footprint centers lack visible contrast"):return
 print("MUD_DARKENED_PIXELS ",darker)
 print("MUD_VISIBLE_PIXELS ",changed," site=",site," tile_count=",mud.tiles.size())
 if not check(changed>40,"Mud deformation is not visibly rendered"):return
 print("MUD_FOOTPRINTS_PASS persistent 20-minute history, dense displaced terrain, sparse allocation, bank/bed, toggle, animated feet; tiles=",mud.tiles.size())
 mud.clear()
 if not check(mud.tiles.is_empty(),"Clear failed"):return
 app.show_setup();await get_tree().process_frame
 get_tree().root.get_node("EvaluationShutdown").shutdown()
