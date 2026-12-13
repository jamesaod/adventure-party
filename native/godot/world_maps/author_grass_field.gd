extends Node3D
var enabled=false
var count=0
func rebuild(editor):
 for child in get_children():
  remove_child(child);child.queue_free()
 count=0
 if not enabled:return
 var d=JSON.parse_string(FileAccess.get_file_as_string("res://world_maps/assets/grass/author_blade.json"))
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in range(d.triangles.size()):
  for j in [0,2,1]:
   var p=d.vertices[int(d.triangles[i][j])];var n=d.normals[i][j]
   st.set_normal(Vector3(n[0],n[2],-n[1]))
   st.add_vertex(Vector3(p[0],p[2],-p[1]))
 var mesh=st.commit()
 var mat=ShaderMaterial.new();mat.shader=load("res://world_maps/author_grass.gdshader")
 for uniform in mat.shader.get_shader_uniform_list():
  var value=editor.material.get_shader_parameter(uniform.name)
  if value!=null:mat.set_shader_parameter(uniform.name,value)
 var transforms=[]
 var ground_normals=[]
 for c in editor.map_coords():
  var rng=RandomNumberGenerator.new();rng.seed=hash([c.x,c.y,editor.gen.seed,713])
  for i in range(96):
   var p=editor.gen.center(c)+Vector3(rng.randf_range(-.55,.55),0,rng.randf_range(-.65,.65))
   if not editor.gen.contains(c,p):continue
   p.y=editor.gen.height(c,p) if editor.gen.cells.has(editor.gen.key(c)) else 0.
   if editor.gen.has_method("is_cut_rock") and editor.gen.is_cut_rock(p):continue
   var n=editor.gen.normal(c) if editor.gen.cells.has(editor.gen.key(c)) else Vector3.UP
   var basis=Basis(Vector3.UP,rng.randf_range(0,TAU))*Basis(Vector3.RIGHT,rng.randf_range(0,.476475239))
   transforms.append(Transform3D(basis.scaled_local(Vector3(1.,lerpf(.035,.18,pow(rng.randf(),2.0)),1.)),p))
   ground_normals.append(Color(n.x*.5+.5,n.y*.5+.5,n.z*.5+.5,1.))
 var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true;mm.mesh=mesh;mm.instance_count=transforms.size()
 for i in range(transforms.size()):
  mm.set_instance_transform(i,transforms[i]);mm.set_instance_custom_data(i,ground_normals[i])
 var node=MultiMeshInstance3D.new();node.multimesh=mm;node.material_override=mat;add_child(node);count=transforms.size()






