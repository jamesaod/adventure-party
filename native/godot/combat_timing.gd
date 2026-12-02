extends RefCounted
## Source: combat-movement.js presentWalkTestStep and workshop-animation-runtime.mjs.
const WALK_SECONDS_PER_HEX := 0.650
static func walk_seconds(distance_in_hexes: float) -> float:
 return maxf(0.0,distance_in_hexes)*WALK_SECONDS_PER_HEX
static func attack(assignment: Dictionary,slot: String) -> Dictionary:
 var speed:=float(assignment.get("speed",1.0))
 assert(speed>0.0)
 var total:=0.5 if assignment.get("mode","")=="pose" else (float(assignment.end)-float(assignment.start))/speed
 var windup:=minf(0.250,total/2.0)
 if slot=="bow" and assignment.has("bowTiming"):
  windup=(float(assignment.bowTiming.release)-float(assignment.start))/speed
 assert(windup>=0.0 and windup<=total,"Invalid authored attack event")
 return {"duration":total,"windup":windup,"recovery":maxf(0.0,total-windup)}

# Browser setCombatMessage / setCriticalRollNotification / deathPauseRemaining.
static func result_hold(outcome:Dictionary, death_assignment:Dictionary={}) -> float:
 var hold:=1.5 if int(outcome.get("rawRoll",0)) in [1,20] else 1.0 if outcome.get("hit",false) else 0.0
 if outcome.get("killed",false):
  var duration:=1.0
  if not death_assignment.is_empty():
   duration=0.5 if death_assignment.get("mode","")=="pose" else maxf(0.0,float(death_assignment.end)-float(death_assignment.start))/maxf(0.01,float(death_assignment.get("speed",1.0)))
  hold=maxf(hold,maxf(0.333,duration))
 return hold
