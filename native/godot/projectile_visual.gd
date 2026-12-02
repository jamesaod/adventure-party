extends RefCounted
## Shared original browser mesh/texture; each arrow owns only its transform.
static var shared_mesh: ArrayMesh
static var source_length:=0.8
static func create() -> MeshInstance3D:
 if shared_mesh==null:
  var data=JSON.parse_string(FileAccess.get_file_as_string("res://generated/projectile-arrow.json"))
  source_length=float(data.length)
  shared_mesh=ArrayMesh.new()
  var material:=StandardMaterial3D.new()
  material.albedo_texture=load("res://generated/"+data.texture)
  material.roughness=0.8
  for part in data.meshes:
   var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
   var vertices:=PackedVector3Array();var normals:=PackedVector3Array();var uv:=PackedVector2Array()
   for i in range(0,part.position.size(),3):
    # Source +Y arrow has its nock at zero and tip at one. Native origin is tip.
    vertices.append(Vector3(part.position[i],part.position[i+1]-1.0,part.position[i+2]))
    normals.append(Vector3(part.normal[i],part.normal[i+1],part.normal[i+2]))
   for i in range(0,part.uv.size(),2):uv.append(Vector2(part.uv[i],part.uv[i+1]))
   arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_INDEX]=PackedInt32Array(part.index)
   shared_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
   shared_mesh.surface_set_material(shared_mesh.get_surface_count()-1,material)
 var node:=MeshInstance3D.new();node.name="CombatArrow";node.mesh=shared_mesh
 node.scale=Vector3.ONE*source_length*preload("res://render_scale.gd").AUTHORED_TO_WORLD
 node.set_meta("combat_projectile",true)
 return node
