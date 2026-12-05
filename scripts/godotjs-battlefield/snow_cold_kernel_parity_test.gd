extends SceneTree
func _initialize():call_deferred("run")
func run():
 var fields:=["coats","eligible","base_allowed","limits","depths","heights","missing","rows","missing_counts","stride","eligible_spans","exposure","coat_progress","constraints"]
 for side in [32,33,64,65,128]:
  var a=load("res://snow_kernel_reference.gd").new();var b=load("res://snow_kernel.gd").new()
  var n:int=side*side;var stream:=PackedFloat32Array();stream.resize(n*4);var wear:=PackedByteArray();wear.resize(n*4);var shore:=PackedFloat32Array();shore.resize(n)
  for i in n:
   stream[i*4]=float(i%17)/100.0;stream[i*4+1]=0.02 if i%19==0 else 0.0;wear[i*4+1]=i%256;shore[i]=float(i%257)/256.0
  var config:Dictionary={"size":side,"bounds":Vector4(-4,-4,8,8),"rect":Rect2(-3.8,-3.7,7.4,7.3),"brushes":[[{"x":0,"y":0,"dose":255}]],"stream":stream,"wear":wear,"shore":shore,"trees":[{"x":0.0,"y":0.0,"radius":2.0,"core":0.4}]}
  a.configure(config);b.configure(config)
  for phase in 3:
   if phase==1:
    for i in n:
     for c in 4:
      var value:int=(i*37+c*59)%256;a.coats[i*4+c]=value;b.coats[i*4+c]=value
    a.recount();b.recount()
   elif phase==2:
    a.coats.fill(0);b.coats.fill(0);a.update_water(0.08);b.update_water(0.08)
   a.constraint_data();b.constraint_data()
   for key in fields:
    if a.get(key)!=b.get(key):push_error("RECOUNT_MISMATCH size="+str(side)+" phase="+str(phase)+" field="+key);quit(1);return
 print("COLD_KERNEL_PARITY_PASS 5 sizes, empty/mixed/water-change, exact fields and row indices")
 quit(0)
