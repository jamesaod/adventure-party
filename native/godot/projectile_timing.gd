extends RefCounted
## Original solveMissileFlight from combat-effect-animation.js in native coordinates.
## Internal physics conversion only; map coordinates remain hexes.
const WORLD_PER_SOURCE_FOOT := 1.5/10.0
const GRAVITY := 32.174*WORLD_PER_SOURCE_FOOT
static func speed(profile: String) -> float:
 return (400.0 if "crossbow" in profile.to_lower() or "direct-fire" in profile.to_lower() else 225.0)*WORLD_PER_SOURCE_FOOT
static func plan(start: Vector3,end: Vector3,launch_speed: float) -> Dictionary:
 var distance:=maxf(0.001*WORLD_PER_SOURCE_FOOT,Vector2(end.x-start.x,end.z-start.z).length())
 var dy:=end.y-start.y;var v2:=launch_speed*launch_speed
 var discriminant:=v2*v2-GRAVITY*(GRAVITY*distance*distance+2.0*dy*v2)
 if not is_finite(discriminant) or discriminant<0:return {}
 var slope: float=(GRAVITY*distance*distance+2.0*dy*v2)/(distance*(v2+sqrt(discriminant)))
 var angle:=atan(slope)
 var seconds:=distance/(launch_speed*cos(angle))
 return {"start":start,"end":end,"seconds":seconds,"angle":angle,"arc":GRAVITY*seconds*seconds/8.0}
static func point(flight: Dictionary,t: float) -> Vector3:
 return flight.start.lerp(flight.end,t)+Vector3.UP*(4.0*t*(1.0-t)*flight.arc)
static func tangent(flight: Dictionary,t: float) -> Vector3:
 return (flight.end-flight.start+Vector3.UP*(4.0*(1.0-2.0*t)*flight.arc)).normalized()
