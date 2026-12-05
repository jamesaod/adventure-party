extends SceneTree
func _initialize():
 var fixture=JSON.parse_string(FileAccess.get_file_as_string("res://generated/snow-deposit-source.json"));var n:int=fixture.n
 var k=preload("res://snow_kernel.gd").new();var stream:=PackedFloat32Array();stream.resize(n*n*4);var wear:=PackedByteArray();wear.resize(n*n*4);var shore:=PackedFloat32Array();shore.resize(n*n);shore.fill(1)
 k.configure({"size":n,"bounds":Vector4(0,0,n,n),"rect":Rect2(0,0,n,n),"stream":stream,"wear":wear,"shore":shore,"brushes":JSON.parse_string(FileAccess.get_file_as_string("res://generated/outdoor/snow-brushes.json"))})
 var bridge=preload("res://snow_v8_bridge.gd").new();assert(bridge.initialize(k))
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
 for i in n*n:assert(k.coats[i*4+3]==i%256,"Helper erased track compaction")
 k.v8_bridge=bridge
 var clear=k.execute({"commands":[{"type":"clear"}],"paused":true,"earned_snow":0})
 assert(clear.reset and k.coats.count(0)==n*n*4)
 bridge.deposit(k,1)
 assert(k.missing_counts[0]>0 and k.missing_counts[1]==n*n,"Clear revived old helper snow")
 bridge.close()
 print("SNOW_V8_PARITY_PASS 20000 source-exact deposits, all coat gates, retained compaction, clear synchronization")
 quit()
