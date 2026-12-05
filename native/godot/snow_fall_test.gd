extends SceneTree
func _initialize():
 var k=preload("res://snow_kernel.gd").new()
 var stream:=PackedFloat32Array();stream.resize(256);stream.fill(0)
 for i in range(32):stream[i*4]=0.4;stream[i*4+1]=0.4
 var wear:=PackedByteArray();wear.resize(256);wear.fill(0)
 var shore:=PackedFloat32Array();shore.resize(64);shore.fill(1)
 k.configure({"size":8,"bounds":Vector4(0,0,8,8),"rect":Rect2(0,0,8,8),"stream":stream,"wear":wear,"shore":shore,"brushes":JSON.parse_string(FileAccess.get_file_as_string("res://generated/outdoor/snow-brushes.json"))})
 var result=k.execute({"dt":0.1,"clock":1.0,"intensity":1.0})
 var water_flakes:=0
 for flake in result.spawned:
  if flake.index<32:
   water_flakes+=1
   assert(abs(flake.y)<0.0001,"Flake landing is below water surface")
 assert(water_flakes>0,"No snowfall above water")
 k.execute({"dt":0.1,"clock":10.0,"intensity":0.0})
 for i in 32:
  for c in 4:assert(k.coats[i*4+c]==0,"Snow deposited in water")
 print("SNOW_FALL_PASS water flakes=",water_flakes)
 quit()
