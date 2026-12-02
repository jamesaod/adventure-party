extends RefCounted
## Source: combat-embedded-arrows.mjs. Scene snapshots on main, posed BVH on worker.
const LIMIT=8
static func surfaces_for(mesh:Mesh) -> Array:
 if mesh.has_meta("arrow_hit_surfaces"):return mesh.get_meta("arrow_hit_surfaces")
 var surfaces:Array=[]
 for surface in mesh.get_surface_count():
  if mesh is ArrayMesh and mesh.surface_get_primitive_type(surface)!=Mesh.PRIMITIVE_TRIANGLES:continue
  var source=mesh.surface_get_arrays(surface)
  var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
  for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_INDEX,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS]:arrays[channel]=source[channel]
  surfaces.append(arrays)
 mesh.set_meta("arrow_hit_surfaces",surfaces)
 return surfaces

static func warm(actor:Node3D) -> void:
 for mesh in actor.model.find_children("*","MeshInstance3D",true,false):
  if mesh.mesh!=null and mesh.skin!=null:surfaces_for(mesh.mesh)
 for slot in actor.equipment:
  if "shield" in str(slot).to_lower():
   for mesh in actor.equipment[slot].root.find_children("*","MeshInstance3D",true,false):
    if mesh.mesh!=null:surfaces_for(mesh.mesh)

static func snapshot(actor:Node3D, camera:Camera3D, aim:Vector3) -> Dictionary:
 var entries:Array=[]
 for mesh in actor.model.find_children("*","MeshInstance3D",true,false):
  if not mesh.is_visible_in_tree() or mesh.mesh==null or mesh.has_meta("combat_projectile"):continue
  var shield:=false
  var parent:Node=mesh
  while parent!=actor and parent!=null:
   if "shield" in parent.name.to_lower():shield=true
   parent=parent.get_parent()
  if mesh.skin==null and not shield:continue
  var palette:Array[Transform3D]=[];var bone_ids:Array[int]=[]
  if mesh.skin!=null:
   for bind in mesh.skin.get_bind_count():
    var bone:int=mesh.skin.get_bind_bone(bind)
    if bone<0:bone=actor.skeleton.find_bone(mesh.skin.get_bind_name(bind))
    if bone<0:return {}
    bone_ids.append(bone)
    palette.append(actor.skeleton.get_bone_global_pose(bone)*mesh.skin.get_bind_pose(bind))
  var surfaces=surfaces_for(mesh.mesh)
  entries.append({"mesh":mesh,"palette":palette,"bones":bone_ids,"surfaces":surfaces,"skinned":mesh.skin!=null,"world":mesh.global_transform,"skeleton_world":actor.skeleton.global_transform})
 var camera_ray:Dictionary={}
 if camera!=null:
  var pixel=camera.unproject_position(aim)
  camera_ray={"origin":camera.project_ray_origin(pixel),"direction":camera.project_ray_normal(pixel)}
 return {"entries":entries,"camera_ray":camera_ray}

static func prepare(actor:Node3D,direction:Vector3,random:RandomNumberGenerator,camera:Camera3D=null,aim:Vector3=Vector3.ZERO) -> Dictionary:
 return solve(snapshot(actor,camera,aim),direction,random)

static func prepare_async(actor:Node3D,direction:Vector3,random:RandomNumberGenerator,camera:Camera3D,aim:Vector3,tree:SceneTree) -> Dictionary:
 var begin=Time.get_ticks_usec()
 var data=snapshot(actor,camera,aim)
 var snapshot_ms=(Time.get_ticks_usec()-begin)/1000.0
 var worker_random:=RandomNumberGenerator.new();worker_random.seed=random.randi()
 var output:Dictionary={}
 var task=WorkerThreadPool.add_task(func():output.hit=solve(data,direction,worker_random),false,"Arrow silhouette")
 while not WorkerThreadPool.is_task_completed(task):await tree.process_frame
 WorkerThreadPool.wait_for_task_completion(task)
 var hit:Dictionary=output.get("hit",{})
 if not hit.is_empty():hit.snapshot_ms=snapshot_ms
 return hit

