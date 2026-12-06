extends Node
# Shared animated viewport per distinct assignment, instantiated only when visible.
var editor:Control
var scene:PackedScene
var definition:Dictionary={}
var tiles:Array=[]
var pool:Dictionary={}
var elapsed:=0.0
var active_count:=0
var sample_us:=0
var peak_setup_us:=0
func clear_tiles():
 tiles.clear()
 for entry in pool.values():entry.viewport.queue_free()
 pool.clear();active_count=0
func set_source(source:PackedScene,metadata:Dictionary):
 for entry in pool.values():entry.viewport.queue_free()
 pool.clear();scene=source;definition=metadata
 for tile in tiles:if is_instance_valid(tile.rect):tile.rect.texture=null
func add_tile(parent:Control,assignment:Dictionary,set_id:String=""):
 var rect:=TextureRect.new();rect.custom_minimum_size=Vector2(106,140);rect.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;rect.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;rect.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(rect)
 tiles.append({"rect":rect,"assignment":assignment.duplicate(true),"set_id":set_id,"key":JSON.stringify([assignment,editor.weapon_library.key_for(set_id,editor.weapon_library.selection(set_id))])})
func on_screen(rect:Control)->bool:
 if not rect.is_visible_in_tree():return false
 var bounds:=rect.get_global_rect().intersection(editor.graph.get_global_rect())
 var parent:Node=rect.get_parent()
 while parent!=null:
  if parent is ScrollContainer:bounds=bounds.intersection(parent.get_global_rect())
  parent=parent.get_parent()
 return bounds.has_area()
func create_preview(assignment:Dictionary,set_id:String="",equipment_override:Dictionary={})->Dictionary:
 var chosen:Dictionary=editor.weapon_library.selection(set_id)
 var equipped:Dictionary=equipment_override if not equipment_override.is_empty() else editor.weapon_library.ready_equipment(set_id)
 if not chosen.is_empty() and equipped.is_empty():
  editor.weapon_library.ensure(set_id);return {}
 var index:=-1
 for i in editor.document.clips.size():
  if editor.document.clips[i].id==assignment.get("clipId",""):index=i;break
 var action:="clip__"+str(index)
 if is_instance_valid(editor.actor):definition=editor.actor.definition
 if scene==null or not definition.get("assignments",{}).has(action):return {}
 var start:=Time.get_ticks_usec()
 var viewport:=SubViewport.new();viewport.size=Vector2i(160,200);viewport.own_world_3d=true;viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED;viewport.msaa_3d=Viewport.MSAA_2X;add_child(viewport)
 viewport.add_child(preload("res://workshop_lighting.gd").environment(Color("10283f")))
 var actor=preload("res://actor.gd").new();viewport.add_child(actor)
 var metadata:Dictionary=definition.duplicate();metadata.erase("weaponVariants")
 if not chosen.is_empty() or not equipment_override.is_empty():metadata.equipment=equipped.equipment;metadata.asset_root=equipped.asset_root
 actor.setup(scene,metadata,0.0,true);actor.set_process(false)
 if is_instance_valid(editor.actor) and editor.actor.player.has_animation_library(""):
  if actor.player.has_animation_library(""):actor.player.remove_animation_library("")
  actor.player.add_animation_library("",editor.actor.player.get_animation_library("").duplicate())
 var a:Dictionary=actor.definition.assignments[action].duplicate(true)
 for key in ["start","end","speed","mode","bowTiming"]:
  if assignment.has(key):a[key]=assignment[key]
 a.loop=true # Repeat the visual demonstration, without changing the saved assignment.
 actor.definition.assignments[action]=a;actor.set_action(action)
 preload("res://workshop_lighting.gd").apply(actor.model)
 var height:float=float(metadata.height)*preload("res://render_scale.gd").AUTHORED_TO_WORLD
 var camera:=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=height*1.55;viewport.add_child(camera);camera.position=Vector3(height*2,height*3.05,height*3);camera.look_at(Vector3(0,height*.5,0));camera.current=true
 peak_setup_us=maxi(peak_setup_us,Time.get_ticks_usec()-start)
 return {"viewport":viewport,"actor":actor,"last":Time.get_ticks_msec()}
func _process(delta:float):
 elapsed+=delta
 if elapsed<1.0/30.0:return
 var step:=elapsed;elapsed=0.0;active_count=0
 if scene==null or editor.client.busy:return
 var wanted:Dictionary={};var created:=false
 for tile in tiles:
  if not is_instance_valid(tile.rect) or not on_screen(tile.rect):continue
  if not pool.has(tile.key):
   if created:continue
   var entry:=create_preview(tile.assignment,tile.set_id)
   if entry.is_empty():continue
   pool[tile.key]=entry;created=true
  tile.rect.texture=pool[tile.key].viewport.get_texture();wanted[tile.key]=true
 var start:=Time.get_ticks_usec()
 for key in pool.keys():
  var entry:Dictionary=pool[key]
  entry.viewport.render_target_update_mode=SubViewport.UPDATE_ONCE if wanted.has(key) else SubViewport.UPDATE_DISABLED
  if wanted.has(key):
   entry.actor.clock+=step;entry.actor.sample();entry.last=Time.get_ticks_msec();active_count+=1
  elif pool.size()>24:
   entry.viewport.queue_free();pool.erase(key)
 sample_us=Time.get_ticks_usec()-start
