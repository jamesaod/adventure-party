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
 var mat=view.outdoor_view.ground_material
 await settle()
 var screen=app.preview.get_viewport().get_texture()
 var before=screen.get_image()
 before.save_png("user://combat-flat-grass.png")
 if not mat.get_shader_parameter("single_ground_material"):push_error("Expected isolated base")
 var paint=mat.get_shader_parameter("grass_paint_mask").get_image().get_pixel(0,0)
 if paint!=Color(0.,0.,0.,0.):push_error("Nonzero unpainted layer weights")
 var controls=preload("res://world_maps/ground_texture_controls.gd").new()
 for key in controls.values:
  if key.ends_with("_source"):continue
  var param="grass_height_world" if key=="grass_height_inches" else key
  var expected=controls.values[key]*(.0125 if key=="grass_height_inches" else 1.)
  if key=="grass_layers_enabled":expected=0.
  if not is_equal_approx(mat.get_shader_parameter(param),expected):push_error("Grass default mismatch "+key)
 if view.outdoor_view.get_node("Grass").visible:push_error("Blades enabled")
 for layer in ["dry","worn"]:
  for kind in ["albedo","normal","height","roughness","ao"]:
   if mat.get_shader_parameter("grass_"+layer+"_"+kind)!=null:push_error("Unexpected layer "+layer)
 for key in ["combat_grass_texture","grass_normal_map","grass_height_map","grass_roughness_map","grass_ao_map","grass_luminance_gain"]:
  var tex=mat.get_shader_parameter(key)
  if tex==null or not tex.resource_path.contains("/uniform_grass/"):
   push_error("Missing grass map "+key)
   get_tree().root.get_node("EvaluationShutdown").shutdown()
   return
 var black=Image.create(4,4,false,Image.FORMAT_RGB8)
 black.fill(Color.BLACK)
 mat.set_shader_parameter("grass_luminance_gain",ImageTexture.create_from_image(black))
 await settle()
 var after=screen.get_image()
 var changed=0
 for y in range(0,before.get_height(),4):
  for x in range(0,before.get_width(),4):
   if before.get_pixel(x,y).g-after.get_pixel(x,y).g>.12:changed+=1
 print("GRASS_BASE_ONLY 6 maps; 10 inactive maps absent; samples darkened by gain override: ",changed," / ",before.get_width()*before.get_height()/16)
 if changed<before.get_width()*before.get_height()/80:push_error("No visible flattened grass response")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
