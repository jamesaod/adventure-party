extends Node2D
## Original missileTrailPoints: 24 backward arc samples, 16px gap, 96px tail.
const Flight=preload("res://projectile_timing.gd")
var points:=PackedVector2Array()
static func clip_samples(samples:PackedVector2Array,offset:float=16.0,max_length:float=96.0) -> PackedVector2Array:
 var result:=PackedVector2Array()
 if samples.size()<2:return result
 var previous:=samples[0];var distance:=0.0
 for next in samples.slice(1):
  var length:=previous.distance_to(next)
  if length>0:
   var from:=maxf(offset,distance);var to:=minf(offset+max_length,distance+length)
   if to>from:
    if result.is_empty():result.append(previous.lerp(next,(from-distance)/length))
    result.append(previous.lerp(next,(to-distance)/length))
  distance+=length
  if distance>=offset+max_length:break
  previous=next
 return result
func update_flight(flight:Dictionary,progress:float,camera:Camera3D) -> void:
 var samples:=PackedVector2Array();var t:=clampf(progress,0,1)
 if t>0:
  for i in 25:
   var p:=Flight.point(flight,t*(1.0-float(i)/24))
   if camera.is_position_behind(p):samples.clear();break
   samples.append(camera.unproject_position(p))
 points=clip_samples(samples);queue_redraw()
func _draw() -> void:
 if points.size()<2:return
 var near:=points[0];var axis:=points[-1]-near;var squared:=axis.length_squared()
 for i in range(1,points.size()):
  var middle:Vector2=(points[i-1]+points[i])*0.5
  var fraction:=clampf((middle-near).dot(axis)/maxf(0.000001,squared),0,1)
  draw_line(points[i-1],points[i],Color(214.0/255,198.0/255,156.0/255,0.5*(1-fraction)),1.0,true)
