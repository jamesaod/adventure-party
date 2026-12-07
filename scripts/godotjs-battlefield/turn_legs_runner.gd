extends Node
func _ready():call_deferred("run")
func check(ok:bool,message:String)->bool:
 if not ok:push_error(message);get_tree().quit(1)
 return ok
func run():
 get_tree().create_timer(120).timeout.connect(func():push_error("TURN_LAYER_TIMEOUT");get_tree().quit(2))
 var catalog:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json"))
 var Actor=preload("res://actor.gd");var cases:=0
 for definition in catalog.units:

  var actor=Actor.new();add_child(actor);actor.setup(load("res://generated/"+definition.id+".glb"),definition,0.)
  actor.paused=true
  if not check(test_generic(actor),"Generic biped adapter failed: "+definition.id):return
  if not check(actor.turn_layer.clips.size()==2,"Missing model-specific turn clips"):return
  for slot in definition.assignments:
   if slot=="death" or str(slot).begins_with("death") or slot=="move":continue
   for direction in [-1.,1.]:
    actor.turn_layer.cancel();actor.set_action(slot);actor.clock=.21;actor.sample()
    var before:Array=[]
    for bone in actor.skeleton.get_bone_count():before.append(actor.skeleton.get_bone_global_pose(bone))
    var position:Vector3=actor.position;var model_position:Vector3=actor.model.position
    var token:int=actor.turn_layer.begin(direction*PI/2);actor.turn_layer.progress=.45;actor.sample()
    var legs:Array=[]
    for track in actor.turn_layer.tracks:legs.append(track.bone)
    var changed:=false
    for bone in actor.skeleton.get_bone_count():
     # Descendants of leg bones may include twist/helper bones.
     var ancestor:int=bone;var lower:=false
     while ancestor>=0:
      if ancestor in legs:lower=true;break
      ancestor=actor.skeleton.get_bone_parent(ancestor)
     if not lower:
      if not check(actor.skeleton.get_bone_global_pose(bone).is_equal_approx(before[bone]),definition.id+" upper body changed in "+slot):return
     elif not actor.skeleton.get_bone_global_pose(bone).is_equal_approx(before[bone]):changed=true
    if not check(changed,"Leg layer did not animate"):return
    if not check(actor.position==position and actor.model.position==model_position and actor.clock==.21,"Turn altered root or action clock"):return
    for mount in actor.equipment.values():
     var expected:Transform3D=actor.model.global_transform.affine_inverse()*actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(mount.bone)*mount.fit
     if not check(mount.root.transform.is_equal_approx(expected),"Equipment socket changed"):return
    actor.turn_layer.progress=1.;actor.sample()
    for bone in actor.skeleton.get_bone_count():
     if not check(actor.skeleton.get_bone_global_pose(bone).is_equal_approx(before[bone]),"Turn did not restore base pose"):return
    actor.turn_layer.begin(direction*PI/2);actor.set_action("move")
    if not check(actor.turn_layer.tracks.is_empty(),"Walking did not cancel turn overlay"):return
    var yaw:float=actor.rotation.y;actor.turn_layer.update_turn(.5,0.,PI,token)
    if not check(actor.rotation.y==yaw,"Stale turn callback moved actor"):return
    actor.turn_layer.begin(direction*PI/2);actor.set_action("death")
    if not check(actor.turn_layer.tracks.is_empty(),"Death did not cancel turn overlay"):return
    cases+=1
  actor.set_action("idle")
  var view=preload("res://hex_battlefield.gd").new();add_child(view);view.add_child(view.ai)
  var start:float=actor.rotation.y
  var tween:Tween=view.start_turn(actor,actor.position+Vector3.RIGHT)
  if tween!=null:await tween.finished
  if not check(absf(wrapf(actor.rotation.y-PI/2,-PI,PI))<.001,"Turn facing missed target"):return
  if not check(actor.turn_layer.progress==1.,"Turn pose did not finish"):return
  view.queue_free();actor.queue_free();await get_tree().process_frame
 for argument in OS.get_cmdline_user_args():
  if argument.begins_with("--turn-rig-source="):
   var document:=GLTFDocument.new();var state:=GLTFState.new()
   if not check(document.append_from_file(argument.substr(len("--turn-rig-source=")),state)==OK,"Cannot load external biped fixture"):return
   var model:Node=document.generate_scene(state)
   var actor=Actor.new();add_child(actor);actor.add_child(model);actor.model=model;actor.paused=true
   actor.skeleton=model.find_children("*","Skeleton3D",true,false)[0]
   actor.definition={};actor.action="idle"
   if not check(test_generic(actor),"External biped fixture failed"):return
   print("TURN_BIPED_SOURCE_PASS ",argument)
   actor.queue_free();await get_tree().process_frame
 print("TURN_LEGS_PASS cases=",cases," upper-body/root/clock/equipment unchanged; all catalog units/directions; cancel and live tween")
 get_tree().root.get_node("EvaluationShutdown").shutdown()

func test_generic(actor)->bool:
 var layer=preload("res://turn_leg_layer.gd").new()
 var saved:Dictionary=actor.definition
 actor.definition={};layer.setup(actor);actor.definition=saved
 if layer.clips.size()!=2:return false
 var original:Array=[]
 for bone in actor.skeleton.get_bone_count():original.append(actor.skeleton.get_bone_global_pose(bone))
 for direction in [-1.,1.]:
  layer.begin(direction*PI/2);layer.progress=.45;layer.apply();actor.skeleton.force_update_all_bone_transforms()
  var changed:=false
  for bone in actor.skeleton.get_bone_count():
   var lower:=false
   for track in layer.tracks:
    if bone==track.bone or descends(actor.skeleton,bone,track.bone):lower=true
   var same:bool=actor.skeleton.get_bone_global_pose(bone).is_equal_approx(original[bone])
   if not lower and not same:return false
   if lower and not same:changed=true
  if not changed:return false
  layer.cancel();actor.skeleton.force_update_all_bone_transforms()
  for bone in actor.skeleton.get_bone_count():
   if not actor.skeleton.get_bone_global_pose(bone).is_equal_approx(original[bone]):return false
 return true

func descends(rig:Skeleton3D,bone:int,parent:int)->bool:
 var ancestor:int=rig.get_bone_parent(bone)
 while ancestor>=0:
  if ancestor==parent:return true
  ancestor=rig.get_bone_parent(ancestor)
 return false
