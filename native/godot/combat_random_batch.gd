extends SceneTree
const Config=preload("res://encounter_config.gd")
const Session=preload("res://combat_session.gd")
const Policy=preload("res://enemy_policy.gd")
class Ledger extends "res://combat_attack_log.gd":
 var report:Dictionary
 func record(actor:Dictionary,target:Dictionary,outcome:Dictionary,hp_before:int,_round:int)->void:
  total+=1
  var die:int=outcome.rawRoll
  report.histogram[die-1]+=1
  var bonus:float=outcome.computedBonus
  var expected_hit:bool=die==20 or (die!=1 and die+bonus>=float(outcome.targetNumber))
  assert(expected_hit==outcome.hit)
  assert(target.hp==maxi(0,hp_before-int(outcome.damage)))
  var chance:=0.0
  for d in range(1,21):
   if d==20 or (d!=1 and d+bonus>=float(outcome.targetNumber)):chance+=0.05
  var key:String=actor.team+("_ranged" if outcome.ranged else "_melee")
  if not report.groups.has(key):report.groups[key]={"attacks":0,"hits":0,"expected":0.0,"variance":0.0}
  var group:Dictionary=report.groups[key]
  group.attacks+=1;group.hits+=int(outcome.hit);group.expected+=chance;group.variance+=chance*(1-chance)
func _initialize():call_deferred("run")
func run():
 var catalog:Dictionary={}
 var manifest=JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json"))
 for unit in manifest.units:catalog[unit.id]=unit
 var report:Dictionary={"groups":{},"histogram":[],"completed":0,"capped":[],"first_teams":{},"seeds":[],"wins":{}}
 report.histogram.resize(20);report.histogram.fill(0)
 var started:=Time.get_ticks_msec()
 for seed_value in 2000:
  var config=Config.defaults("validation-field");config.seed=8276;config.combat_seed=seed_value
  config.groups=[{"unit_id":"wood-elf-archer","team":"friendly","count":6},{"unit_id":"orc-warrior","team":"hostile","count":18}]
  var session=Session.new();var ok:bool=session.setup(Config.create_session(config,catalog),catalog);assert(ok)
  session.field={"id":"outdoor-field","blocked":[],"edges":[]}
  var ledger=Ledger.new();ledger.report=report;session.attack_log=ledger
  var first:String=session.selected().team;report.first_teams[first]=report.first_teams.get(first,0)+1
  for step in 2500:
   if session.state.phase=="finished" or session.state.phase=="no-active-units":break
   # Scripted engagement isolates RNG/result consumption from expensive AI pathfinding.
   var actor:Dictionary=session.selected()
   var enemies:Array=session.state.units.filter(func(u):return u.alive and u.team!=actor.team)
   if enemies.is_empty():break
   var target:Dictionary=enemies[0]
   var decision:Dictionary={"kind":"end"}
   if actor.combat.get("ranged")!=null and actor.ammo<=0:
    decision={"kind":"weapon","item":"long-sword"}
   else:
    actor.x=0;actor.y=0
    target.x=([4,9,15][step%3] if actor.combat.get("ranged")!=null else 1);target.y=0
    target.facing=step%6
    if session.can_attack(target):decision={"kind":"attack","target":target.id}
   match decision.kind:
    "attack":
     var command:Dictionary=session.begin_attack(decision.target);assert(not command.is_empty())
     var before:int=ledger.total
     var prepared:Dictionary=session.prepare_attack_result(command.token);assert(not prepared.is_empty())
     var rng_state:int=session.random.state
     var repeat:Dictionary=session.prepare_attack_result(command.token);assert(repeat==prepared and session.random.state==rng_state and ledger.total==before)
     var outcome:Dictionary=session.resolve_attack(command.token);assert(outcome.hit==prepared.hit and session.random.state==rng_state and ledger.total==before+1)
     var duplicate:Dictionary=session.resolve_attack(command.token);assert(duplicate.is_empty() and ledger.total==before+1 and session.random.state==rng_state)
     var finished:bool=session.finish_attack(command.token);assert(finished)
    "weapon":
     var switched:bool=session.switch_weapon(decision.item);assert(switched)
    "escape":
     var escaped:bool=session.escape_selected();assert(escaped)
    "move":
     var command:Dictionary=session.move_to(decision.cell,decision.get("path",[]));assert(not command.is_empty())
     for i in range(1,command.path.size()):
      var began:Dictionary=session.begin_movement_step(command.token,i);assert(not began.is_empty())
      var committed:bool=session.commit_movement_step(command.token,i);assert(committed)
     var finished:bool=session.finish_movement(command.token);assert(finished)
    _:
     var ended:bool=session.end_turn();assert(ended)
  if session.state.phase in ["finished","no-active-units"]:report.completed+=1
  else:report.capped.append(seed_value)
  var alive_teams:Dictionary={}
  for unit in session.state.units:
   if unit.alive and not unit.get("fled",false):alive_teams[unit.team]=true
  var winner:String=str(alive_teams.keys());report.wins[winner]=report.wins.get(winner,0)+1
  report.seeds.append({"seed":seed_value,"attacks":ledger.total,"rounds":session.turns.round_number})
  if seed_value%200==199:print("BATCH_PROGRESS ",seed_value+1," encounters; seconds=",(Time.get_ticks_msec()-started)/1000.0)
  await process_frame
 # Independent raw generator audit includes fresh seeds and exact replay.
 var raw_hist:Array=[];raw_hist.resize(20);raw_hist.fill(0)
 var prefixes:Dictionary={};var duplicate_prefixes:=0
 var fresh_seeds:Dictionary={}
 for i in 1000:
  var seed_value:int=Config.fresh_combat_seed();fresh_seeds[seed_value]=true
  var a=Session.new();var b=Session.new();a.random.seed=seed_value;b.random.seed=seed_value
  var prefix:Array=[]
  for j in 1000:
   var value:int=a.roll_sided(20);var replay:int=b.roll_sided(20);assert(value==replay)
   raw_hist[value-1]+=1
   if j<12:prefix.append(value)
  var key:=str(prefix)
  if prefixes.has(key):duplicate_prefixes+=1
  prefixes[key]=true
 report.raw_histogram=raw_hist;report.raw_seeds=fresh_seeds.size();report.duplicate_prefixes=duplicate_prefixes
 report.elapsed_seconds=(Time.get_ticks_msec()-started)/1000.0
 var output:=FileAccess.open("res://combat-random-batch-results.json",FileAccess.WRITE);output.store_string(JSON.stringify(report,"  "));output.close()
 print("COMBAT_RANDOM_BATCH_PASS ",JSON.stringify(report.groups)," completed=",report.completed," capped=",report.capped," duplicate_prefixes=",duplicate_prefixes)
 quit()
