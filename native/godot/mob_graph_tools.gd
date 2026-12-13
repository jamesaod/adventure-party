extends Node
# Standalone inspector adapter. Transform math and timeline semantics ported from
# workshop_layout.gd; sequence composition stays in original bow-animation-sequence.mjs.
var editor:Control
var fit_slot:="main"
var fit_enabled:=false
var fit_mode:="move"
var fit_space:="local"
var fit_snap:=false
var fit_axes:MeshInstance3D
var fit_drag:Dictionary={}
var built_fits:Dictionary={}
var built_mounts:Dictionary={}
var fit_controls:Dictionary={}
var fit_undo:Array=[]
var fit_redo:Array=[]
var gizmo=preload("res://mob_graph_fit_gizmo.gd").new()
var quiver_view:Node3D
var hand_client:Node
var built_hand:Dictionary={}
var hand_key:=""
var hand_deltas:Array=[]
var hand_restore:Dictionary={}
var recipe:Dictionary={}
var sequence_owner:=""
var assignment_path:Array=[]
var preview_assignment:Dictionary={}
var range_fields:Dictionary={}
var clip_index:=-1
var sequence_editing:=false
var sequence_dirty:=false
func mark_sequence_dirty():sequence_dirty=true;editor.dirty=true
func _ready():
 hand_client=preload("res://workshop_client.gd").new();add_child(hand_client)
 fit_axes=MeshInstance3D.new();var lines:=ImmediateMesh.new();fit_axes.mesh=lines
 var material:=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.vertex_color_use_as_albedo=true;material.no_depth_test=true;fit_axes.material_override=material
 lines.surface_begin(Mesh.PRIMITIVE_LINES)
 for i in 3:
  lines.surface_set_color([Color.RED,Color.GREEN,Color.DODGER_BLUE][i]);lines.surface_add_vertex(Vector3.ZERO)
  var endpoint:=Vector3.ZERO;endpoint[i]=1;lines.surface_add_vertex(endpoint)
 lines.surface_end();editor.world.add_child(fit_axes);fit_axes.visible=false
func host()->VBoxContainer:
 return editor.equipment_fitting.fields if is_instance_valid(editor.equipment_fitting) and editor.equipment_fitting.visible else editor.inspector
func numeric(title:String,value:float,lo:float,hi:float,step:float,changed:Callable)->SpinBox:
 var row:=HBoxContainer.new();host().add_child(row);var title_label=editor.label(row,title);title_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 var spin:=SpinBox.new();spin.min_value=lo;spin.max_value=hi;spin.step=step;spin.value=value;row.add_child(spin)
 spin.value_changed.connect(func(v):if not editor.client.busy:changed.call(v))
 editor.controls[title]=spin;return spin
func choice(title:String,values:Array,current,changed:Callable):
 editor.label(host(),title);var pick:=OptionButton.new();host().add_child(pick)
 for row in values:
  var id=row[0] if row is Array else row;pick.add_item(str(row[1] if row is Array else row));pick.set_item_metadata(pick.item_count-1,id)
  if id==current:pick.select(pick.item_count-1)
 pick.item_selected.connect(func(i):if not editor.client.busy:changed.call(pick.get_item_metadata(i)))
 editor.controls[title]=pick;return pick
func active_fit()->Dictionary:return editor.fits.get("back",{}).get("arrows",{}) if fit_slot=="quiverArrows" else editor.fits.get(fit_slot,{})
func fit_snapshot()->Dictionary:return {"mob":editor.mob_id,"slot":fit_slot,"item":editor.document.equipment.get("back" if fit_slot=="quiverArrows" else fit_slot,"none"),"fit":active_fit().duplicate(true)}
func snapshot_fit():fit_undo.append(fit_snapshot());fit_redo.clear()
func restore_fit(redo:bool=false):
 var source:Array=fit_redo if redo else fit_undo
 if editor.client.busy or source.is_empty():return
 var saved:Dictionary=source[-1]
 if saved.mob!=editor.mob_id or saved.get("item","")!=editor.document.equipment.get("back" if saved.slot=="quiverArrows" else saved.slot,"none"):return
 source.pop_back();fit_slot=saved.slot
 var target:Array=fit_undo if redo else fit_redo;target.append(fit_snapshot())
 active_fit().clear();active_fit().merge(saved.fit,true);editor.dirty=true;apply_live_fit();show_fit(fit_slot)
