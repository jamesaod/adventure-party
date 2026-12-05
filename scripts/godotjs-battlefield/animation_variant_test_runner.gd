extends Node
func _ready():call_deferred("run")
func check(value:bool,message:String)->bool:
 if not value:push_error(message);get_tree().quit(1)
 return value
func run():
 var manifest=JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json"))
 for id in ["wood-elf-archer","orc-warrior"]:
  var d:Dictionary=manifest.units.filter(func(u):return u.id==id)[0]
  var original:=JSON.stringify(d)
  var actor=preload("res://actor.gd").new();get_tree().root.add_child(actor)
  actor.setup(load("res://generated/"+id+".glb"),d,0);actor.paused=true
  var fixtures=JSON.parse_string(FileAccess.get_file_as_string("res://generated/"+id+"-death-selection.json"))
  for row in fixtures:
   actor.set_action("idle")
   var calls:Array=[0]
   actor.death_random=func():calls[0]+=1;return float(row.roll)
   actor.set_action("death")
   if not check(actor.selected_death_slot==row.key,"Native selection differs from original"):return
   if not check(actor.get_meta("death_geometry")==actor.death_supports[row.key].geometry,"Wrong corpse support geometry"):return
   var assignment:Dictionary=d.assignments[row.key]
   if not check(actor.definition.assignments.death==assignment,"Death hold uses wrong assignment"):return
   actor.clock=(float(assignment.end)-float(assignment.start))*0.45/float(assignment.speed);actor.sample()
   for reference in d.references[row.key]:
    var bone:int=actor.skeleton.find_bone(reference.name)
    var point:Vector3=actor.model.global_transform.affine_inverse()*actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(bone).origin
    if not check(point.distance_to(Vector3(reference.position[0],reference.position[1],reference.position[2]))<0.002,"Death pose differs from original source"):return
   var signature=actor.pose_signature()
   for frame in 10:actor.sample()
   if not check(actor.pose_signature()==signature and calls[0]==1,"Variant rerolled during sampling"):return
   actor.set_action("death")
   if not check(calls[0]==1,"Same fall selected again"):return
   if not check(JSON.stringify(d)==original,"Actor modified shared definition"):return
  actor.free()
 var elf:Dictionary=manifest.units.filter(func(u):return u.id=="wood-elf-archer")[0]
 var sword:Dictionary=elf.weaponVariants["long-sword"].combat
 var session=preload("res://combat_session.gd").new()
 var origin:=Vector2i(0,0);var destination:=Vector2i(1,0)
 var victim:Dictionary={"facing":session.direction_toward(destination,origin),"combat":{"ac":sword.thaco-11,"dexDefense":0,"shieldBonus":0,"size":"medium"}}
 var attacker:Dictionary={"combat":sword.duplicate(true)}
 var dice=func(sides:int):return 10 if sides==20 else 1
 var outcome:Dictionary=session.roll_physical_attack(attacker,victim,false,origin,destination,dice)
 if not check(outcome.hit and outcome.damage==2,"Elf sword +1 hit/damage did not reach resolution"):return
 attacker.combat.attackBonus=0;attacker.combat.damageBonus=0
 if not check(not session.roll_physical_attack(attacker,victim,false,origin,destination,dice).hit,"Bonus boundary fixture is not discriminating"):return
 await get_tree().process_frame
 print("PASS source death selection, exact poses, stable sampling, selected hold/support geometry and shared-definition isolation")
 get_tree().quit()
