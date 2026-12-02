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
static func prepare(field:Dictionary,units:Array,unit:Dictionary,path:Array) -> Array:
 var wet:=false
 for i in range(1,path.size()):
  if Rules.step_cost(field,unit,path[i-1],path[i])>1:wet=true
 for strength in ([0.0] if wet else [0.32,0.24,0.16,0.08,0.0]):
  var points:Array=[];var curves:Array=[];var valid:=true
  for i in path.size():
   var p:=Vector2(path[i])
   if i>0 and i<path.size()-1:p+=float(strength)*(Vector2(path[i-1])+Vector2(path[i+1])-2*p)
   points.append(p)
  for i in range(1,points.size()):
   var a:Vector2=points[i-1];var b:Vector2=points[i]
   var prev:Vector2=points[maxi(0,i-2)];var next:Vector2=points[mini(points.size()-1,i+1)]
   var c:Array=[a,a+(b-prev)/6,b-(next-a)/6,b] if strength>0 else [a,a+(b-a)/3,a+2*(b-a)/3,b]
   curves.append(c)
   if strength>0 and not clear(field,units,unit,c):valid=false;break
  if valid:return curves
 return []
