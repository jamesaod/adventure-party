extends RefCounted
# Cached skin-owned articulated bounds; current pose/terrain determine snow contact.
# Uses the existing swept capsule, compaction and union-bank path, not final-pose stamps.
static var cache:Dictionary={}
static func prepare(actor:Node3D,key:String)->Dictionary:
 if cache.has(key):return cache[key]
 var boxes:Dictionary={}
 for mesh in actor.model.find_children("*","MeshInstance3D",true,false):
  if mesh.skin==null or mesh.mesh==null:continue
  var ids:Array[int]=[];var palette:Array[Transform3D]=[]
  for bind in mesh.skin.get_bind_count():
   var bone:int=mesh.skin.get_bind_bone(bind)
   if bone<0:bone=actor.skeleton.find_bone(mesh.skin.get_bind_name(bind))
   ids.append(bone);palette.append(actor.skeleton.get_bone_global_rest(bone)*mesh.skin.get_bind_pose(bind))
  for surface in mesh.mesh.get_surface_count():
   var arrays:Array=mesh.mesh.surface_get_arrays(surface)
   var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var bones:PackedInt32Array=arrays[Mesh.ARRAY_BONES];var weights:PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
   var count:int=bones.size()/maxi(1,vertices.size())
   for i in vertices.size():
    var best:=-1;var weight:=-1.0;var posed:=Vector3.ZERO
    for j in count:
     var index:=i*count+j;var bind:=bones[index]
     posed+=(palette[bind]*vertices[i])*weights[index]
     if weights[index]>weight:weight=weights[index];best=ids[bind]
    if best<0:continue
    var bone_name:String=actor.skeleton.get_bone_name(best).to_lower()
    if "finger" in bone_name or "thumb" in bone_name or "toe" in bone_name:continue
    var point:Vector3=actor.skeleton.get_bone_global_rest(best).affine_inverse()*posed
    var box:Dictionary=boxes.get(best,{"lo":point,"hi":point})
    box.lo=box.lo.min(point);box.hi=box.hi.max(point);boxes[best]=box
 if cache.size()>=64:cache.erase(cache.keys()[0])
 cache[key]=boxes
 return boxes
static func contacts(actor:Node3D)->Array:
 var result:Array=[]
 if actor.action!="death" and not "prone" in actor.action:return result
 var scale:float=preload("res://render_scale.gd").AUTHORED_TO_WORLD
 var now:=Time.get_ticks_usec()/1000000.0
 for bone in actor.snow_body_shapes:
  # Standing boots retain the original calibrated sole brush.
  if actor.action!="death" and not "prone" in actor.action and bone in actor.foot_bones:continue
  var box:Dictionary=actor.snow_body_shapes[bone]
  var transform:Transform3D=actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(bone)
  var extent:Vector3=box.hi-box.lo;var axis:int=extent.max_axis_index()
  var along:Vector3=transform.basis[axis];var angle:=atan2(along.z,along.x)
  var c:=cos(angle);var sn:=sin(angle);var lo:=Vector2(INF,INF);var hi:=-lo;var sole:=INF
  for x in [box.lo.x,box.hi.x]:
   for y in [box.lo.y,box.hi.y]:
    for z in [box.lo.z,box.hi.z]:
     var p:Vector3=transform*Vector3(x,y,z)
     var q:=Vector2(p.x*c+p.z*sn,-p.x*sn+p.z*c)
     lo=lo.min(q);hi=hi.max(q);sole=minf(sole,p.y)
  var middle:Vector2=(lo+hi)*0.5
  var at:=Vector2(middle.x*c-middle.y*sn,middle.x*sn+middle.y*c)
  var ground:float=actor.ground_sampler.call(at.x,at.y) if actor.ground_sampler.is_valid() else actor.global_position.y
  var clearance:=maxf(0.0,(sole-ground)/scale)
  if clearance>0.4632:continue
  var length:float=maxf(0.001,hi.x-lo.x);var width:float=maxf(0.001,hi.y-lo.y)
  if width>length:var swap:=length;length=width;width=swap;angle+=PI/2
  result.append({"id":str(actor.get_instance_id())+":body:"+str(bone),"x":at.x,"z":at.y,"angle":angle,"length":length,"width":width,"clearance":clearance,"time":now,"occupied":true})
 return result
