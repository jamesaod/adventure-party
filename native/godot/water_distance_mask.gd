extends RefCounted
## Browser-equivalent 1024/128 round-segment stroke distance mask.
## 12 nested strokes, radius i*.015, gray round(radius/.25*255).
const SIZE=1024
const SCALE=8.0
var image:=Image.create(SIZE,SIZE,false,Image.FORMAT_RF)
var texture: ImageTexture
var records: Dictionary={}
var dirty:=false
var revision:=0
func _init() -> void:
 image.fill(Color.WHITE);texture=ImageTexture.create_from_image(image)
func put(id: int,segments: Array) -> void:
 records[id]=segments;dirty=true
func remove(id: int) -> void:
 if records.erase(id):dirty=true
func update() -> void:
 if not dirty:return
 dirty=false
 # Supersampled Euclidean distance to the union of round-capped segments.
 # Sparse touched pixels avoid a map-wide distance-transform per corpse.
 var pixels: Dictionary={}
 for segments in records.values():
  for segment in segments:
   var a: Vector2=segment[0];var b: Vector2=segment[1];var ab:=b-a;var length_squared:=ab.length_squared()
   var lo:=((a.min(b)-Vector2.ONE*0.25+Vector2.ONE*64)*SCALE).floor()
   var hi:=((a.max(b)+Vector2.ONE*0.25+Vector2.ONE*64)*SCALE).ceil()
   for y in range(maxi(0,int(lo.y)),mini(SIZE,int(hi.y)+1)):
    for x in range(maxi(0,int(lo.x)),mini(SIZE,int(hi.x)+1)):
     var key:=y*SIZE+x
     if not pixels.has(key):
      var samples:=PackedFloat32Array();samples.resize(16);samples.fill(1000);pixels[key]=samples
     var values: PackedFloat32Array=pixels[key]
     for sy in 4:
      for sx in 4:
       var point: Vector2=(Vector2(x+(sx+0.5)/4.0,y+(sy+0.5)/4.0)/SCALE)-Vector2.ONE*64
       var nearest:=a+ab*clampf((point-a).dot(ab)/maxf(0.0000001,length_squared),0,1)
       var index:=sy*4+sx;values[index]=minf(values[index],point.distance_to(nearest))
     pixels[key]=values
 image.fill(Color.WHITE)
 for key in pixels:
  var value:=1.0
  for i in range(12,0,-1):
   var radius:=i*0.015;var coverage:=0.0
   for distance in pixels[key]:if distance<=radius:coverage+=1.0/16.0
   value=lerpf(value,roundf(radius/0.25*255.0)/255.0,coverage)
  image.set_pixel(int(key)%SIZE,int(key)/SIZE,Color(value,value,value,1))
 texture.update(image);revision+=1
