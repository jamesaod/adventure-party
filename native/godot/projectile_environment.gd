extends RefCounted
const Scale=preload("res://render_scale.gd")
const Field=preload("res://outdoor_field.gd")
# Port of resolveEnvironmentArrow's ordinary miss scatter in unsquashed map space.
static func scatter(from: Vector3,aim: Vector3,hex_distance: int,random_values: Vector4) -> Vector3:
 var delta:=Vector2(aim.x-from.x,aim.z-from.z)
 var length:=maxf(delta.length(),0.00001);var direction:=delta/length
 var side: float=(random_values.x-0.5)*Scale.HEX_SPACING*0.65
 var short_landing:=hex_distance>=3 and random_values.y<0.5
 var distance: float=Scale.HEX_SPACING*(0.5+random_values.z*2.0)
 var extra: float=-minf(distance,length*(0.25+random_values.w*0.55)) if short_landing else distance
 return Vector3(aim.x+direction.x*extra-direction.y*side,0,aim.z+direction.y*extra+direction.x*side)
static func destination(from: Vector3,point: Vector3,field: Dictionary) -> Dictionary:
 var a:=Vector2(from.x,from.z);var ray:=Vector2(point.x,point.z)-a
 var nearest:=1.0;var kind:="ground";var wall_id: Variant=null
 for wall in field.get("walls",[]):
  if not wall.get("blocksLOS",true):continue
  var c:=Vector2(float(wall.a.x)*1.5/64.0,float(wall.a.y)*1.5*sqrt(3.0)/63.0)
  var d:=Vector2(float(wall.b.x)*1.5/64.0,float(wall.b.y)*1.5*sqrt(3.0)/63.0)
  var edge:=d-c;var denominator:=ray.cross(edge)
  if absf(denominator)<0.00000001:continue
  var t: float=(c-a).cross(edge)/denominator;var u: float=(c-a).cross(ray)/denominator
  if t>0.00001 and t<=nearest and u>=0 and u<=1:
   nearest=t;kind="wall";wall_id=wall.get("id","")
 var p:=from.lerp(point,nearest)
 if kind=="wall":p.y=0.75*Scale.AUTHORED_TO_WORLD
 elif field.get("id","")=="outdoor-field":
  p.y=Field.elevation(p.x,p.z)
  var sample:=Field.sample(p.x,p.z)
  if sample.y>0.002:kind="water";p.y=(sample.y-sample.x)*Scale.AUTHORED_TO_WORLD
 else:p.y=0
 return {"point":p,"kind":kind,"wall_id":wall_id}
