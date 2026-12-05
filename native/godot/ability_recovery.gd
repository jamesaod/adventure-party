extends RefCounted
# One AD&D round is one game minute; ten rounds make one turn.
static func advance(unit:Dictionary,minutes:float) -> int:
 var adjustments=unit.get("combat",{}).get("characteristicAdjustments")
 if adjustments==null:return 0
 var interval:float=float(adjustments.get("constitution",{}).get("regenerationMinutes",0))
 if interval<=0 or minutes<=0 or not unit.get("alive",false):return 0
 var ceiling:int=maxi(0,int(unit.max_hp)-int(unit.get("unregenerable_damage",0)))
 if int(unit.hp)>=ceiling:
  unit.regeneration_minutes=0.0
  return 0
 var elapsed:float=float(unit.get("regeneration_minutes",0))+minutes
 var healed:int=mini(ceiling-int(unit.hp),int(floor(elapsed/interval)))
 unit.hp+=healed
 unit.regeneration_minutes=fmod(elapsed,interval) if unit.hp<ceiling else 0.0
 return healed

static func damage(unit:Dictionary,amount:int,kind:String="physical") -> void:
 var actual:int=mini(maxi(0,amount),int(unit.hp))
 if kind in ["fire","acid"]:unit.unregenerable_damage=int(unit.get("unregenerable_damage",0))+actual
 unit.hp=maxi(0,int(unit.hp)-actual)
 unit.alive=unit.hp>0
