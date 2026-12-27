extends RefCounted
## Thread-owned packed fields only. Never accesses nodes, textures, or RenderingServer.
const COMPLETE=87
const MAX_BATCH=131072
# Larger bounded helper jobs amortize transfers without discarding earned grains.
const MAX_HELPER_BATCH=524288
var size:=1024
var bounds:=Vector4(-64,-64,128,128)
var coats:=PackedByteArray()
var eligible:=PackedByteArray()
var base_allowed:=PackedByteArray()
var limits:=PackedByteArray()
var depths:=PackedFloat32Array()
var heights:=PackedFloat32Array()
var depth_offset:=0.0
var depth_revision:=0
var occupied_contacts:Dictionary={}
var occupied_shapes:Dictionary={}
var constraints:=PackedByteArray()
var constraints_dirty:=true
var changed:=true
var missing:Array[PackedInt32Array]=[PackedInt32Array(),PackedInt32Array()]
var rows:Array[PackedInt32Array]=[]
var missing_counts:=PackedInt32Array([0,0,0])
var stride:=0
var eligible_spans:=PackedInt32Array()
var dirty:Dictionary={}
var cut_dirty:Dictionary={}
var exposure:=PackedByteArray()
var shelter_key:String=""
var previous_feet:Dictionary={}
var track_records:Array=[]
var track_pixels:Dictionary={}
# Persistent fractional cut depth per touched texel; history is diagnostics only.
var track_depths:Dictionary={}
var track_rebuild:=false
var coat_progress:=0.0
var measured_layers:=3.0
var measured_grains:=1.0
var corpse_pixels:Dictionary={}
var brushes:Array=[]
var brush_points:Array[PackedInt32Array]=[]
var brush_margin:int=0
var rng:=RandomNumberGenerator.new()
var random_source:Callable
func random_unit()->float:return random_source.call() if random_source.is_valid() else rng.randf()
var v8_bridge:RefCounted
var helper_revision:=0
var grain_credit:=0.0
var flake_credit:=0.0
var flakes:Array=[]
var pending_landings:=PackedInt32Array()
var clock:=0.0
var water_level:=-1.0
var ramp:=PackedByteArray()
var blend_table:=PackedFloat32Array()
func blend(value:float)->float:return smoothstep(0.015,0.34,value/255.0)
func configure(config:Dictionary)->void:
 size=config.size;bounds=config.bounds;brushes=config.brushes;rng.seed=8276
 brush_points.clear();brush_margin=0
 for source:Array in brushes:
  var points:=PackedInt32Array()
  for p:Dictionary in source:
   points.append_array([int(p.x),int(p.y),int(p.dose),int(p.y)*size+int(p.x)])
   brush_margin=maxi(brush_margin,maxi(absi(int(p.x)),absi(int(p.y))))
  brush_points.append(points)
 var n:=size*size
 track_records.clear();track_depths.clear();track_pixels.clear();track_rebuild=false;occupied_contacts.clear();occupied_shapes.clear()
 depth_offset=0.0;changed=true;constraints_dirty=true;water_level=-1.0;shelter_key="__unconfigured__"
 constraints.resize(n*4)
 coats.resize(n*4);coats.fill(0);eligible.resize(n);base_allowed.resize(n);limits.resize(n*3);depths.resize(n);heights.resize(n)
 blend_table.resize(256)
 for i:int in 256:blend_table[i]=blend(i)
 ramp.resize(1025)
 for i in 1025:
  if i==0:ramp[i]=0;continue
  if i==1024:ramp[i]=255;continue
  var best:=4;var error:=INF
  for v in range(4,88):
   var e:float=abs(blend(v)-float(i)/1024)
   if e<error:error=e;best=v
  ramp[i]=best
 for y in size:
  for x in size:
   var i:=y*size+x;var point:=Vector2(bounds.x+(x+0.5)*bounds.z/size,bounds.y+(y+0.5)*bounds.w/size)
   var c:float=config.stream[i*4];var water:float=config.stream[i*4+1]
   var bank:=maxf(smoothstep(0,0.14,c),smoothstep(0,0.02,water))
   depths[i]=config.wear[i*4+1]/255.0*0.1524
   heights[i]=(-depths[i]*(1-bank)-c*bank)*0.4921259843
   if water>0:heights[i]=(-c+water)*0.4921259843
   base_allowed[i]=int(config.rect.has_point(point) and water<=0)
   var layers:float=config.shore[i]*3
   limits[i*3]=ramp[roundi(clampf(layers,0,1)*1024)]
   limits[i*3+1]=ramp[roundi(clampf(layers-1,0,1)*1024)]
   limits[i*3+2]=roundi(clampf(layers-2,0,1)*255)
 exposure.resize(n);exposure.fill(255)
 # The uppermost surface owns the local snow history, including foot contacts.
 if config.has("deck"):
  var path:PackedVector2Array=config.deck
  var half_width:float=config.deck_width
  for y in size:
   var z:float=bounds.y+(y+.5)*bounds.w/size
   if absf(z)>half_width:continue
   for x in size:
    var wx:float=bounds.x+(x+.5)*bounds.z/size
    if wx<path[0].x or wx>path[-1].x:continue
    var u:float=(wx-path[0].x)*(path.size()-1)/(path[-1].x-path[0].x)
    var j:=mini(int(u),path.size()-2)
    var k:=y*size+x
    heights[k]=lerpf(path[j].y,path[j+1].y,u-j)
    depths[k]=0.
    base_allowed[k]=2
    for c in 3:limits[k*3+c]=255
 update_shelter(config.get("trees",[]))
 update_water(0)
 var mass:=0.0
 for brush:Array in brushes:
  for point:Dictionary in brush:mass+=float(point.dose)/255.0
 mass/=maxi(1,brushes.size())
 measured_layers=3.0;measured_grains=3.0*missing_counts[2]/maxf(0.00001,mass)
