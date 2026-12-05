extends RefCounted
## Worker-thread-only local V8 experiment. No sockets, no remote service.
var process:Dictionary={}
var failed:=false
var last_error:=""
var revision:int=-1
var prefix:String
var last_stats:Dictionary={}
func read_exact(pipe:FileAccess,count:int)->PackedByteArray:
 var result:=PackedByteArray()
 while result.size()<count:
  var part:=pipe.get_buffer(count-result.size())
  if part.is_empty():break
  result.append_array(part)
 return result
func request(message:Dictionary)->Dictionary:
 var pipe:FileAccess=process.stdio
 var bytes:=JSON.stringify(message).to_utf8_buffer()
 pipe.store_32(bytes.size());pipe.store_buffer(bytes)
 var header:=read_exact(pipe,8)
 if header.size()!=8:return {"error":"Snow helper closed its pipe"}
 var payload:=read_exact(pipe,header.decode_u32(0))
 if payload.size()!=int(header.decode_u32(0)):return {"error":"Truncated snow helper metadata"}
 var meta=JSON.parse_string(payload.get_string_from_utf8())
 if not meta is Dictionary:return {"error":"Invalid snow helper metadata"}
 var length:int=header.decode_u32(4)
 meta.bytes=read_exact(pipe,length)
 meta.patch=PackedInt32Array() if meta.get("full",false) else meta.bytes.to_int32_array()
 return meta
func initialize(k)->bool:
 if failed:return false
 if process.is_empty():
  var node:=OS.get_environment("ADVENTURE_SNOW_NODE")
  if node.is_empty() and not OS.has_feature("editor"):node=OS.get_executable_path().get_base_dir().path_join("fallback/node.exe")
  if node.is_empty():fail("Set ADVENTURE_SNOW_NODE for the local V8 test");return false
  process=OS.execute_with_pipe(node,[("C:/Users/james/Documents/Codex/2026-10-26/continue-development-of-adventure-party-using/work/repo/scripts/snow-v8-helper.mjs" if OS.has_feature("editor") else OS.get_executable_path().get_base_dir().path_join("fallback/snow-v8-helper.mjs"))],true)
  if process.is_empty():fail("Could not start snow V8 helper");return false
  prefix=OS.get_user_data_dir()+"/snow-v8-"+str(process.pid)+"-"
 for field in ["coats","eligible","limits","exposure"]:
  var file:=FileAccess.open(prefix+field+".bin",FileAccess.WRITE);file.store_buffer(k.get(field));file.close()
 var answer:=request({"type":"init","prefix":prefix,"size":k.size})
 for field in ["coats","eligible","limits","exposure"]:DirAccess.remove_absolute(prefix+field+".bin")
 if answer.has("error"):fail(answer.error);return false
 revision=k.helper_revision
 return true
func deposit(k,count:int)->PackedInt32Array:
 if failed:return PackedInt32Array()
 if revision!=k.helper_revision:
  if not initialize(k):return PackedInt32Array()
 var take:=mini(count,k.pending_landings.size())
 var landings:Array=[]
 for j in take:landings.append(k.pending_landings[k.pending_landings.size()-take+j])
 var answer:=request({"type":"deposit","count":count,"landings":landings})
 if answer.has("error"):fail(answer.error);return PackedInt32Array()
 k.pending_landings.resize(k.pending_landings.size()-take)
 var patch:PackedInt32Array=answer.patch
 var start:=Time.get_ticks_usec()
 for j in range(0,patch.size(),2):
  var at:int=patch[j]*4
  # Native alpha is the retained foot/corpse cut, not browser extra-height.
  var value:int=patch[j+1]|(int(k.coats[at+3])<<24)
  k.coats.encode_u32(at,value)
  patch[j+1]=value if value<=0x7fffffff else value-0x100000000
 k.missing_counts[0]=int(answer.missing[0]);k.missing_counts[1]=int(answer.missing[1]);k.coat_progress=answer.progress
 last_stats={"v8_ms":answer.total_ms,"mirror_ms":(Time.get_ticks_usec()-start)/1000.0}
 return patch
func close()->void:
 if process.is_empty():return
 var pipe:FileAccess=process.stdio
 if OS.is_process_running(process.pid):
  var bytes:=JSON.stringify({"type":"quit"}).to_utf8_buffer();pipe.store_32(bytes.size());pipe.store_buffer(bytes)
 pipe.close()
 process.stderr.close()
 process={}

func fail(message:String)->void:
 failed=true;last_error=message;last_stats={"helper_error":message};push_error(message)

func adjust_depth(k,layers:Array)->bool:
 if failed:return false
 if revision!=k.helper_revision:
  if not initialize(k):return false
 var file:=FileAccess.open(prefix+"adjust.bin",FileAccess.WRITE);file.store_buffer(k.coats);file.close()
 var result:=request({"type":"depth","layers":layers,"coats":prefix+"adjust.bin"})
 DirAccess.remove_absolute(prefix+"adjust.bin")
 if result.has("error"):fail(result.error);return false
 k.coats=result.bytes;k.missing_counts[0]=int(result.missing[0]);k.missing_counts[1]=int(result.missing[1]);k.coat_progress=result.progress
 return true