func capture_preview():
 built_fits=editor.fits.duplicate(true);built_mounts.clear()
 for slot in editor.actor.equipment:built_mounts[slot]=editor.actor.equipment[slot].fit
 built_hand=editor.document.equipment.get("primaryHandPose",{}).duplicate(true);hand_key=JSON.stringify(built_hand);hand_deltas=[];hand_restore={}
 if is_instance_valid(quiver_view):quiver_view.free()
func show_fit(slot:String):
 if editor.document.is_empty():return
 fit_slot=slot;fit_enabled=true;fit_controls.clear();editor.clear(host());editor.controls.clear()
 editor.label(host(),"Equipment fitting",20)
 choice("Attachment",["main","off","shield","back","quiverArrows"],slot,show_fit)
 if active_fit().is_empty():editor.label(host(),"Equip this attachment first.");return
 var modes:=HBoxContainer.new();host().add_child(modes);var group:=ButtonGroup.new()
 for mode in ["rotate","move","none"]:
  var button=editor.button(modes,mode.capitalize(),func():fit_mode=mode;gizmo.rebuild(self);update_axes());button.toggle_mode=true;button.button_group=group;button.button_pressed=fit_mode==mode;button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 choice("Handle space",["local","world"],fit_space,func(v):fit_space=v)
 var snap:=CheckBox.new();snap.text="Snap · 0.005 m / 5°";snap.button_pressed=fit_snap;host().add_child(snap);snap.toggled.connect(func(v):fit_snap=v)
 editor.button(host(),"Close up",func():
  update_axes()
  if fit_axes.visible:editor.camera_focus=fit_axes.global_position;editor.camera_zoom=.35;editor.update_camera())
 var history:=HBoxContainer.new();host().add_child(history)
 editor.button(history,"Undo",func():restore_fit(false));editor.button(history,"Redo",func():restore_fit(true))
 for key in ["position","rotation"]:
  for axis in 3:
   var limit:float=180 if key=="rotation" else 1 if slot=="quiverArrows" else 20
   fit_controls[key+str(axis)]=numeric(key.capitalize()+" "+["X","Y","Z"][axis],active_fit()[key][axis],-limit,limit,.1 if key=="rotation" else .005,func(v):snapshot_fit();active_fit()[key][axis]=v;editor.dirty=true;apply_live_fit())
 if slot!="quiverArrows":numeric("Size %",active_fit().get("sizePercent",100),25,250,1,func(v):snapshot_fit();active_fit().sizePercent=v;editor.dirty=true;apply_live_fit())
 if slot=="back" or slot=="quiverArrows":
  if not editor.fits.back.has("arrows"):editor.fits.back.arrows={"widthPercent":40,"count":4,"spacing":100,"position":[0,0,0],"rotation":[0,0,0]}
  for row in [["widthPercent",5,100],["count",0,30],["spacing",0,300]]:
   numeric("Arrows "+str(row[0]),editor.fits.back.arrows.get(row[0],40),row[1],row[2],1,func(v):snapshot_fit();editor.fits.back.arrows[row[0]]=v;editor.dirty=true)
  editor.button(host(),"Preview quiver / go to pickup",func():refresh_quiver(true))
 if slot in ["main","off"]:
  editor.button(host(),"Auto-fit from Kevin reference",reference_fit)
  editor.button(host(),"Capture reusable hand fit",func():calibrate("capture"))
  editor.button(host(),"Reset reusable hand fit",func():calibrate("reset"))
 if slot=="main":editor.button(host(),"Hand pose",show_hand)
 if slot=="main":editor.button(host(),"Apply Kevin bow setup",reference_bow)
