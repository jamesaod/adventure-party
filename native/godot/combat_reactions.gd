extends RefCounted
# Presentation only: no attack rolls, damage, AC or action budgets are changed.
static func available(actor,slot:String)->Array:
 return actor.definition.get("reactionVariants",{}).get(slot,[slot] if actor.definition.assignments.has(slot) else []).filter(func(key):return actor.definition.assignments.has(key) and actor.player.has_animation(key))
static func choose(actor,slot:String)->String:
 var choices:=available(actor,slot)
 if choices.is_empty():return ""
 var previous:String=actor.reaction_choices.get(slot,"")
 if choices.size()>1:choices.erase(previous)
 var selected:String=choices[actor.reaction_random.randi_range(0,choices.size()-1)]
 actor.reaction_choices[slot]=selected
 return selected
static func capable(unit:Dictionary,actor)->bool:
 if unit.is_empty() or not unit.get("alive",false) or unit.get("fled",false) or actor.action=="death":return false
 var effects:Array=unit.get("effects",[]).map(func(e):return e.get("id","") if e is Dictionary else e)
 for key in ["sleep","held-person","held-undead","paralyzed","stunned","unconscious","prone"]:
  if unit.get(key,false)==true or key in effects:return false
 return true
const RANGED_LEAD:=0.20
static func orc_shield(actor)->bool:
 return str(actor.definition.combat.get("raceId",""))=="orc" and actor.equipment.has("shield") and not available(actor,"shield-hold").is_empty()
static func prepare(view,attacker,target,ranged:bool)->void:
 begin(view,attacker,target,ranged)
static func lead(target)->float:return .75 if orc_shield(target) else RANGED_LEAD
static func windup(view,attacker,target,ranged:bool,seconds:float,flight:float)->void:
 var delay:float=maxf(0.,seconds+flight-lead(target))
 if delay<seconds:
  if delay>0:await view.get_tree().create_timer(delay).timeout
  begin(view,attacker,target,ranged)
  await view.get_tree().create_timer(maxf(.001,seconds-delay)).timeout
 else:await view.get_tree().create_timer(maxf(.001,seconds)).timeout
static func parry_family(target)->String:
 if not target.equipment.has("main") or not target.definition.combat.weapon.get("melee",false):return ""
 var profile:String=target.attack_slot()
 if profile=="dual-wield":return "parry-dual"
 if profile in ["two-handed-spear","polearm"]:return "parry-pole"
 if profile.begins_with("two-handed"):return "parry-two"
 return "parry-left" if target.reaction_random.randf()<.5 else "parry-right"
static func defense(view,attacker,target,ranged:bool)->String:
 var unit:Dictionary=view.controller.unit_by_id(str(target.name))
 if not capable(unit,target):return ""
 var shield:bool=target.equipment.has("shield") and not available(target,"shield-hold").is_empty()
 if ranged:return "shield" if shield else ""
 var parry:=parry_family(target)
 if not parry.is_empty() and available(target,parry+"-hold").is_empty():parry=""
 if shield and not parry.is_empty():return "shield" if target.reaction_random.randf()<.5 else parry
 return "shield" if shield else parry
static func begin(view,attacker,target,ranged:bool,remaining:float=.45)->void:
 var unit:Dictionary=view.controller.unit_by_id(str(target.name))
 if not capable(unit,target):return
 target.reaction_defense=defense(view,attacker,target,ranged)
 view.start_turn(target,attacker.position,maxf(.001,minf(RANGED_LEAD,remaining)) if ranged else .45)
 var key:=choose(target,target.reaction_defense+"-hold")
 if not key.is_empty():target.set_action(key)
static func ranged_due(progress:float,seconds:float,lead_seconds:float=RANGED_LEAD)->bool:
 return (1.-progress)*seconds<=lead_seconds
static func impact(view,outcome:Dictionary,ranged:bool)->float:
 if not view.views.has(outcome.get("target_id","")):return 0
 var actor=view.views[outcome.target_id]
 if outcome.get("killed",false):actor.reaction_defense="";return 0
 var unit:Dictionary=view.controller.unit_by_id(outcome.target_id)
 if not capable(unit,actor):actor.reaction_defense="";return 0
 var family:String=actor.reaction_defense
 var key:=""
 if family=="shield":
  if not ranged or outcome.get("shieldBlocked",false):key=choose(actor,"shield-impact")
 elif outcome.get("hit",false):
  var slot:="hit-bow" if unit.combat.get("ranged")!=null else "hit-cast" if actor.attack_slot() in ["cast","aim-fire-spell"] else "hit"
  key=choose(actor,slot)
  if key.is_empty():key=choose(actor,"hit")
 elif not ranged and family.begins_with("parry-"):
  key=choose(actor,family+"-impact")
 actor.reaction_defense=""
 var hold_shield:bool=family=="shield" and orc_shield(actor)
 if hold_shield and key.is_empty():
  actor.set_action(choose(actor,"shield-hold"));actor.reaction_auto_idle=true;actor.reaction_duration_override=.5
  return .7
 if key.is_empty():
  if actor.action.contains("-hold"):actor.set_action("idle")
  return .2 if actor.action=="idle" else 0.
 actor.set_action(key);actor.reaction_auto_idle=true
 if hold_shield:actor.reaction_followup=choose(actor,"shield-hold")
 var assignment:Dictionary=actor.definition.assignments[key]
 return (float(assignment.end)-float(assignment.start))/maxf(.01,float(assignment.get("speed",1)))+.2+(.5 if hold_shield else 0.)
static func cancel(target)->void:
 if not target.reaction_defense.is_empty() and target.action.contains("-hold"):target.set_action("idle")
 target.reaction_defense=""
