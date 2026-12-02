extends Node
# Small encounter-owned coverage mask. CPU work scales with actors, never blades.
const SIZE=1024
const SPAN=128.0
var image:=Image.create(SIZE,SIZE,false,Image.FORMAT_R8)
var texture: ImageTexture
var previous: Array=[]
var revision:=0
func _init() -> void:
 image.fill(Color.BLACK)
 texture=ImageTexture.create_from_image(image)
func update_actors(actors: Array) -> void:
 var records: Array=[]
 for actor in actors:
  if not is_instance_valid(actor):continue
  records.append_array(actor.grass_contacts())
 if records==previous:return
 previous=records;image.fill(Color.BLACK)
 for record in records:
  var center:=Vector2(record.x+SPAN*0.5,record.y+SPAN*0.5)*SIZE/SPAN
  var radius: float=record.z*SIZE/SPAN
  for y in range(maxi(0,int(floor(center.y-radius-1))),mini(SIZE,int(ceil(center.y+radius+1)))):
   for x in range(maxi(0,int(floor(center.x-radius-1))),mini(SIZE,int(ceil(center.x+radius+1)))):
    var distance:=Vector2(x+0.5,y+0.5).distance_to(center)/radius
    var coverage: float=(1.0-smoothstep(0.55,1.0,distance))*record.w
    if coverage>image.get_pixel(x,y).r:image.set_pixel(x,y,Color(coverage,0,0,1))
 texture.update(image);revision+=1