func apply_live_fit():
 if fit_slot=="quiverArrows":
  if is_instance_valid(quiver_view):quiver_view.settings=active_fit()
  sync_fit_controls();return
 if not is_instance_valid(editor.actor) or not built_mounts.has(fit_slot) or not built_fits.get(fit_slot) is Dictionary:return
 var before:Dictionary=built_fits[fit_slot];var after:Dictionary=active_fit()
 var a:Array=before.rotation;var b:Array=after.rotation
 var old_basis:=Basis.from_euler(Vector3(deg_to_rad(a[0]),deg_to_rad(a[1]),deg_to_rad(a[2])),EULER_ORDER_XYZ)
 var new_basis:=Basis.from_euler(Vector3(deg_to_rad(b[0]),deg_to_rad(b[1]),deg_to_rad(b[2])),EULER_ORDER_XYZ)
 var contact:Transform3D=editor.actor.equipment[fit_slot].get("contact",Transform3D.IDENTITY)
 var baseline:Transform3D=built_mounts[fit_slot]*contact
 var basis:Basis=baseline.basis*old_basis.inverse()*new_basis if fit_slot=="shield" else new_basis*old_basis.inverse()*baseline.basis
 basis=basis.scaled(Vector3.ONE*float(after.sizePercent)/float(before.sizePercent))
 var p:Array=before.position;var q:Array=after.position
 editor.actor.equipment[fit_slot].fit=Transform3D(basis,baseline.origin+Vector3(q[0]-p[0],q[1]-p[1],q[2]-p[2]))*contact.affine_inverse()
 editor.actor.sample();sync_fit_controls()
func sync_fit_controls():
 for key in ["position","rotation"]:
  for axis in 3:
   var id:String=key+str(axis)
   if is_instance_valid(fit_controls.get(id)):fit_controls[id].set_value_no_signal(active_fit()[key][axis])
func update_axes():
 fit_axes.visible=fit_enabled and fit_mode!="none" and is_instance_valid(editor.actor) and not active_fit().is_empty()
 if not fit_axes.visible:return
 var frame:Transform3D
 if fit_slot=="quiverArrows":
  fit_axes.visible=is_instance_valid(quiver_view)
  if not fit_axes.visible:return
  frame=quiver_view.bundle_transform
 else:
  fit_axes.visible=editor.actor.equipment.has(fit_slot)
  if not fit_axes.visible:return
  frame=editor.actor.equipment[fit_slot].root.global_transform
 fit_axes.global_transform=Transform3D((Basis.IDENTITY if fit_space=="world" else frame.basis.orthonormalized()).scaled(Vector3.ONE*editor.camera_zoom*.14),frame.origin)
 gizmo.update(self)
