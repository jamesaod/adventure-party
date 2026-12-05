extends SceneTree
func bake(name:String):
 var p:=FileAccess.get_file_as_bytes("res://generated/outdoor/"+name+".bin").to_float32_array()
 var n:=FileAccess.get_file_as_bytes("res://generated/outdoor/"+name+"-normal.bin").to_float32_array()
 var vertices:=PackedVector3Array();vertices.resize(p.size()/3)
 var normals:=PackedVector3Array();normals.resize(n.size()/3)
 for i:int in vertices.size():
  vertices[i]=Vector3(p[i*3],p[i*3+1],p[i*3+2]);normals[i]=Vector3(n[i*3],n[i*3+1],n[i*3+2])
 var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_INDEX]=FileAccess.get_file_as_bytes("res://generated/outdoor/"+name+"-index.bin").to_int32_array()
 var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 assert(ResourceSaver.save(mesh,"res://generated/outdoor/"+name+".res")==OK)
func _initialize():
 bake("snow-surface")
 for name in JSON.parse_string(FileAccess.get_file_as_string("res://generated/outdoor/snow-chunks.json")):bake(name)
 print("SNOW_SURFACE_BAKE_PASS")
 quit()
