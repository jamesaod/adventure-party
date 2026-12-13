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
 var world:PackedVector3Array=[];var sole:=INF
 for p in points:
  var q:Vector3=transform*p;world.append(q);sole=minf(sole,q.y)
 # Choose the longest projected box edge, preserving the footprint's orientation.
 var along:=Vector2.RIGHT;var longest:=0.
 for axis in 3:
  var v:Vector3=world[1<<axis]-world[0];var edge:=Vector2(v.x,v.z)
  if edge.length_squared()>longest:longest=edge.length_squared();along=edge.normalized()
 var across:=Vector2(-along.y,along.x);var lo:=Vector2(INF,INF);var hi:=-lo
 for p in world:
  var q:=Vector2(p.x,p.z);var local:=Vector2(q.dot(along),q.dot(across));lo=lo.min(local);hi=hi.max(local)
 var center:Vector2=along*(lo.x+hi.x)*.5+across*(lo.y+hi.y)*.5
 var ground:float=actor.ground_sampler.call(center.x,center.y) if actor.ground_sampler.is_valid() else actor.global_position.y
 var scale:float=preload("res://render_scale.gd").AUTHORED_TO_WORLD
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
 for slot in actor.equipment:
  if slot not in ["main","shield","off"]:continue
  var root:Node3D=actor.equipment[slot].root
  if not is_instance_valid(root) or not root.is_visible_in_tree():continue
  for part in root.get_meta("grass_parts",[]):
   if is_instance_valid(part.mesh) and part.mesh.is_visible_in_tree():append_box(actor,part.mesh.global_transform,part.points,result)
 return result