func fit_input(event:InputEvent)->bool:
 if editor.client.busy or fit_mode=="none":return false
 var camera:Camera3D=editor.camera
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
  if not event.pressed:fit_drag={};return false
  if fit_axes.visible:
   var selected:Dictionary=gizmo.pick(self,event.position)
   if selected.is_empty():return false
   var was_dirty:bool=editor.dirty;var old_redo:Array=fit_redo.duplicate(true);snapshot_fit();editor.playing=false
   var parent:Transform3D;var socket_basis:Basis
   if fit_slot=="quiverArrows":parent=quiver_view.bundle_parent;socket_basis=quiver_view.bundle_transform.basis.orthonormalized()
   else:
    var mount:Dictionary=editor.actor.equipment[fit_slot]
    parent=editor.actor.skeleton.global_transform*editor.actor.skeleton.get_bone_global_pose(mount.bone);socket_basis=mount.root.global_basis.orthonormalized()
   var direction:Vector3=fit_axes.global_basis[selected.axis].normalized() if selected.axis>=0 else camera.global_basis.z
   var hit=Plane(direction,fit_axes.global_position).intersects_ray(camera.project_ray_origin(event.position),camera.project_ray_normal(event.position))
   fit_drag={"pointer":event.position,"axis":direction,"origin":fit_axes.global_position,"parent":parent,"fit":active_fit().duplicate(true),"socket":socket_basis,"dirty":was_dirty,"kind":selected.kind,"hit":hit,"angle":0.0,"redo":old_redo}
   return true
 if event is InputEventMouseMotion and not fit_drag.is_empty():
  var direction:Vector3=fit_drag.axis;var origin:Vector3=fit_drag.origin
  var screen_axis:Vector2=camera.unproject_position(origin+direction)-camera.unproject_position(origin)
  var start:Dictionary=fit_drag.fit;var parent:Transform3D=fit_drag.parent
  if fit_mode=="move":
   var world_offset:=Vector3.ZERO
   if fit_drag.kind=="axis":
    if screen_axis.length_squared()<.0001:return true
    world_offset=direction*(event.position-fit_drag.pointer).dot(screen_axis)/screen_axis.length_squared()
   else:
    var hit=Plane(direction,origin).intersects_ray(camera.project_ray_origin(event.position),camera.project_ray_normal(event.position))
    if hit==null or fit_drag.hit==null:return true
    world_offset=hit-fit_drag.hit
   var offset:Vector3=parent.basis.inverse()*world_offset
   if fit_snap:offset=offset.snapped(Vector3.ONE*.005)
   for axis in 3:active_fit().position[axis]=clampf(float(start.position[axis])+offset[axis],-1 if fit_slot=="quiverArrows" else -20,1 if fit_slot=="quiverArrows" else 20)
  else:
   var angle:=0.0
   if fit_drag.kind=="free":
    var delta:Vector2=event.position-fit_drag.pointer;angle=delta.length()*.005
    direction=(camera.global_basis.y*delta.x+camera.global_basis.x*delta.y).normalized()
    if direction.length_squared()<.1:return true
   else:
    var hit=Plane(direction,origin).intersects_ray(camera.project_ray_origin(event.position),camera.project_ray_normal(event.position))
    if hit!=null and fit_drag.hit!=null and (hit-origin).length_squared()>.000001:
     var previous:Vector3=(fit_drag.hit-origin).normalized();var current:Vector3=(hit-origin).normalized()
     fit_drag.angle+=atan2(direction.dot(previous.cross(current)),previous.dot(current));fit_drag.hit=hit;angle=fit_drag.angle
    else:angle=(event.position-fit_drag.pointer).dot(Vector2(-screen_axis.y,screen_axis.x).normalized())*.005
   if fit_snap:angle=snappedf(angle,deg_to_rad(5))
   var local_axis:Vector3=(parent.basis.orthonormalized().inverse()*direction).normalized()
   var old:=Basis.from_euler(Vector3(deg_to_rad(start.rotation[0]),deg_to_rad(start.rotation[1]),deg_to_rad(start.rotation[2])),EULER_ORDER_XYZ)
   var socket:Basis=parent.basis.orthonormalized().inverse()*fit_drag.socket
   var extra:Basis=socket*old.inverse() if fit_slot=="shield" else old.inverse()*socket
   var changed:Basis=Basis(local_axis,angle)*socket
   var authored:Basis=extra.inverse()*changed if fit_slot=="shield" else changed*extra.inverse()
   var angles:Vector3=authored.get_euler(EULER_ORDER_XYZ);active_fit().rotation=[rad_to_deg(angles.x),rad_to_deg(angles.y),rad_to_deg(angles.z)]
  editor.dirty=true;apply_live_fit();return true
 return false
