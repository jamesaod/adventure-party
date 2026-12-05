extends RefCounted
## Source: combat-movement.js prepareCombatWalkPath/sampleCombatWalkCurve/combatWalkArc.
const Rules=preload("res://movement_rules.gd")
static func world(p:Vector2) -> Vector3:return Vector3((p.x+p.y*0.5)*1.5,0,p.y*sqrt(3.0)*0.75)
static func sample(c:Array,t:float) -> Vector2:
 var u:=1.0-t
 return c[0]*u*u*u+c[1]*3.0*u*u*t+c[2]*3.0*u*t*t+c[3]*t*t*t
static func arc(c:Array) -> Dictionary:
 var lengths:Array=[0.0];var previous:Vector2=c[0]
 for i in range(1,33):
  var p:=sample(c,float(i)/32.0)
  lengths.append(float(lengths[-1])+world(p-previous).length()/1.5);previous=p
 return {"length":lengths[-1],"lengths":lengths}
static func parameter(a:Dictionary,progress:float) -> float:
 var distance:float=progress*a.length;var i:=1
 while i<32 and a.lengths[i]<distance:i+=1
 return (i-1+(distance-a.lengths[i-1])/maxf(0.000000001,a.lengths[i]-a.lengths[i-1]))/32.0
static func clear(field:Dictionary,units:Array,unit:Dictionary,c:Array) -> bool:
 # Current native production actors occupy one hex. Sweep the original .23-hex disk.
 var previous:Vector2
 for i in 25:
  var p:=sample(c,float(i)/24)
  for k in 9:
   var angle:=k*PI/4.0
   var dy:=0.0 if k==8 else sin(angle)*0.23/0.8660254
   var dx:=0.0 if k==8 else cos(angle)*0.23-dy/2
   var q:=p+Vector2(dx,dy);var cell:=Rules.rounded(q.x,q.y)
   if Rules.blocked(field,units,unit,cell,cell):return false
   if Rules.step_cost(field,unit,cell,cell)>1:return false
   var center:=Rules.rounded(p.x,p.y)
   if Rules.blocked(field,units,unit,center,cell):return false
   if i>0:
    var old:=Rules.rounded(previous.x+dx,previous.y+dy)
    if Rules.blocked(field,units,unit,old,cell):return false
  previous=p
 return true
static func from_world(p:Vector3) -> Vector2:
 var r:=p.z/(sqrt(3.0)*0.75)
 return Vector2(p.x/1.5-r*0.5,r)
static func anchored(c:Array,position:Vector3) -> Array:
 var result:=c.duplicate();var start:=from_world(position);var delta:Vector2=start-result[0]
 result[0]=start;result[1]+=delta
 return result
# Correlated Gaussian lateral offsets, bounded to 0.14 hex spacing.
# Presentation-only RNG never advances combat/damage randomness.
static func wander(unit:Dictionary,path:Array)->Array:
 var rng:=RandomNumberGenerator.new();rng.seed=hash(str(unit.get("id",""))+str(path[0]))
 var offsets:Array=[];var lateral:=0.0
 for i in path.size():
  lateral=clampf(lateral*0.75+rng.randfn(0.0,0.055),-0.14,0.14)
  if i==0 or i==path.size()-1:offsets.append(Vector2.ZERO);continue
  var direction:=world(Vector2(path[i+1])-Vector2(path[i-1])).normalized()
  var offset:=Vector3(-direction.z,0,direction.x)*lateral*1.5
  offsets.append(from_world(offset))
 return offsets
static func prepare(field:Dictionary,units:Array,unit:Dictionary,path:Array) -> Array:
 if path.size()<2:return []
 # Original corner strengths and Catmull-Rom-to-Bezier construction. Restrict
 # only affected corners instead of flattening every turn on a mixed route.
 var offsets:=wander(unit,path)
 var strengths:Array=[0.32,0.24,0.16,0.08,0.0]
 var levels:Array=[];levels.resize(path.size());levels.fill(0)
 levels[0]=4;levels[-1]=4
 var wet:Array=[]
 for i in range(1,path.size()):
  var restricted:=Rules.step_cost(field,unit,path[i-1],path[i])>1
  wet.append(restricted)
  if restricted:levels[i-1]=4;levels[i]=4
 for attempt in path.size()*4+1:
  var points:Array=[];var curves:Array=[]
  for i in path.size():
   var p:=Vector2(path[i])
   if i>0 and i<path.size()-1:p+=float(strengths[levels[i]])*(Vector2(path[i-1])+Vector2(path[i+1])-2*p)
   if i>0 and i<path.size()-1:p+=offsets[i]*float(4-levels[i])/4.0
   points.append(p)
  var retry:=false
  for i in range(1,points.size()):
   var a:Vector2=points[i-1];var b:Vector2=points[i]
   var prev:Vector2=points[maxi(0,i-2)];var next:Vector2=points[mini(points.size()-1,i+1)]
   var rounded:bool=not wet[i-1] and (levels[i-1]<4 or levels[i]<4 or (path.size()==2 and attempt==0))
   var c:Array=[a,a+(b-prev)/6,b-(next-a)/6,b] if rounded else [a,a+(b-a)/3,a+2*(b-a)/3,b]
   curves.append(c)
   if rounded and not clear(field,units,unit,c):
    retry=true
    for corner in [i-1,i]:
     if levels[corner]<4:levels[corner]+=1;retry=true
  if not retry:return curves
 return []

