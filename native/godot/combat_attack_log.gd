extends RefCounted
var rows:Array[String]=[]
var counts:Dictionary={}
var total:=0
var hits:=0
var header:=""
var path:=""
func setup(config:Dictionary)->void:
 var build=JSON.parse_string(FileAccess.get_file_as_string("res://snow_v8_build.json")) if FileAccess.file_exists("res://snow_v8_build.json") else {}
 header="ATTACK LOG | %s | %s\nMap: %s | Map seed: %s | Combat seed: %s\nRoster: %s\nReplay requires the same build, roster, map seed, combat seed and action order.\nPhysical attacks only; recorded on impact, not preparation.\n"%[build.get("revision","source"),Time.get_datetime_string_from_system(),config.get("map_id",""),config.get("seed",""),config.get("combat_seed",""),JSON.stringify(config.get("groups",[]))]
func record(actor:Dictionary,target:Dictionary,outcome:Dictionary,hp_before:int,round_number:int)->void:
 total+=1
 if outcome.hit:hits+=1
 var key="%s [%s / %s]"%[actor.combat.name,actor.id,actor.get("team","")]
 if not counts.has(key):counts[key]={"attacks":0,"hits":0,"expected":0.0}
 var c:Dictionary=counts[key];c.attacks+=1
 if outcome.hit:c.hits+=1
 var bonus:float=outcome.get("computedBonus",outcome.attackModifier)
 var chance:=0.0
 for die in range(1,21):
  if die==20 or (die!=1 and die+bonus>=outcome.targetNumber):chance+=0.05
 c.expected+=chance
 var row:="%d | round %d | %s -> %s [%s] | %s | d20=%d bonus=%+.1f total=%.1f target=%.1f | %s | damage=%d HP=%d->%d | expected=%.0f%% | %s"%[total,round_number,key,target.combat.name,target.id,"ranged" if outcome.get("ranged",false) else "melee",outcome.rawRoll,bonus,float(outcome.rawRoll)+bonus,outcome.targetNumber,"HIT" if outcome.hit else "MISS",outcome.damage,hp_before,target.hp,chance*100,JSON.stringify(outcome.get("audit",{}))]
 rows.append(row)
 if rows.size()>2000:rows.pop_front()
 if path.is_empty():
  DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://combat-logs"))
  path="user://combat-logs/attacks-%s-%d.txt"%[Time.get_datetime_string_from_system().replace(":","-"),Time.get_ticks_usec()]
  var first:=FileAccess.open(path,FileAccess.WRITE)
  if first:first.store_string(header);first.close()
 var file:=FileAccess.open(path,FileAccess.READ_WRITE)
 if file:file.seek_end();file.store_line(row);file.close()
func text()->String:
 var result:=header+"\nTOTAL: %d attacks | %d hits | %d misses | %.1f%% hit rate\n"%[total,hits,total-hits,100.0*hits/maxi(1,total)]
 for key in counts:
  var c:Dictionary=counts[key]
  result+="%s: %d attacks, %d hits, %d misses (%.1f%%); expected hits %.2f\n"%[key,c.attacks,c.hits,c.attacks-c.hits,100.0*c.hits/c.attacks,c.expected]
 if total>rows.size():result+="Showing latest 2000 attacks; full history is in the saved file.\n"
 result+="\n"+"\n".join(rows)
 if not path.is_empty():result+="\n\nSaved: "+ProjectSettings.globalize_path(path)
 return result
