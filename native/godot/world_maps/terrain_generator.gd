extends RefCounted
const R=0.866025403784
const A=0.75
const ZSTEP=1.299038105676
const DIRS=[Vector2i(1,0),Vector2i(0,1),Vector2i(-1,1),Vector2i(-1,0),Vector2i(0,-1),Vector2i(1,-1)]
var cells:Dictionary={}
var seed:int=0
var rock_size:float=.24
var rocks:Array=[]
var flush_cut_enabled=true
var rocks_enabled=true
var support_enabled=true
var coverage_report={}
var generated_rocks={}
var rejected:int=0
var accepted:int=0
var triangle_count:int=0
func _init():
 rocks=JSON.parse_string(FileAccess.get_file_as_string("res://world_maps/assets/author_rocks_fidelity.json"))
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
func grass_uv(c:Vector2i,p:Vector3)->Vector2:
 var uv=Vector2(p.x,p.z)
 if cells.has(key(c)) and cells[key(c)].has("ramp"):
  var cell=cells[key(c)]
  if cells.has(cell.ramp):
   var axis3=(center(coord(cell.ramp))-center(c)).normalized()
   var axis=Vector2(axis3.x,axis3.z)
   var gradient=(float(cells[cell.ramp].h)-float(cell.h))/(2.*A)
   var stretch=sqrt(1.+gradient*gradient)
   var relative=Vector2(p.x-center(c).x,p.z-center(c).z)
   uv+=axis*relative.dot(axis)*(stretch-1.)
 return uv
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
func build_base(c:Vector2i)->ArrayMesh:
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
  if not cells.has(key(neighbor)) and maxf(height(c,a),height(c,b))<=.00001:continue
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


const Sampling=preload("res://world_maps/source_sampling.gd")
var prepared_signature=""
var mesh_cache={}
var base_meshes={}
var point_groups={}
var debug_points=[]
var base_normals={}
var preparation_ms=0.
func vertex_key(p:Vector3)->String:return "%.6f,%.6f,%.6f"%[p.x,p.y,p.z]
func prepare():
 var signature=JSON.stringify([cells,cells.keys(),seed,rock_size])
 if signature==prepared_signature:return
 prepared_signature=signature
 var started=Time.get_ticks_usec()
 base_meshes.clear();point_groups.clear();debug_points.clear();base_normals.clear()
 var triangles=[];var top_edges=[];var edge_keys={}
 for k in cells:
  var mesh=build_base(coord(k));base_meshes[k]=mesh;point_groups[k]=[]
  var a=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
  for i in range(0,a.size(),3):
   var v=[a[i],a[i+1],a[i+2]];var n=(v[2]-v[0]).cross(v[1]-v[0]).normalized()
   triangles.append({"v":v,"normal":n,"owner":k})
   for j in range(3):
    var key_v=vertex_key(v[j]);var e1=(v[(j+1)%3]-v[j]).normalized();var e2=(v[(j+2)%3]-v[j]).normalized()
    base_normals[key_v]=base_normals.get(key_v,Vector3.ZERO)+n*acos(clampf(e1.dot(e2),-1.,1.))
   if n.y>=.699999988:
    for j in range(3):
     var x=vertex_key(v[j]);var y=vertex_key(v[(j+1)%3]);var ek=x+"|"+y if x<y else y+"|"+x
     if not edge_keys.has(ek):edge_keys[ek]=true;top_edges.append([v[j],v[(j+1)%3]])
 for k in base_normals:base_normals[k]=base_normals[k].normalized()
 var candidates=[]
 for index in range(triangles.size()):
  var tri=triangles[index];var v=tri.v
  var area=Sampling.f32((v[1]-v[0]).cross(v[2]-v[0]).length()*.5)
  var rng=Sampling.new(Sampling.hash2(index,(seed*5383843)&0xffffffff))
  var amount=rng.count(Sampling.f32(area*10.))
  for i in range(amount):
   var bary=rng.barycentric()
   var pos=v[0]*bary.x+v[1]*bary.y+v[2]*bary.z
   candidates.append({"p":pos,"normal":tri.normal,"owner":tri.owner,"id":Sampling.point_id(bary,index),"tri":index})
 # Greedy Poisson exclusion over the entire input surface, including across hex edges.
 var spacing=Sampling.f32(rock_size*.899999976);var spatial={};var retained=[]
 for point in candidates:
  var bin=Vector3i(floor(point.p/spacing));var clear=true
  for x in range(-1,2):
   for y in range(-1,2):
    for z in range(-1,2):
     for other in spatial.get(bin+Vector3i(x,y,z),[]):
      if point.p.distance_squared_to(other)<spacing*spacing:clear=false;break
  if clear:
   if not spatial.has(bin):spatial[bin]=[]
   spatial[bin].append(point.p);retained.append(point)
 # Source graph deletes gentle-surface points AFTER Poisson spacing.
 for point in retained:
  if point.normal.y>=.699999988:continue
  var nearest=INF
  for edge in top_edges:
   var d=edge[1]-edge[0];var t=clampf((point.p-edge[0]).dot(d)/d.length_squared(),0.,1.)
   nearest=minf(nearest,point.p.distance_to(edge[0]+d*t))
  var scale=Vector3(
   Sampling.f32(Sampling.f32(Sampling.field(point.id,94,1.099999905,2.499999762)*2.)*rock_size),
   Sampling.f32(Sampling.field(point.id,41,.699999928,3.599999905)*rock_size),
   minf(nearest,Sampling.f32(Sampling.f32(Sampling.field(point.id,0,1.099999905,3.5)*2.)*rock_size)))
  point["scale"]=scale;point["distance"]=nearest
  point["template"]=posmod(point.id,rocks.size())
  debug_points.append(point);point_groups[point.owner].append(point)
 preparation_ms=(Time.get_ticks_usec()-started)/1000.
