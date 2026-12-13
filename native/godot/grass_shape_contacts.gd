extends RefCounted
# Reuse cached skin-owned bounds; never rescan or reskin meshes in the grass loop.
static func build(actor)->Array:
 var result:Array=[]
 var fallen:bool=actor.action=="death" or "prone" in actor.action
 if fallen:
  for bone in actor.snow_body_shapes:
   var box:Dictionary=actor.snow_body_shapes[bone]
   var points:PackedVector3Array=[]
   for x in [box.lo.x,box.hi.x]:
    for y in [box.lo.y,box.hi.y]:
     for z in [box.lo.z,box.hi.z]:points.append(Vector3(x,y,z))
   append_shape(actor,bone,points,result)
 else:
  for bone in actor.snow_foot_shapes:append_shape(actor,bone,actor.snow_foot_shapes[bone],result)
 return result
static func append_shape(actor,bone:int,points:PackedVector3Array,result:Array)->void:
 if points.is_empty():return
 var transform:Transform3D=actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(bone)
 append_box(actor,transform,points,result)
static func append_box(actor,transform:Transform3D,points:PackedVector3Array,result:Array)->void:
 # All prepared contacts are eight-corner boxes in x/y/z loop order.
 var origin:Vector3=transform*points[0]
 var edges:Array[Vector3]=[transform.basis*(points[1]-points[0]),transform.basis*(points[2]-points[0]),transform.basis*(points[4]-points[0])]
 var middle:Vector3=origin+(edges[0]+edges[1]+edges[2])*.5
 var sole:float=middle.y-(absf(edges[0].y)+absf(edges[1].y)+absf(edges[2].y))*.5
 var scale:float=preload("res://render_scale.gd").AUTHORED_TO_WORLD
 if actor.ground_sampler==preload("res://outdoor_field.gd").elevation and sole>preload("res://outdoor_field.gd").maximum_elevation()+.18*scale:return
 var along:=Vector2.RIGHT;var longest:=0.
 for edge3 in edges:
  var edge:=Vector2(edge3.x,edge3.z)
  if edge.length_squared()>longest:longest=edge.length_squared();along=edge.normalized()
 var across:=Vector2(-along.y,along.x);var half:=Vector2.ZERO
 for edge3 in edges:
  var edge:=Vector2(edge3.x,edge3.z)
  half+=Vector2(absf(edge.dot(along)),absf(edge.dot(across)))*.5
 var center:=Vector2(middle.x,middle.z)
 var projected:=Vector2(center.dot(along),center.dot(across))
 var lo:=projected-half;var hi:=projected+half
 var ground:float=actor.ground_sampler.call(center.x,center.y) if actor.ground_sampler.is_valid() else actor.global_position.y
 var strength:float=1.-smoothstep(.02,.18,maxf(0.,(sole-ground)/scale))
 if strength<=.01:return
 var width:float=maxf(.025*scale,hi.y-lo.y)
 var radius:float=width*.65
 var length:float=maxf(0.,hi.x-lo.x-width)
 var steps:int=maxi(1,int(ceil(length/maxf(width*.45,.01))))
 for i in steps+1:
  var at:Vector2=center+along*length*(float(i)/steps-.5)
  result.append(Vector4(at.x,at.y,radius,strength))

static func prepare_equipment(root:Node3D)->Array:
 var result:Array=[]
 for mesh in root.find_children("*","MeshInstance3D",true,false):
  if mesh.mesh==null or mesh.name=="NativeBowRestString":continue
  var box:AABB=mesh.mesh.get_aabb();var axis:int=box.size.max_axis_index()
  # Slice long shapes so a low sword tip does not clear the whole weapon's shadow.
  for segment in 8:
   var lo:Vector3=box.position;var hi:Vector3=box.end
   lo[axis]+=box.size[axis]*segment/8.;hi[axis]=box.position[axis]+box.size[axis]*(segment+1)/8.
   var points:PackedVector3Array=[]
   for x in [lo.x,hi.x]:
    for y in [lo.y,hi.y]:
     for z in [lo.z,hi.z]:points.append(Vector3(x,y,z))
   result.append({"mesh":mesh,"points":points})
 return result
static func equipment(actor)->Array:
 var result:Array=[]
 var ceiling:=INF
 if actor.ground_sampler==preload("res://outdoor_field.gd").elevation:ceiling=preload("res://outdoor_field.gd").maximum_elevation()+.18*preload("res://render_scale.gd").AUTHORED_TO_WORLD
 var last_mesh:MeshInstance3D
 var skip_mesh:=false
 for slot in actor.equipment:
  if slot not in ["main","shield","off"]:continue
  var root:Node3D=actor.equipment[slot].root
  if not is_instance_valid(root) or not root.is_visible_in_tree():continue
  for part in root.get_meta("grass_parts",[]):
   if not is_instance_valid(part.mesh) or not part.mesh.is_visible_in_tree():continue
   if part.mesh!=last_mesh:
    last_mesh=part.mesh
    var box:AABB=last_mesh.mesh.get_aabb();var transform:Transform3D=last_mesh.global_transform
    var center:Vector3=transform*box.get_center();var half:Vector3=box.size*.5
    var low:float=center.y-absf(transform.basis.x.y)*half.x-absf(transform.basis.y.y)*half.y-absf(transform.basis.z.y)*half.z
    skip_mesh=low>ceiling
   if not skip_mesh:append_box(actor,part.mesh.global_transform,part.points,result)
 return result
