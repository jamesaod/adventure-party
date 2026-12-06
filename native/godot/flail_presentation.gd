extends RefCounted
## Source flail-visual.mjs; per-actor geometry, shared source bake data.
var actor:Node3D
var visual:Node3D
var head:Node3D
var chain:MeshInstance3D
var data:Dictionary
var source_points:=PackedVector3Array()
var source_normals:=PackedVector3Array()
var indices:=PackedInt32Array()
var last_key:=""
var bent:=false
func prepare(owner:Node3D,root:Node3D,descriptor:Dictionary)->void:
 actor=owner;visual=root;data=descriptor.flail
 head=visual.find_child("FlailHead",true,false)
 var old=visual.find_child("FlailChain",true,false)
 assert(head and old,"Flail parts missing")
 old.hide();chain=MeshInstance3D.new();chain.name="FlexibleFlailChain";visual.add_child(chain)
 var geometry=JSON.parse_string(FileAccess.get_file_as_string("res://generated/flail-chain.json"))
 for i in range(0,geometry.position.size(),3):
  source_points.append(Vector3(geometry.position[i],geometry.position[i+1],geometry.position[i+2]))
  source_normals.append(Vector3(geometry.normal[i],geometry.normal[i+1],geometry.normal[i+2]))
 indices=PackedInt32Array(geometry.index)
 var material:=StandardMaterial3D.new();material.albedo_color=Color("69727a");material.metallic=0.7;material.roughness=0.55
 chain.material_override=material;chain.mesh=ArrayMesh.new();write_mesh(source_points)
func write_mesh(points:PackedVector3Array,deformed:bool=false)->void:
 var normals:=source_normals
 if deformed:
  normals=PackedVector3Array();normals.resize(points.size())
  for i in range(0,indices.size(),3):
   var a:=indices[i];var b:=indices[i+1];var c:=indices[i+2]
   var normal:Vector3=(points[b]-points[a]).cross(points[c]-points[a])
   normals[a]+=normal;normals[b]+=normal;normals[c]+=normal
  for i in normals.size():normals[i]=normals[i].normalized()
 var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=points;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_INDEX]=indices
 chain.mesh.clear_surfaces();chain.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
func sample()->void:
 if not visual.is_visible_in_tree():return
 var slot:String=actor.action_aliases.get(actor.action,actor.action)
 var frames:Array=data.frames.get(slot,[])
 if frames.size()<2:return
 var duration:float=frames[-1].t
 var t:float=fposmod(actor.clock,duration) if actor.definition.assignments[slot].get("loop",false) else minf(actor.clock,duration)
 var signature:=slot+str(t)+str(actor.global_transform)
 if signature==last_key:return
 last_key=signature
 var i:=mini(frames.size()-2,int(t/duration*(frames.size()-1)))
 var a:Dictionary=frames[i];var b:Dictionary=frames[i+1]
 var w:=clampf((t-float(a.t))/maxf(0.000001,float(b.t)-float(a.t)),0,1)
 var offset:=Vector3(a.offset[0],a.offset[1],a.offset[2]).lerp(Vector3(b.offset[0],b.offset[1],b.offset[2]),w)
 var tip:Vector3=visual.to_global(Vector3(0,0.47,0))
 var ball:Vector3=tip+actor.model.global_basis*(offset*float(data.metresToModel))
 var scale:float=visual.global_basis.get_scale().abs().x
 var ground:float=actor.ground_sampler.call(ball.x,ball.z) if actor.ground_sampler.is_valid() else actor.global_position.y
 if actor.action=="death":ball.y=maxf(ball.y,ground+float(data.get("radius",.15))*float(data.metresToModel)*actor.model.global_basis.get_scale().abs().x)
 var axis:Vector3=(tip-ball).normalized()
 if axis.length_squared()<0.5:axis=Vector3.UP
 head.global_position=ball
 head.quaternion=head.get_parent().global_basis.get_rotation_quaternion().inverse()*Quaternion(Vector3.UP,axis)
 var eye:Vector3=ball+axis*0.135*scale
 chain.global_transform=Transform3D(Basis(Quaternion(Vector3.UP,axis)).scaled(Vector3(scale,tip.distance_to(eye)/0.365,scale)),(tip+eye)*0.5)
 var points:=source_points.duplicate()
 if actor.action=="death":
  var span:=tip.distance_to(eye);var available:=maxf(span,float(data.length)*float(data.metresToModel)*actor.model.global_basis.get_scale().abs().x-0.135*scale)
  var sag:=minf(available*0.45,sqrt(maxf(0,available*available-span*span))*0.5)
  for n in points.size():
   var p:=chain.to_global(source_points[n]);var u:=clampf(source_points[n].y/0.365+0.5,0,1)
   p.y=maxf(ground+0.005*scale,p.y-4*u*(1-u)*sag);points[n]=chain.to_local(p)
 if actor.action=="death":write_mesh(points,true);bent=true
 elif bent:write_mesh(source_points);bent=false
