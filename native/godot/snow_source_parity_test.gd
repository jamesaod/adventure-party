extends SceneTree
func _initialize():
 var fixture=JSON.parse_string(FileAccess.get_file_as_string("res://generated/snow-source-fixture.json"))
 var n:int=fixture.size;var stream:=PackedFloat32Array();stream.resize(n*n*4);stream.fill(0)
 var wear:=PackedByteArray();wear.resize(n*n*4);wear.fill(0)
 var shore:=PackedFloat32Array();shore.resize(n*n);shore.fill(1)
 var k=preload("res://snow_kernel.gd").new()
 k.configure({"size":n,"bounds":Vector4(-.2,-.2,.4,.4),"rect":Rect2(-.2,-.2,.4,.4),"stream":stream,"wear":wear,"shore":shore,"brushes":JSON.parse_string(FileAccess.get_file_as_string("res://generated/outdoor/snow-brushes.json"))})
 k.adjust(2)
 var before:PackedByteArray=k.coats.duplicate()
 for contact in fixture.contacts:
  contact.merge({"id":"foot","length":.133,"width":.054,"clearance":0})
  k.stamp_foot(contact)
 var error:=0
 for i in n*n:error=maxi(error,absi(k.coats[i*4+3]-int(fixture.expected[i])))
 assert(error<=1,"Browser footprint raster differs: %s"%error)
 k.refill_tracks(.3)
 for record in k.track_records:assert(abs(record.depth-(2.0/3.0-.1))<.00001)
 for i in n*n:
  for channel in 3:assert(k.coats[i*4+channel]==before[i*4+channel],"Track removed retained coating")
 print("SNOW_SOURCE_PARITY_PASS 16384 samples, MAX overlap, curved sweep, refill; max byte error=",error)
 quit()
