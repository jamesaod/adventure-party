extends RefCounted
## Sample the selected authored clip; never infer a swing from victim facing.
static func weapon_points(actor:Node3D)->Array:
 var points:Array=[]
 if not actor.equipment.has("main"):return points
 var mount:Node3D=actor.equipment.main.root
 for mesh in mount.find_children("*","MeshInstance3D",true,false):
  if mesh.mesh==null or not mesh.is_visible_in_tree():continue
  var candidates:PackedVector3Array=mesh.mesh.get_meta("blood_contact_vertices",PackedVector3Array())
  if candidates.is_empty():
   for surface in mesh.mesh.get_surface_count():candidates.append_array(mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX])
   mesh.mesh.set_meta("blood_contact_vertices",candidates)
  var farthest:=Vector3.ZERO
  var distance:float=-1.
  for vertex in candidates:
   var point:Vector3=mesh.to_global(vertex)
   var d:float=point.distance_squared_to(mount.global_position)
   if d>distance:distance=d;farthest=vertex
  points.append({"node":mesh,"point":farthest})
 return points

static func plan(actor:Node3D,target:Node3D,duration:float,fallback:float)->Dictionary:
 var started:=Time.get_ticks_usec()
 var clock:float=actor.clock
 var probes:=weapon_points(actor)
 var bodies:Array=[]
 for i in target.skeleton.get_bone_count():
  var name:String=target.skeleton.get_bone_name(i).to_lower()
  if "spine" in name or "head" in name or "hips" in name or "upperarm" in name:
   bodies.append({"bone":i,"point":(target.skeleton.global_transform*target.skeleton.get_bone_global_pose(i)).origin})
 var best:Dictionary={"time":fallback,"direction":Vector3.ZERO,"hit":{},"distance":INF}
 if probes.is_empty() or bodies.is_empty():return best
 var frames:Array=[]
 const STEPS=48
 var cache:Dictionary=actor.get_meta("blood_swing_cache",{})
 var key:String=str(actor.equipment.main.root.get_instance_id())+JSON.stringify(actor.definition.assignments[actor.action_aliases.get(actor.action,actor.action)])
 if not cache.has(key) or not actor.flails.is_empty():
  var local_frames:Array=[]
  for frame in STEPS+1:
   actor.clock=duration*frame/STEPS;actor.sample()
   var positions:Array[Vector3]=[]
   for probe in probes:positions.append(actor.to_local(probe.node.to_global(probe.point)))
   local_frames.append(positions)
  if cache.size()>=8:cache.erase(cache.keys()[0])
  cache[key]=local_frames;actor.set_meta("blood_swing_cache",cache)
 for positions in cache[key]:
  var world:Array[Vector3]=[]
  for position in positions:world.append(actor.to_global(position))
  frames.append(world)
 # Discard stationary anticipation/recovery; find closest moving weapon sample.
 for frame in range(1,STEPS):
  for p in probes.size():
   var velocity:Vector3=(frames[frame+1][p]-frames[frame-1][p])/(2.*duration/STEPS)
   if velocity.length()<.15:continue
   for body in bodies:
    var distance:float=frames[frame][p].distance_squared_to(body.point)
    if distance<best.distance:
     var towards:Vector3=(frames[frame][p]-body.point).normalized()
     best={"time":duration*frame/STEPS,"direction":velocity.normalized(),"hit":{"bone":body.bone,"point":body.point+towards*.12},"distance":distance,"speed":velocity.length()}
 actor.clock=clock;actor.sample()
 if not best.hit.is_empty():
  var pose:Transform3D=target.skeleton.global_transform*target.skeleton.get_bone_global_pose(best.hit.bone)
  best.hit.local_point=pose.affine_inverse()*best.hit.point
  best.hit.cone_degrees=20.
 best.sample_ms=(Time.get_ticks_usec()-started)/1000.
 return best
