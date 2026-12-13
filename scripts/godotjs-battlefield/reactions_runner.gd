extends Node
const R=preload("res://combat_reactions.gd")
var failed:=false
func check(ok:bool,message:String):
 if not ok:failed=true;push_error("REACTIONS_FAIL "+message)
func _ready():call_deferred("run")
func run():
 var manifest=JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json"))
 for id in ["wood-elf-archer","orc-warrior"]:
  var d:Dictionary=manifest.units.filter(func(u):return u.id==id)[0]
  var actor=preload("res://actor.gd").new();add_child(actor);actor.name="defender"
  actor.setup(load("res://generated/"+id+".glb"),d,0);actor.paused=true
  check(d.reactionVariants.size()==16,"all reaction slots exported")
  for slot in d.reactionVariants:
   check(not R.available(actor,slot).is_empty(),"playable "+slot)
   var previous:=""
   for i in 4:
    var key:=R.choose(actor,slot)
    check(key!=previous or R.available(actor,slot).size()==1,"variation avoids repetition")
    actor.set_action(key);actor.clock=.15;actor.sample();previous=key
  if id=="orc-warrior":
   var blend=actor.action_blend;actor.action_blend=null
   actor.set_action("idle");actor.clock=.43;actor.sample()
   var reduced:Array=[]
   for bone in actor.skeleton.get_bone_count():reduced.append([actor.skeleton.get_bone_pose_position(bone),actor.skeleton.get_bone_pose_rotation(bone)])
   var reference:Array=actor.idle_reference[actor.action_aliases.get("idle","idle")]
   actor.workshop_preview=true;actor.sample()
   for bone in actor.skeleton.get_bone_count():
    check(reduced[bone][0].is_equal_approx(reference[bone][0].lerp(actor.skeleton.get_bone_pose_position(bone),.5)),"idle translation halved")
    check(absf(reduced[bone][1].dot(reference[bone][1].slerp(actor.skeleton.get_bone_pose_rotation(bone),.5)))>.99999,"idle rotation halved")
   actor.workshop_preview=false;actor.action_blend=blend
  var controller=preload("res://combat_session.gd").new()
  var unit:Dictionary={"id":"defender","alive":true,"combat":d.combat.duplicate(true)}
  controller.state={"units":[unit]}
  var view:Dictionary={"views":{"defender":actor},"controller":controller}
  actor.set_action("idle");actor.reaction_defense="shield"
  var hold:=R.impact(view,{"target_id":"defender","hit":false,"shieldBlocked":true},false)
  check(actor.action=="shield-impact" and hold>0 and actor.reaction_auto_idle,"shield contact starts impact")
  actor.paused=false;actor._process(hold);actor.paused=true
  check(actor.action=="idle","impact automatically recovers")
  for hit in [false,true]:
   actor.set_action("shield-hold");actor.reaction_defense="shield"
   R.impact(view,{"target_id":"defender","hit":hit,"shieldBlocked":false},false)
   check(actor.action=="shield-impact","shield sequence never uses dodge/body damage")
  actor.set_action("shield-hold");actor.reaction_defense="shield"
  R.impact(view,{"target_id":"defender","hit":false,"shieldBlocked":false},true)
  check(actor.action=="idle","ranged miss clears shield without dodge")
  if id=="orc-warrior":
   actor.set_action("idle");actor.reaction_random.seed=1234
   # Base orc fixture has no shield; supply presence for the selection-only check.
   var original_equipment:Dictionary=actor.equipment.duplicate()
   actor.equipment.shield={}
   var shields:=0
   for i in 1000:
    var family:=R.defense(view,actor,actor,false)
    if family=="shield":shields+=1
    else:check(family.begins_with("parry-"),"armed non-shield choice is parry")
   check(shields>450 and shields<550,"melee shield/parry is 50/50")
   var shield=actor.equipment.shield;actor.equipment.erase("shield")
   check(R.defense(view,actor,actor,false).begins_with("parry-"),"no shield uses weapon parry")
   check(R.defense(view,actor,actor,true)=="","no ranged weapon parry")
   actor.equipment.shield=shield
   actor.set_action("shield-hold");actor.reaction_defense="shield"
   var shield_time:=R.impact(view,{"target_id":"defender","hit":false,"shieldBlocked":true},true)
   check(actor.reaction_followup=="shield-hold" and shield_time>=.7,"orc impact retains shield followup")
   var clip:Dictionary=actor.definition.assignments[actor.action]
   actor.paused=false;actor._process((float(clip.end)-float(clip.start))/float(clip.speed)+.001)
   check(actor.action=="shield-hold","impact returns to raised shield")
   actor._process(.49);check(actor.action=="shield-hold","shield stays raised for half second")
   actor._process(.02);check(actor.action=="idle","shield releases after half second")
   actor.paused=true
   actor.equipment=original_equipment
  check(not R.ranged_due(.5,1.) and R.ranged_due(.81,1.),"ranged defense waits until final arrival window")
  unit.effects=[{"id":"stunned"}]
  check(not R.capable(unit,actor),"incapacitated defender cannot react")
  unit.effects=[];actor.set_action("idle")
  check(R.impact(view,{"target_id":"defender","hit":true,"killed":true},false)==0 and actor.action=="idle","fatal hit does not play damage first")
  actor.free()
 var session=preload("res://combat_session.gd").new()
 var d:Dictionary=manifest.units.filter(func(u):return u.id=="wood-elf-archer")[0]
 var stats:Dictionary=d.weaponVariants["long-sword"].combat.duplicate(true);stats.attackBonus=0
 var origin:=Vector2i(0,0);var dest:=Vector2i(1,0)
 var victim:Dictionary={"facing":session.direction_toward(dest,origin),"combat":{"ac":stats.thaco-11,"dexDefense":0,"shieldBonus":1,"size":"medium"}}
 var attacker:Dictionary={"combat":stats}
 var blocked:Dictionary=session.roll_physical_attack(attacker,victim,false,origin,dest,func(sides):return 10 if sides==20 else 1)
 check(not blocked.hit and blocked.shieldBlocked,"shield AC boundary identifies prevented hit")
 var miss:Dictionary=session.roll_physical_attack(attacker,victim,false,origin,dest,func(sides):return 9 if sides==20 else 1)
 check(not miss.hit and not miss.shieldBlocked,"ordinary miss is not shield block")
 var hit:Dictionary=session.roll_physical_attack(attacker,victim,false,origin,dest,func(sides):return 11 if sides==20 else 1)
 check(hit.hit and not hit.shieldBlocked,"hit remains hit")
 stats.thaco=0;victim.combat.ac=-12
 var clamped:Dictionary=session.roll_physical_attack(attacker,victim,false,origin,dest,func(sides):return 9 if sides==20 else 1)
 check(not clamped.hit and not clamped.shieldBlocked,"shield cannot change AC already beyond cap")
 var editor=load("res://mob_graph_editor.gd").new();add_child(editor)
 while editor.client.busy:await get_tree().process_frame
 editor.client.library=ProjectSettings.globalize_path("user://reaction-test-"+str(Time.get_ticks_usec()))
 editor.layout_path=editor.client.library+"-layout.json";editor.positions={}
 await editor.open_project("orc-warrior")
 check(editor.document.get("reactionDefaultsVersion",0)==1,"Workshop auto-population saved")
 editor.reveal(["assignments","shield-impact",0]);editor.render_graph()
 check(editor.animation_tools.slots.has("shield-impact"),"expanded reaction controls")
 check(editor.document.assignments["hit-bow"].size()==2,"multiple hit choices")
 editor.animation_tools.remove_assignment("shield-impact",0)
 check(editor.document.assignments["shield-impact"].is_empty(),"remove default")
 editor.undo_edit(false)
 check(editor.document.assignments["shield-impact"].size()==1,"undo default removal")
 editor.animation_tools.remove_assignment("shield-impact",0)
 await editor.save_project();await editor.open_project("orc-warrior")
 check(editor.document.assignments["shield-impact"].is_empty(),"removed default stays removed on reopen")
 print("REACTIONS_", "FAIL" if failed else "PASS", ": exported clips, variants, impact recovery, shield AC attribution, incapacitation, death priority, Workshop population/edit/undo/save/reopen")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