func build(c:Vector2i)->ArrayMesh:
 if not rocks_enabled:return build_base(c)
 prepare();triangle_count=0;accepted=0;rejected=0
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var k=key(c);var a=base_meshes[k].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
 var shading=PackedVector3Array()
 for v in a:shading.append(base_normals[vertex_key(v)])
 var neighbors={}
 for other in affected(c):
  if cells.has(key(other)):neighbors[key(other)]=cells[key(other)]
 var stamp=hash([a,shading,point_groups[k],neighbors,support_enabled,flush_cut_enabled])
 if mesh_cache.has(k) and mesh_cache[k].stamp==stamp:
  var cached=mesh_cache[k];triangle_count=cached.triangles;accepted=cached.accepted;rejected=cached.rejected;return cached.mesh
 var instances=[]
 for point in point_groups[k]:
  var instance=make_rock(point,c,support_enabled)
  if instance.is_empty():rejected+=1;continue
  instances.append(instance)
 var probes=wall_probes(c)
 var missing_before=0;var filled=0
 for probe in probes:
  if not covered(probe,instances):missing_before+=1
 if support_enabled:
  # Fill only measured gaps. The same templates, stable fields and protection test
  # are used in every direction, with no front/back or camera-dependent branch.
  for probe in probes:
   if covered(probe,instances):continue
   var point=coverage_point(probe,c)
   var instance=make_rock(point,c,true)
   if instance.is_empty():continue
   instances.append(instance);filled+=1
 var missing_after=0
 for probe in probes:
  if not covered(probe,instances):missing_after+=1
 coverage_report[k]={"probes":probes.size(),"missing_before":missing_before,"missing_after":missing_after,"added":filled}
 var caps=[]
 if flush_cut_enabled:
  for instance in instances:
   instance["cap"]=cut_outline(instance,c)
   if instance.cap.size()>=3:caps.append(instance.cap)
 if flush_cut_enabled:
  # The walking surface is planar: retain only its perimeter and cut boundaries.
  var outline=PackedVector2Array()
  for i in range(6):
   var v=corner(c,i);outline.append(Vector2(v.x,v.z))
  if Geometry2D.is_polygon_clockwise(outline):outline.reverse()
  var pieces=[outline]
  for cap in caps:
   var next=[]
   for piece in pieces:next.append_array(subtract_convex(piece,cap))
   pieces=next
  var top_normal=normal(c)
  for piece in pieces:
   var indices=Geometry2D.triangulate_polygon(piece)
   for i in range(0,indices.size(),3):
    for j in range(3):
     var uv=piece[indices[i+j]];var v=Vector3(uv.x,0,uv.y);v.y=height(c,v)
     emit_vertex(st,v,top_normal,c,false)
    triangle_count+=1
 for i in range(0,a.size(),3):
  var tri=[a[i],a[i+1],a[i+2]]
  var top=true
  for v in tri:
   if absf(v.y-height(c,v))>.0001:top=false
  if flush_cut_enabled and top:continue
  # Tag 3 is a terrain side: rock shading, but not a scattered rock foot or cut cap.
  for v in tri:emit_vertex(st,v,base_normals[vertex_key(v)],c,not top,3.)
  triangle_count+=1
 generated_rocks[k]=instances
 accepted=instances.size()
 for instance in instances:
  var template=rocks[instance.template];var vertices=instance.vertices
  var shading_data=rock_shading(vertices,template)
  for i in range(template.triangles.size()):
   var tri=template.triangles[i]
   var poly=[]
   var face=int(template.tri_faces[i])
   for j in [0,1,2]:
    var index=int(tri[j])
    poly.append({"p":vertices[index],"n":shading_data.corners[face][index]})
   if flush_cut_enabled:poly=clip_rock_face(poly,c)
   for j in range(1,poly.size()-1):
    if buried_triangle([poly[0].p,poly[j].p,poly[j+1].p],c):continue
    for v in [poly[0],poly[j],poly[j+1]]:emit_vertex(st,v.p,v.n,c,true)
    triangle_count+=1
  if flush_cut_enabled and instance.cap.size()>=3:
   var cap=instance.cap
   for j in range(1,cap.size()-1):
    # Positive XZ winding gives Godot's upward-facing clockwise surface.
    for uv in [cap[0],cap[j],cap[j+1]]:
     var v=Vector3(uv.x,0,uv.y);v.y=cut_height(c,v)
     emit_vertex(st,v,normal(c),c,true,2.)
    triangle_count+=1
 var result=st.commit()
 mesh_cache[k]={"stamp":stamp,"mesh":result,"triangles":triangle_count,"accepted":accepted,"rejected":rejected}
 return result


