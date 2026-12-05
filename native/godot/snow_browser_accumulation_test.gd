extends SceneTree
var rng_state:int=8276
func random_unit()->float:
 rng_state=(rng_state*1664525+1013904223)&0xffffffff
 return float(rng_state)/4294967296.0
func _initialize():
 var fixture=JSON.parse_string(FileAccess.get_file_as_string("res://generated/snow-deposit-source.json"));var n:int=fixture.n
 var k=preload("res://snow_kernel.gd").new();var stream:=PackedFloat32Array();stream.resize(n*n*4);var wear:=PackedByteArray();wear.resize(n*n*4);var shore:=PackedFloat32Array();shore.resize(n*n);shore.fill(1)
 k.configure({"size":n,"bounds":Vector4(0,0,n,n),"rect":Rect2(0,0,n,n),"stream":stream,"wear":wear,"shore":shore,"brushes":JSON.parse_string(FileAccess.get_file_as_string("res://generated/outdoor/snow-brushes.json"))});k.random_source=random_unit
 var reconstructed:=PackedByteArray();reconstructed.resize(n*n*4);reconstructed.fill(0)
 var completed:=0
 for frame in fixture.frames:
  while completed<int(frame.deposits):k.deposit(completed%(n*n));completed+=1
  for i in n*n:
   for c in 3:assert(k.coats[i*4+c]==int(frame.bytes[i*3+c]),"Browser deposit mismatch at %s/%s after %s"%[i,c,completed])
  for layer in 2:
   assert(k.missing_counts[layer]==int(frame.missing[layer]))
   var found:Array=[]
   for i in n*n:
    if k.coats[i*4+layer]<87:found.append(i)
   for rank in found.size():assert(k.pick_rank(layer,rank)==found[rank],"Fenwick rank differs")
  var patch=k.take_patch();assert(patch.size()<=n*n*2)
  for j in range(0,patch.size(),2):reconstructed.encode_u32(patch[j]*4,patch[j+1]&0xffffffff)
  assert(reconstructed==k.coats,"Sparse delta omitted a changed texel")
 # Worker delay must retain all earned mass and drain bounded batches, without extra snowfall.
 k.grain_credit=k.MAX_BATCH*2+17
 var out=k.execute({"earned_snow":0,"show_flakes":false,"dt":0})
 assert(is_equal_approx(out.pending_grains,k.MAX_BATCH+17))
 out=k.execute({"earned_snow":0,"show_flakes":false,"dt":0});assert(out.pending_grains==17)
 out=k.execute({"earned_snow":0,"show_flakes":false,"dt":0});assert(out.pending_grains==0)
 # Equal elapsed snowfall split across jobs must produce identical accumulation.
 k.execute({"commands":[{"type":"clear"}],"paused":true});k.random_source=Callable();k.rng.seed=8276
 k.execute({"dt":1.0,"intensity":1.0,"show_flakes":false})
 var once:PackedByteArray=k.coats.duplicate();var pending:float=k.grain_credit
 k.execute({"commands":[{"type":"clear"}],"paused":true});k.rng.seed=8276
 for i in 8:k.execute({"dt":0.125,"intensity":1.0,"show_flakes":false})
 assert(k.coats==once and absf(k.grain_credit-pending)<0.000001,"Worker scheduling changed snowfall mass")
 k.execute({"earned_snow":0.1,"paused":true});assert(k.grain_credit<1,"Pause discarded previously earned snowfall")
 print("SNOW_BROWSER_ACCUMULATION_PASS 20000 identical deposits; all three coats; every missing rank; retained backlog")
 quit()
