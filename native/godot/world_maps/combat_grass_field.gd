extends Node3D
var triangles=0
var count=0
var busy=false
var revision=0
var roots=PackedFloat32Array()
var mesh:ArrayMesh
var material:ShaderMaterial
func prepare():
 if mesh:return
 var d=JSON.parse_string(FileAccess.get_file_as_string("res://world_maps/assets/combat_grass/grass.json"))
 # Retain three source blade centerlines and heights; widen only the ribbon.
 var positions=PackedVector3Array();var normals=PackedVector3Array();var uv=PackedVector2Array();var indices=PackedInt32Array()
 for blade in [0,1,2]:
  var base=blade*11
  var points=[]
  for j in 11:points.append(Vector3(d.position[(base+j)*3],d.position[(base+j)*3+1],d.position[(base+j)*3+2]))
  var root=(points[0]+points[1])*.5
  var shoulder=(points[6]+points[7])*.5
  var side=(points[1]-points[0])*.9
  # Full width through two-thirds height, followed by a triangular tip.
  var v=[root-side,root+side,shoulder+side*.9,shoulder-side*.9,points[10]]
  var coords=[Vector2(0,0),Vector2(1,0),Vector2(1,2./3.),Vector2(0,2./3.),Vector2(.5,1)]
  for tri in [[0,1,2],[0,2,3],[3,2,4]]:
   var n=(v[tri[1]]-v[tri[0]]).cross(v[tri[2]]-v[tri[0]]).normalized()
   for j in tri:
    indices.append(positions.size());positions.append(v[j]);normals.append(n);uv.append(coords[j])
 var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=positions;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_INDEX]=indices
 mesh=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 material=ShaderMaterial.new();material.shader=load("res://world_maps/combat_grass.gdshader");mesh.surface_set_material(0,material)
 roots=FileAccess.get_file_as_bytes("res://world_maps/assets/combat_grass/grass-instances.bin").to_float32_array()
func rebuild(editor):
 revision+=1;var ticket=revision
 if not visible:
  busy=false;count=0;triangles=0
  for child in get_children():remove_child(child);child.queue_free()
  return
 busy=true
 prepare()
 var groups={};var total=0
 # Crop the simulator's central field around its existing camera focus.
 # Stable 75% subset of original roots; preserve palette, yaw and height.
 for i in range(0,roots.size(),5):
  if i%25000==0:
   await get_tree().process_frame
   if ticket!=revision:return
  if (i/5 as int)%4==0:continue
  var p=Vector3(roots[i]+15.,0.,roots[i+2]-7.7942286)
  var c=editor.gen.from_world(p)
  if not editor.inside_map(c):continue
  p.y=editor.gen.height(c,p) if editor.gen.cells.has(editor.gen.key(c)) else 0.
  if editor.gen.is_cut_rock(p):continue
  if editor.streams.excludes_grass(p):continue
  if editor.trails.excludes_grass(p):continue
  p.y-=editor.streams.grass_bank(p).x
  var seed=roots[i+3];var field=clampf(roots[i+4],0.,1.)
  var width=.28+seed*.12
  var basis=Basis(Vector3.UP,seed*TAU).scaled(Vector3(width,.22*lerpf(.65,1.35,field),width))
  if not groups.has(c):groups[c]=[]
  groups[c].append([Transform3D(basis,p),Color(seed,field,float((i/5 as int)%101)/100.,1)])
  total+=1
 if ticket!=revision:return
 for child in get_children():remove_child(child);child.queue_free()
 count=total;triangles=count*mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3
 for c in groups:
  var placements=groups[c]
  var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true;mm.mesh=mesh;mm.instance_count=placements.size()
  for i in placements.size():mm.set_instance_transform(i,placements[i][0]);mm.set_instance_custom_data(i,placements[i][1])
  var node=MultiMeshInstance3D.new();node.multimesh=mm;node.name="CombatGrass_"+editor.gen.key(c).replace(",","_")
  node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  add_child(node)
 busy=false
 print("COMBAT_GRASS_READY clumps=",count," triangles=",triangles," chunks=",groups.size())

func _process(_delta):
 if material and get_viewport().get_camera_3d():
  material.set_shader_parameter("view_span",get_viewport().get_camera_3d().size)
