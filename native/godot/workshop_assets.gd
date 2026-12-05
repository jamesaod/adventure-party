extends RefCounted
## Runtime GLB loading for editable Workshop generations outside res://.
## Shares the actual combat Actor; never rewrites imported/bundled resources.
static var scenes:Dictionary={}
static func load_scene(file:String,expected_hash:String)->PackedScene:
 if expected_hash.length()!=64 or FileAccess.get_sha256(file)!=expected_hash:
  push_error("Workshop asset checksum mismatch: "+file);return null
 var key:=file+":"+expected_hash
 if scenes.has(key):return scenes[key]
 var document:=GLTFDocument.new();var state:=GLTFState.new()
 if document.append_from_file(file,state)!=OK:return null
 var model:=document.generate_scene(state)
 if model==null:return null
 var packed:=PackedScene.new();var error:=packed.pack(model);model.free()
 if error!=OK:return null
 packed.resource_path=file
 if scenes.size()>=64:scenes.erase(scenes.keys()[0])
 scenes[key]=packed
 return packed
static func open_generation(file:String)->Dictionary:
 var manifest=JSON.parse_string(FileAccess.get_file_as_string(file))
 if not manifest is Dictionary or manifest.get("schema",0)!=3:return {}
 if manifest.get("units",[]).size()!=1:return {}
 return open_definition(manifest.units[0].duplicate(true),file.get_base_dir())
static func open_definition(definition:Dictionary,directory:String)->Dictionary:
 var id:String=definition.get("id","")
 if id.is_empty() or id.get_file()!=id or id.contains("..") or id.contains("\\"):return {}
 var pattern:=RegEx.new();pattern.compile("^[a-z0-9][a-z0-9-]{1,79}$")
 if pattern.search(id)==null:return {}
 var descriptors:Array=definition.get("equipment",[]).duplicate()
 for variant in definition.get("weaponVariants",{}).values():descriptors.append_array(variant.get("equipment",[]))
 for descriptor in descriptors:
  var asset:String=descriptor.get("file","")
  if asset.is_empty() or asset.get_file()!=asset or asset.contains("..") or asset.contains(":") or asset.contains("\\") or not asset.ends_with(".glb"):return {}
  if FileAccess.get_sha256(directory.path_join(asset))!=descriptor.get("generatedSha256",""):return {}
 for option in definition.get("loadouts",[]):
  var loaded:=open_definition(option.definition,directory)
  if loaded.is_empty():return {}
  option.definition=loaded.definition
 definition.asset_root=directory+"/"
 var scene=load_scene(definition.asset_root+id+".glb",definition.generatedSha256)
 if scene==null:return {}
 return {"definition":definition,"scene":scene}
