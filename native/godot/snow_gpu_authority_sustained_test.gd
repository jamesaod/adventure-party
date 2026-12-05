extends SceneTree
const GPU=preload("res://snow_gpu_authority_trial.gd")
func _initialize():call_deferred("run")
func run():
 var fixture=load("res://snow_gpu_authority_trial_test.gd").new()
 var k=preload("res://snow_kernel.gd").new();k.configure(fixture.config(32));fixture.free()
 var cfg={"size":4096,"bounds":Vector4(-64,-64,128,128),"blend_table":k.blend_table,"ramp":k.ramp,"brushes":k.brushes}
 var packed:=PackedInt64Array();packed.resize(4096*4096);packed.fill(0x00ff03ff00ffffff)
 var gpu=GPU.new();gpu.initialize(cfg,packed.to_byte_array().to_int32_array());packed.clear()
 var rng:=RandomNumberGenerator.new();rng.seed=8276
 var sets:Array=[]
 for batch in 128:
  var inputs:=PackedFloat32Array()
  for j in 2048:inputs.append_array([float(rng.randi_range(0,4096*4096-1)),rng.randf(),rng.randf(),rng.randf()])
  sets.append(inputs)
 var start:=Time.get_ticks_usec();var previous:=start;var completed:=0;var queued:=0.;var times:Array=[];var controls:Array=[];var edits:=0;var report:=0
 var demand:=4096.*4096./2.3*4./60.
 while (Time.get_ticks_usec()-start)/1000000.<60.:
  var now:=Time.get_ticks_usec();var seconds:float=(now-start)/1000000.;queued+=(now-previous)/1000000.*demand;previous=now
  if queued>=2048:
   var begin:=Time.get_ticks_usec();gpu.deposits(sets[(completed/2048)%sets.size()]);gpu.flush()
   times.append((Time.get_ticks_usec()-begin)/1000.);queued-=2048;completed+=2048
  if seconds>=float(edits+1)*10.:
   var begin:=Time.get_ticks_usec();gpu.adjust(.5 if edits%2==0 else -.5);gpu.flush();controls.append((Time.get_ticks_usec()-begin)/1000.);edits+=1
  if seconds>=float(report+1)*10.:
   print("GPU_SUSTAINED_PROGRESS seconds=",seconds," processed=",completed," backlog=",roundi(queued));report+=1
  await create_timer(.016667).timeout
 times.sort();var result={"seconds":(Time.get_ticks_usec()-start)/1000000.,"processed":completed,"pending":queued,"demand_per_second":demand,"batch":2048,"median_batch_ms":times[times.size()/2],"p95_batch_ms":times[int(times.size()*.95)],"depth_control_submit_wait_ms":controls,"note":"Isolated local RenderingDevice, 2048 deposits per scheduled frame; no battlefield integration or GPU timestamps."}
 FileAccess.open("user://gpu-snow-authority-sustained.json",FileAccess.WRITE).store_string(JSON.stringify(result,"  "))
 print("GPU_AUTHORITY_SUSTAINED_RESULT ",JSON.stringify(result))
 gpu.release();quit()
