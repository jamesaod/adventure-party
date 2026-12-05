extends RefCounted
const Rules=preload("res://movement_rules.gd")
const BOUNDS=Vector4(-12,-12,24,24)
var texture:ImageTexture
func build()->void:
 var image:=Image.create(256,256,false,Image.FORMAT_RGBA8)
 var offsets:Array=[Vector2i.ZERO];offsets.append_array(Rules.DIRS)
 for y in 256:
  for x in 256:
   var p:=Vector2(-12+(x+0.5)*24/256.0,-12+(y+0.5)*24/256.0)
   # Low-amplitude continuous warp avoids ruler-straight material edges.
   var w:=p+Vector2(sin(p.y*2.1+p.x*0.7),sin(p.x*1.7-p.y*0.6))*0.12
   var cell:=Rules.from_world(Vector3(w.x,0,w.y))
   var weights:=Vector3.ZERO
   for offset:Vector2i in offsets:
    var c:Vector2i=cell+offset;var center:=Rules.world(c)
    var distance:=w.distance_to(Vector2(center.x,center.z))
    var influence:=pow(maxf(0.0,1.0-distance/1.65),3.0)
    var kind:=0
    if maxi(absi(c.x),maxi(absi(c.y),absi(c.x+c.y)))<=4:
     if c.x==0:kind=1
     elif c.x>0 and c.y>=-2:kind=2
    weights[kind]+=influence
   weights/=maxf(weights.x+weights.y+weights.z,0.00001)
   var area:=1.0-smoothstep(8.0,10.0,p.length())
   image.set_pixel(x,y,Color(weights.x,weights.y,weights.z,area))
 texture=ImageTexture.create_from_image(image)
