extends RefCounted
## Install a source-faithful motion without rebuilding meshes or combat contacts.
static func install(actor:Node,clip:Dictionary,draft:Dictionary,tree:SceneTree)->bool:
 var index:=-1
 for i in draft.clips.size():
  if draft.clips[i].id==clip.id:index=i;break
 if index<0:return false
 var root:Node=actor.player.get_node(actor.player.root_node)
 if actor.skeleton.get_bone_count()!=clip.bones.size():return false
 for i in clip.bones.size():
  if actor.skeleton.get_bone_parent(i)!=int(clip.bones[i].parent):return false
  var actual:String=actor.skeleton.get_bone_name(i);var original:String=clip.bones[i].name
  if actual!=original and not actual.begins_with(original+"_"):return false
 var document:=GLTFDocument.new();var state:=GLTFState.new()
 if document.append_from_buffer(Marshalls.base64_to_raw(clip.glb),"",state)!=OK:return false
 var scene=document.generate_scene(state)
 if scene==null:return false
 var players=scene.find_children("*","AnimationPlayer",true,false)
 if players.is_empty():scene.free();return false
 var animation:Animation=players[0].get_animation("preview").duplicate()
 scene.free()
 # Rebind the temporary skeleton's bone paths to the existing model skeleton.
 for i in animation.get_track_count():
  var path:NodePath=animation.track_get_path(i)
  if path.get_subname_count()!=1:return false
  var name:String=path.get_subname(0)
  if actor.skeleton.find_bone(name)<0:return false
  animation.track_set_path(i,NodePath(str(root.get_path_to(actor.skeleton))+":"+name))
 await tree.process_frame
 if not is_instance_valid(actor):return false
 # Do not mutate the shared scene's AnimationLibrary.
 if not actor.has_meta("workshop_local_library"):
  var owned=actor.player.get_animation_library("").duplicate()
  actor.player.remove_animation_library("");actor.player.add_animation_library("",owned)
  actor.set_meta("workshop_local_library",true)
 var key:="clip__"+str(index)
 var library:AnimationLibrary=actor.player.get_animation_library("")
 if library.has_animation(key):library.remove_animation(key)
 library.add_animation(key,animation)
 actor.definition.assignments[key]={"clipId":clip.id,"start":0.0,"end":clip.duration,"duration":clip.duration,"sourceName":clip.sourceName,"speed":1.0,"loop":false,"mode":"animation"}
 return true
