extends RefCounted
const SCALE=preload("res://render_scale.gd").AUTHORED_TO_WORLD
const Field=preload("res://outdoor_field.gd")
const Bounds=Rect2(-35,-12.2057714,40,40)
const SIZE=256
func sample_map(im:Image,p:Vector2)->Color:
 var q=(p-Bounds.position)/Bounds.size*SIZE-Vector2(0.5,0.5)
 var x=int(floor(q.x));var y=int(floor(q.y));var f=q-Vector2(x,y)
 return im.get_pixel(clampi(x,0,SIZE-1),clampi(y,0,SIZE-1)).lerp(im.get_pixel(clampi(x+1,0,SIZE-1),clampi(y,0,SIZE-1)),f.x).lerp(im.get_pixel(clampi(x,0,SIZE-1),clampi(y+1,0,SIZE-1)).lerp(im.get_pixel(clampi(x+1,0,SIZE-1),clampi(y+1,0,SIZE-1)),f.x),f.y)
func build(trees:Array,mesh_bounds:Dictionary,representation:int=0)->Dictionary:
 var weights=Image.create(SIZE,SIZE,false,Image.FORMAT_RGBAF)
 var noise=FastNoiseLite.new();noise.seed=7182;noise.frequency=0.34/SCALE
 for y in SIZE:
  for x in SIZE:
   var p=Bounds.position+(Vector2(x,y)+Vector2(0.5,0.5))/SIZE*Bounds.size
   var forest=preload("res://ground_profiles.gd").canopy(p.x,p.y,trees)
   forest=smoothstep(0.12,0.85,forest)
   var water=Field.sample(p.x,p.y)
   var wet=clampf(maxf(water.x/0.10,water.y/0.015),0,1)
   var dry=(1.0-smoothstep(-26.0,-17.0,p.x+noise.get_noise_2d(p.x*0.25,p.y*0.25)*2.0))*(1.0-forest)*(1.0-wet)
   var wood=forest*(1.0-wet)
   weights.set_pixel(x,y,Color(dry,maxf(0,1-dry-wood-wet),wet,wood))
 var rng=RandomNumberGenerator.new();rng.seed=9943
 var groups:Dictionary={};var species_counts={}
 # Source lab: 3600 attempts / 48 square metres, scaled into battlefield units.
 var attempts=int(Bounds.get_area()*75.0/(SCALE*SCALE))
 for i in attempts:
  var p=Bounds.position+Vector2(rng.randf(),rng.randf())*Bounds.size
  var water=Field.sample(p.x,p.y)
  if water.y>0.001 or water.x>0.10 or Field.wear_at(p.x,p.y)>0.35:continue
  var w=sample_map(weights,p);var selector=rng.randf();var biome=0 if selector<w.r else (1 if selector<w.r+w.g else (2 if selector<w.r+w.g+w.b else 3))
  var patch=noise.get_noise_2d(p.x,p.y)
  var kind=0
  if rng.randf()<0.68+patch*0.12 and (biome!=3 or rng.randf()<0.10):
   kind=0
  else:
   # Companion density from the source's independent 75/160-attempt passes.
   if rng.randf()>(0.085 if biome==3 else 0.045):continue
   kind=2
   if biome==0 and rng.randf()>0.18:continue
   if biome==1:kind=3 if rng.randf()<0.45 else 2
   if biome==2:kind=5 if w.b>0.25 else 2
   if biome==3:kind=4 if rng.randf()<0.55 else 2
  var variant=rng.randi_range(0,3);var index=kind*4+variant
  var scale_value=rng.randf_range(0.65,1.25) if kind==0 else rng.randf_range(0.65,1.15)
  if biome==0 and kind==0:scale_value*=0.95+patch*0.08
  var blend=clampf(0.48+noise.get_noise_2d(p.x*0.12,p.y*0.12)*0.12,0,1)
  var tint=Color("89934c").lerp(Color("728443"),blend).srgb_to_linear()*w.r+Color("91a64d").lerp(Color("638439"),blend).srgb_to_linear()*w.g+Color("879e48").lerp(Color("5b803c"),blend).srgb_to_linear()*w.b+Color("879f49").lerp(Color("5c7e36"),blend).srgb_to_linear()*w.a
  if kind==3:tint=Color("6a8a3b").srgb_to_linear()
  if kind==4:tint=Color("8fac50").lerp(Color("628839"),blend).srgb_to_linear()
  tint*=rng.randf_range(0.92,1.08)*(1.0-0.22*w.a)
  add_plant(groups,index,p,scale_value,tint,rng,mesh_bounds)
  species_counts[kind]=species_counts.get(kind,0)+1
 # Original lab forest litter density: 650 / 144 square metres.
 for i in int(Bounds.get_area()*650.0/144.0/(SCALE*SCALE)):
  var p=Bounds.position+Vector2(rng.randf(),rng.randf())*Bounds.size
  if rng.randf()>sample_map(weights,p).a or Field.wear_at(p.x,p.y)>0.35 or Field.sample(p.x,p.y).length()>0.025:continue
  add_plant(groups,24,p,1.0,Color("8a633b").lerp(Color("55432b"),rng.randf()).srgb_to_linear(),rng,mesh_bounds)
  species_counts[6]=species_counts.get(6,0)+1
 if representation>0:
  var expanded:Dictionary={};var blade_rng=RandomNumberGenerator.new();blade_rng.seed=19283
  var copies=5 if representation==1 else 11
  for key in groups:
   var data:Dictionary=groups[key]
   if key.z>=4:
    expanded[key]=data
    continue
   var buffer:PackedFloat32Array=data.buffer
   var center=Vector3(key.x*4+2,0,key.y*4+2)
   for n in data.count:
    var o=n*16;var root=Vector2(buffer[o+3]+center.x,buffer[o+11]+center.z)
    var size=Vector3(buffer[o],buffer[o+4],buffer[o+8]).length()/SCALE
    var tint=Color(buffer[o+12],buffer[o+13],buffer[o+14])
    for blade in copies:
     # Source clumps spread their roots within 6.5 cm; preserve that footprint.
     var p=root+Vector2.from_angle(blade_rng.randf()*TAU)*blade_rng.randf_range(0,0.065)*SCALE*size
     add_plant(expanded,4+blade_rng.randi_range(0,3),p,size,tint,blade_rng,mesh_bounds)
  species_counts[1]=species_counts.get(0,0)*copies;species_counts.erase(0)
  groups=expanded
 return {"weights":weights,"groups":groups,"species":species_counts}
func add_plant(groups:Dictionary,index:int,p:Vector2,size:float,tint:Color,rng:RandomNumberGenerator,mesh_bounds:Dictionary):
 var cell=Vector2i(floori(p.x/4.0),floori(p.y/4.0));var key=Vector3i(cell.x,cell.y,index)
 if not groups.has(key):groups[key]={"buffer":PackedFloat32Array(),"bounds":AABB(),"count":0}
 var data:Dictionary=groups[key]
 var center=Vector3(cell.x*4+2,0,cell.y*4+2)
 var tr=Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*SCALE*size),Vector3(p.x,Field.elevation(p.x,p.y)+(0.008 if index==24 else 0.0),p.y)-center)
 var b=tr.basis;var o=tr.origin
 data.buffer.append_array(PackedFloat32Array([b.x.x,b.y.x,b.z.x,o.x,b.x.y,b.y.y,b.z.y,o.y,b.x.z,b.y.z,b.z.z,o.z,tint.r,tint.g,tint.b,1]))
 var box:AABB=tr*mesh_bounds[index];data.bounds=box if data.count==0 else data.bounds.merge(box);data.count+=1