static func solve(data:Dictionary,direction:Vector3,random:RandomNumberGenerator) -> Dictionary:
 var started=Time.get_ticks_usec()
 var faces:=PackedVector3Array()
 var parts:Array=[]
 var body_bounds:=AABB();var bounds:=AABB();var has_body:=false;var has_bounds:=false
 var camera_ray:Dictionary=data.get("camera_ray",{})
 for entry in data.get("entries",[]):
  var mesh=entry.mesh
  var palette:Array=entry.palette
  var bone_ids:Array=entry.bones
  for arrays in entry.surfaces:
   var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
   if vertices.is_empty():continue
   var posed:=PackedVector3Array();posed.resize(vertices.size())
   var influences:=0
   if entry.skinned:influences=arrays[Mesh.ARRAY_BONES].size()/vertices.size()
   for vertex in vertices.size():
    var point:Vector3=vertices[vertex]
    if influences>0:
     point=Vector3.ZERO
     for influence in influences:
      var index=vertex*influences+influence
      point+=(palette[arrays[Mesh.ARRAY_BONES][index]]*vertices[vertex])*arrays[Mesh.ARRAY_WEIGHTS][index]
     point=entry.skeleton_world*point
    else:point=entry.world*point
    posed[vertex]=point
    if not has_bounds:bounds=AABB(point,Vector3.ZERO);has_bounds=true
    else:bounds=bounds.expand(point)
    if entry.skinned:
     if not has_body:body_bounds=AABB(point,Vector3.ZERO);has_body=true
     else:body_bounds=body_bounds.expand(point)
   var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
   if indices.is_empty():
    for vertex in vertices.size():indices.append(vertex)
   var first=faces.size()/3
   for index in indices:faces.append(posed[index])
   parts.append({"first":first,"end":faces.size()/3,"mesh":mesh,"arrays":arrays,"indices":indices,"bones":bone_ids,"influences":influences})
 if faces.is_empty():return {}
 if not has_body:body_bounds=bounds
 var tree:=TriangleMesh.new()
 if not tree.create_from_faces(faces):return {}
 var d=direction.normalized()
 var side=d.cross(Vector3.RIGHT if absf(d.y)>0.95 else Vector3.UP).normalized()
 var up=side.cross(d).normalized()
 var center=body_bounds.get_center();var span=bounds.size.length()+1.0
 var lo=Vector2(INF,INF);var hi=Vector2(-INF,-INF)
 for corner in 8:
  var point=body_bounds.get_endpoint(corner)-center
  var projected=Vector2(point.dot(side),point.dot(up))
  lo=lo.min(projected);hi=hi.max(projected)
 var hit:Dictionary={}
 for attempt in 24:
  var point=center+side*lerpf(lo.x,hi.x,random.randf())+up*lerpf(lo.y,hi.y,random.randf())
  hit=tree.intersect_ray(point-d*span,d)
  if not hit.is_empty():break
 if hit.is_empty():
  var fallback=center
  if not camera_ray.is_empty():
   var visible=tree.intersect_ray(camera_ray.origin,camera_ray.direction)
   if not visible.is_empty():fallback=visible.position
  hit=tree.intersect_ray(fallback-d*span,d)
 if hit.is_empty():return {}
 for part in parts:
  if hit.face_index<part.first or hit.face_index>=part.end:continue
  var bone:=-1
  if part.influences>0:
   var scores:Dictionary={}
   for corner in 3:
    var vertex=part.indices[(hit.face_index-part.first)*3+corner]
    for influence in mini(4,part.influences):
     var index=vertex*part.influences+influence
     var bind=part.arrays[Mesh.ARRAY_BONES][index]
     scores[bind]=scores.get(bind,0.0)+part.arrays[Mesh.ARRAY_WEIGHTS][index]
   var strongest:=-1.0
   for bind in scores:
    if scores[bind]>strongest:strongest=scores[bind];bone=part.bones[bind]
  return {"point":hit.position,"mesh":part.mesh,"bone":bone,"preparation_ms":(Time.get_ticks_usec()-started)/1000.0}
 return {}

static func embed(actor:Node3D, arrow:MeshInstance3D, hit:Dictionary, direction:Vector3) -> void:
 var anchor:Node3D=hit.mesh
 var anchor_world:Transform3D=anchor.global_transform
 if hit.bone>=0:
  var socket:=BoneAttachment3D.new()
  socket.name="EmbeddedArrowSocket"
  actor.skeleton.add_child(socket)
  socket.bone_idx=hit.bone
  anchor=socket
  anchor_world=actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(hit.bone)
 var d=direction.normalized()
 var length:float=preload("res://projectile_visual.gd").source_length*preload("res://render_scale.gd").AUTHORED_TO_WORLD
 # Native origin is the tip; browser origin is the nock, 85% outside the body.
 var world=Transform3D(Basis(Quaternion(Vector3.UP,d)).scaled(Vector3.ONE*length),hit.point+d*length*0.15)
 arrow.reparent(anchor,false)
 arrow.transform=anchor_world.affine_inverse()*world
 arrow.set_meta("embedded_arrow",true)
 var owned:Node3D=anchor if hit.bone>=0 else arrow
 actor.embedded_arrows.append(owned)
 if actor.embedded_arrows.size()>LIMIT:actor.embedded_arrows.pop_front().queue_free()
