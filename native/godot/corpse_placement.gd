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
 var values:Array=[];var lo:=Vector2(INF,INF);var hi:=-lo
 for point in points:
  var p:Vector2=to_source(Basis(Vector3.UP,yaw)*point);p.y/=SQUASH
  values.append(p);lo=lo.min(p);hi=hi.max(p)
 if values.is_empty():return {"shift":Vector2.ZERO,"radius":24.}
 var middle:Vector2=(lo+hi)*.5;var extent:=0.
 for p in values:extent=maxf(extent,p.distance_to(middle))
 return {"shift":Vector2(middle.x,middle.y*SQUASH),"radius":extent}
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
  if overlap==0. and free:return offset
  # Corpse separation takes priority, then living occupancy, then nearest candidate.
  if overlap<best_overlap or (is_equal_approx(overlap,best_overlap) and free and not best_preferred):
   best=offset;best_overlap=overlap;best_preferred=free
 return best
