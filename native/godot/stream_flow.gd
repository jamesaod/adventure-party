extends RefCounted
const Field=preload("res://outdoor_field.gd")
var path:PackedVector2Array=[]
var tangents:PackedVector2Array=[]
var speed:=0.0
func prepare(map:Dictionary)->void:
 path.clear();tangents.clear();speed=maxf(0.,float(map.settings.speed))
 for p in map.path:path.append(Vector2(p.x,p.y))
 for i in path.size():tangents.append((path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized())
func velocity(point:Vector2)->Vector2:
 var best:=INF;var direction:=Vector2.ZERO
 for i in range(path.size()-1):
  var edge:Vector2=path[i+1]-path[i];var t:float=clampf((point-path[i]).dot(edge)/maxf(edge.length_squared(),.00001),0.,1.)
  var distance:float=point.distance_squared_to(path[i]+edge*t)
  if distance<best:best=distance;direction=tangents[i].lerp(tangents[i+1],t).normalized()
 var water:float=Field.sample(point.x,point.y).y
 if water<=.001:return Vector2.ZERO
 return direction*speed*.35*smoothstep(.001,.20,water)
