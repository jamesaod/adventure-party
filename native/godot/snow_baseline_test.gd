extends SceneTree
const Fixture=preload("res://snow_gpu_authority_trial_test.gd")
func _initialize():call_deferred("run")
func sample(gpu,at:Vector2)->Vector2:
 var q:Vector2i=Vector2i(((at-Vector2(gpu.bounds.x,gpu.bounds.y))/Vector2(gpu.bounds.z,gpu.bounds.w)*gpu.n).floor())
 var a:PackedFloat32Array=gpu.local_snapshot();var i: int=(q.y*gpu.n+q.x)*4
 if a[i+3]<0.:return Vector2(gpu.baseline,0.)
 return Vector2(clampf(a[i]+(gpu.baseline-a[i+2])*a[i+3],0.,.4572),maxf(0.,a[i+1]-maxf(0.,gpu.baseline-a[i+2])*a[i+3]))
func run():
 create_timer(60).timeout.connect(func():quit(2))
 var fixture=Fixture.new();var k=load("res://snow_kernel.gd").new();k.configure(fixture.config(128));fixture.free()
 var gpu=load("res://snow_baseline_gpu.gd").new();gpu.initialize(k)
 var f:=RDTextureFormat.new();f.width=128;f.height=128;f.format=RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM;f.usage_bits=RenderingDevice.TEXTURE_USAGE_STORAGE_BIT|RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
 var target:RID=gpu.rd.texture_create(f,RDTextureView.new());gpu.initialize_local(target)
 var trees=[{"x":-.5,"y":0.,"radius":.3,"core":.6}]
 gpu.shelters(trees);gpu.reconcile();gpu.advance(10.);gpu.refresh();gpu.flush()
 assert(absf(sample(gpu,Vector2(.5,0)).x-.00254)<.000001,"Rate must equal 0.1 inches per ten seconds")
 assert(sample(gpu,Vector2(-.5,0)).x<.000001,"Shelter must prevent actual storage")
 gpu.advance(190.);gpu.refresh();gpu.flush()
 assert(absf(sample(gpu,Vector2(.5,0)).x-.0508)<.000001)
 gpu.shelters([]);gpu.reconcile();gpu.flush();assert(sample(gpu,Vector2(-.5,0)).x<.000001,"Removing canopy revealed hidden snow")
 gpu.advance(10.);gpu.refresh();gpu.flush();assert(absf(sample(gpu,Vector2(-.5,0)).x-.00254)<.000001,"Exposed area must accumulate from its own history")
 gpu.brush(Vector2(.5,0),.4,.13,.05,.01);gpu.refresh();gpu.flush();var before:=sample(gpu,Vector2(.5,0));assert(before.y>.03)
 for j in 4200:gpu.brush(Vector2(0,.5),.2,.1,.04,.01)
 gpu.refresh();gpu.flush();assert(absf(sample(gpu,Vector2(.5,0)).y-before.y)<.000001,"Old track evicted")
 gpu.advance(10.);gpu.refresh();gpu.flush();assert(absf(sample(gpu,Vector2(.5,0)).y-(before.y-.00254))<.000002,"Refill must use local fresh snow")
 # Shelter newly placed over an existing track stops future accumulation/refill.
 gpu.shelters([{"x":.5,"y":0.,"radius":.3,"core":.6}]);gpu.reconcile();gpu.flush();var sheltered:=sample(gpu,Vector2(.5,0))
 gpu.advance(20.);gpu.refresh();gpu.flush();assert(sample(gpu,Vector2(.5,0)).distance_to(sheltered)<.000002)
 gpu.melt_local(Vector4(.5,0,.2,1.));gpu.refresh();gpu.flush();assert(sample(gpu,Vector2(.5,0)).x<.001)
 # Continued snowfall at the open-ground depth ceiling must still fill newly exposed shelter.
 gpu.advance(2000.);gpu.shelters([]);gpu.reconcile();gpu.flush();var shallow:=sample(gpu,Vector2(.5,0)).x
 gpu.advance(10.);gpu.refresh();gpu.flush();assert(absf(sample(gpu,Vector2(.5,0)).x-shallow-.00254)<.000002)
 gpu.edit_depth(-.0762);gpu.refresh();gpu.flush();assert(absf(sample(gpu,Vector2(.8,.8)).x-.381)<.000002)
 gpu.water(.3);gpu.reconcile();gpu.flush();assert(sample(gpu,Vector2(.8,.8)).length()<.000001)
 gpu.water(0.);gpu.reconcile();gpu.flush();assert(sample(gpu,Vector2(.8,.8)).length()<.000001,"Receding water restored hidden snow")
 gpu.advance(10.);gpu.refresh();gpu.flush();assert(absf(sample(gpu,Vector2(.8,.8)).x-.00254)<.000001)
 gpu.clear_local();gpu.refresh();gpu.flush();assert(sample(gpu,Vector2(.5,0)).length()<.000001)
 print("SNOW_BASELINE_PASS rate coverage shelter-history 4200-track-retention local-refill saturation water-history melt clear")
 gpu.rd.free_rid(target);gpu.local_set=RID();gpu.release();quit()