func rock_shading(vertices:Array,template:Dictionary)->Dictionary:
 var face_normals=[];var vertex_normals=[];var weights=[];var edges={};var fans=[]
 vertex_normals.resize(vertices.size());vertex_normals.fill(Vector3.ZERO)
 for fi in range(template.faces.size()):
  var face=template.faces[fi];var n=Vector3.ZERO;var origin:Vector3=vertices[int(face[0])]
  for j in range(face.size()):
   var a:Vector3=vertices[int(face[j])]-origin;var b:Vector3=vertices[int(face[(j+1)%face.size()])]-origin
   n+=a.cross(b)
   var x=int(face[j]);var y=int(face[(j+1)%face.size()]);var key=Vector2i(mini(x,y),maxi(x,y))
   if not edges.has(key):edges[key]=[]
   edges[key].append(fi)
  n=-n.normalized();face_normals.append(n);var angles={}
  for j in range(face.size()):
   var index=int(face[j]);var center:Vector3=vertices[index]
   var u=(vertices[int(face[(j+1)%face.size()])]-center).normalized()
   var v=(vertices[int(face[(j+face.size()-1)%face.size()])]-center).normalized()
   var angle=acos(clampf(u.dot(v),-1.,1.));angles[index]=angle;vertex_normals[index]+=n*angle
  weights.append(angles)
 for i in range(vertex_normals.size()):vertex_normals[i]=vertex_normals[i].normalized()
 for fi in range(template.faces.size()):
  var face=template.faces[fi];var normals={}
  for raw in face:
   var vertex=int(raw)
   if not template.smooth[fi]:normals[vertex]=face_normals[fi];continue
   var visited={fi:true};var queue=[fi];var sum=Vector3.ZERO
   while not queue.is_empty():
    var current=int(queue.pop_back());sum+=face_normals[current]*weights[current][vertex]
    var polygon=template.faces[current];var j=polygon.find(raw)
    for other in [int(polygon[(j+1)%polygon.size()]),int(polygon[(j+polygon.size()-1)%polygon.size()])]:
     var edge=Vector2i(mini(vertex,other),maxi(vertex,other))
     for neighbor in edges[edge]:
      if template.smooth[neighbor] and not visited.has(neighbor):visited[neighbor]=true;queue.append(neighbor)
   normals[vertex]=sum.normalized()
  fans.append(normals)
 return {"faces":face_normals,"vertices":vertex_normals,"corners":fans}

