extends SceneTree
func _initialize():call_deferred("run")
func run():
 var camera:=Camera3D.new();root.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL
 var worst:=0.0;var count:=0
 for size in [3.5,10.0,40.0]:
  camera.size=size
  for pitch in [atan2(30.0,32.0),PI/4,PI/6]:
   for yaw in [0.0,PI/3,PI/2]:
    camera.position=Basis(Vector3.UP,yaw)*Vector3(0,sin(pitch)*40,cos(pitch)*40);camera.look_at(Vector3.ZERO)
    await process_frame
    var up:Vector3=camera.global_transform.basis.inverse()*Vector3.UP
    var factor:float=(35.0/3.5)*(1.5/64.0)/Vector2(up.x,up.y).length()
    var anchor:=camera.unproject_position(Vector3.ZERO)
    var hex_pixels:=anchor.distance_to(camera.unproject_position(camera.global_basis.x*1.5))
    for depth in [0.0254,0.1524,0.3048,0.4572]:
     var lift:=anchor.distance_to(camera.unproject_position(Vector3.UP*depth*factor))
     var original:float=depth*(35.0/3.5)*hex_pixels/64.0
     worst=maxf(worst,absf(lift-original));count+=1
     assert(absf(lift-original)<0.001,"Source screen displacement mismatch")
    if yaw==0 and size==3.5:print("SNOW_PROJECTION pitch=",rad_to_deg(pitch)," corrected_scale=",factor," previous_amplification=",(1.5/3.048)/factor)
 print("SNOW_PROJECTION_PASS cases=",count," worst_pixel_error=",worst)
 quit()

