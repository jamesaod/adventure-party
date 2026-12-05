extends RefCounted
# Source combat-foot-shape: >=50% foot/descendant skin ownership; cached bone-local box.
static var cache:Dictionary={}
static func prepare(actor:Node3D,key:String)->Dictionary:
 if cache.has(key):return cache[key]
 var result:Dictionary={}
 for foot in actor.foot_bones:
  var lo:=Vector3(INF,INF,INF);var hi:=-lo
  var inverse:Transform3D=actor.skeleton.get_bone_global_rest(foot).affine_inverse()
  for mesh in actor.model.find_children("*","MeshInstance3D",true,false):
   if mesh.skin==null:continue
   var palette:Array[Transform3D]=[];var owned:Array[bool]=[]
   for bind in mesh.skin.get_bind_count():
    var bone:int=mesh.skin.get_bind_bone(bind)
    if bone<0:bone=actor.skeleton.find_bone(mesh.skin.get_bind_name(bind))
    palette.append(actor.skeleton.get_bone_global_rest(bone)*mesh.skin.get_bind_pose(bind))
    var ancestor:=bone
    while ancestor>=0 and ancestor!=foot:ancestor=actor.skeleton.get_bone_parent(ancestor)
    owned.append(ancestor==foot)
   for surface in mesh.mesh.get_surface_count():
    var arrays:Array=mesh.mesh.surface_get_arrays(surface)
    var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var bones:PackedInt32Array=arrays[Mesh.ARRAY_BONES];var weights:PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
    var count:=int(bones.size()/maxi(1,vertices.size()))
    for v in vertices.size():
     var weight:=0.0
     for j in count:
      if owned[bones[v*count+j]]:weight+=weights[v*count+j]
     if weight<0.5:continue
     var posed:=Vector3.ZERO
     for j in count:posed+=(palette[bones[v*count+j]]*vertices[v])*weights[v*count+j]
     var p:=inverse*posed;lo=lo.min(p);hi=hi.max(p)
  var corners:PackedVector3Array=[]
  if lo.x<INF:
   for x in [lo.x,hi.x]:
    for y in [lo.y,hi.y]:
     for z in [lo.z,hi.z]:corners.append(Vector3(x,y,z))
  result[foot]=corners
 if cache.size()>=64:cache.erase(cache.keys()[0])
 cache[key]=result
 return result
