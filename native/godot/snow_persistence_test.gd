extends SceneTree
func _initialize():
 var n:=64;var data:=PackedFloat32Array();data.resize(n*n*4);data.fill(0)
 var shore:=PackedFloat32Array();shore.resize(n*n);shore.fill(1)
 var wear:=PackedByteArray();wear.resize(n*n*4);wear.fill(0)
 var k=preload("res://snow_kernel.gd").new()
 k.configure({"size":n,"bounds":Vector4(-1,-1,2,2),"rect":Rect2(-1,-1,2,2),"stream":data,"wear":wear,"shore":shore,"brushes":[]})
 k.adjust(2)
 var f={"id":"first","x":-.6,"z":0.,"angle":0.,"time":0.,"length":.133,"width":.054,"clearance":0.}
 k.stamp_foot(f)
 var first:int=k.track_depths.keys()[0];var cut:int=k.coats[first*4+3]
 for j in 4200:
  f=f.duplicate();f.id=str(j);f.x=.6;f.time=j*.01;k.stamp_foot(f)
 k.refill_tracks(0)
 assert(k.track_records.size()==4096 and k.coats[first*4+3]==cut,"History eviction erased old cut")
 k.exposure[first]=0;k.refill_tracks(.3)
 assert(k.coats[first*4+3]==cut,"Sheltered cut refilled")
 k.exposure[first]=255;k.refill_tracks(.3)
 assert(k.coats[first*4+3]<cut,"Exposed cut did not refill")
 print("SNOW_PERSISTENCE_PASS 4200 stamps; old cut retained; local shelter and refill")
 quit()