func _input(event:InputEvent):
 if fit_drag.is_empty():return
 if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
  active_fit().merge(fit_drag.fit.duplicate(true),true);editor.dirty=fit_drag.dirty;fit_redo=fit_drag.redo;fit_undo.pop_back();fit_drag={};apply_live_fit();get_viewport().set_input_as_handled()
 elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:fit_drag={}
func reference_fit():
 var op:Dictionary=editor.payload("reference-fit");op.slot=fit_slot
 var result:Dictionary=await editor.request(op)
 if result.has("fit"):snapshot_fit();editor.fits[fit_slot]=result.fit;editor.document.checks.equipment=false;editor.dirty=true;apply_live_fit();show_fit(fit_slot)
func calibrate(action:String):
 await editor.save_project()
 if editor.dirty:return
 var result:Dictionary=await editor.request({"op":"calibration","id":editor.mob_id,"revision":editor.revision,"slot":fit_slot,"action":action})
 if not result.is_empty():editor.accept(result);await editor.build_preview();show_fit(fit_slot)
func show_hand():
 editor.clear(host());editor.controls.clear();editor.label(host(),"Primary hand pose",20)
 if not editor.document.equipment.has("primaryHandPose"):editor.document.equipment.primaryHandPose={"wrist":[0,0,0],"curl":[0,0,0,0,0],"axis":"z","opposition":0}
 var pose:Dictionary=editor.document.equipment.primaryHandPose
 var presets:Dictionary={"authored":[0,0,0,0,0],"relaxed":[12,15,18,20,10],"shaft":[45,55,60,65,30],"tight":[65,75,80,85,45]}
 var selected:="custom"
 for name in presets:
  if pose.curl==presets[name]:selected=name
 choice("Grip",["custom","authored","relaxed","shaft","tight"],selected,func(v):
  if v=="custom":return
  editor.edit_transaction([{"path":["equipment","primaryHandPose","axis"],"value":"anatomical"},{"path":["equipment","primaryHandPose","curl"],"value":presets[v]}]);show_hand())
 choice("Curl axis",["anatomical","x","y","z"],pose.get("axis","z"),func(v):editor.edit_value(["equipment","primaryHandPose","axis"],v))
 for key in ["wrist","curl"]:
  for i in pose[key].size():numeric(key.capitalize()+" "+str(i+1),pose[key][i],-110,110,1,func(v):editor.edit_value(["equipment","primaryHandPose",key,i],v))
 numeric("Thumb opposition",pose.get("opposition",0),-90,90,1,func(v):editor.edit_value(["equipment","primaryHandPose","opposition"],v))
 editor.button(host(),"Back to fitting",func():show_fit("main"))
func before_sample():
 for bone in hand_restore:editor.actor.skeleton.set_bone_pose_rotation(bone,hand_restore[bone])
 hand_restore.clear()
func after_sample():
 var pose:Dictionary=editor.document.equipment.get("primaryHandPose",{})
 var next:=JSON.stringify(pose)
 if next!=hand_key and not hand_client.busy:update_hand(next,pose.duplicate(true))
 for correction in hand_deltas:
  var q:Array=correction.q;var bone:int=correction.index
  hand_restore[bone]=editor.actor.skeleton.get_bone_pose_rotation(bone)
  editor.actor.skeleton.set_bone_pose_rotation(bone,hand_restore[bone]*Quaternion(q[0],q[1],q[2],q[3]))
 if not hand_deltas.is_empty():
  editor.actor.skeleton.force_update_all_bone_transforms()
  for mount in editor.actor.equipment.values():mount.root.transform=editor.actor.model.global_transform.affine_inverse()*editor.actor.skeleton.global_transform*editor.actor.skeleton.get_bone_global_pose(mount.bone)*mount.fit
 if is_instance_valid(quiver_view):quiver_view.settings=editor.fits.back.arrows;quiver_view.sample(float(preview_assignment.get("start",0))+editor.clock*float(preview_assignment.get("speed",1)),fit_enabled,fit_enabled)
 update_axes()
