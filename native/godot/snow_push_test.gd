extends SceneTree
func _initialize():call_deferred("run")
func run():
 var fixture=preload("res://snow_gpu_authority_trial_test.gd").new();var k=load("res://snow_kernel.gd").new();k.configure(fixture.config(256));fixture.free()
 var gpu=load("res://snow_baseline_gpu.gd").new();gpu.initialize(k)
 var f:=RDTextureFormat.new();f.width=256;f.height=256;f.format=RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM;f.usage_bits=RenderingDevice.TEXTURE_USAGE_STORAGE_BIT|RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT|RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
 var target:RID=gpu.rd.texture_create(f,RDTextureView.new());gpu.initialize_local(target);gpu.edit_depth(.1524)
 var owner=load("res://snow_gpu_authority_owner.gd").new();owner.gpu=gpu
 var foot:Dictionary={"id":"boot","x":-.3,"z":0.,"length":.26,"width":.1,"angle":0.,"time":0.,"clearance":.02}
 for j in 21:
  foot.x=-.3+j*.02;foot.time=j*.05;owner.stamp(foot)
 gpu.refresh();gpu.flush()
 var data:PackedByteArray=gpu.rd.texture_get_data(target,0)
 var front:=0;var left:=0;var right:=0
 for y in 256:
  for x in 256:
   var pos:=Vector2(gpu.bounds.x+(x+.5)*gpu.bounds.z/256.,gpu.bounds.y+(y+.5)*gpu.bounds.w/256.)
   if data[(y*256+x)*4+1]==0:continue
   if pos.x>.23 and pos.x<.30 and absf(pos.y)<.05:front+=1
   if pos.x>-.2 and pos.x<.1 and pos.y>.05 and pos.y<.12:left+=1
   if pos.x>-.2 and pos.x<.1 and pos.y<-.05 and pos.y>-.12:right+=1
 assert(front>0 and left>0 and right>0,"Swept foot lost forward or lateral snow banks")
 foot.time+=.05;owner.stamp(foot);gpu.refresh();gpu.flush()
 assert(data==gpu.rd.texture_get_data(target,0),"Stationary feet repeatedly build ridges")
 foot.x=.7;foot.clearance=.5;foot.time+=.05;owner.stamp(foot);gpu.refresh();gpu.flush()
 assert(data==gpu.rd.texture_get_data(target,0),"Airborne foot displaced snow")
 print("SNOW_PUSH_PASS front=",front," left=",left," right=",right," idle stable; airborne clear")
 gpu.rd.free_rid(target);gpu.local_set=RID();gpu.release();quit()
