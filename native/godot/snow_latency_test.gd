extends SceneTree
func _initialize():
 var k=preload("res://snow_kernel.gd").new()
 var size:=512
 var stream:=PackedFloat32Array();stream.resize(size*size*4)
 var wear:=PackedByteArray();wear.resize(size*size*4)
 var shore:=PackedFloat32Array();shore.resize(size*size);shore.fill(1)
 k.configure({"size":size,"bounds":Vector4(0,0,72,72),"rect":Rect2(0,0,72,72),"stream":stream,"wear":wear,"shore":shore,"brushes":[]})
 var start:=Time.get_ticks_usec()
 k.adjust(0.5)
 print("ADJUST_MS ",(Time.get_ticks_usec()-start)/1000.0)
 start=Time.get_ticks_usec();k.recount();print("RECOUNT_MS ",(Time.get_ticks_usec()-start)/1000.0)
 assert(abs(k.effective_depth(0)/0.1524-0.5)<0.03)
 k.adjust(-0.5);assert(k.effective_depth(0)==0)
 quit()