func update_hand(key:String,pose:Dictionary):
 hand_key=key;var target=editor.actor;var bones:Array=[]
 for bone in target.skeleton.get_bone_count():
  var rest:Transform3D=target.skeleton.get_bone_rest(bone);var q:Quaternion=rest.basis.get_rotation_quaternion()
  bones.append({"name":target.skeleton.get_bone_name(bone),"parent":target.skeleton.get_bone_parent(bone),"position":[rest.origin.x,rest.origin.y,rest.origin.z],"rotation":[q.x,q.y,q.z,q.w],"scale":[rest.basis.get_scale().x,rest.basis.get_scale().y,rest.basis.get_scale().z]})
 var response:Dictionary=await hand_client.request({"op":"hand-deltas","bones":bones,"before":built_hand,"after":pose})
 if is_instance_valid(target) and target==editor.actor and response.get("ok",false):hand_deltas=response.result
func refresh_quiver(visit:bool):
 if editor.document.equipment.main!="longbow-1":editor.status.text="Quiver pickup preview requires 1.0 Longbow, as in the original Workshop.";return
 if editor.client.busy or preview_assignment.get("bowTiming",{}).is_empty():editor.status.text="Preview a Bow assignment with draw/release timing first.";return
 var op:Dictionary=editor.payload("quiver-calibrate");op.assignment=preview_assignment;op.preview=true
 var target=editor.actor;var result:Dictionary=await editor.request(op)
 if result.is_empty() or not is_instance_valid(target) or target!=editor.actor:return
 if is_instance_valid(quiver_view):quiver_view.free()
 quiver_view=preload("res://workshop_quiver.gd").new();editor.world.add_child(quiver_view);quiver_view.setup(result,editor.actor)
 if visit:editor.clock=maxf(0,(float(result.pickup)-float(preview_assignment.start))/float(preview_assignment.speed));editor.playing=false
func show_assignment(path:Array):
 var value=editor.value_at(path)
 if not value is Dictionary:return
 var a:Dictionary=value
 for i in editor.document.clips.size():
  if editor.document.clips[i].id==a.clipId:show_animation(i,path);return
func show_animation(index:int,path:Array):
 fit_enabled=false;sequence_editing=false;clip_index=index;assignment_path=path.duplicate()
 var clip:Dictionary=editor.document.clips[index]
 range_fields=editor.value_at(path).duplicate(true) if not path.is_empty() else {"clipId":clip.id,"start":0.0,"end":clip.duration,"speed":1.0,"loop":true,"mode":"animation"}
 editor.label(host(),"Animation timing",20)
 for key in ["start","end","speed"]:numeric(key.capitalize(),range_fields[key],.1 if key=="speed" else 0,4 if key=="speed" else clip.duration,.01,func(v):range_fields[key]=v;commit_range())
 choice("Playback",["animation","pose"],range_fields.get("mode","animation"),func(v):range_fields.mode=v;commit_range())
 var loop:=CheckBox.new();loop.text="Loop";loop.button_pressed=range_fields.get("loop",true);host().add_child(loop);loop.toggled.connect(func(v):if not editor.client.busy:range_fields.loop=v;commit_range())
 editor.button(host(),"Preview range",func():editor.play_assignment(range_fields))
 for event in ["draw","release"]:
  if range_fields.get("bowTiming",{}).has(event):numeric(event.capitalize()+" (clip seconds)",range_fields.bowTiming[event],0,clip.duration,.01,func(v):range_fields.bowTiming[event]=v;commit_range())
  editor.button(host(),"Set "+event+" here",func():
   if not range_fields.has("bowTiming"):range_fields.bowTiming={"draw":range_fields.start,"release":range_fields.end}
   range_fields.bowTiming[event]=range_fields.start+editor.clock*range_fields.speed;commit_range())
 var actions:Array=[]
 for row in editor.catalogs.slots:actions.append(row)
 var pick=choice("Assign to action",actions,"bow",func(_v):pass)
 editor.button(host(),"Apply edited range",func():
  var slot:String=pick.get_item_metadata(pick.selected)
  var rows:Array=editor.document.assignments.get(slot,[]).duplicate(true) if slot=="death" else []
  rows.append(range_fields.duplicate(true));editor.epoch+=1;editor.edit_value(["assignments",slot],rows);editor.reveal(["assignments",slot,rows.size()-1]))
 if clip.has("bowSequence"):editor.button(host(),"Edit Notch → Shoot sequence",func():show_sequence(clip.bowSequence,clip.id))
 editor.play_assignment(range_fields)
