extends RefCounted
## combat-environment-state.js sampleCorpseOffset, in original projected map coordinates.
const SQUASH=31.5/64.0
static func radius(height:float) -> float:return 24.0*maxf(0.35,height/1.8288)
static func sample(center:Vector2,height:float,others:Array,random:Callable,valid_path:Callable) -> Vector2:
 if height>=3.6576:return Vector2.ZERO
 var vertices=[Vector2(0,-21),Vector2(32,-10.5),Vector2(32,10.5),Vector2(0,21),Vector2(-32,10.5),Vector2(-32,-10.5)]
 var valid=func(offset:Vector2)->bool:
  var end:=center+offset
  if not valid_path.call(center,end):return false
  for other in others:
   var delta:Vector2=end-other.center
   if Vector2(delta.x,delta.y/SQUASH).length()<radius(height)+other.radius+3:return false
  return true
 var preferred:=Vector2.ZERO
 for attempt in 12:
  var side:=mini(5,int(float(random.call())*6));var r:=0.5*sqrt(float(random.call()));var mix:=float(random.call())
  var offset:Vector2=vertices[side].lerp(vertices[(side+1)%6],mix)*r
  if attempt==0:preferred=offset
  if valid.call(offset):return offset
 var phase:=atan2(preferred.y/SQUASH,preferred.x)
 for ring in range(1,13):
  for i in 24:
   var angle:=phase+i*PI/12;var offset:=Vector2(cos(angle)*ring*12,sin(angle)*ring*12*SQUASH)
   if valid.call(offset):return offset
 return Vector2.ZERO
static func to_source(p:Vector3)->Vector2:return Vector2(p.x*64/1.5,p.z*31.5/(sqrt(3.0)*0.75))
static func to_world(p:Vector2)->Vector3:return Vector3(p.x*1.5/64,0,p.y*sqrt(3.0)*0.75/31.5)

# Final-pose footprint, in the same unsquashed source space used for separation.
static func footprint(points:Array,yaw:float)->Dictionary:
 var hull:=PackedVector2Array()
 var values:Array=[];var lo:=Vector2(INF,INF);var hi:=-lo
 for point in points:
  var p:Vector2=to_source(Basis(Vector3.UP,yaw)*point);hull.append(p);p.y/=SQUASH
  values.append(p);lo=lo.min(p);hi=hi.max(p)
 if values.is_empty():return {"shift":Vector2.ZERO,"radius":24.}
 var middle:Vector2=(lo+hi)*.5;var extent:=0.
 for p in values:extent=maxf(extent,p.distance_to(middle))
 return {"shift":Vector2(middle.x,middle.y*SQUASH),"radius":extent,"hull":Geometry2D.convex_hull(hull)}
static func clear_path(field:Dictionary,height:float,a:Vector2,b:Vector2)->bool:
 const Rules=preload("res://movement_rules.gd")
 const Bridge=preload("res://timber_bridge.gd")
 var start:=to_world(a);var end:=to_world(b)
 if field.get("id")=="outdoor-field":
  # First and last posts are two deck segments inward. Allow for post width and skinning bins.
  var left:=Rules.world(Vector2i(Bridge.WEST,0)).x
  var span:=Rules.world(Vector2i(Bridge.EAST,0)).x-left
  var inset:=span*2./Bridge.COUNT
  for side in [-1,1]:
   var nearest:=Geometry2D.get_closest_points_between_segments(Vector2(start.x,start.z),Vector2(end.x,end.z),Vector2(left+inset,side*.738),Vector2(left+span-inset,side*.738))
   if nearest[0].distance_to(nearest[1])<.15:return false
 var previous:=Rules.from_world(start)
 var steps:=maxi(1,ceili(start.distance_to(end)/.1))
 for i in range(steps+1):
  var cell:=Rules.from_world(start.lerp(end,float(i)/steps))
  if i>0 and cell==previous:continue
  if Rules.blocked(field,[],{},previous,cell):return false
  if cell!=previous and is_inf(Rules.step_cost(field,{"height":height},previous,cell)):return false
  previous=cell
 return true

static func fits(root:Vector2,body:Dictionary,clear:Callable)->bool:
 var hull:PackedVector2Array=body.get("hull",PackedVector2Array())
 for i in hull.size():
  var tip:Vector2=root+hull[i]
  if not clear.call(root,tip) or not clear.call(tip,root+hull[i-1]):return false
 return true

static func place(center:Vector2,body:Dictionary,others:Array,random:Callable,valid_path:Callable,preferred:Callable)->Vector2:
 var candidates:Array=[Vector2.ZERO];var phase:float=float(random.call())*TAU
 for ring in range(1,13):
  for i in 24:
   var angle:float=phase+i*PI/12.
   candidates.append(Vector2(cos(angle)*ring*12,sin(angle)*ring*12*SQUASH))
 var best:=Vector2.ZERO;var best_overlap:=INF;var best_preferred:=false
 for offset in candidates:
  if not valid_path.call(center,center+offset):continue
  var at:Vector2=center+offset+body.shift;var overlap:=0.
  for other in others:
   var delta:Vector2=at-other.center;delta.y/=SQUASH
   overlap+=maxf(0.,float(body.radius)+float(other.radius)+3.-delta.length())
  var free:bool=preferred.call(center+offset,at,float(body.radius))
  if overlap>best_overlap or (overlap==best_overlap and (best_preferred or not free)):continue
  if not fits(center+offset,body,valid_path):continue
  if overlap==0. and free:return offset
  # Corpse separation takes priority, then living occupancy, then nearest candidate.
  if overlap<best_overlap or (is_equal_approx(overlap,best_overlap) and free and not best_preferred):
   best=offset;best_overlap=overlap;best_preferred=free
 return Vector2.INF if is_inf(best_overlap) and body.has("hull") else best