func value_progress(layer:int,value:int,cap:int)->float:
 if cap==0:return 1.0
 return float(value)/cap if layer==2 else minf(1.0,blend_table[value]/maxf(0.000001,blend_table[cap]))
func update_water(value:float)->void:
 if abs(value-water_level)<0.002:return
 water_level=value;changed=true
 for i in eligible.size():
  if base_allowed[i]==2:
   eligible[i]=1;constraints[i*4+3]=255;continue
  eligible[i]=int(base_allowed[i]>0 and maxf(0,value-0.1524+depths[i])<=0.002)
  constraints[i*4+3]=255 if value<=0.002 else roundi(255*smoothstep(0.0,0.02,0.1524-value-depths[i]))
  if eligible[i]==0:
   for c in 4:
    if coats[i*4+c]!=0:dirty[i]=true;cut_dirty[i]=true
    coats[i*4+c]=0
 constraints_dirty=true
 recount()
# Source combat-snow-coats: compact missing bitsets and Fenwick row ranks.
func recount()->void:
 helper_revision+=1
 stride=ceili(float(size)/32)
 eligible_spans.clear()
 missing=[];rows=[];missing_counts=PackedInt32Array([0,0,0]);coat_progress=0.0
 for layer in 2:
  var bits:=PackedInt32Array();bits.resize(stride*size);bits.fill(0);missing.append(bits)
  var counts:=PackedInt32Array();counts.resize(size+1);counts.fill(0);rows.append(counts)
 var run_start:=-1
 for i:int in eligible.size():
  if run_start>=0 and (eligible[i]==0 or i%size==0):
   eligible_spans.append_array([run_start,i,missing_counts[2]]);run_start=-1
  if eligible[i]==0:continue
  if run_start<0:run_start=i
  var y:int=i/size;var word:int=y*stride+(i%size)/32;var bit:int=1<<(i%32)
  missing_counts[2]+=1
  if exposure[i]==0:coat_progress+=3.0;continue
  for layer:int in 3:coat_progress+=value_progress(layer,coats[i*4+layer],limits[i*3+layer])
  for layer:int in 2:
   if coats[i*4+layer]<mini(COMPLETE,limits[i*3+layer]):
    missing[layer][word]|=bit;rows[layer][y+1]+=1;missing_counts[layer]+=1
 if run_start>=0:eligible_spans.append_array([run_start,eligible.size(),missing_counts[2]])
 for layer in 2:
  for i in range(1,size+1):
   var parent:int=i+(i&-i)
   if parent<=size:rows[layer][parent]+=rows[layer][i]
