extends SceneTree
func _initialize():
 var old=preload("res://snow_deposit_reference.gd").new()
 var next=preload("res://snow_kernel.gd").new()
 var n:=32
 var stream:=PackedFloat32Array();stream.resize(n*n*4)
 for i in range(0,n*n,9):stream[i*4+1]=0.5
 var wear:=PackedByteArray();wear.resize(n*n*4)
 var shore:=PackedFloat32Array();shore.resize(n*n);shore.fill(1)
 for i in range(0,n*n,7):shore[i]=0.2
 var config={"size":n,"bounds":Vector4(-1,-1,2,2),"rect":Rect2(-1,-1,2,2),"stream":stream,"wear":wear,"shore":shore,"brushes":JSON.parse_string(FileAccess.get_file_as_string("res://generated/outdoor/snow-brushes.json")),"trees":[{"x":0.0,"y":0.0,"radius":0.3,"core":0.26}]}
 old.configure(config);next.configure(config)
 for j in 60000:
  var i:int=old.rng.randi_range(0,n*n-1);assert(i==next.rng.randi_range(0,n*n-1))
  old.deposit(i,j%2==0);next.deposit(i,j%2==0)
  if j==20000:
   var foot={"id":"boot","x":0.5,"z":0.5,"length":0.15,"width":0.06,"angle":0.3,"time":1.0,"clearance":0.0}
   old.stamp_foot(foot.duplicate());next.stamp_foot(foot.duplicate())
  if j%1000==0:
   assert(old.coats==next.coats,"Grain/track byte mismatch")
   assert(old.missing==next.missing and old.indices==next.indices,"Stage index mismatch")
 assert(next.missing[0].is_empty() and next.missing[1].is_empty(),"Did not exercise all three stages")
 assert(old.coats==next.coats)
 print("SNOW_DEPOSIT_EQUIVALENCE_PASS 60000 deposits, all stages, shores, shelter, water, edges and track refill")
 quit()
