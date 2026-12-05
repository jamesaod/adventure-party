extends SceneTree
var source:=PackedByteArray()
const N=64
func sample_cut(p:Vector2)->float:
 var x:=floori(p.x);var y:=floori(p.y);var f:=p-Vector2(x,y)
 var a:float=source[(clampi(y,0,N-1)*N+clampi(x,0,N-1))*4+3]/255.0
 var b:float=source[(clampi(y,0,N-1)*N+clampi(x+1,0,N-1))*4+3]/255.0
 var c:float=source[(clampi(y+1,0,N-1)*N+clampi(x,0,N-1))*4+3]/255.0
 var d:float=source[(clampi(y+1,0,N-1)*N+clampi(x+1,0,N-1))*4+3]/255.0
 return lerpf(lerpf(a,b,f.x),lerpf(c,d,f.x),f.y)
func _initialize():call_deferred("run")
func run():
 var field=preload("res://snow_gpu_field.gd").new();field.bank.extent=Vector2(1,1);field.prepare(N)
 await process_frame;await RenderingServer.frame_post_draw
 source.resize(N*N*4);var patch:=PackedInt32Array();var indices:=PackedInt32Array()
 for y in N:
  for x in N:
   var cut:float=clampf(1.0-absf(y-0.45*x-10)/2.0,0,1)*0.7
   if Vector2(x-32,y-32).length()<4:cut=1
   if cut<=0:continue
   var i:int=y*N+x;var value:int=roundi(cut*255);source[i*4+3]=value;patch.append(i);patch.append((value<<24)-0x100000000 if value>=128 else value<<24);indices.append(i)
 field.apply(patch);field.refresh_bank(indices)
 await process_frame;await RenderingServer.frame_post_draw
 var result:PackedByteArray=field.bank.texture.get_image().get_data();var worst:=0
 var reach:=Vector2(2.5*1.5/64.0,1.42*sqrt(3.0)*0.75/31.5)*N
 for y in N:
  for x in N:
   var i:int=y*N+x;var center:float=source[i*4+3]/255.0;var edge:=0.0
   for j in 8:
    var angle:float=j*0.785398163;var d:=Vector2(cos(angle),sin(angle))*reach
    edge=maxf(edge,maxf(sample_cut(Vector2(x,y)+d)*0.55,sample_cut(Vector2(x,y)+d*0.5)))
   var bank:float=maxf(0,edge-center)*(1-center)
   assert(result[i*4]==source[i*4+3],"Cut changed during bank pass")
   worst=maxi(worst,absi(result[i*4+1]-roundi(bank*255)))
 assert(worst<=1,"Cached bank differs from source equation")
 field.apply(PackedInt32Array(),true);field.refresh_bank(PackedInt32Array(),true)
 await process_frame;await RenderingServer.frame_post_draw
 assert(field.bank.texture.get_image().get_data().count(0)==N*N*4)
 field.dispose();await process_frame
 print("SNOW_BANK_SOURCE_PASS 4096 texels; source eight-direction union; filtered samples; halo; clear; max_error=",worst);quit()
