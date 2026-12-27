extends Node
## Encounter-owned playback. Combat events/actor clocks own timing; no independent timers.
const LIMIT=12
var manifest:Dictionary
var streams:Dictionary={}
var voices:Array=[]
var scheduled:Array=[]
var last:Dictionary={}
var seen:Dictionary={}
var events:Array=[]
var played:Array=[]
var enabled:=true
var rng:=RandomNumberGenerator.new()
func _ready() -> void:
 manifest=JSON.parse_string(FileAccess.get_file_as_string("res://generated/audio/manifest.json"))
 for key in manifest.clips:streams[key]=load("res://generated/audio/"+manifest.clips[key].file)
 rng.seed=8276
func set_enabled(value:bool) -> void:
 enabled=value
 if not value:stop_all()
func stop_all() -> void:
 scheduled.clear()
 for record in voices:
  record.player.stop();record.player.queue_free()
 voices.clear()
func stop_role(id:String,role:String) -> void:
 for record in voices.duplicate():
  if record.id==id and record.role==role:
   record.player.stop();record.player.queue_free();voices.erase(record)
func play(key:String,id:String,role:String="",duration:float=INF) -> void:
 if not enabled or voices.size()>=LIMIT or not streams.has(key):return
 if key.begins_with("step-") and voices.filter(func(v):return v.key.begins_with("step-")).size()>=8:return
 var player:=AudioStreamPlayer.new();player.stream=streams[key]
 player.volume_db=linear_to_db(float(manifest.clips[key].gain)*0.65);add_child(player)
 var record:Dictionary={"player":player,"key":key,"id":id,"role":role,"until":Time.get_ticks_msec()/1000.0+duration}
 voices.append(record)
 player.finished.connect(func():
  voices.erase(record);player.queue_free(),CONNECT_ONE_SHOT)
 player.play()
 played.append({"key":key,"id":id,"time":Time.get_ticks_usec()})
 if played.size()>128:played.pop_front()
func pool(key:String,id:String) -> void:
 var choices:Array=manifest.pools.get(key,[]).duplicate()
 if choices.size()>1:choices.erase(last.get(key,""))
 if choices.is_empty():return
 var selected:String=choices[rng.randi_range(0,choices.size()-1)]
 last[key]=selected;play(selected,id,"step")
func event(kind:String,id:String,data:Dictionary={}) -> bool:
 var key:=id+":"+kind
 if seen.has(key):return false
 seen[key]=true
 if seen.size()>512:seen.erase(seen.keys()[0])
 events.append({"kind":kind,"id":id,"time":Time.get_ticks_usec(),"data":data.duplicate()})
 if events.size()>256:events.pop_front()
 if not enabled:return true
 var profile:Dictionary=manifest.unitProfiles.get(data.get("definition_id",""),{}).get("actions",{})
 match kind:
  "windup":
   if data.get("ranged",false):
    var actor=data.actor.get_ref()
    if actor==null:return true
    var length:=minf(1.7,maxf(0.0,float(data.windup)-float(data.get("draw_delay",0))))
    if length>0:scheduled.append({"actor":data.actor,"clock":maxf(0,float(data.windup)-length-0.3),"kind":"draw","id":id,"duration":length})
  "release":
   scheduled=scheduled.filter(func(s):return s.id!=id)
   stop_role(id,"draw");play("bow-release",id)
   scheduled.append({"at":Time.get_ticks_msec()/1000.0+0.025,"kind":"flight","id":id})
  "impact":
   scheduled=scheduled.filter(func(s):return s.id!=id)
   stop_role(id,"draw")
   var outcome:Dictionary=data.get("outcome",{})
   if outcome.is_empty():return true
   if data.get("ranged",false):play("bow-shield" if data.get("shield_embedded",false) else "bow-hit" if outcome.get("hit",false) else "bow-miss",id)
   else:play(str(profile.get("meleeHit","melee-hit")) if outcome.get("hit",false) else str(profile.get("meleeMiss","melee-miss")),id)
   if not data.get("ranged",false):roll_cue(int(outcome.get("rawRoll",0)),id)
   if outcome.get("hit",false) and not outcome.get("killed",false):play(str(profile.get("agony","agony")),id)
  "roll":roll_cue(int(data.rawRoll),id)
  "death":play(str(profile.get("death","death")),id)
  "footstep":pool("step-"+str(data.surface),id)
  "cancel","complete":
   scheduled=scheduled.filter(func(s):return s.id!=id)
   stop_role(id,"draw")
 return true
func _process(_delta:float) -> void:
 var now:=Time.get_ticks_msec()/1000.0
 for record in voices.duplicate():
  if now>=record.until:
   record.player.stop();record.player.queue_free();voices.erase(record)
 for cue in scheduled.duplicate():
  if cue.kind=="flight":
   if now>=cue.at:play("bow-flight",cue.id,"flight");scheduled.erase(cue)
  else:
   var actor=cue.actor.get_ref()
   if actor==null or actor.action!="bow":scheduled.erase(cue);continue
   if actor.clock>=cue.clock:
    play("bow-draw",cue.id,"draw",cue.duration);scheduled.erase(cue)
func _exit_tree() -> void:stop_all()

func roll_cue(roll:int,id:String) -> void:
 if roll==1:play("critical-miss",id)
 elif roll==20:play("critical-hit",id)
static func footstep_surface(kind:String="grass",wear:float=0.0,wetness:float=0.0,water:float=0.0,indoor:bool=false,snow:bool=false) -> String:
 if indoor or snow or kind not in ["grass","dirt"]:return ""
 if water>0.002:return "water"
 if kind=="dirt" or wear>=0.5:return "mud" if wetness>=0.6 else "dirt"
 return "grass"
