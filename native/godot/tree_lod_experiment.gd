extends RefCounted
static var index:Dictionary={}
static var loaded:=false
static func apply(outdoor,mode:int)->int:
 if not loaded:
  if FileAccess.file_exists("res://generated/tree_lod/index.json"):index=JSON.parse_string(FileAccess.get_file_as_string("res://generated/tree_lod/index.json"))
  loaded=true
 var changed:=0
 var trees=outdoor.get_node_or_null("Trees")
 if trees==null:return 0
 for tree in trees.get_children():
  for node in tree.find_children("*","MeshInstance3D",true,false):
   if node.name=="OutlineCover":continue
   var key:=str(tree.get_meta("tree_asset",""))+"::"+str(tree.get_path_to(node))
   if not index.has(key):continue
   if not node.has_meta("video_original_mesh"):node.set_meta("video_original_mesh",node.mesh)
   node.mesh=node.get_meta("video_original_mesh") if mode==0 else load(index[key])
   node.lod_bias=128.0 if mode==0 and not outdoor.treegen_test_enabled else (1.0 if mode<2 else .25)
   var cover=node.get_node_or_null("OutlineCover")
   if cover is MeshInstance3D:cover.mesh=node.mesh;cover.lod_bias=node.lod_bias
   changed+=1
 return changed