func sample_eligible()->int:
 # Uniform sampling over eligible texels; no map-sized lookup array.
 if missing_counts[2]*4>=eligible.size():
  while true:
   var i:int=rng.randi_range(0,eligible.size()-1)
   if eligible[i]>0:return i
 return pick_eligible(rng.randi_range(0,missing_counts[2]-1))
func pick_eligible(rank:int)->int:
 var lo:=0;var hi:int=eligible_spans.size()/3-1
 while lo<hi:
  var mid:int=(lo+hi)/2
  if rank<eligible_spans[mid*3+2]:hi=mid
  else:lo=mid+1
 var before:int=eligible_spans[(lo-1)*3+2] if lo>0 else 0
 return eligible_spans[lo*3]+rank-before
func popcount(bits:int)->int:
 bits&=0xffffffff
 bits-=((bits>>1)&0x55555555)
 bits=(bits&0x33333333)+((bits>>2)&0x33333333)
 return (((bits+(bits>>4))&0x0f0f0f0f)*0x01010101>>24)&255
func pick_rank(layer:int,rank:int)->int:
 assert(rank>=0 and rank<missing_counts[layer])
 var y:=0;var bit:=1
 while (bit<<1)<=size:bit<<=1
 while bit>0:
  var next:int=y+bit
  if next<=size and rows[layer][next]<=rank:rank-=rows[layer][next];y=next
  bit>>=1
 for word in stride:
  var bits:int=missing[layer][y*stride+word]&0xffffffff
  var count:=popcount(bits)
  if rank>=count:rank-=count;continue
  while rank>0:bits&=bits-1;rank-=1
  var x:=0
  while (bits&1)==0:bits>>=1;x+=1
  return y*size+word*32+x
 assert(false,"Snow coverage index inconsistent")
 return 0
func remove_missing(layer:int,i:int)->void:
 var y:int=i/size;var word:int=y*stride+(i%size)/32;var bit:int=1<<(i%32)
 if (missing[layer][word]&bit)==0:return
 missing[layer][word]&=~bit;missing_counts[layer]-=1
 var row:int=y+1
 while row<=size:rows[layer][row]-=1;row+=row&-row
func take_patch()->PackedInt32Array:
 var patch:=PackedInt32Array();patch.resize(dirty.size()*2);var j:=0
 for i:int in dirty:
  var p:int=i*4;var value:int=int(coats[p])|(int(coats[p+1])<<8)|(int(coats[p+2])<<16)|(int(coats[p+3])<<24)
  patch[j]=i;patch[j+1]=value if value<=0x7fffffff else value-0x100000000;j+=2
 dirty.clear();return patch
func deposit(i:int,landed:bool=false)->void:
 if missing_counts[2]==0 or (landed and eligible[i]==0):return
 var brush:PackedInt32Array=brush_points[mini(15,floori(random_unit()*16))]
 var layer:int=0 if missing_counts[0]>0 else 1 if missing_counts[1]>0 else 2
 if layer<2 and not landed and missing_counts[layer]<=floori(missing_counts[2]*0.1):i=pick_rank(layer,mini(missing_counts[layer]-1,floori(random_unit()*missing_counts[layer])))
 if random_unit()>=exposure[i]/255.0:return
 var x:int=i%size;var y:int=i/size
 var interior:bool=x>=brush_margin and y>=brush_margin and x<size-brush_margin and y<size-brush_margin
 for p:int in range(0,brush.size(),4):
  if not interior:
   var px:int=x+brush[p];var py:int=y+brush[p+1]
   if px<0 or py<0 or px>=size or py>=size:continue
  var k:int=i+brush[p+3]
  if eligible[k]==0 or exposure[k]==0:continue
  var at:int=k*4+layer;var cap:int=limits[k*3+layer];var previous:int=coats[at]
  if previous>=cap:continue
  var next:int=mini(cap,previous+brush[p+2])
  coat_progress+=(blend_table[next]-blend_table[previous])/blend_table[cap] if layer<2 else float(next-previous)/cap
  changed=true;dirty[k]=true;coats[at]=next
  if layer<2 and previous<mini(COMPLETE,cap) and next>=mini(COMPLETE,cap):remove_missing(layer,k)

