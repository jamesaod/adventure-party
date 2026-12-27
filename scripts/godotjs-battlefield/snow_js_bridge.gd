extends RefCounted
# Native snow thread waits here; the main thread only dispatches messages.
var mutex:=Mutex.new()
var ready:=Semaphore.new()
var queued:Dictionary={}
var answer:Dictionary={}
var waiting:=false
var closed:=false
var failed:=false
var last_error:=""
var revision:int=-1
var last_stats:Dictionary={}
func request(message:Dictionary)->Dictionary:
 mutex.lock()
 if closed:mutex.unlock();return {"error":"GodotJS snow session closed"}
 assert(not waiting)
 waiting=true;queued=message;mutex.unlock()
 ready.wait()
 mutex.lock();var result:=answer;answer={};mutex.unlock()
 return result
func poll_request()->Dictionary:
 mutex.lock();var message:=queued;queued={};mutex.unlock();return message
func is_closed()->bool:
 mutex.lock();var value:=closed;mutex.unlock();return value
func complete(meta:String,bytes:PackedByteArray)->void:
 mutex.lock()
 if waiting and not closed:
  answer=JSON.parse_string(meta)
  if answer.has("mirror_bytes"):
   var split:=int(answer.mirror_bytes)
   answer.bytes=bytes.slice(0,split);answer.patch=bytes.slice(split).to_int32_array()
  else:
   answer.bytes=bytes;answer.patch=PackedInt32Array() if (answer.get("prepared",false) or answer.get("canopy",false) or answer.get("full",false)) else bytes.to_int32_array()
  waiting=false;ready.post()
 mutex.unlock()
func initialize(k)->bool:
 if failed:return false
 var result:=request({"type":"init","size":k.size,"coats":k.coats,"eligible":k.eligible,"limits":k.limits,"exposure":k.exposure})
 if result.has("error"):fail(result.error);return false
 revision=k.helper_revision;return true
func deposit(k,count:int)->PackedInt32Array:
 if failed:return PackedInt32Array()
 if revision!=k.helper_revision:
  if not initialize(k):return PackedInt32Array()
 var take:=mini(count,k.pending_landings.size())
 var landings:Array=[]
 for j in take:landings.append(k.pending_landings[k.pending_landings.size()-take+j])
 var message:Dictionary={"type":"deposit","count":count,"landings":landings}
 if count>=65536:message.coats=k.coats
 var answer:=request(message)
 if answer.has("error"):fail(answer.error);return PackedInt32Array()
 k.pending_landings.resize(k.pending_landings.size()-take)
 var patch:PackedInt32Array=answer.patch
 var start:=Time.get_ticks_usec()
 if answer.has("mirror_bytes"):
  k.coats=answer.bytes
 else:
  for j in range(0,patch.size(),2):
   var at:int=patch[j]*4
   # Native alpha is retained compaction, not browser extra height.
   var value:int=patch[j+1]|(int(k.coats[at+3])<<24)
   k.coats.encode_u32(at,value)
   patch[j+1]=value if value<=0x7fffffff else value-0x100000000
 k.missing_counts[0]=int(answer.missing[0]);k.missing_counts[1]=int(answer.missing[1]);k.coat_progress=answer.progress
 last_stats.merge({"v8_ms":answer.total_ms,"mirror_ms":(Time.get_ticks_usec()-start)/1000.0,"bulk_mirror_bytes":answer.get("mirror_bytes",0)},true)
 return patch
func close()->void:
 mutex.lock();closed=true;queued={}
 if waiting:answer={"error":"GodotJS snow session cancelled"};waiting=false;ready.post()
 mutex.unlock()
func fail(message:String)->void:
 failed=true;last_error=message
 if is_closed():last_stats={"cancelled":true};return
 last_stats={"helper_error":message};push_error(message)

func prepare_field(k,config:Dictionary)->bool:
 var b:Vector4=config.bounds;var r:Rect2=config.rect
 var description={"size":config.size,"bounds":[b.x,b.y,b.z,b.w],"rect":[r.position.x,r.position.y,r.size.x,r.size.y],"trees":config.get("trees",[])}
 if config.has("deck"):
  description.deck=[]
  for station in config.deck:description.deck.append([station.x,station.y])
  description.deck_width=config.deck_width
 var result:=request({"type":"prepare","config":JSON.stringify(description,"",true,true),"stream":config.stream.to_byte_array(),"wear":config.wear,"shore":config.shore.to_byte_array(),"ramp":k.ramp,"blend":k.blend_table.to_byte_array()})
 if result.has("error"):
  fail(result.error)
  if k.cancel_token!=null:k.cancel_token.cancel()
  return false
 var bytes:PackedByteArray=result.bytes
 k.rows.clear();k.rows.append(PackedInt32Array());k.rows.append(PackedInt32Array())
 for name:String in result.layout:
  var span:Array=result.layout[name];var data:=bytes.slice(int(span[0]),int(span[0]+span[1]))
  if name in ["depths","heights"]:k.set(name,data.to_float32_array())
  elif name=="eligible_spans":k.set(name,data.to_int32_array())
  elif name.begins_with("missing"):k.missing[int(name[-1])]=data.to_int32_array()
  elif name.begins_with("rows"):k.rows[int(name[-1])]=data.to_int32_array()
  else:k.set(name,data)
 k.stride=int(result.stride);k.missing_counts=PackedInt32Array([int(result.missing[0]),int(result.missing[1]),int(result.total)])
 k.coat_progress=result.progress;k.water_level=0.0;k.shelter_key=JSON.stringify(config.get("trees",[]))
 k.js_constraints_ready=true;k.helper_revision+=1;revision=k.helper_revision;last_stats={"initialization_ms":result.total_ms,"terrain_ms":result.terrain_ms,"shelter_ms":result.shelter_ms}
 return true



func canopy_field(k,trees:Array)->PackedByteArray:
 var b:Vector4=k.bounds
 var result:=request({"type":"canopy","config":JSON.stringify({"size":k.size,"bounds":[b.x,b.y,b.z,b.w],"trees":trees},"",true,true)})
 if result.has("error"):
  fail(result.error)
  if k.cancel_token!=null:k.cancel_token.cancel()
  return PackedByteArray()
 return result.bytes

func adjust_depth(k,layers:Array)->bool:
 if failed:return false
 if revision!=k.helper_revision:
  if not initialize(k):return false
 var start:=Time.get_ticks_usec()
 var result:=request({"type":"depth","layers":layers,"coats":k.coats})
 if result.has("error"):fail(result.error);return false
 last_stats.merge({"depth_roundtrip_ms":(Time.get_ticks_usec()-start)/1000.0,"depth_encode_ms":result.get("depth_encode_ms",0)},true)
 k.coats=result.bytes
 k.missing_counts[0]=int(result.missing[0]);k.missing_counts[1]=int(result.missing[1]);k.coat_progress=result.progress
 return true
