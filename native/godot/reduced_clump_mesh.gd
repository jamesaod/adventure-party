extends RefCounted
# Keep exact original vertex attributes, remove complete living blades only.
# Seed stalks and seed leaves carry UV2 tag 2 and always survive.
static func reduce(source:ArrayMesh,keep:Array)->ArrayMesh:
 var result=ArrayMesh.new()
 for surface in source.get_surface_count():
  var arrays=source.surface_get_arrays(surface)
  var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
  if indices.is_empty():
   indices.resize(arrays[Mesh.ARRAY_VERTEX].size())
   for i in indices.size():indices[i]=i
  var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
  var tags:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
  var selected=PackedInt32Array();var blade=-1;var seeds=0;var kept_seeds=0
  for t in range(0,indices.size(),3):
   var a=indices[t];var b=indices[t+1]
   var living=tags[a].x<1.5
   if living and uv[a].is_equal_approx(Vector2.ZERO) and is_zero_approx(uv[b].x) and uv[b].y>0.0:blade+=1
   if not living:seeds+=1
   if not living or blade in keep:
    selected.append_array(indices.slice(t,t+3))
    if not living:kept_seeds+=1
  assert(blade==10,"Expected 11 source blades")
  assert(seeds==kept_seeds)
  arrays[Mesh.ARRAY_INDEX]=selected
  result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
  result.surface_set_material(surface,source.surface_get_material(surface))
 return result