func adjust(layers:Variant)->void:
 var edits:Array=layers if layers is Array else [layers]
 # One authoritative coat field, using the original inverse material ramp.
 if v8_bridge!=null and v8_bridge.has_method("adjust_depth"):
  if not v8_bridge.adjust_depth(self,edits):return
 else:
  for i in range(eligible.size()):
   if eligible[i]==0:continue
   var p:int=i*4;var q:int=i*3
   var h:float=blend_table[coats[p]]+blend_table[coats[p+1]]+coats[p+2]/255.0
   var cap:float=blend_table[limits[q]]+blend_table[limits[q+1]]+limits[q+2]/255.0
   for edit:float in edits:h=clampf(h+edit*(exposure[i]/255.0 if edit>0 else 1.0),0,cap)
   coats[p]=mini(limits[q],ramp[roundi(clampf(h,0,1)*1024)])
   coats[p+1]=mini(limits[q+1],ramp[roundi(clampf(h-1,0,1)*1024)])
   coats[p+2]=mini(limits[q+2],roundi(clampf(h-2,0,1)*255))
  recount()
 depth_revision+=edits.size()
 for edit:float in edits:
  depth_offset+=edit # Diagnostic only, never a rendering override.
  refill_tracks(maxf(0,edit))
 previous_feet.clear()
func effective_depth(i:int)->float:
 if eligible[i]==0:return 0.0
 var p:int=i*4;var q:int=i*3
 var natural:float=blend_table[coats[p]]+blend_table[coats[p+1]]+coats[p+2]/255.0
 var cap:float=blend_table[limits[q]]+blend_table[limits[q+1]]+limits[q+2]/255.0
 return clampf(natural,0,cap)*0.1524*puddle_margin(i)
func puddle_margin(i:int)->float:
 return constraints[i*4+3]/255.0
func constraint_data()->PackedByteArray:
 for i:int in eligible.size():
  var p:int=i*4;var q:int=i*3
  # RGBA8: normalized depth cap, canopy exposure, dry-bank coverage, cached puddle margin.
  constraints[p]=roundi((blend_table[limits[q]]+blend_table[limits[q+1]]+limits[q+2]/255.0)/3.0*255)
  constraints[p+1]=exposure[i];constraints[p+2]=constraints[p+3] if eligible[i]>0 else 0
 return constraints.duplicate()
func stamp(point:Vector4,melt:bool=false)->void:
 changed=true
 var cx:float=(point.x-bounds.x)*size/bounds.z;var cy:float=(point.y-bounds.y)*size/bounds.w
 var radius:float=maxf(0.75,point.z*size/bounds.z)
 for y in range(maxi(0,floori(cy-radius)),mini(size,ceili(cy+radius+1))):
  for x in range(maxi(0,floori(cx-radius)),mini(size,ceili(cx+radius+1))):
   var d:=Vector2(x+0.5-cx,y+0.5-cy).length()/radius
   if d>=1:continue
   var i:=y*size+x
   if melt:
    dirty[i]=true;cut_dirty[i]=true
    for c in 4:coats[i*4+c]=roundi(coats[i*4+c]*(1-point.w*(1-smoothstep(0,1,d))))
   elif coats[i*4]>0 or coats[i*4+1]>0 or coats[i*4+2]>0:
    dirty[i]=true;cut_dirty[i]=true
    coats[i*4+3]=maxi(coats[i*4+3],roundi(255*point.w*(1-smoothstep(0.55,1,d))))
