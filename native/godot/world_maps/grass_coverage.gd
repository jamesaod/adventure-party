extends Node3D
var per_hex=0
var original=false
var clump_scale=.5
var count=0
var chunks={}
var meshes=[]
var material:ShaderMaterial
func _init():
 for kind in ["original","low"]:
  var d=JSON.parse_string(FileAccess.get_file_as_string("res://world_maps/assets/grass/"+kind+".json"))
  var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
  for i in range(d.triangles.size()):
   for j in [0,2,1]:
    var p=d.vertices[int(d.triangles[i][j])];var n=d.normals[i][j];var uv=d.uv[i][j]
    st.set_normal(Vector3(n[0],n[2],-n[1]));st.set_uv(Vector2(uv[0],1.-uv[1]));st.add_vertex(Vector3(p[0],p[2],-p[1]))
  meshes.append(st.commit())
 material=ShaderMaterial.new();material.shader=load("res://world_maps/grass_coverage.gdshader")
 var texture=load("res://world_maps/assets/grass/grass.png")
 var im=texture.get_image();im.generate_mipmaps();texture=ImageTexture.create_from_image(im)
 material.set_shader_parameter("grass_texture",texture)
func set_original(value:bool):
 original=value
 for node in chunks.values():node.multimesh.mesh=meshes[0 if original else 1]
func rebuild(editor):
 for node in chunks.values():remove_child(node);node.queue_free()
 chunks.clear();count=0
 if per_hex==0:return
 var groups={}
 for c in editor.map_coords():
  var rng=RandomNumberGenerator.new();rng.seed=hash([c.x,c.y,editor.gen.seed,835])
  var group=Vector2i(floori(c.x/4.),floori(c.y/4.))
  if not groups.has(group):groups[group]=[]
  # Sequence is independent of density: sparse placements are a subset of dense.
  for i in range(per_hex):
   var p=editor.gen.center(c)
   while true:
    p=editor.gen.center(c)+Vector3(rng.randf_range(-.75,.75),0,rng.randf_range(-.866,.866))
    if editor.gen.contains(c,p):break
   p.y=editor.gen.height(c,p) if editor.gen.cells.has(editor.gen.key(c)) else 0.
   var n=editor.gen.normal(c) if editor.gen.cells.has(editor.gen.key(c)) else Vector3.UP
   var basis=(Basis(Quaternion(Vector3.UP,n))*Basis(Vector3.UP,rng.randf_range(0,TAU))).scaled(Vector3.ONE*clump_scale*rng.randf_range(.85,1.15))
   groups[group].append(Transform3D(basis,p));count+=1
 for key in groups:
  var node=MultiMeshInstance3D.new();node.name="Grass_%d_%d"%[key.x,key.y]
  var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=meshes[0 if original else 1];mm.instance_count=groups[key].size()
  for i in range(mm.instance_count):mm.set_instance_transform(i,groups[key][i])
  node.multimesh=mm;node.material_override=material;add_child(node);chunks[key]=node
func triangles()->int:return count*(200 if original else 32)
func export_into(root:Node3D):
 var mat=material.duplicate(true);mat.shader=material.shader.duplicate();mat.shader.resource_path=""
 for node in chunks.values():
  var copy=MultiMeshInstance3D.new();copy.name=node.name;copy.multimesh=node.multimesh;copy.material_override=mat;root.add_child(copy);copy.owner=root