func commit_range():
 if editor.client.busy:return
 range_fields.speed=clampf(float(range_fields.speed),.1,4)
 range_fields.end=maxf(float(range_fields.start),float(range_fields.end))
 if not assignment_path.is_empty():editor.edit_value(assignment_path,range_fields)
 var time:float=editor.clock;editor.play_assignment(range_fields);editor.clock=minf(time,editor.timeline.max_value);editor.playing=false
func set_clip_timeline(clip:Dictionary,a:Dictionary):
 if sequence_editing:return
 var events:Array=[]
 for id in ["draw","release"]:
  if a.get("bowTiming",{}).has(id):events.append({"id":id,"label":id,"segmentId":"clip","value":a.bowTiming[id],"before":"release" if id=="draw" else "","after":"draw" if id=="release" else ""})
 editor.timeline.set_model({"segments":[{"id":"clip","label":clip.name,"duration":clip.duration,"start":a.get("start",0),"end":a.get("end",clip.duration),"speed":a.get("speed",1)}],"events":events,"frozen":a.get("mode","")=="pose"})
func timeline_edited(model:Dictionary,_id:String,commit:bool):
 if editor.client.busy or model.segments.is_empty():return
 editor.playing=false
 if sequence_editing:
  for segment in model.segments:
   for key in ["start","end","speed"]:recipe[segment.id][key]=segment[key]
   if segment.id=="notch":recipe.blend=segment.blendOut
  for event in model.events:recipe[event.id]=event.value
  mark_sequence_dirty()
  if commit:await compose_sequence(false)
 else:
  if range_fields.is_empty():range_fields=preview_assignment.duplicate(true)
  var segment:Dictionary=model.segments[0];range_fields.start=segment.start;range_fields.end=segment.end
  for event in model.events:
   if not range_fields.has("bowTiming"):range_fields.bowTiming={}
   range_fields.bowTiming[event.id]=event.value
  if commit:commit_range()
func show_sequence(initial:Dictionary={},owner:String=""):
 if editor.document.is_empty():return
 fit_enabled=false;sequence_editing=true;editor.clear(host());editor.controls.clear();editor.label(host(),"Bow sequence · Notch → Shoot",20)
 if not initial.is_empty():recipe=initial.duplicate(true);sequence_owner=owner
 var options:Array=[]
 for clip in editor.document.clips:
  if not clip.has("bowSequence"):options.append([clip.id,clip.name])
 if options.is_empty():editor.label(host(),"Import Notch and Shoot source clips first.");return
 if recipe.is_empty():
  recipe={"blend":.08,"draw":.625,"release":.1}
  for part in ["notch","shoot"]:
   var chosen:Dictionary={}
   for clip in editor.document.clips:
    if not clip.has("bowSequence") and (chosen.is_empty() or clip.name=="UAL2 Bow "+part.capitalize()):chosen=clip
   recipe[part]={"clipId":chosen.id,"start":0,"end":chosen.duration,"speed":1}
 for part in ["notch","shoot"]:
  choice(part.capitalize()+" source",options,recipe[part].clipId,func(id):
   for clip in editor.document.clips:
    if clip.id==id:recipe[part]={"clipId":id,"start":0,"end":clip.duration,"speed":1}
   mark_sequence_dirty();show_sequence())
  for key in ["start","end","speed"]:numeric(part.capitalize()+" "+key,recipe[part][key],.1 if key=="speed" else 0,4 if key=="speed" else 10000,.01,func(v):recipe[part][key]=v;mark_sequence_dirty();sequence_timeline())
 for key in ["blend","draw","release"]:numeric(key.capitalize()+" (s)",recipe[key],0,10000,.01,func(v):recipe[key]=v;mark_sequence_dirty();sequence_timeline())
 editor.button(host(),"Preview full sequence",func():compose_sequence(false))
 editor.button(host(),"Apply sequence to Bow",func():compose_sequence(true))
 sequence_timeline()
