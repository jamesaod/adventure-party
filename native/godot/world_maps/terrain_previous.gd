extends RefCounted
const R=0.866025403784
const A=0.75
const ZSTEP=1.299038105676
const DIRS=[Vector2i(1,0),Vector2i(0,1),Vector2i(-1,1),Vector2i(-1,0),Vector2i(0,-1),Vector2i(1,-1)]
var cells:Dictionary={}
var seed:int=0
var rock_size:float=.24
var rocks:Array=[]
var rejected:int=0
var accepted:int=0
var triangle_count:int=0
func _init():
 rocks=JSON.parse_string(FileAccess.get_file_as_string("res://world_maps/assets/author_rocks.json"))
func key(c:Vector2i)->String:return "%d,%d"%[c.x,c.y]
func coord(k:String)->Vector2i:
 var a=k.split(",");return Vector2i(int(a[0]),int(a[1]))
func center(c:Vector2i)->Vector3:return Vector3((c.x+c.y*.5)*1.5,0.,c.y*ZSTEP)
func corner(c:Vector2i,i:int)->Vector3:
 var angle=deg_to_rad(30.+60.*i);return center(c)+Vector3(cos(angle)*R,0.,sin(angle)*R)
func contains(c:Vector2i,p:Vector3)->bool:
 var d=p-center(c)
 return maxf(absf(d.x),.5*absf(d.x)+sqrt(3.)*.5*absf(d.z))<=A+.000001
func from_world(p:Vector3)->Vector2i:
 var rr=p.z/ZSTEP;var qq=p.x/1.5-rr*.5
 var q=roundi(qq);var r=roundi(rr);var best=Vector2i(q,r);var distance=INF
 for x in range(q-1,q+2):
  for y in range(r-1,r+2):
   var c=Vector2i(x,y);var d=center(c).distance_squared_to(Vector3(p.x,0,p.z))
   if d<distance:distance=d;best=c
 return best
func height(c:Vector2i,p:Vector3)->float:
 if not cells.has(key(c)):return -.08
 var cell=cells[key(c)];var h=float(cell.h)
 if cell.has("ramp") and cells.has(cell.ramp):
  var other=coord(cell.ramp);var axis=(center(other)-center(c)).normalized()
  var t=clampf(((p-center(c)).dot(axis)+A)/(2.*A),0.,1.)
  return lerpf(h,float(cells[cell.ramp].h),t)
 return h
func normal(c:Vector2i)->Vector3:
 var p=center(c);var e=.001
 return Vector3(-(height(c,p+Vector3(e,0,0))-height(c,p-Vector3(e,0,0)))/(2*e),1.,-(height(c,p+Vector3(0,0,e))-height(c,p-Vector3(0,0,e)))/(2*e)).normalized()
func emit(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,owner:Vector2i):
 # XZ positive winding corresponds to Godot clockwise; lighting normal points outward.
 var n=(c-a).cross(b-a).normalized()
 if n.length_squared()<.1:return
 for p in [a,b,c]:
  st.set_normal(n);st.set_uv2(Vector2(height(owner,p),0));st.add_vertex(p)
 triangle_count+=1
func triangle_intrudes(points:Array,c:Vector2i)->bool:
 var poly=points.duplicate()
 for edge in range(6):
  if poly.is_empty():return false
  var a=corner(c,edge);var b=corner(c,(edge+1)%6);var d=b-a;var output=[]
  for i in range(poly.size()):
   var p:Vector3=poly[i];var q:Vector3=poly[(i+1)%poly.size()]
   var dp=d.x*(p.z-a.z)-d.z*(p.x-a.x);var dq=d.x*(q.z-a.z)-d.z*(q.x-a.x)
   if dp>=0:output.append(p)
   if (dp>=0)!=(dq>=0):output.append(p+(q-p)*(dp/(dp-dq)))
  poly=output
 for p in poly:
  if p.y>height(c,p)+.00002:return true
 return false