# Terrain adaptation after the original Type A placement. It leaves the input
# hex/ramp mesh and all sampling arithmetic intact.
func make_rock(point:Dictionary,c:Vector2i,supported:bool)->Dictionary:
 var p:Vector3=point.p;var outward:Vector3=point.normal
 var up=(Vector3.UP-outward*outward.dot(Vector3.UP)).normalized()
 var tangent=up.cross(outward).normalized();var scale:Vector3=point.scale
 if scale.z<.00001:return {}
 var template=rocks[point.template]
 var raw_lo=Vector3(INF,INF,INF);var raw_hi=-raw_lo
 for raw in template.vertices:
  var v=Vector3(raw[0],raw[1],raw[2]);raw_lo=raw_lo.min(v);raw_hi=raw_hi.max(v)
 var span=raw_hi-raw_lo
 if supported:
  var thickness=span.z*scale.z
  var required=maxf(.18,maxf(span.x*scale.x*.65,maxf(raw_hi.y,0.)*scale.y*2.))
  var extra=maxf(0.,required-thickness)/maxf(span.z,.00001)
  # Keep the highest point fixed, deepen only the body beneath it.
  p-=up*(extra*raw_hi.z);scale.z+=extra
 if flush_cut_enabled:
  # Extend upper rock shoulders through the walk plane; clipping supplies the top.
  var reach=maxf(0.,cut_height(c,p)-p.y)+rock_size*.7
  if raw_hi.z>0. and cut_height(c,point.p)-point.p.y<rock_size*2.5:scale.z=maxf(scale.z,reach/raw_hi.z)
 var vertices=[];var lo=Vector3(INF,INF,INF);var hi=-lo
 for raw in template.vertices:
  var depth=float(raw[1])*scale.y
  if supported:
   var t=(float(raw[2])-raw_lo.z)/maxf(span.z,.00001)
   # Embed the foot in the existing cliff core instead of leaving a hanging plate.
   depth=lerpf(minf(depth,-.035),depth,smoothstep(0.,.45,t))
  var v=p+tangent*float(raw[0])*scale.x+outward*depth+up*float(raw[2])*scale.z
  vertices.append(v);lo=lo.min(v);hi=hi.max(v)
 var possible=[]
 for ck in cells:
  var other=coord(ck);var cp=center(other)
  if cp.x+R>=lo.x and cp.x-R<=hi.x and cp.z+R>=lo.z and cp.z-R<=hi.z:possible.append(other)
 if flush_cut_enabled:return {"vertices":vertices,"template":point.template,"lo":lo,"hi":hi,"point":point}
 for tri in template.triangles:
  var points=[vertices[int(tri[0])],vertices[int(tri[1])],vertices[int(tri[2])]]
  for other in possible:
   if triangle_intrudes(points,other):return {}
 return {"vertices":vertices,"template":point.template,"lo":lo,"hi":hi,"point":point}

func wall_probes(c:Vector2i)->Array:
 var probes=[]
 for side in range(6):
  var a=corner(c,side);var b=corner(c,(side+1)%6)
  var out=((a+b)*.5-center(c)).normalized()
  var neighbor=from_world((a+b)*.5+out*.1)
  if not cells.has(key(neighbor)) and maxf(height(c,a),height(c,b))<=.00001:continue
  for col in range(4):
   var p=a.lerp(b,(col+.5)/4.)
   var top=height(c,p);var bottom=height(neighbor,p)
   if top-bottom<.08:continue
   # Keep the 2x edge sections. Probe more vertical rows only on tall walls.
   var rows=maxi(1,ceili((top-bottom)/.4))
   for row in range(rows):
    var v=p;v.y=lerpf(bottom,top,(row+.5)/rows)
    probes.append({"p":v,"normal":out,"side":side,"col":col,"row":row,"top":top,"bottom":bottom})
 return probes

func covered(probe:Dictionary,instances:Array)->bool:
 var origin:Vector3=probe.p+probe.normal*2.
 var direction:Vector3=-probe.normal
 for instance in instances:
  var box=AABB(instance.lo,instance.hi-instance.lo).grow(.001)
  if not box.intersects_ray(origin,direction):continue
  var vertices=instance.vertices
  for tri in rocks[instance.template].triangles:
   var hit=Geometry3D.ray_intersects_triangle(origin,direction,vertices[int(tri[0])],vertices[int(tri[1])],vertices[int(tri[2])])
   if hit!=null and (hit-probe.p).dot(probe.normal)>.015:return true
 return false

func coverage_point(probe:Dictionary,c:Vector2i)->Dictionary:
 var id=Sampling.hash3(c.x,c.y,probe.side*10000+probe.col*1000+probe.row+seed*6151)
 var sx=Sampling.field(id,94,1.099999905,2.499999762)*2.*rock_size
 var sy=Sampling.field(id,41,.699999928,3.599999905)*rock_size
 var sz=maxf(.4,rock_size*2.4)
 var p:Vector3=probe.p
 p.y=minf(p.y-sz*.35,probe.top-sz-.025)
 return {"p":p,"normal":probe.normal,"scale":Vector3(sx,sy,sz),"template":posmod(id,rocks.size()),"id":id}


