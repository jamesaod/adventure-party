extends Node
## Source: adventure-party.js updateComputerCameraFollow/frameRangedAction/
## restoreRangedCameraForTurn. Projection adapter uses Godot's orthographic axes.
var shadow_fit=preload("res://shadow_camera_fit.gd").new()
var view:Node3D
static var ranged_preference:=true
var enabled:=ranged_preference
var generation:=0
var framing:=false
var saved:Dictionary={}
var active_id:=""
var sample_id:=""
var previous:=Vector3.ZERO
const CINEMATIC_DEGREES:=25.0
const MAX_VIEW_HEXES:=18.0
static func maximum_zoom_size(camera:Camera3D)->float:
 # Bound the ground-plane footprint along both world map axes, not screen pixels.
 var aspect:=camera.get_viewport().get_visible_rect().size.aspect()
 var ray:Vector3=-camera.global_basis.z
 if absf(ray.y)<0.001:return 2.0
 var right:Vector3=camera.global_basis.x-ray*(camera.global_basis.x.y/ray.y)
 var up:Vector3=camera.global_basis.y-ray*(camera.global_basis.y.y/ray.y)
 var width:=1.0 if camera.keep_aspect==Camera3D.KEEP_WIDTH else aspect
 var height:=1.0/aspect if camera.keep_aspect==Camera3D.KEEP_WIDTH else 1.0
 var span:=maxf(absf(right.x)*width+absf(up.x)*height,absf(right.z)*width+absf(up.z)*height)
 return MAX_VIEW_HEXES*preload("res://render_scale.gd").HEX_SPACING/maxf(span,0.001)
func clamp_zoom(value:float)->float:
 return clampf(value,2.0,maxf(2.0,maximum_zoom_size(view.camera)))
func center()->Vector3:
 var camera:Camera3D=view.camera
 var hit=Plane(Vector3.UP,0).intersects_ray(camera.project_ray_origin(view.get_viewport().get_visible_rect().size*0.5),camera.project_ray_normal(Vector2.ZERO))
 return hit if hit!=null else Vector3.ZERO
func elevation_degrees()->float:
 var back:Vector3=view.camera.basis.z
 return rad_to_deg(atan2(back.y,Vector2(back.x,back.z).length()))

func set_elevation(degrees:float)->void:
 manual()
 view.stop_rotation()
 var cam:Camera3D=view.camera
 var pivot:=center()
 var distance:=cam.position.distance_to(pivot)
 # The screen-right axis still defines heading at the vertical pole.
 var right:=cam.basis.x.normalized()
 var back:=right.cross(Vector3.UP).rotated(right,-deg_to_rad(clampf(degrees,15.,90.)))
 cam.transform=Transform3D(Basis(right,back.cross(right),back),pivot+back*distance)
 cam.size=clamp_zoom(cam.size)
 shadow_fit.update(cam)

func focus(point:Vector3)->void:
 view.camera.position+=point-center()
func cancel()->void:
 generation+=1;framing=false;sample_id=""
func set_enabled(value:bool)->void:
 enabled=value;ranged_preference=value;cancel()
func manual()->void:
 cancel();saved.clear()
func source_ease(t:float)->float:return t*t*t*(t*(t*6-15)+10)
func animate(destination:Vector3,size:float,seconds:float)->void:
 cancel();var token:=generation;framing=true;view.stop_rotation()
 size=clamp_zoom(size)
 var start:Vector3=view.camera.position;var end:Vector3=start+destination-center();var start_size:float=view.camera.size
 var started:=Time.get_ticks_usec()
 while is_inside_tree() and generation==token:
  var t:=minf(1.0,(Time.get_ticks_usec()-started)/1000000.0/seconds)
  view.camera.position=start.lerp(end,source_ease(t));view.camera.size=clamp_zoom(lerpf(start_size,size,source_ease(t)))
  if t>=1:break
  await get_tree().process_frame
 if generation==token:framing=false
func frame_attack(id:String,target_id:String)->void:
 if not view.views.has(id) or not view.views.has(target_id):return
 while framing and saved.is_empty():await get_tree().process_frame
 var a:Node3D=view.views[id];var b:Node3D=view.views[target_id]
 if not a.visible or not b.visible:return
 if not enabled:
  cancel();focus(a.position);await get_tree().create_timer(0.18).timeout;return
 if saved.is_empty():saved={"actor":id,"size":view.camera.size}
 var camera:Camera3D=view.camera;var span:Vector3=b.position-a.position
 var aspect:float=view.get_viewport().get_visible_rect().size.aspect()
 var vertical:=maxf(absf(span.dot(camera.global_basis.y))+1.5*2.8,(absf(span.dot(camera.global_basis.x))+1.5*2)/aspect)
 var needed:float=vertical*aspect if camera.keep_aspect==Camera3D.KEEP_WIDTH else vertical
 var destination:Vector3=(a.position+b.position)*0.5+camera.global_basis.y*1.5*0.65
 var size:=clamp_zoom(maxf(camera.size,needed)) # Never zoom in for a ranged shot.
 if camera.unproject_position(destination).distance_to(view.get_viewport().get_visible_rect().size*0.5)<0.5 and absf(size-camera.size)<0.0001:return
 await animate(destination,size,0.7)
func turn_changed()->void:
 var unit:Dictionary=view.controller.selected()
 if unit.is_empty() or unit.id==active_id:return
 active_id=unit.id;sample_id=""
 var actor:Node3D=view.views.get(active_id)
 var can_focus:bool=is_instance_valid(actor) and actor.visible and unit.alive
 if not saved.is_empty() and saved.actor!=active_id:
  var size:float=saved.size;saved.clear()
  animate(actor.position if can_focus else center(),size,0.45)
 elif saved.is_empty() and can_focus:
  animate(actor.position,view.camera.size,0.45)
func impact(target:Node3D,hit:bool)->void:
 if enabled or not target.visible:return
 var screen:Vector2=view.camera.unproject_position(target.position)
 if not hit or not view.get_viewport().get_visible_rect().has_point(screen):focus(target.position)
func _process(dt:float)->void:
 var stamp:int=preload("res://combat_profiler.gd").start()
 _profiled_process(dt)
 preload("res://combat_profiler.gd").finish("Camera / follow",stamp)

func _profiled_process(dt:float)->void:
 if is_instance_valid(view) and is_instance_valid(view.camera):view.camera.size=clamp_zoom(view.camera.size)
 if is_instance_valid(view) and view.ready_for_test and is_instance_valid(view.outdoor_view):
  if not shadow_fit.initialized:shadow_fit.prepare(view.outdoor_view)
  shadow_fit.update(view.camera)
 if not is_instance_valid(view) or not view.ready_for_test or framing:return
 var unit:Dictionary=view.controller.selected()
 if unit.is_empty() or not unit.alive or unit.get("fled",false):sample_id="";return
 var actor:Node3D=view.views.get(unit.id)
 if not is_instance_valid(actor) or not actor.visible or actor.action!="move":sample_id="";return
 var target:Vector3=actor.position;target.y=0
 # Manual and automated movement share continuous actor-position follow.
 dt=clampf(dt,0.000001,0.1)
 var prior:Vector3=previous if sample_id==unit.id else target
 var velocity:Vector3=(target-prior)/dt;var decay:=exp(-12*dt)
 var next:Vector3=target-velocity/12+(center()-prior+velocity/12)*decay
 view.camera.position+=next-center();previous=target;sample_id=unit.id