func execute(job:Dictionary)->Dictionary:
 var start:=Time.get_ticks_usec()
 if job.has("config"):configure(job.config)
 changed=false if not job.has("config") else true
 var reset:=false
 var full_coats:=PackedByteArray()
 update_water(float(job.get("water",0)))
 if job.has("trees"):update_shelter(job.trees)
 var ordered:Array=[]
 for command:Dictionary in job.get("commands",[]):
  if command.type=="depth":
   var key:=JSON.stringify(command.get("trees",job.get("trees",[])))
   if not ordered.is_empty() and ordered[-1].type=="depth" and ordered[-1].key==key:ordered[-1].value.append(command.value)
   else:
    var entry:Dictionary=command.duplicate();entry.value=[command.value];entry.key=key;ordered.append(entry)
  else:ordered.append(command)
 for command in ordered:
  if command.type=="clear":
   full_coats=PackedByteArray();coats.fill(0);dirty.clear();cut_dirty.clear();depth_offset=0.0;occupied_contacts.clear();occupied_shapes.clear();corpse_pixels.clear();changed=true;previous_feet.clear();track_records.clear();track_depths.clear();track_pixels.clear();flakes.clear();pending_landings.clear();grain_credit=0;flake_credit=0;recount();reset=true
  elif command.type=="depth":
   if command.has("trees"):update_shelter(command.trees)
   adjust(command.value);full_coats=coats.duplicate()
  elif command.type=="melt":stamp(command.value,true);recount()
 if job.has("trees"):update_shelter(job.trees)
 for point in job.get("contacts",[]):
  if point.get("occupied",false):occupied_contacts[point.id]=point.duplicate()
  stamp_foot(point)
 for body in job.get("bodies",[]):stamp_body(body)
 var before_progress:float=coat_progress/maxi(1,missing_counts[2])
 var deposited:int=0
 var spawned:Array=[]
 var dt:float=maxf(0,job.get("dt",0))
 var intensity:float=clampf(job.get("intensity",0),0,3)
 var landed:=0
 if not job.get("paused",false):
  clock=float(job.get("clock",clock+dt))
  var keep:Array=[]
  for f in flakes:
   if clock>=f.birth+f.life:
    if eligible[f.index]>0:pending_landings.append(f.index)
   else:keep.append(f)
  flakes=keep
  if missing_counts[2]>0:
   flake_credit+=dt*10500*intensity if job.get("show_flakes",true) else 0.0
   var count:=mini(98304-flakes.size(),mini(MAX_BATCH,floori(flake_credit)))
   for j in count:
    var i:=rng.randi_range(0,eligible.size()-1)
    var f:Dictionary={"index":i,"x":bounds.x+(i%size+0.5)*bounds.z/size,"z":bounds.y+(floori(float(i)/size)+0.5)*bounds.w/size,"y":heights[i],"birth":clock,"life":rng.randf_range(100,200)/65.0,"phase":rng.randf()*TAU}
    flakes.append(f);spawned.append(f)
   flake_credit=minf(100,flake_credit-count)
 grain_credit+=float(job.get("earned_snow",0.0 if job.get("paused",false) else dt*intensity/60.0))*missing_counts[2]/2.3*4.0
 if pending_landings.size()>4096:pending_landings=pending_landings.slice(-4096)
 var grains:=mini(MAX_HELPER_BATCH if v8_bridge!=null else MAX_BATCH,floori(grain_credit)) if missing_counts[2]>0 else 0
 var helper_patch:=PackedInt32Array()
 if v8_bridge!=null and grains>0:
  helper_patch=v8_bridge.deposit(self,grains)
  if v8_bridge.failed:grains=0 # Retain earned work on helper failure.
 else:
  for j in grains:
   if not pending_landings.is_empty():
    var i:int=pending_landings[-1];pending_landings.resize(pending_landings.size()-1);deposit(i,true)
   else:deposit(sample_eligible())
 grain_credit=maxf(0,grain_credit-grains)
 deposited=grains

 if deposited>0:
  var after_progress:float=coat_progress/maxi(1,missing_counts[2])
  var deposited_layers:float=maxf(0,after_progress-before_progress)
  if before_progress>=3.0-0.000000001:deposited_layers=deposited*measured_layers/maxf(1,measured_grains)
  else:measured_layers+=deposited_layers;measured_grains+=deposited
  refill_tracks(deposited_layers)
 elif track_rebuild:refill_tracks(0)
 # Occupants resist refill, independently of the bounded/fading footstep history.
 for id in occupied_shapes:
  var shape:Dictionary=occupied_shapes[id];var point:Dictionary=occupied_contacts[id]
  var ix:=clampi(floori((point.x-bounds.x)*size/bounds.z),0,size-1)
  var iy:=clampi(floori((point.z-bounds.y)*size/bounds.w),0,size-1)
  var strength:=clampf((effective_depth(iy*size+ix)-point.clearance)/0.4572,0,1)
  for j in shape.pixels.size():
   var i:int=shape.pixels[j];var cut:=roundi(255*strength*shape.weights[j])
   if cut>coats[i*4+3]:coats[i*4+3]=cut;changed=true;dirty[i]=true;cut_dirty[i]=true
   track_pixels[i]=true
 for i in corpse_pixels:
  if effective_depth(i)>0 and coats[i*4+3]!=255:coats[i*4+3]=255;changed=true;dirty[i]=true;cut_dirty[i]=true
 var mask:PackedByteArray=constraint_data() if constraints_dirty else PackedByteArray()
 constraints_dirty=false
 var cut_indices:=PackedInt32Array(cut_dirty.keys());cut_dirty.clear()
 return {"depth_revision":depth_revision,"full_coats":full_coats,"cut_indices":cut_indices,"constraints":mask,"exposure":exposure if not mask.is_empty() else PackedByteArray(),"shelter_key":shelter_key,"data":PackedByteArray(),"helper_patch":helper_patch,"patch":take_patch(),"pending_grains":grain_credit,"clock":clock,"spawned":spawned,"reset":reset,"flakes":flakes.size(),"first_missing":missing_counts[0],"second_missing":missing_counts[1],"eligible":missing_counts[2],"compute_ms":(Time.get_ticks_usec()-start)/1000.0}