func cut_height(c:Vector2i,p:Vector3)->float:
 var n=normal(c);var origin=center(c);origin.y=height(c,origin)
 return origin.y-(n.x*(p.x-origin.x)+n.z*(p.z-origin.z))/maxf(n.y,.0001)
func emit_vertex(st:SurfaceTool,v:Vector3,n:Vector3,c:Vector2i,rock:bool,tag:float=1.):
 st.set_normal(n);st.set_color(Color(n.x*.5+.5,n.y*.5+.5,n.z*.5+.5,1.))
 st.set_uv(grass_uv(c,v));st.set_uv2(Vector2(height(c,v),tag if rock else 0.));st.add_vertex(v)
func clip_rock_face(poly:Array,c:Vector2i)->Array:
 var result=[]
 for i in range(poly.size()):
  var a=poly[i];var b=poly[(i+1)%poly.size()]
  var da=a.p.y-cut_height(c,a.p);var db=b.p.y-cut_height(c,b.p)
  if da<=0.:result.append(a)
  if (da<=0.)!=(db<=0.):
   var t=da/(da-db)
   result.append({"p":a.p.lerp(b.p,t),"n":a.n.lerp(b.n,t).normalized()})
 return result
func cut_outline(instance:Dictionary,c:Vector2i)->PackedVector2Array:
 var points=PackedVector2Array()
 for tri in rocks[instance.template].triangles:
  for i in range(3):
   var a:Vector3=instance.vertices[int(tri[i])];var b:Vector3=instance.vertices[int(tri[(i+1)%3])]
   var da=a.y-cut_height(c,a);var db=b.y-cut_height(c,b)
   if (da<0.)!=(db<0.):
    var v=a.lerp(b,da/(da-db));points.append(Vector2(v.x,v.z))
 if points.size()<3:return PackedVector2Array()
 var hull=Geometry2D.convex_hull(points)
 if hull.size()>1 and hull[0].is_equal_approx(hull[-1]):hull.remove_at(hull.size()-1)
 if Geometry2D.is_polygon_clockwise(hull):hull.reverse()
 return hull
func half_polygon(poly:PackedVector2Array,a:Vector2,b:Vector2,inside:bool)->PackedVector2Array:
 var out=PackedVector2Array()
 for i in range(poly.size()):
  var p=poly[i];var q=poly[(i+1)%poly.size()]
  var dp=(b-a).cross(p-a);var dq=(b-a).cross(q-a)
  var pin=dp>=0. if inside else dp<=0.
  var qin=dq>=0. if inside else dq<=0.
  if pin:out.append(p)
  if pin!=qin and absf(dp-dq)>1e-12:out.append(p.lerp(q,dp/(dp-dq)))
 return out
func subtract_convex(poly:PackedVector2Array,cap:PackedVector2Array)->Array:
 # A disjoint cutter must not fragment the polygon along its infinite edge lines.
 if Geometry2D.intersect_polygons(poly,cap).is_empty():return [poly]
 var pieces=[];var remaining=poly
 for i in range(cap.size()):
  if remaining.size()<3:break
  var a=cap[i];var b=cap[(i+1)%cap.size()]
  var outside=half_polygon(remaining,a,b,false)
  if outside.size()>=3:pieces.append(outside)
  remaining=half_polygon(remaining,a,b,true)
 return pieces
func is_cut_rock(p:Vector3)->bool:
 if not flush_cut_enabled:return false
 for k in generated_rocks:
  var c=coord(k)
  if absf(p.y-cut_height(c,p))>.002:continue
  for instance in generated_rocks[k]:
   if instance.has("cap") and instance.cap.size()>=3 and Geometry2D.is_point_in_polygon(Vector2(p.x,p.z),instance.cap):return true
 return false



func buried_triangle(points:Array,owner:Vector2i)->bool:
 for c in [from_world((points[0]+points[1]+points[2])/3.)]:
  if not cells.has(key(c)):continue
  var interior=true
  for p in points:
   var d:Vector3=p-center(c)
   if maxf(absf(d.x),.5*absf(d.x)+sqrt(3.)*.5*absf(d.z))>=A-.0001:
    interior=false;break
   if p.y<=-.08+.0001 or p.y>=cut_height(c,p)-.0001:
    interior=false;break
  if interior:return true
 return false

