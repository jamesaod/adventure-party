extends SceneTree
var entries:Dictionary={}
var meshes:=0
var levels:=0
func _initialize():call_deferred("run")
func scan(folder:String):
 for f in DirAccess.get_files_at(folder):
  if f.ends_with(".gltf") or f.ends_with(".glb"):bake(folder+"/"+f)
 for d in DirAccess.get_directories_at(folder):scan(folder+"/"+d)
func bake(path:String):
 var scene=load(path)
 if not scene is PackedScene:return
 var root=scene.instantiate()
 for node in root.find_children("*","MeshInstance3D",true,false):
  var source=node.mesh
  if not source is ArrayMesh or source.get_blend_shape_count()>0:continue
  var importer:=ImporterMesh.new()
  for i in source.get_surface_count():
   importer.add_surface(source.surface_get_primitive_type(i),source.surface_get_arrays(i),[],{},source.surface_get_material(i),source.surface_get_name(i),source.surface_get_format(i))
  importer.generate_lods(60.,25.,[])
  var count:=0
  for i in importer.get_surface_count():count+=importer.get_surface_lod_count(i)
  if count==0:continue
  var key:=path+"::"+str(root.get_path_to(node))
  var out:="res://generated/tree_lod/"+key.md5_text()+".res"
  assert(ResourceSaver.save(importer.get_mesh(),out)==OK)
  entries[key]=out;meshes+=1;levels+=count
 root.free()
func run():
 DirAccess.make_dir_recursive_absolute("res://generated/tree_lod")
 for folder in ["res://treegen_test","res://treegen_pack","res://generated/firs"]:scan(folder)
 var f:=FileAccess.open("res://generated/tree_lod/index.json",FileAccess.WRITE);f.store_string(JSON.stringify(entries));f.close()
 print("TREE_LOD_BAKE_PASS meshes=",meshes," levels=",levels)
 quit()
