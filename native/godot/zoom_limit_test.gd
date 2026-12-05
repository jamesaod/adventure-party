extends SceneTree
func _initialize():call_deferred("run")
func run():
 var v=SubViewport.new();root.add_child(v)
 var c=Camera3D.new();v.add_child(c);c.projection=Camera3D.PROJECTION_ORTHOGONAL
 var cases=0
 for dims in [Vector2i(1920,1080),Vector2i(1080,1920),Vector2i(2560,1080),Vector2i(1000,1000)]:
  v.size=dims
  for keep in [Camera3D.KEEP_WIDTH,Camera3D.KEEP_HEIGHT]:
   c.keep_aspect=keep
   for pitch in [25,43,65]:
    for yaw in [0,30,90,135]:
     c.rotation=Vector3(deg_to_rad(-pitch),deg_to_rad(yaw),0);c.position=Vector3(0,30,0)
     c.size=preload("res://combat_camera.gd").maximum_zoom_size(c)
     var lo=Vector2(INF,INF);var hi=Vector2(-INF,-INF)
     for screen in [Vector2.ZERO,Vector2(dims.x,0),Vector2(dims),Vector2(0,dims.y)]:
      var hit=Plane(Vector3.UP,0).intersects_ray(c.project_ray_origin(screen),c.project_ray_normal(screen))
      assert(hit!=null)
      lo=lo.min(Vector2(hit.x,hit.z));hi=hi.max(Vector2(hit.x,hit.z))
     var span=hi-lo
     assert(span.x<=27.001 and span.y<=27.001,"Ground footprint exceeded 18 hexes")
     assert(absf(maxf(span.x,span.y)-27)<0.001,"Limit does not reach 18 hexes")
     cases+=1
 print("ZOOM_LIMIT_PASS ",cases," aspect/pitch/yaw/projection cases")
 quit()
