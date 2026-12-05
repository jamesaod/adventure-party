extends SceneTree
const GPU=preload("res://snow_gpu_authority_trial.gd")
func _initialize():call_deferred("run")
func run():
 var fixture=load("res://snow_gpu_authority_trial_test.gd").new()
 var k=preload("res://snow_kernel.gd").new();k.configure(fixture.config(32));fixture.free()
 var cfg={"size":4096,"bounds":Vector4(-64,-64,128,128),"blend_table":k.blend_table,"ramp":k.ramp,"brushes":k.brushes}
 var packed:=PackedInt64Array();packed.resize(4096*4096);packed.fill(0x00ff03ff00ffffff)
 var gpu=GPU.new();var start:=Time.get_ticks_usec();gpu.initialize(cfg,packed.to_byte_array().to_int32_array())
 print("GPU_FULL_SETUP_MS ",(Time.get_ticks_usec()-start)/1000.)
 var edits:Array=[]
 for j in 6:
  start=Time.get_ticks_usec();gpu.adjust(.5 if j%2==0 else -.5);gpu.flush();edits.append((Time.get_ticks_usec()-start)/1000.)
 print("GPU_FULL_DEPTH_EDIT_MS ",edits)
 var rng:=RandomNumberGenerator.new();rng.seed=8276
 var records:Array=[]
 for count in [256,2048,8192,32768]:
  var inputs:=PackedFloat32Array()
  for j in count:inputs.append_array([float(rng.randi_range(0,4096*4096-1)),rng.randf(),rng.randf(),rng.randf()])
  var times:Array=[]
  for repeat in 5:
   start=Time.get_ticks_usec();gpu.deposits(inputs);gpu.flush();times.append((Time.get_ticks_usec()-start)/1000.)
  records.append({"deposits":count,"submit_wait_ms":times})
 print("GPU_FULL_DEPOSITS ",JSON.stringify(records))
 var path_times:Array=[]
 for repeat in 10:
  start=Time.get_ticks_usec()
  for j in 64:gpu.brush(Vector2(j*.01,repeat*.01),.3,.08,.035,.01)
  gpu.flush();path_times.append((Time.get_ticks_usec()-start)/1000.)
 print("GPU_FULL_64_CONTACTS_MS ",path_times)
 var result={"depth_edits_ms":edits,"deposits":records,"contacts_ms":path_times,"size":4096,"device":RenderingServer.get_video_adapter_name()}
 FileAccess.open("user://gpu-snow-authority-benchmark.json",FileAccess.WRITE).store_string(JSON.stringify(result,"  "))
 gpu.release();print("GPU_AUTHORITY_BENCHMARK_COMPLETE");quit()
