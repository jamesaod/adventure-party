extends SceneTree
func _initialize():call_deferred("run")
func run():
 var view:=SubViewport.new();view.size=Vector2i(64,64);view.own_world_3d=true;view.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(view)
 var world:=Node3D.new();view.add_child(world)
 var env=preload("res://workshop_lighting.gd").environment(Color.BLACK);env.environment.tonemap_mode=Environment.TONE_MAPPER_LINEAR;env.environment.tonemap_exposure=1;world.add_child(env)
 var camera:=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=2;world.add_child(camera)
 var quad:=MeshInstance3D.new();quad.mesh=QuadMesh.new();world.add_child(quad)
 var material:=StandardMaterial3D.new();material.albedo_color=Color(.5,.4,.3);quad.set_surface_override_material(0,material)
 preload("res://workshop_lighting.gd").apply(world)
 var data:Dictionary=preload("res://workshop_lighting.gd").config();var worst:=0.0
 for normal in [Vector3.BACK,Vector3.UP,Vector3.DOWN]:
  quad.quaternion=Quaternion(Vector3.BACK,normal);camera.position=normal*3;camera.look_at(Vector3.ZERO,Vector3.BACK if absf(normal.y)>.9 else Vector3.UP)
  for i in 5:await process_frame
  await RenderingServer.frame_post_draw
  var pixel:=view.get_texture().get_image().get_pixel(32,32).srgb_to_linear()
  var sky:=Vector3(data.sky[0],data.sky[1],data.sky[2]);var ground:=Vector3(data.ground[0],data.ground[1],data.ground[2]);var sun:=Vector3(data.sun[0],data.sun[1],data.sun[2])
  var base:=material.albedo_color.srgb_to_linear();var diffuse:=Vector3(base.r,base.g,base.b)*(sun*float(data.sunEnergy)+ground.lerp(sky,normal.y*.5+.5)*float(data.skyEnergy))/PI
  var peak:=maxf(diffuse.x,maxf(diffuse.y,diffuse.z))
  if peak>.6:diffuse*=((.6+.6*(peak-.6)/peak)/peak)
  worst=maxf(worst,Vector3(pixel.r,pixel.g,pixel.b).distance_to(diffuse))
 if worst>.025:push_error("Original ambient/hemisphere GPU mismatch: "+str(worst));quit(1);return
 print("PASS original noon ambient/hemisphere GPU diffuse; maximum linear RGB error=",worst)
 world.free();view.free();quit()
