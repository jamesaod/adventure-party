extends SceneTree
func _initialize():call_deferred("run")
func run():
 var output:=OS.get_cmdline_user_args()[0]
 var count:=0
 for file in DirAccess.get_files_at(output):
  if not file.ends_with(".bin"):continue
  var data:=FileAccess.get_file_as_bytes(output+"/"+file).to_float32_array()
  assert(data.size()>0 and data.size()%24==0)
  var vertices:=PackedVector3Array();var normals:=PackedVector3Array();var uv:=PackedVector2Array();var indices:=PackedInt32Array();var unique:Dictionary={}
  for j in data.size()/8:
   var i:=j*8;var key:=data.slice(i,i+8)
   if not unique.has(key):
    unique[key]=vertices.size();vertices.append(Vector3(data[i],data[i+1],data[i+2]));normals.append(Vector3(data[i+3],data[i+4],data[i+5]));uv.append(Vector2(data[i+6],data[i+7]))
   indices.append(unique[key])
  assert(indices.size()==data.size()/8)
  var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_INDEX]=indices
  var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
  assert(ResourceSaver.save(mesh,output+"/"+file.get_basename()+".res",ResourceSaver.FLAG_COMPRESS)==OK)
  count+=1
 print("OBJECT_SNOW_RESOURCES_PASS ",count);quit()
