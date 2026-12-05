extends SceneTree
func _initialize():
 var k=preload("res://snow_kernel.gd").new()
 var n:=512
 var stream:=PackedFloat32Array();stream.resize(n*n*4)
 var wear:=PackedByteArray();wear.resize(n*n*4)
 var shore:=PackedFloat32Array();shore.resize(n*n);shore.fill(1)
 k.configure({"size":n,"bounds":Vector4(0,0,72,72),"rect":Rect2(0,0,72,72),"stream":stream,"wear":wear,"shore":shore,"brushes":JSON.parse_string(FileAccess.get_file_as_string("res://generated/outdoor/snow-brushes.json"))})
 var times:Array=[]
 for batch in 5:
  var start:=Time.get_ticks_usec()
  for j in 50000:k.deposit(k.allowed[k.rng.randi_range(0,k.allowed.size()-1)])
  times.append((Time.get_ticks_usec()-start)/1000.0)
 var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(k.coats)
 print("DEPOSIT_BENCH ",JSON.stringify({"ms":times,"sha256":hash.finish().hex_encode(),"missing":[k.missing[0].size(),k.missing[1].size()]}))
 quit()
