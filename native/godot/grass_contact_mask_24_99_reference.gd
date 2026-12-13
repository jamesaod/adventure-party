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
var upload_rect:=Rect2i()
var texture_rect:=Rect2i(0,0,SIZE,SIZE)
var tiles:Dictionary={}
var actors_previous:Dictionary={}
var brush_cache:Dictionary={}
var live_pixels:Dictionary={}
# Exact per-contact brushes; no quantized positions, throttling, or trail decay.
func brush(contact:Vector4)->Dictionary:
 if brush_cache.has(contact):return brush_cache[contact]
 var pixels:Dictionary={}
 var rect:=bounds(contact)
 var center:=Vector2(contact.x+SPAN*.5,contact.y+SPAN*.5)*SIZE/SPAN
 var radius:float=maxf(.001,contact.z*SIZE/SPAN)
 for y in range(rect.position.y,rect.end.y):
  for x in range(rect.position.x,rect.end.x):
   var c:float=(1.-smoothstep(.8,1.,maxf(0.,Vector2(x+.5,y+.5).distance_to(center)-.5)/radius))*contact.w
   if c>0.:pixels[y*SIZE+x]=c
 return pixels
func _init()->void:
 image.fill(Color(0,0,.5,.5));texture=ImageTexture.create_from_image(image)
 set_upload_mapping()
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
 var next_brushes:Dictionary={};var next_live:Dictionary={}
 for actor in actors:
  if not is_instance_valid(actor):continue
  var contacts:Array=actor.grass_contacts()
  records.append_array(contacts)
  for contact in contacts:
   var rect:=bounds(contact)
   if rect.has_area():upload_rect=upload_rect.merge(rect) if upload_rect.has_area() else rect
  var actor_pixels:Dictionary={}
  for contact in contacts:
   var pixels:Dictionary=next_brushes.get(contact,{})
   if not next_brushes.has(contact):pixels=brush(contact);next_brushes[contact]=pixels
   for key in pixels:
    var c:float=pixels[key]
    if c>float(actor_pixels.get(key,0.)):actor_pixels[key]=c
    if c>float(next_live.get(key,0.)):next_live[key]=c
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
   for key in actor_pixels:
    var c:float=actor_pixels[key]
    if c<.1:continue
    if not pending.has(key) or c>pending[key].strength:
     pending[key]={"strength":c,"direction":direction,"fallen":fallen}
   actors_previous[id]={"position":position,"contacts":contacts}
  elif contacts.is_empty():actors_previous[id]={"position":position,"contacts":[]}
 for id in actors_previous.keys():
  if not present.has(id):actors_previous.erase(id)
 brush_cache=next_brushes
 if records==previous and pending.is_empty():return
 var changed_pixels:=false
 # Update the union once, preserving all persistent channels and overlapping actors.
 for key in live_pixels:
  if next_live.has(key):continue
  var x:int=key%SIZE;var y:int=key/SIZE
  var pixel:=image.get_pixel(x,y)
  if pixel.r!=0.:pixel.r=0.;image.set_pixel(x,y,pixel);changed_pixels=true
 for key in next_live:
  if live_pixels.get(key,-1.)==next_live[key]:continue
  var x:int=key%SIZE;var y:int=key/SIZE
  var old_pixel:=image.get_pixel(x,y);var pixel:=old_pixel;pixel.r=next_live[key]
  image.set_pixel(x,y,pixel)
  if image.get_pixel(x,y)!=old_pixel:changed_pixels=true
 live_pixels=next_live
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
  var old_pixel:=image.get_pixel(x,y);var pixel:=old_pixel;pixel.g=value.r;pixel.b=value.g;pixel.a=value.b;image.set_pixel(x,y,pixel)
  if image.get_pixel(x,y)!=old_pixel:changed_pixels=true
 previous=records
 if changed_pixels:
  var upload_stamp:int=preload("res://combat_profiler.gd").start()
  # Preserve texel resolution, all history, and a neutral filtering border. Grow only.
  var padded:=upload_rect.grow(2)
  var lo:=Vector2i(floori(float(padded.position.x)/TILE)*TILE,floori(float(padded.position.y)/TILE)*TILE)
  var hi:=Vector2i(ceili(float(padded.end.x)/TILE)*TILE,ceili(float(padded.end.y)/TILE)*TILE)
  var region:=Rect2i(lo,hi-lo).intersection(Rect2i(0,0,SIZE,SIZE))
  var data:Image=image if region==Rect2i(0,0,SIZE,SIZE) else image.get_region(region)
  if region!=texture_rect:
   texture.set_image(data);texture_rect=region;set_upload_mapping()
  else:texture.update(data)
  revision+=1
  preload("res://combat_profiler.gd").finish("Grass / contact upload",upload_stamp)
func set_upload_mapping()->void:
 RenderingServer.global_shader_parameter_set("grass_contact_region",Vector4(float(texture_rect.position.x)/SIZE,float(texture_rect.position.y)/SIZE,float(texture_rect.size.x)/SIZE,float(texture_rect.size.y)/SIZE))
