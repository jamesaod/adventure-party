extends SceneTree
func _initialize():call_deferred("run")
func run():
 var bridge=load('res://snow_v8_bridge.gd').new() if OS.get_environment('ADVENTURE_SNOW_EXTERNAL_TEST')=='1' else root.get_node('SnowJS').call('get_bridge')
 var thread:=Thread.new();thread.start(check.bind(bridge))
 while thread.is_alive():await process_frame
 var passed=thread.wait_to_finish()
 bridge.close()
 var host=root.get_node('SnowJS')
 var until:=Time.get_ticks_msec()+10000
 while int(host.call('active_sessions'))>0 and Time.get_ticks_msec()<until:await process_frame
 if int(host.call('active_sessions'))!=0:push_error('Parity worker did not drain');quit(1);return
 quit(0 if passed else 1)
func check(bridge):
 var fixture=JSON.parse_string(FileAccess.get_file_as_string("res://generated/snow-deposit-source.json"));var n:int=fixture.n
 var k=preload("res://snow_kernel.gd").new();var stream:=PackedFloat32Array();stream.resize(n*n*4);var wear:=PackedByteArray();wear.resize(n*n*4);var shore:=PackedFloat32Array();shore.resize(n*n);shore.fill(1)
 k.configure({"size":n,"bounds":Vector4(0,0,n,n),"rect":Rect2(0,0,n,n),"stream":stream,"wear":wear,"shore":shore,"brushes":JSON.parse_string(FileAccess.get_file_as_string("res://generated/outdoor/snow-brushes.json"))})
 assert(bridge.initialize(k))
 var reconstructed:=PackedByteArray();reconstructed.resize(n*n*4)
 var completed:=0
 for frame in fixture.frames:
  var indices:Array=[]
  while completed<int(frame.deposits):indices.append(completed%(n*n));completed+=1
  var answer:Dictionary=bridge.request({"type":"deposit","count":indices.size(),"indices":indices})
  assert(not answer.has("error"))
  var patch:PackedInt32Array=answer.patch
  for j in range(0,patch.size(),2):reconstructed.encode_u32(patch[j]*4,patch[j+1]&0xffffffff)
  for i in n*n:
   for c in 3:assert(reconstructed[i*4+c]==int(frame.bytes[i*3+c]),"Original module differs at %s/%s"%[i,c])
  assert(answer.missing==frame.missing)
 # A is native compaction; deposition must retain every alpha byte.
 k.coats=reconstructed.duplicate();k.recount()
 for i in n*n:k.coats[i*4+3]=i%256
 bridge.deposit(k,2000)
 bridge.deposit(k,65536)
 for i in n*n:assert(k.coats[i*4+3]==i%256,"Helper erased track compaction")
 k.v8_bridge=bridge
 var clear=k.execute({"commands":[{"type":"clear"}],"paused":true,"earned_snow":0})
 assert(clear.reset and k.coats.count(0)==n*n*4)
 bridge.deposit(k,1)
 assert(k.missing_counts[0]>0 and k.missing_counts[1]==n*n,"Clear revived old helper snow")
 # Shelter is enforced in stored coats, including brush edges and manual depth.
 k.execute({"commands":[{"type":"clear"}],"paused":true})
 k.exposure.fill(255)
 for y in n:
  for x in n/2:k.exposure[y*n+x]=0
 k.recount()
 bridge.deposit(k,20000)
 for y in n:
  for x in n/2:
   for c in 3:assert(k.coats[(y*n+x)*4+c]==0,"Snowfall deposited beneath shelter")
 k.adjust(2)
 for y in n:
  for x in n/2:
   for c in 3:assert(k.coats[(y*n+x)*4+c]==0,"Manual addition bypassed shelter")
 var retained:PackedByteArray=k.coats.duplicate()
 k.exposure.fill(255);k.recount()
 assert(k.coats==retained,"Canopy removal changed stored coats")
 k.adjust(0.5)
 assert(k.coats[0]>0,"Newly exposed ground rejected later snow")
 k.exposure.fill(0);k.recount()
 k.adjust(-3)
 for i in n*n:
  for c in 3:assert(k.coats[i*4+c]==0,"Shelter blocked removal/melt")
 bridge.close()
 print("SNOW_GODOTJS_PARITY_PASS 20000 source-exact deposits, all coat gates, retained compaction, clear synchronization")
 return true
