extends SceneTree
func _initialize():call_deferred("run")
func run():
 var k=preload("res://snow_kernel.gd").new()
 var stream:=PackedFloat32Array();stream.resize(8*8*4);stream.fill(0)
 var wear:=PackedByteArray();wear.resize(8*8*4);wear.fill(0)
 var shore:=PackedFloat32Array();shore.resize(64);shore.fill(1)
 k.configure({"size":8,"bounds":Vector4(0,0,8,8),"rect":Rect2(0,0,8,8),"stream":stream,"wear":wear,"shore":shore,"brushes":JSON.parse_string(FileAccess.get_file_as_string("res://generated/outdoor/snow-brushes.json"))})
 for j in 2000:
  k.deposit(j%64,true)
  if k.missing_counts[0]>0:
   for i in 64:assert(k.coats[i*4+1]==0 and k.coats[i*4+2]==0)
  elif k.missing_counts[1]>0:
   for i in 64:assert(k.coats[i*4+2]==0)
 assert(k.missing_counts[0]==0 and k.missing_counts[1]==0)
 k.execute({"commands":[{"type":"clear"}]})
 k.adjust(0.5);assert(abs(k.effective_depth(0)/0.1524-0.5)<0.03)
 k.adjust(-0.5);assert(k.effective_depth(0)==0)

 # Resolve boot-sized features in a small physical test field.
 k.configure({"size":8,"bounds":Vector4(-0.08,-0.08,0.16,0.16),"rect":Rect2(-0.08,-0.08,0.16,0.16),"stream":stream,"wear":wear,"shore":shore,"brushes":JSON.parse_string(FileAccess.get_file_as_string("res://generated/outdoor/snow-brushes.json"))})
 k.adjust(2)
 var before:PackedByteArray=k.coats.duplicate()
 var foot:Dictionary={"id":"boot","x":0.01,"z":0.01,"length":0.133,"width":0.054,"angle":0.0,"time":0.1,"clearance":0.4}
 k.stamp_foot(foot);assert(k.coats==before,"Airborne foot carved snow")
 foot.time=0.2;foot.clearance=0.0;k.stamp_foot(foot)
 assert(k.coats[(4*8+4)*4+3]>0 and k.coats[(1*8+4)*4+3]==0,"Boot width not respected")
 for i in 64:
  for c in 3:assert(k.coats[i*4+c]==before[i*4+c],"Footsteps removed accumulated load")
 var history:PackedByteArray=k.coats.duplicate()
 k.update_shelter([{"x":0.01,"y":0.01,"radius":0.1,"core":0.26,"irregular":true}])
 assert(k.exposure[4*8+4]==0 and k.coats==history,"Shelter erased retained snow")
 k.update_shelter([]);assert(k.exposure[4*8+4]==255 and k.coats==history,"Winter changed retained snow")
 var body:=PackedVector2Array([Vector2(-0.03,-0.03),Vector2(0.06,-0.03),Vector2(0.0,0.06)])
 k.stamp_body(body)
 var body_before:PackedByteArray=k.coats.duplicate()
 k.execute({"paused":true})
 assert(not k.corpse_pixels.is_empty())
 for i in k.corpse_pixels:
  assert(k.coats[i*4+3]==255)
  for c in 3:assert(k.coats[i*4+c]==body_before[i*4+c],"Body erased snow coating")
 # Scalar edits keep natural grains and contact cuts; constraints bound only the result.
 var preserved:PackedByteArray=k.coats.duplicate()
 k.adjust(-0.5);k.adjust(0.5)
 for i in 64:
  for c in 3:assert(k.coats[i*4+c]==preserved[i*4+c])
 k.execute({"paused":true,"depth_offset":0.5})
 assert(k.depth_offset==0.5)
 var unchanged=k.execute({"paused":true,"depth_offset":0.5})
 assert(unchanged.data.is_empty() and unchanged.constraints.is_empty(),"Idle frame reuploads full fields")
 k.eligible[0]=0;assert(k.effective_depth(0)==0,"Water got uniform snow")
 k.exposure[1]=0;assert(k.effective_depth(1)==0,"Shelter core got uniform snow")
 k.limits[6]=k.ramp[256];k.limits[7]=0;k.limits[8]=0
 assert(k.effective_depth(2)<=0.1524*0.26,"Shoreline cap ignored")
 k.adjust(-3)
 assert(k.effective_depth(3)==0,"Negative depth")
 print("SNOW_KERNEL_PASS stages, scalar edits, water, shelter, shore, feet, bodies, idle uploads")
 quit()
