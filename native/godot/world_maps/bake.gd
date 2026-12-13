extends RefCounted
## Compile once in the editor. Combat consumes the resulting PackedScene directly.
const VERSION=2
static func signature()->String:
 var files:Array=[]
 scan("res://world_maps",files)
 for path in ["res://tree_materials.gd","res://tree_foliage.gdshader","res://tree_native_wind.gdshader","res://tree_wind.gdshaderinc","res://foliage_palette.gdshaderinc"]:files.append(path)
 files.sort();var text=str(VERSION)
 for path in files:
  text+=path+FileAccess.get_sha256(path)
  if path.ends_with(".remap") or path.ends_with(".import"):
   var remap=ConfigFile.new()
   if remap.load(path)==OK:
    var target=remap.get_value("remap","path","")
    if not target.is_empty():text+=FileAccess.get_sha256(target)
 return text.sha256_text()
static func scan(folder,files):
 for file in DirAccess.get_files_at(folder):
  if file.get_extension() in ["gd","gdshader","gdshaderinc","json","mjs","png","res","remap","import"]:files.append(folder+"/"+file)
 for sub in DirAccess.get_directories_at(folder):
  if sub not in ["tests","reference"]:scan(folder+"/"+sub,files)
static func build(editor)->Dictionary:
 if editor.build_requested or editor.build_thread or not editor.pending.is_empty() or editor.streams.busy or editor.trails.busy:
  return {"error":"Wait for map generation to finish before baking."}
 if not editor.streams.draft.is_empty() or not editor.trails.draft.is_empty():return {"error":"Finish or cancel the current path before baking."}
 var recipe:Dictionary=editor.map_data()
 var stamp=(JSON.stringify(recipe)+signature()).sha256_text()
 var directory="user://map_bakes/"+stamp
 var path=directory+"/world.scn"
 if FileAccess.file_exists(path) and FileAccess.file_exists(directory+"/field.json"):
  return {"scene":path,"field":JSON.parse_string(FileAccess.get_file_as_string(directory+"/field.json")),"cached":true,"stamp":stamp}
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
 var root=Node3D.new();root.name="AuthoredWorld"
 root.set_script(load("res://world_maps/runtime_world.gd"));root.recipe=recipe
 for original in editor.chunks.values():copy_mesh(original,root,true)
 if editor.ground and editor.ground.mesh:copy_mesh(editor.ground,root,true)
 for original in editor.get_children():
  if original is MeshInstance3D and original.mesh is PlaneMesh:copy_mesh(original,root,false)
 editor.streams.export_into(root)
 editor.vegetation.export_into(root)
 editor.grass_coverage.export_into(root)
 editor.simple_grass.export_into(root)
 # Reuse the exact live grass MultiMesh when explicitly enabled.
 if editor.combat_grass.visible:
  var grass=editor.combat_grass.duplicate();grass.set_script(null);root.add_child(grass);own(grass,root)
 var field={"id":"authored-field","cells":[],"domain":{},"blocked":[],"edges":[],"depths":{},"recipe":recipe,"scene":path,"bake_version":VERSION}
 for key in recipe.cells:
  var c=editor.gen.coord(key);field.cells.append([c.x,c.y]);field.domain[key]=true
  var point=editor.gen.center(c);point.y=editor.gen.height(c,point)
  var depth=editor.streams.grass_bank(point).y/.4921259843
  if depth>0:field.depths[key]=depth
 var packed=PackedScene.new();var error=packed.pack(root)
 if error==OK:error=ResourceSaver.save(packed,path)
 root.free()
 if error!=OK:return {"error":"Could not save baked world: "+str(error)}
 var file=FileAccess.open(directory+"/recipe.json",FileAccess.WRITE);file.store_string(JSON.stringify(recipe));file.close()
 file=FileAccess.open(directory+"/field.json",FileAccess.WRITE);file.store_string(JSON.stringify(field));file.close()
 return {"scene":path,"field":field,"cached":false,"stamp":stamp}
static func own(node,root):
 node.owner=root
 for child in node.get_children():own(child,root)
static func copy_mesh(original,root,collision):
 var mesh=MeshInstance3D.new();mesh.name=original.name;mesh.mesh=original.mesh;mesh.material_override=original.material_override
 mesh.transform=original.transform;mesh.cast_shadow=original.cast_shadow;root.add_child(mesh);mesh.owner=root
 if collision:
  var body=StaticBody3D.new();mesh.add_child(body);body.owner=root
  var shape=CollisionShape3D.new();shape.shape=mesh.mesh.create_trimesh_shape();body.add_child(shape);shape.owner=root