func update_shelter(trees:Array)->void:
 var key:=JSON.stringify(trees)
 if key==shelter_key:return
 constraints_dirty=true
 shelter_key=key;exposure.fill(255)
 for tree in trees:
  var radius:float=tree.radius;var reach:=radius*1.22
  var x0:=maxi(0,floori((tree.x-reach-bounds.x)/bounds.z*size));var x1:=mini(size-1,ceili((tree.x+reach-bounds.x)/bounds.z*size))
  var y0:=maxi(0,floori((tree.y-reach-bounds.y)/bounds.w*size));var y1:=mini(size-1,ceili((tree.y+reach-bounds.y)/bounds.w*size))
  for y in range(y0,y1+1):
   for x in range(x0,x1+1):
    var dx:float=bounds.x+(x+0.5)*bounds.z/size-tree.x;var dy:float=bounds.y+(y+0.5)*bounds.w/size-tree.y
    var angle:=atan2(dy,dx);var phase:float=tree.x*0.017+tree.y*0.031
    var edge:=1+0.12*sin(angle*3+phase)+0.065*sin(angle*7-phase)+0.025*sin(angle*13+phase*2)
    var d:=Vector2(dx,dy).length()/(radius*edge)
    exposure[y*size+x]=mini(exposure[y*size+x],roundi(255*smoothstep(tree.core,1.0,d)))
 if not eligible.is_empty():recount()