func build(c:Vector2i)->ArrayMesh:
 triangle_count=0;accepted=0;rejected=0
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var base=center(c);base.y=height(c,base)
 for side in range(6):
  var a=corner(c,side);var b=corner(c,(side+1)%6)
  # 4 segments per edge: same 2x detail as the established rig.
  for i in range(4):
   for j in range(4-i):
    var p=base+(a-Vector3(base.x,0,base.z))*float(i)/4.+(b-Vector3(base.x,0,base.z))*float(j)/4.
    var q=p+(a-Vector3(base.x,0,base.z))/4.
    var t=p+(b-Vector3(base.x,0,base.z))/4.
    p.y=height(c,p);q.y=height(c,q);t.y=height(c,t);emit(st,p,q,t,c)
    if i+j<3:
     var u=q+(b-Vector3(base.x,0,base.z))/4.;u.y=height(c,u);emit(st,q,u,t,c)
  var midpoint=(a+b)*.5
  var outward=(midpoint-center(c)).normalized()
  var neighbor=from_world(midpoint+outward*.1)
  var tangent=(b-a).normalized()
  var boundary=[]
  for i in range(5):
   var p=a.lerp(b,i/4.);p.y=height(c,p);boundary.append(p)
  for i in range(4):
   var p:Vector3=boundary[i];var q:Vector3=boundary[i+1]
   var lp=height(neighbor,p);var lq=height(neighbor,q)
   if p.y<=lp+.00001 and q.y<=lq+.00001:continue
   # Split if two different ramp planes cross on a shared edge.
   if (p.y-lp)*(q.y-lq)<0.:
    var t=(p.y-lp)/((p.y-lp)-(q.y-lq));var crosspoint=p.lerp(q,t)
    if p.y<lp:p=crosspoint;lp=p.y
    else:q=crosspoint;lq=q.y
   for row in range(4):
    var p0=p.lerp(Vector3(p.x,lp,p.z),row/4.);var q0=q.lerp(Vector3(q.x,lq,q.z),row/4.)
    var p1=p.lerp(Vector3(p.x,lp,p.z),(row+1)/4.);var q1=q.lerp(Vector3(q.x,lq,q.z),(row+1)/4.)
    emit(st,p0,p1,q1,c);emit(st,p0,q1,q0,c)
  var rng=RandomNumberGenerator.new();rng.seed=hash("%s:%d:%d"%[key(c),side,seed])
  var spacing=rock_size*.9
  var maxdrop=maxf(height(c,a)-height(neighbor,a),height(c,b)-height(neighbor,b))
  var area=(b-a).length()*maxf(0,maxdrop)
  var candidates=int(area*10.) # Original Type A density maximum is 10 per square unit.
  var placed:Array[Vector3]=[]
  for attempt in range(candidates):
   var p=a.lerp(b,rng.randf());var ceiling=height(c,p);var bottom=height(neighbor,p)
   if ceiling-bottom<.06:continue
   p.y=lerpf(bottom,ceiling,rng.randf())
   var valid=true
   for previous in placed:
    if p.distance_squared_to(previous)<spacing*spacing:valid=false;break
   if not valid:continue
   placed.append(p)
   var template=rocks[rng.randi_range(0,rocks.size()-1)]
   # Source axes: X along wall, Y outward, Z up. Original random scale ranges retained.
   var width=rng.randf_range(1.1,2.5)*2.*rock_size
   var depth=rng.randf_range(.7,3.6)*rock_size
   var tall=minf(rng.randf_range(1.1,3.5)*2.*rock_size,ceiling-p.y)
   if tall<.015:continue
   var vertices=[]
   var lo=Vector3(INF,INF,INF);var hi=Vector3(-INF,-INF,-INF)
   for raw in template.vertices:
    var v=p+tangent*float(raw[0])*width+outward*float(raw[1])*depth+Vector3.UP*float(raw[2])*tall
    vertices.append(v);lo=lo.min(v);hi=hi.max(v)
   var possible=[]
   for k in cells:
    var other=coord(k);var cp=center(other)
    if cp.x+R>=lo.x and cp.x-R<=hi.x and cp.z+R>=lo.z and cp.z-R<=hi.z:possible.append(other)
   var blocked=false
   for tri in template.triangles:
    var points=[vertices[int(tri[0])],vertices[int(tri[1])],vertices[int(tri[2])]]
    for other in possible:
     if triangle_intrudes(points,other):blocked=true;break
    if blocked:break
   if blocked:rejected+=1;continue
   accepted+=1
   # Source Blender CCW becomes Godot clockwise after source axes are mapped to wall basis.
   for tri in template.triangles:
    emit(st,vertices[int(tri[0])],vertices[int(tri[2])],vertices[int(tri[1])],c)
 return st.commit()
func affected(c:Vector2i)->Array[Vector2i]:
 # Include two rings: rocks can reach farther than the immediate shared edge.
 var found={c:true}
 for pass_id in range(2):
  for p in found.keys():
   for d in DIRS:found[p+d]=true
 var result:Array[Vector2i]=[]
 for p in found:result.append(p)
 return result

