extends Node3D
## Upper wood faces only; UV.x carries diameter-dependent capacity in world units.
static var cache:Dictionary={}
var material:=ShaderMaterial.new()
var triangles:=0
var last_depth:=-1.0
func prepare(tree:Node3D)->void:
 material.shader=load("res://bare_tree_snow.gdshader")
 for source in tree.find_children("*","MeshInstance3D",true,false):
  if source.name.begins_with("Outline") or source.name.begins_with("PillowSnow") or source.mesh==null:continue
  for surface in source.mesh.get_surface_count():
   var original=source.mesh.surface_get_material(surface)
   if original is StandardMaterial3D and original.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:continue
   var up:Vector3=source.global_basis.transposed()*Vector3.UP
   var key:String=str(source.mesh.get_rid())+":"+str(surface)+":"+str(up)
   if not cache.has(key):cache[key]=build_cap(source,surface)
   var mesh:ArrayMesh=cache[key]
   if mesh==null:continue
   var cap:=MeshInstance3D.new();cap.mesh=mesh;cap.material_override=material;source.add_child(cap)
   cap.name="PillowSnow";cap.extra_cull_margin=.15
   cap.set_instance_shader_parameter("wind_origin",source.get_instance_shader_parameter("wind_origin"))
   cap.set_instance_shader_parameter("wind_height",source.get_instance_shader_parameter("wind_height"))
   triangles+=mesh.surface_get_array_len(0)/3
func build_cap(source:MeshInstance3D,surface:int)->ArrayMesh:
 var arrays:Array=source.mesh.surface_get_arrays(surface)
 var p:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
 var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
 if indices.is_empty():
  for i in p.size():indices.append(i)
 # Weld seams to derive geometric normals; imported shading normals cannot select snow support.
 var welded:Dictionary={};var ids:Array=[];var points:Array[Vector3]=[];var sums:Array[Vector3]=[]
 for point in p:
  var key:Vector3=point.snapped(Vector3.ONE*.00001)
  if not welded.has(key):welded[key]=points.size();points.append(point);sums.append(Vector3.ZERO)
  ids.append(welded[key])
 for i in range(0,indices.size(),3):
  var a:int=ids[indices[i]];var b:int=ids[indices[i+1]];var c:int=ids[indices[i+2]]
  # Godot front faces use clockwise winding.
  var face:Vector3=(points[c]-points[a]).cross(points[b]-points[a])
  sums[a]+=face;sums[b]+=face;sums[c]+=face
 var normals:Array[Vector3]=[];var radius:Array[float]=[]
 for n in sums:normals.append(n.normalized());radius.append(INF)
 for i in range(0,indices.size(),3):
  for e in 3:
   var a:int=ids[indices[i+e]];var b:int=ids[indices[i+(e+1)%3]]
   var dn:Vector3=normals[b]-normals[a];var edge:Vector3=source.global_basis*(points[b]-points[a])
   var world_dn:Vector3=source.global_basis.inverse().transposed()*dn
   if world_dn.length_squared()<.04:continue
   var r:float=edge.dot(world_dn)/world_dn.length_squared()
   if r>.0001:radius[a]=minf(radius[a],r);radius[b]=minf(radius[b],r)
 var eligible:=0;var fallback:=0
 var vertices:=PackedVector3Array();var ns:=PackedVector3Array();var uv:=PackedVector2Array()
 for i in range(0,indices.size(),3):
  var a:int=ids[indices[i]];var b:int=ids[indices[i+1]];var c:int=ids[indices[i+2]]
  var wa:Vector3=source.global_basis*points[a];var wb:Vector3=source.global_basis*points[b];var wc:Vector3=source.global_basis*points[c]
  var face:Vector3=(wc-wa).cross(wb-wa).normalized()
  if face.y<=.15:continue
  eligible+=1
  var r:float=minf(radius[a],minf(radius[b],radius[c]))
  # Broad planar wood can have no usable curvature. Never discard its snow.
  # Triangle altitude supplies a conservative local width for that case.
  var width:float=(wb-wa).cross(wc-wa).length()/maxf(.00001,maxf((wb-wa).length(),maxf((wc-wa).length(),(wc-wb).length())))
  if not is_finite(r):r=width;fallback+=1
  r=maxf(r,width*.5)
  var capacities:Array[float]=[]
  for id in [a,b,c]:
   var diameter:float=2.*maxf(r,minf(radius[id],r*2.))
   var radial:float=Vector2(points[id].x,points[id].z).length()*source.global_basis.get_scale().x
   var junction:float=1.+.35*(1.-smoothstep(diameter,diameter*3.,radial))
   capacities.append(minf(.045,diameter*.18*junction))
  var first_vertex:int=vertices.size()
  emit_triangle(vertices,ns,uv,points[a],points[b],points[c],normals[a],normals[b],normals[c],capacities[0],capacities[1],capacities[2],2)
  for j in range(first_vertex,uv.size()):uv[j]=Vector2(uv[j].x,face.y)
 print("BRANCH_CAP_COVERAGE eligible=",eligible," represented=",vertices.size()/48," planar_width_fallback=",fallback)
 assert(vertices.size()==eligible*48)
 if vertices.is_empty():return null
 var output:Array=[];output.resize(Mesh.ARRAY_MAX);output[Mesh.ARRAY_VERTEX]=vertices;output[Mesh.ARRAY_NORMAL]=ns;output[Mesh.ARRAY_TEX_UV]=uv
 var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,output);return mesh
func emit_triangle(v:PackedVector3Array,n:PackedVector3Array,uv:PackedVector2Array,a:Vector3,b:Vector3,c:Vector3,na:Vector3,nb:Vector3,nc:Vector3,ra:float,rb:float,rc:float,level:int)->void:
 if level>0:
  var ab:Vector3=(a+b)*.5;var bc:Vector3=(b+c)*.5;var ca:Vector3=(c+a)*.5
  var nab:Vector3=(na+nb).normalized();var nbc:Vector3=(nb+nc).normalized();var nca:Vector3=(nc+na).normalized()
  emit_triangle(v,n,uv,a,ab,ca,na,nab,nca,ra,(ra+rb)*.5,(rc+ra)*.5,level-1)
  emit_triangle(v,n,uv,ab,b,bc,nab,nb,nbc,(ra+rb)*.5,rb,(rb+rc)*.5,level-1)
  emit_triangle(v,n,uv,ca,bc,c,nca,nbc,nc,(rc+ra)*.5,(rb+rc)*.5,rc,level-1)
  emit_triangle(v,n,uv,ab,bc,ca,nab,nbc,nca,(ra+rb)*.5,(rb+rc)*.5,(rc+ra)*.5,level-1);return
 v.append_array(PackedVector3Array([a,b,c]));n.append_array(PackedVector3Array([na,nb,nc]));uv.append_array(PackedVector2Array([Vector2(ra,0),Vector2(rb,0),Vector2(rc,0)]))
func set_depth(metres:float)->void:
 var depth:float=clampf(metres,0.,.4572)*.4921259843
 if is_equal_approx(depth,last_depth):return
 last_depth=depth;material.set_shader_parameter("snow_depth",depth)
