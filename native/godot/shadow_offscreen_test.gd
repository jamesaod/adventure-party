extends SceneTree
func _initialize():call_deferred("run")
func run():
 var world:=Node3D.new();root.add_child(world)
 var light:=DirectionalLight3D.new();world.add_child(light);light.rotation_degrees=Vector3(-15,-30,0);light.shadow_enabled=true;light.directional_shadow_fade_start=1.0
 RenderingServer.directional_shadow_atlas_set_size(4096,false)
 var floor_node:=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=Vector2(100,100);floor_node.mesh=plane;world.add_child(floor_node)
 var pole:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=Vector3(1.,8.,1.);pole.mesh=box;pole.position.y=4.;world.add_child(pole)
 var camera:=Camera3D.new();world.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.current=true
 var ray:Vector3=-light.global_basis.z
 var target:Vector3=pole.position+ray*(-pole.position.y/ray.y)
 var fit=preload("res://shadow_camera_fit.gd").new();fit.initialized=true;fit.minimum_y=-1.;fit.maximum_y=10.
 for zoom in [2.,4.,7.]:
  camera.size=zoom;camera.position=target+Vector3(0,20,20);camera.look_at(target);fit.update(camera)
  var size:Vector2=root.get_visible_rect().size
  # Entire caster sits outside the receiver's camera frustum.
  var outside:=true
  for i in 8:
   var point:Vector3=pole.global_transform*pole.get_aabb().get_endpoint(i)
   if Rect2(Vector2.ZERO,size).has_point(camera.unproject_position(point)):outside=false
  assert(outside,"Offscreen test caster entered viewport")
  var values:Array=[]
  for shadow in [false,true]:
   light.shadow_enabled=shadow
   for frame in 20:await process_frame
   await RenderingServer.frame_post_draw
   var image:=root.get_texture().get_image();var at:=camera.unproject_position(target)
   values.append(image.get_pixelv(at).get_luminance())
  assert(values[0]-values[1]>.1,"Offscreen caster lost its visible shadow")
  print("OFFSCREEN_SHADOW_PASS zoom=",zoom," lit/shadow=",values)
 world.queue_free();await process_frame;await process_frame;quit()
