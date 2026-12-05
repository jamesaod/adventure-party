extends RefCounted
## Exact CombatWetBasins scalar rates; accelerated presentation seconds.
const MAX_WATER=0.1524
var wet:=0.0
var water:=0.0
var credit:=0.0
func step(dt:float,rain:float)->void:
 if not is_finite(dt) or dt<=0:return
 rain=clampf(rain,0,1)
 wet=clampf(wet+dt*(rain*0.035-(0.0 if water>0 else 0.003)),0,1)
 var infiltration:=0.00018+0.001*(1-wet)
 var evaporation:=0.0 if rain>0 else 0.0008
 water=clampf(water+dt*(0.0018*pow(rain,3)*pow(wet,3)-infiltration-evaporation),0,MAX_WATER)
func advance(dt:float,rain:float)->bool:
 credit+=clampf(dt,0,0.5)
 if credit<0.25:return false
 step(credit,rain);credit=0;return true
