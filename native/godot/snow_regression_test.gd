extends SceneTree
func _initialize():call_deferred("run")
func run():
 var k=preload("res://snow_kernel.gd").new()
 var n:=64;var stream:=PackedFloat32Array();stream.resize(n*n*4)
 var wear:=PackedByteArray();wear.resize(n*n*4)
 var shore:=PackedFloat32Array();shore.resize(n*n);shore.fill(1)
 var tree={"x":0.0,"y":0.0,"radius":0.8,"core":0.26}
 k.configure({"size":n,"bounds":Vector4(-1,-1,2,2),"rect":Rect2(-1,-1,2,2),"stream":stream,"wear":wear,"shore":shore,"trees":[tree],"brushes":JSON.parse_string(FileAccess.get_file_as_string("res://generated/outdoor/snow-brushes.json"))})
 var center:=32*n+32
 k.adjust(2);assert(k.effective_depth(center)==0)
 k.update_shelter([]);assert(k.effective_depth(center)==0,"Removing tree revealed stored manual snow")
 k.adjust(0.5);assert(absf(k.effective_depth(center)-0.0762)<0.002)
 k.update_shelter([tree]);assert(absf(k.effective_depth(center)-0.0762)<0.002,"Adding shelter erased existing snow")
 k.update_shelter([])
 var body={"id":"body","x":0.015625,"z":0.015625,"length":0.3,"width":0.18,"angle":0.0,"clearance":0.0,"time":1.0,"occupied":true}
 k.execute({"paused":true,"contacts":[body]})
 var cut:int=k.coats[center*4+3]
 for j in 30:
  k.refill_tracks(0.3)
  k.execute({"paused":true})
  assert(k.coats[center*4+3]==cut,"Occupied cut faded after refill")
 assert(k.track_records.size()<3,"Resting corpse exhausted footstep history")
 # Unoccupied old tracks under a new canopy must not refill from outdoor snowfall.
 var foot=body.duplicate();foot.id="old-step";foot.occupied=false;foot.x=0.1
 k.stamp_foot(foot)
 var depth_before:float=k.track_records[-1].depth
 k.update_shelter([tree]);k.refill_tracks(0.3)
 assert(is_equal_approx(k.track_records[-1].depth,depth_before),"Sheltered old step refilled")
 # Local melt must affect manual additions because they are real coat data.
 k.stamp(Vector4(0.015625,0.015625,0.15,1.0),true)
 assert(k.effective_depth(center)==0,"Melt ignored manually added accumulation")
 k.update_shelter([]);assert(k.effective_depth(center)==0,"Shelter removal resurrected melted snow")
 var field=preload("res://snow_gpu_field.gd").new();field.prepare(n)
 await process_frame;await RenderingServer.frame_post_draw
 field.replace_coats(k.coats)
 await process_frame;await RenderingServer.frame_post_draw
 assert(field.texture.get_image().get_data()==k.coats,"GPU coat snapshot differs")
 field.dispose();await process_frame;await RenderingServer.frame_post_draw
 print("SNOW_REGRESSION_PASS sheltered deposits, canopy removal, occupied cuts, shared melt, GPU coat snapshot")
 quit()
