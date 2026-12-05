extends RefCounted
## combat-reactions.js eligibility for the native single-hex creature model.
const Move=preload("res://movement_rules.gd")
static func eligible(field:Dictionary,attacker:Dictionary,mover:Dictionary,destination:Vector2i) -> bool:
 if attacker.id==mover.id or attacker.team==mover.team or not attacker.alive or attacker.get("fled",false) or attacker.get("fleeing",false):return false
 if attacker.combat.get("ranged")!=null or not attacker.combat.weapon.melee:return false
 for effect in attacker.get("effects",[]):
  var id=str(effect.get("id","")) if effect is Dictionary else str(effect)
  if id in ["sleep","unconscious","stunned"]:return false
 var a=Vector2i(attacker.x,attacker.y);var origin=Vector2i(mover.x,mover.y)
 var reach=maxi(1,int(attacker.combat.get("meleeRange",1)))
 if destination==origin or Move.distance(a,origin)>reach or Move.distance(a,destination)<=reach:return false
 if reach==1 and (Move.key(a)+":"+Move.key(origin) in field.edges or Move.key(origin)+":"+Move.key(a) in field.edges):return false
 return true
