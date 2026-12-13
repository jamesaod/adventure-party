extends Node
# Packed GPU map: R live contact, G persistent compression, BA bend direction.
# History is owned by lazily allocated 4-world-unit CPU tiles; the packed image
# is a fixed upload buffer. Only changed contact footprints are rasterized.
const SIZE=1024
const SPAN=128.0
const TILE=32
var image:=Image.create(SIZE,SIZE,false,Image.FORMAT_RGBA8)
var texture:ImageTexture
var previous:Array=[]
var revision:=0
var tiles:Dictionary={}
var actors_previous:Dictionary={}
func _init()->void:
 image.fill(Color(0,0,.5,.5));texture=ImageTexture.create_from_image(image)
func bounds(record:Vector4)->Rect2i:
 var center:=Vector2(record.x+SPAN*.5,record.y+SPAN*.5)*SIZE/SPAN
 var radius:float=record.z*SIZE/SPAN
 var lo:=Vector2i(maxi(0,floori(center.x-radius-1)),maxi(0,floori(center.y-radius-1)))
 var hi:=Vector2i(mini(SIZE,ceili(center.x+radius+1)),mini(SIZE,ceili(center.y+radius+1)))
 return Rect2i(lo,(hi-lo).max(Vector2i.ZERO))
func coverage(record:Vector4,x:int,y:int)->float:
 var center:=Vector2(record.x+SPAN*.5,record.y+SPAN*.5)*SIZE/SPAN
 var radius:float=maxf(.001,record.z*SIZE/SPAN)
 return (1.-smoothstep(.8,1.,maxf(0.,Vector2(x+.5,y+.5).distance_to(center)-.5)/radius))*record.w
func update_actors(actors:Array)->void:
 var stamp:int=preload("res://combat_profiler.gd").start()
 _profiled_update_actors(actors)
 preload("res://combat_profiler.gd").finish("Grass / contact mask",stamp)

func _profiled_update_actors(actors:Array)->void:
 var records:Array=[];var pending:Dictionary={};var present:Dictionary={}
 for actor in actors:
  if not is_instance_valid(actor):continue
  var contacts:Array=actor.grass_contacts()
  records.append_array(contacts)
  var id:int=actor.get_instance_id();present[id]=true
  var position:Vector2=Vector2(actor.global_position.x,actor.global_position.z)
  var old:Dictionary=actors_previous.get(id,{})
  var width:=.04
  for contact in contacts:width=maxf(width,float(contact.z))
  var offset:Vector2=position-old.get("position",position)
  var fallen:bool=actor.action=="death" or "prone" in actor.action
  var changed:bool=old.is_empty() or contacts!=old.get("contacts",[])
  var stamp:bool=changed and (old.is_empty() or offset.length()>=width*.6 or (not contacts.is_empty() and old.get("contacts",[]).is_empty()) or fallen)
  if stamp:
   var direction:Vector2=offset.normalized()
   if direction.length_squared()<.01:
    var forward:Vector3=-actor.global_transform.basis.z
    direction=Vector2(forward.x,forward.z).normalized()
   for contact in contacts:
    var rect:Rect2i=bounds(contact)
    for y in range(rect.position.y,rect.end.y):
     for x in range(rect.position.x,rect.end.x):
      var c:float=coverage(contact,x,y)
      if c<.1:continue
      var key:int=y*SIZE+x
      # Union overlapping foot/body brushes before accumulating a single visit.
      if not pending.has(key) or c>pending[key].strength:
       pending[key]={"strength":c,"direction":direction,"fallen":fallen}
   actors_previous[id]={"position":position,"contacts":contacts}
  elif contacts.is_empty():actors_previous[id]={"position":position,"contacts":[]}
 for id in actors_previous.keys():
  if not present.has(id):actors_previous.erase(id)
 if records==previous and pending.is_empty():return
 # Clear only former live footprints, preserving the history channels.
 for record in previous:
  var rect:Rect2i=bounds(record)
  for y in range(rect.position.y,rect.end.y):
   for x in range(rect.position.x,rect.end.x):
    var pixel:=image.get_pixel(x,y);pixel.r=0.;image.set_pixel(x,y,pixel)
 for record in records:
  var rect:Rect2i=bounds(record)
  for y in range(rect.position.y,rect.end.y):
   for x in range(rect.position.x,rect.end.x):
    var pixel:=image.get_pixel(x,y);pixel.r=maxf(pixel.r,coverage(record,x,y));image.set_pixel(x,y,pixel)
 for key in pending:
  var x:int=key%SIZE;var y:int=key/SIZE
  var tile_key:=Vector2i(x/TILE,y/TILE)
  if not tiles.has(tile_key):
   var tile:=Image.create(TILE,TILE,false,Image.FORMAT_RGB8);tile.fill(Color(0,.5,.5));tiles[tile_key]=tile
  var tile:Image=tiles[tile_key];var old:=tile.get_pixel(x%TILE,y%TILE)
  var visit:Dictionary=pending[key]
  var floor_strength:float=(.72 if visit.fallen else .60)*visit.strength
  var compression:float=minf(.88,maxf(floor_strength,old.r+.075*visit.strength*(1.-old.r)))
  var dir:Vector2=visit.direction
  var value:=Color(compression,dir.x*.5+.5,dir.y*.5+.5)
  tile.set_pixel(x%TILE,y%TILE,value)
  var pixel:=image.get_pixel(x,y);pixel.g=value.r;pixel.b=value.g;pixel.a=value.b;image.set_pixel(x,y,pixel)
 previous=records;texture.update(image);revision+=1