func stamp_foot(f:Dictionary)->void:
 var old:Dictionary=previous_feet.get(f.id,{})
 var ix:=clampi(floori((f.x-bounds.x)*size/bounds.z),0,size-1);var iy:=clampi(floori((f.z-bounds.y)*size/bounds.w),0,size-1);var slot:=(iy*size+ix)*4
 var depth:=effective_depth(iy*size+ix)
 f.contact=f.clearance<depth+0.006 and depth>0.0005
 previous_feet[f.id]=f.duplicate()
 if not f.contact:
  if f.get("occupied",false):occupied_shapes.erase(f.id)
  return
 var center:=Vector2(f.x,f.z)
 var join:bool=not old.is_empty() and old.get("contact",false) and f.time>old.time and f.time-old.time<=0.2 and center.distance_to(Vector2(old.x,old.z))<0.8*0.4921259843
 var turn:float=wrapf(f.angle-float(old.get("angle",f.angle)),-PI,PI)
 if not old.is_empty() and old.get("contact",false) and center.distance_to(Vector2(old.x,old.z))<0.001*0.4921259843 and absf(turn)<0.01 and f.clearance>=old.clearance-0.001 :return
 var steps:=maxi(1,maxi(ceili(center.distance_to(Vector2(old.x,old.z))/(0.07*0.4921259843)),ceili(absf(turn)/0.15))) if join else 1
 for step in range(1,steps+1):
  var at:=Vector2(old.x,old.z).lerp(center,float(step)/steps) if join else center
  var from:=Vector2(old.x,old.z).lerp(center,float(step-1)/steps) if join else center
  var angle:float=old.angle+turn*float(step)/steps if join else f.angle
  var c:float=cos(angle);var sn:float=sin(angle);var delta:=at-from
  var half:float=(f.length+absf(delta.x*c+delta.y*sn))*0.5
  var width:float=(f.width+absf(-delta.x*sn+delta.y*c))*0.5
  var reach:=sqrt(half*half+width*width)
  var ix_at:int=clampi(floori((at.x-bounds.x)*size/bounds.z),0,size-1);var iy_at:int=clampi(floori((at.y-bounds.y)*size/bounds.w),0,size-1)
  var strength:float=clampf((minf(depth,effective_depth(iy_at*size+ix_at))-f.clearance)/0.4572,0,1)
  at=(at+from)*0.5
  var cx:float=(at.x-bounds.x)*size/bounds.z;var cy:float=(at.y-bounds.y)*size/bounds.w;var radius:=reach*size/minf(bounds.z,bounds.w)+1
  var pixels:=PackedInt32Array();var weights:=PackedFloat32Array()
  for y in range(maxi(0,floori(cy-radius)),mini(size,ceili(cy+radius+1))):
   for x in range(maxi(0,floori(cx-radius)),mini(size,ceili(cx+radius+1))):
    var dx:=bounds.x+(x+0.5)*bounds.z/size-at.x;var dz:=bounds.y+(y+0.5)*bounds.w/size-at.y
    var u:float=(dx*c+dz*sn)/width;var v:float=(-dx*sn+dz*c)/width
    var d:=Vector2(maxf(absf(u)-(half/width-1),0),v).length()
    if d>=1:continue
    var i:=y*size+x
    var weight:float=1-smoothstep(0.65,1,d)
    pixels.append(i);weights.append(weight);track_pixels[i]=true
    var cut:float=strength*weight
    track_depths[i]=maxf(float(track_depths.get(i,0.0)),cut)
    var next:int=maxi(coats[i*4+3],roundi(255*cut))
    if next!=coats[i*4+3]:coats[i*4+3]=next;changed=true;dirty[i]=true;cut_dirty[i]=true

  track_records.append({"pixels":pixels,"weights":weights,"depth":strength,"index":iy_at*size+ix_at})
  if f.get("occupied",false):occupied_shapes[f.id]={"pixels":pixels,"weights":weights}
 if track_records.size()>4096:
  track_records=track_records.slice(-4096)
func refill_tracks(layers:float)->void:
 # New snow fills persistent cuts locally. Never reconstruct from a rolling log.
 if layers<=0:return
 for i:int in track_depths.keys():
  var depth:=maxf(0,float(track_depths[i])-layers/3.0*exposure[i]/255.0)
  var cut:=roundi(255*depth)
  if coats[i*4+3]!=cut:coats[i*4+3]=cut;changed=true;dirty[i]=true;cut_dirty[i]=true
  if depth<=0:track_depths.erase(i);track_pixels.erase(i)
  else:track_depths[i]=depth
 var retained:Array=[]
 for record:Dictionary in track_records:
  record.depth=maxf(0,float(record.depth)-layers/3.0*exposure[int(record.get("index",0))]/255.0)
  if record.depth>0.0001:retained.append(record)
 track_records=retained;track_rebuild=false
# Original projected final-pose triangles, unioned once; occupied cuts resist refill.
func stamp_body(triangles:PackedVector2Array)->void:
 for t in range(0,triangles.size()-2,3):
  var a:=triangles[t];var b:=triangles[t+1];var c:=triangles[t+2]
  var area:float=(b-a).cross(c-a)
  if absf(area)<0.0000001:continue
  var lo:=a.min(b).min(c);var hi:=a.max(b).max(c)
  var x0:=maxi(0,floori((lo.x-bounds.x)*size/bounds.z));var x1:=mini(size-1,ceili((hi.x-bounds.x)*size/bounds.z))
  var y0:=maxi(0,floori((lo.y-bounds.y)*size/bounds.w));var y1:=mini(size-1,ceili((hi.y-bounds.y)*size/bounds.w))
  for y in range(y0,y1+1):
   for x in range(x0,x1+1):
    var point:=Vector2(bounds.x+(x+0.5)*bounds.z/size,bounds.y+(y+0.5)*bounds.w/size)
    var u:float=(b-a).cross(point-a)/area;var v:float=(point-a).cross(c-a)/area
    if u>=0 and v>=0 and u+v<=1:corpse_pixels[y*size+x]=true
