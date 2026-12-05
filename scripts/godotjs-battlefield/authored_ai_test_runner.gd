extends Node
const Policy=preload("res://enemy_policy.gd")
class TestSession extends "res://combat_session.gd":
 var hidden:Dictionary={}
 func sees(_actor:Dictionary,target:Dictionary) -> bool:return not hidden.has(target.get("id",""))
var definitions:Dictionary={}
func _ready():call_deferred("run")
func check(ok:bool,message:String) -> bool:
 if not ok:push_error(message);get_tree().quit(1)
 return ok
func unit(id:String,definition:String,team:String,p:Vector2i) -> Dictionary:
 return {"id":id,"definition_id":definition,"team":team,"x":p.x,"y":p.y,"alive":true,"fled":false,"fleeing":false,"hp":10,"max_hp":10,"height":2.0,"move":9.0,"spent":0.0,"full_move":false,"ammo":20,"attacks_remaining":1,"shots_remaining":2,"facing":0,"effects":[],"combat":definitions[definition].combat.duplicate(true),"ai_memory":{}}
func session(units:Array):
 var s=TestSession.new();s.catalog=definitions;s.state={"units":units,"phase":"combat-test"};s.field={"radius":17,"blocked":[],"edges":[],"depths":{}};s.selected_id=units[0].id;s.turns.round_number=1
 return s
func run():
 var manifest=JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json"))
 for d in manifest.units:definitions[d.id]=d
 var fixture=JSON.parse_string(FileAccess.get_file_as_string("res://generated/authored-ai-fixtures.json"))
 for row in fixture.memory:
  if not check(Policy.memory_lifetime(int(row.intelligence))==int(row.lifetime),"Source memory lifetime mismatch"):return
 for row in fixture.archers:
  var elf:=unit("elf","wood-elf-archer","friendly",Vector2i.ZERO)
  elf.combat.ranged.increment=7;elf.combat.ranged.maximum=21
  var enemy:=unit("enemy","orc-warrior","hostile",Vector2i(row.target[0],row.target[1]))
  var s=session([elf,enemy])
  for p in row.get("blocked",[]):s.field.blocked.append("%d,%d"%[p[0],p[1]])
  if row.get("water",false):
   for y in range(-17,18):s.field.depths["-1,%d"%y]=0.6
  var route:=Policy.search(s,elf,[enemy],Callable(),9,true,func(p):return Policy.archer_score(s,elf,p,[enemy]))
  var expected:Array=[]
  for p in row.path:expected.append(Vector2i(p[0],p[1]))
  if not check(route==expected,"Source archer route mismatch "+row.name+": "+str(route)+" != "+str(expected)):return
  print("PASS original archer path ",row.name)
 for row in fixture.navigation:
  var mover:=unit("orc","orc-warrior","hostile",Vector2i.ZERO)
  var target:=unit("target","wood-elf-archer","friendly",Vector2i(row.target[0],row.target[1]))
  var units:Array=[mover,target];var enemies:Array=[target]
  if row.has("threat"):
   var threat:=unit("threat","orc-warrior","friendly",Vector2i(row.threat[0],row.threat[1]));units.append(threat);enemies.append(threat)
  var scenario=session(units)
  for p in row.blocked:scenario.field.blocked.append("%d,%d"%[p[0],p[1]])
  var destination:=Vector2i(target.x,target.y)
  var route:=Policy.search(scenario,mover,enemies,func(p):return Policy.Move.distance(p,destination)==1,INF,false,Callable(),func(p):return maxi(0,Policy.Move.distance(p,destination)-1))
  var expected:Array=[]
  for p in row.path:expected.append(Vector2i(p[0],p[1]))
  if not check(route==expected,"Source navigation mismatch "+row.name+str(route)+" != "+str(expected)):return
  print("PASS original navigation ",row.name)
 var elf:=unit("elf","wood-elf-archer","friendly",Vector2i.ZERO)
 var enemy:=unit("orc","orc-warrior","hostile",Vector2i(1,0))
 var s=session([elf,enemy])
 var decision:=Policy.choose(s)
 if not check(decision.kind=="weapon" and decision.item=="long-sword","Engaged elf must draw authored sword"):return
 if not check(s.switch_weapon(decision.item) and elf.ammo==20 and elf.attacks_remaining==1,"AI switch changed budgets"):return
 decision=Policy.choose(s)
 if not check(decision.kind=="attack" and decision.target==enemy.id,"Engaged elf must stand and fight"):return
 enemy.x=9
 if not check(Policy.choose(s).get("item")=="composite-longbow","Unengaged elf should recover bow"):return
 elf.ammo=0
 if not check(Policy.choose(s).get("item","")!="composite-longbow","Empty bow selected"):return
 # Last observed positions are retained, never replaced by hidden movement.
 Policy.known_targets(s,elf);s.hidden[enemy.id]=true;enemy.x=15
 var known:=Policy.known_targets(s,elf)
 if not check(known.size()==1 and known[0].p==Vector2i(9,0) and not known[0].visible,"Hidden position leaked into memory"):return
 s.turns.round_number=8
 if not check(Policy.known_targets(s,elf).is_empty(),"Expired memory pursued"):return
 # The browser's elf selector favors actual hit chance before HP/distance.
 s.hidden.clear();s.turns.round_number=1;elf.ammo=20;s.switch_weapon("composite-longbow")
 enemy.x=10;enemy.hp=1;enemy.combat.ac=-5
 var easy:=unit("easy","orc-warrior","hostile",Vector2i(11,0));easy.combat.ac=10;s.state.units.append(easy)
 if not check(Policy.ranged_target(s,elf,[enemy,easy]).id=="easy","Elf did not use original hit-chance preference"):return
 elf.combat.raceId="orc"
 if not check(Policy.ranged_target(s,elf,[enemy,easy]).id=="orc","Authored weakest-visible preference missing for ordinary ranged AI"):return
 # Fleeing costs another point at the boundary and cannot attack or guard.
 elf.x=17;elf.y=0;elf.spent=8;s.set_morale_fleeing(elf,true)
 if not check(not s.can_guard() and not s.can_attack(enemy),"Panicked unit can attack/guard"):return
 if not check(Policy.choose(s).kind=="escape" and s.escape_selected() and elf.fled and elf.spent==9,"Edge escape contract failed"):return
 s.set_morale_fleeing(elf,false)
 if not check(elf.effects.is_empty(),"Panic effect not cleared"):return
 elf.fled=false;elf.spent=9;s.selected_id=elf.id;s.state.phase="combat-test";s.set_morale_fleeing(elf,true)
 if not check(not s.escape_selected(),"Edge escape was free"):return
 # Supplied AI paths are checked and retained, including detours.
 elf.fleeing=false;elf.x=0;elf.y=0;elf.spent=0
 var path:Array=[Vector2i.ZERO,Vector2i(0,1),Vector2i(1,1),Vector2i(2,0)]
 var command:Dictionary=s.move_to(Vector2i(2,0),path)
 if not check(command.get("path",[])==path,"AI detour was replaced by shortest route"):return
 s.abort_movement(command.token)
 if not check(s.move_to(Vector2i(3,0),[Vector2i.ZERO,Vector2i(3,0)]).is_empty(),"Invalid AI route accepted"):return
 print("PASS authored targeting, memory, equipment, budgets, panic/escape and exact path execution")
 get_tree().quit()
