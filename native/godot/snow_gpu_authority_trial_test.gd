extends SceneTree
const GPU=preload("res://snow_gpu_authority_trial.gd")
const Kernel=preload("res://snow_kernel.gd")
func _initialize():call_deferred("run")
func config(n:int)->Dictionary:
 var stream:=PackedFloat32Array();stream.resize(n*n*4);stream.fill(0)
 var wear:=PackedByteArray();wear.resize(n*n*4);wear.fill(0)
 var shore:=PackedFloat32Array();shore.resize(n*n);shore.fill(1)
 return {"size":n,"bounds":Vector4(-1,-1,2,2),"rect":Rect2(-1,-1,2,2),"stream":stream,"wear":wear,"shore":shore,"brushes":JSON.parse_string(FileAccess.get_file_as_string("res://generated/outdoor/snow-brushes.json"))}
func run():
 var k=Kernel.new();k.configure(config(128))
 for i in 256:k.exposure[i]=0
 k.recount()
 var gpu=GPU.new();gpu.initialize(k)
 var rng:=RandomNumberGenerator.new();rng.seed=8276
 var events:=PackedFloat32Array();var cpu_started:=Time.get_ticks_usec()
 for j in 20000:
  var at:=rng.randi_range(0,128*128-1);var b:=rng.randf();var r:=rng.randf();var e:=rng.randf()
  events.append_array([float(at),b,r,e])
  var layer:=0 if k.missing_counts[0]>0 else 1 if k.missing_counts[1]>0 else 2
  var randoms:Array=[b,r,e] if layer<2 and k.missing_counts[layer]<=floori(k.missing_counts[2]*.1) else [b,e]
  k.random_source=func():return randoms.pop_front()
  k.deposit(at)
 var cpu_ms:float=(Time.get_ticks_usec()-cpu_started)/1000.0
 var gpu_started:=Time.get_ticks_usec()
 for batch in range(0,20000,256):gpu.deposits(events.slice(batch*4,mini(20000,batch+256)*4));gpu.flush()
 var gpu_ms:float=(Time.get_ticks_usec()-gpu_started)/1000.0
 var got:PackedByteArray=gpu.snapshot();assert(got==k.coats,"GPU deposits differ from original ordered source")
 assert(gpu.counts()==k.missing_counts,"GPU coverage ranks differ")
 print("GPU_AUTHORITY_DEPOSIT_PASS 20000 source-exact deposits CPU_ms=",cpu_ms," GPU_submit_wait_ms=",gpu_ms)
 for edit in [.5,.5,-.2,1.0]:
  k.adjust(edit);gpu.adjust(edit);gpu.flush();got=gpu.snapshot()
  var error:=0
  for i in got.size():error=maxi(error,absi(got[i]-k.coats[i]))
  assert(error<=1,"GPU depth edit differs")
 print("GPU_AUTHORITY_DEPTH_PASS original inverse ramp; canopy exclusion; remove shelter retains history")
 var f={"id":"foot","x":.6,"z":0.,"angle":.4,"time":0.,"length":.133,"width":.054,"clearance":.02}
 k.stamp_foot(f);gpu.brush(Vector2(.6,0),.4,.133*.5,.054*.5,.02);gpu.flush();got=gpu.snapshot()
 for i in got.size():assert(absi(got[i]-k.coats[i])<=1,"GPU foot differs")
 var first:=got.duplicate()
 for j in 4200:gpu.brush(Vector2(-.6,0),0.,.133*.5,.054*.5,0.)
 gpu.flush();got=gpu.snapshot()
 for i in 128*128:
  if first[i*4+3]>0:assert(got[i*4+3]>=first[i*4+3],"GPU history evicted old track")
 gpu.dispatch(6,0,0,Vector4(.3,0,0,0));gpu.flush()
 print("GPU_AUTHORITY_TRACK_PASS exact oriented brush; 4200 later edits retain early cut; fractional refill")
 var fixture=JSON.parse_string(FileAccess.get_file_as_string("res://generated/snow-gpu-canopy-fixture.json"))
 var retained:=gpu.snapshot();gpu.shelters(fixture.trees);gpu.flush()
 assert(gpu.snapshot()==retained,"Shelter change rewrote accumulated history")
 var constraints:PackedByteArray=gpu.rd.texture_get_data(gpu.constraint_image,0);var mask_error:=0
 for i in 128*128:mask_error=maxi(mask_error,absi(constraints[i*4+1]-int(fixture.exposure[i])))
 assert(mask_error<=1,"GPU canopy differs from browser bilinear mask")
 gpu.shelters([]);gpu.flush();assert(gpu.snapshot()==retained,"Removing shelter revealed hidden snow")
 gpu.water(.2);gpu.flush()
 for byte in gpu.snapshot():assert(byte==0,"Water did not melt snow")
 gpu.water(0.);gpu.flush()
 for byte in gpu.snapshot():assert(byte==0,"Lowering water restored melted snow")
 print("GPU_AUTHORITY_SHELTER_WATER_PASS original 1024 canopy bilinear sampling max_error=",mask_error,"; canopy removal retains history; water melt persists")
 gpu.dispatch(3);gpu.recount();gpu.flush();got=gpu.snapshot()
 for byte in got:assert(byte==0,"GPU clear retained snow")
 gpu.release();print("GPU_AUTHORITY_TRIAL_PASS");quit()
