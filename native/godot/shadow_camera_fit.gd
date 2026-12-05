extends RefCounted
## Orthographic receiver depth fit. Directional caster extrusion stays engine-owned.
var enabled:=true
var minimum_y:=-1.0
var maximum_y:=8.0
var initialized:=false
func prepare(outdoor:Node3D)->void:
 var field=preload("res://outdoor_field.gd")
 var deepest:=0.0
 for i in range(0,field.values.size(),4):deepest=maxf(deepest,field.values[i])
 minimum_y=-(deepest+0.1524)*preload("res://render_scale.gd").AUTHORED_TO_WORLD-2.0
 # Keep the full authored tree height even when a tree is outside the camera.
 for mesh in outdoor.find_children("*","MeshInstance3D",true,false):
  var box: AABB=mesh.global_transform*mesh.get_aabb()
  maximum_y=maxf(maximum_y,box.end.y+2.0)
 initialized=true
func update(camera:Camera3D)->void:
 if not enabled or not initialized:return
 if camera.projection!=Camera3D.PROJECTION_ORTHOGONAL:return
 var forward:Vector3=-camera.global_basis.z
 if forward.y>=-0.05:return
 var rect:=camera.get_viewport().get_visible_rect()
 var nearest:=INF;var farthest:=0.0
 for screen in [Vector2.ZERO,Vector2(rect.size.x,0),rect.size,Vector2(0,rect.size.y)]:
  var origin:=camera.project_ray_origin(screen)
  for height in [minimum_y,maximum_y]:
   var point:Vector3=origin+forward*((height-origin.y)/forward.y)
   var depth:float=(point-camera.global_position).dot(forward)
   nearest=minf(nearest,depth);farthest=maxf(farthest,depth)
 # Outward quantization avoids small oscillations; margins cover motion/snow.
 var near_plane:=maxf(0.05,floorf(nearest-2.0))
 var far_plane:=maxf(near_plane+1.0,ceilf(farthest+2.0))
 if not is_equal_approx(camera.near,near_plane):camera.near=near_plane
 if not is_equal_approx(camera.far,far_plane):camera.far=far_plane