func sequence_timeline():
 var segments:Array=[]
 for id in ["notch","shoot"]:
  var part:Dictionary=recipe[id];var source:Dictionary={}
  for clip in editor.document.clips:
   if clip.id==part.clipId:source=clip
  segments.append({"id":id,"label":source.get("name",id),"duration":source.get("duration",part.end),"start":part.start,"end":part.end,"speed":part.speed,"blendOut":recipe.blend if id=="notch" else 0})
 editor.timeline.set_model({"segments":segments,"events":[{"id":"draw","label":"String attaches","segmentId":"notch","value":recipe.draw,"beforeBlend":true},{"id":"release","label":"Arrow release","segmentId":"shoot","value":recipe.release}]})
func compose_sequence(apply:bool):
 if editor.client.busy:return
 var time:float=editor.timeline.value
 var op:Dictionary=editor.payload("bow-sequence");op.recipe=recipe;op.apply=apply
 var result:Dictionary=await editor.request(op)
 if result.is_empty():return
 sequence_dirty=false
 var saved_recipe:Dictionary=recipe.duplicate(true);sequence_owner=result.selectedClipId
 editor.accept(result);await editor.build_preview()
 for i in editor.document.clips.size():
  if editor.document.clips[i].id!=sequence_owner:continue
  editor.visible_clips[sequence_owner]=true;editor.render_graph();editor.play_clip(i)
  show_sequence(saved_recipe,sequence_owner);editor.clock=minf(time,editor.timeline.max_value);editor.playing=true;return

func reference_bow():
 var clip:Dictionary={}
 for c in editor.document.clips:
  if c.id==preview_assignment.get("clipId",""):clip=c;break
 var timing:Dictionary=clip.get("referenceBowTiming",{})
 if timing.is_empty():
  if editor.library.is_empty():editor.library=await editor.request({"op":"animation-catalog"})
  for entry in editor.library.get("kevin",[]):
   if entry.sourceKey==clip.get("sourceKey",""):timing=entry.get("referenceBowTiming",{});break
 if timing.is_empty():editor.status.text="Select a Kevin Bow Shoot Sequence with reference timing.";return
 if editor.document.equipment.main!="longbow-1":editor.status.text="Equip 1.0 Longbow first.";return
 var op:Dictionary=editor.payload("reference-fit");op.slot="main"
 var result:Dictionary=await editor.request(op)
 if result.is_empty():return
 fit_slot="main";snapshot_fit();editor.fits.main=result.fit
 if editor.document.equipment.back=="none":
  var back:Dictionary=await editor.request({"op":"back-default"})
  if back.is_empty():return
  editor.edit_value(["equipment","back"],"auto");editor.fits.back=back.fit
 editor.epoch+=1;editor.edit_value(["assignments","bow"],[{"clipId":clip.id,"start":0,"end":clip.duration,"speed":1,"mode":"animation","loop":false,"bowTiming":timing.duplicate(true)}])
 editor.document.checks.equipment=false;editor.dirty=true
 await editor.build_preview();editor.reveal(["assignments","bow",0])
