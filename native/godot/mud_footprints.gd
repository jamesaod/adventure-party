extends Node3D
signal foot_disturbed(contact:Dictionary)
signal water_step(contact:Dictionary)
const Field=preload("res://outdoor_field.gd")
const SPAN:=4.0
const SIZE:=128
var ground_material:ShaderMaterial
var pages:=Image.create(32,32,false,Image.FORMAT_R8)
var page_texture:ImageTexture
var sync_elapsed:=0.
var parameters:Dictionary={}
var channel:Texture2D
var enabled:=true
var tiles:Dictionary={}
var feet:Dictionary={}
var movement_positions:Dictionary={}
var elapsed:=0.
var uploads:=0

func clear()->void:
 for tile in tiles.values():tile.node.queue_free()
 tiles.clear();feet.clear()
 pages.fill(Color.BLACK)
 if page_texture:page_texture.update(pages)
func set_enabled(value:bool)->void:
 enabled=value;visible=value;feet.clear()
 if ground_material:ground_material.set_shader_parameter("mud_enabled",value)
func eligible(x:float,z:float)->bool:
 var s:Vector2=Field.sample(x,z)
 return s.x>.008 or s.y>.001
func new_tile(key:Vector2i)->Dictionary:
 var image:=Image.create(SIZE,SIZE,false,Image.FORMAT_RG8);image.fill(Color(0,0,0,1))
 var texture:=ImageTexture.create_from_image(image)
 var mesh:=ArrayMesh.new();var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
 var vertices:=PackedVector3Array();var normals:=PackedVector3Array();var uvs:=PackedVector2Array();var indices:=PackedInt32Array()
 for z in SIZE+1:
  for x in SIZE+1:
   var p:=Vector2(key.x*SPAN+x*SPAN/SIZE,key.y*SPAN+z*SPAN/SIZE)
   vertices.append(Vector3(p.x,Field.elevation(p.x,p.y),p.y));normals.append(Vector3.UP);uvs.append(Vector2(float(x)/SIZE,float(z)/SIZE))
 for z in SIZE:
  for x in SIZE:
   var i:=z*(SIZE+1)+x;indices.append_array([i,i+1,i+SIZE+1,i+1,i+SIZE+2,i+SIZE+1])
 arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TEX_UV]=uvs;arrays[Mesh.ARRAY_INDEX]=indices
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 var material:ShaderMaterial=ground_material.duplicate()
 material.set_shader_parameter("mud_patch",true);material.set_shader_parameter("mud_impressions",texture);material.set_shader_parameter("mud_origin",Vector2(key.x*SPAN,key.y*SPAN))
 var node:=MeshInstance3D.new();node.mesh=mesh;node.material_override=material;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;node.extra_cull_margin=.05;add_child(node)
 var tile:Dictionary={"image":image,"texture":texture,"node":node,"dirty":false}
 tiles[key]=tile
 pages.set_pixel(key.x+16,key.y+16,Color.WHITE);page_texture.update(pages)
 return tile
func stamp(contact:Dictionary)->void:
 if not enabled or not eligible(contact.x,contact.z):return
 var length:float=maxf(.025,float(contact.length));var width:float=maxf(.015,float(contact.width))
 var radius:float=maxf(length,width)*.65
 var low:=Vector2i(floori((contact.x-radius)/SPAN),floori((contact.z-radius)/SPAN))
 var high:=Vector2i(floori((contact.x+radius)/SPAN),floori((contact.z+radius)/SPAN))
 var c:float=cos(contact.angle);var s:float=sin(contact.angle)
 for tz in range(low.y,high.y+1):
  for tx in range(low.x,high.x+1):
   var key:=Vector2i(tx,tz)
   if tx< -16 or tx>=16 or tz< -16 or tz>=16:continue
   var tile:Dictionary=tiles.get(key,{})
   for y in range(maxi(0,floori((contact.z-radius-tz*SPAN)*SIZE/SPAN)),mini(SIZE,ceili((contact.z+radius-tz*SPAN)*SIZE/SPAN))):
    for x in range(maxi(0,floori((contact.x-radius-tx*SPAN)*SIZE/SPAN)),mini(SIZE,ceili((contact.x+radius-tx*SPAN)*SIZE/SPAN))):
     var wx:float=tx*SPAN+(x+.5)*SPAN/SIZE;var wz:float=tz*SPAN+(y+.5)*SPAN/SIZE
     var dx:float=wx-contact.x;var dz:float=wz-contact.z
     var q:=Vector2((dx*c+dz*s)/(length*.5),(-dx*s+dz*c)/(width*.5))
     var distance:float=q.length()
     if distance>1.2 or not eligible(wx,wz):continue
     var cut:float=1.-smoothstep(.65,1.,distance)
     var rim:float=(1.-smoothstep(.10,.23,absf(distance-1.02)))*.6
     if maxf(cut,rim)<.02:continue
     if tile.is_empty():tile=new_tile(key)
     var old:Color=tile.image.get_pixel(x,y)
     var value:=Color(maxf(old.r,cut),maxf(old.g,rim),0,1)
     if value!=old:tile.image.set_pixel(x,y,value);tile.dirty=true
func flush()->void:
 for tile in tiles.values():
  if tile.dirty:tile.texture.update(tile.image);tile.dirty=false;uploads+=1
func update_actors(actors:Array,delta:float)->void:
 var stamp:int=preload("res://combat_profiler.gd").start()
 _profiled_update_actors(actors,delta)
 preload("res://combat_profiler.gd").finish("Mud / footprint deformation",stamp)

func _profiled_update_actors(actors:Array,delta:float)->void:
 elapsed+=delta;sync_elapsed+=delta
 if sync_elapsed>=.25:sync_elapsed=0.;sync_materials()
 if elapsed<.05:return
 var interval:float=elapsed
 elapsed=0.
 var moving:Dictionary={}
 var present:Dictionary={}
 for actor in actors:
  if actor.action!="move":continue
  var actor_id:int=actor.get_instance_id()
  moving[actor_id]=true
  var position_now:Vector3=actor.global_position
  var velocity:Vector3=(position_now-movement_positions.get(actor_id,position_now))/interval
  movement_positions[actor_id]=position_now
  for contact in actor.snow_contacts():
   present[contact.id]=true
   var p:=Vector2(contact.x,contact.z);var old:Dictionary=feet.get(contact.id,{})
   var down:bool=contact.clearance<=.035
   if down and (old.is_empty() or not old.down or p.distance_to(old.position)>maxf(.06,contact.length*.8)):
    contact["movement_velocity"]=velocity
    water_step.emit(contact)
    if enabled:stamp(contact);foot_disturbed.emit(contact)
    feet[contact.id]={"down":true,"position":p}
   elif not down:feet[contact.id]={"down":false,"position":p}
 for id in movement_positions.keys():
  if not moving.has(id):movement_positions.erase(id)
 for id in feet.keys():
  if not present.has(id):feet.erase(id)
 flush()
func prepare(material:ShaderMaterial)->void:
 ground_material=material;pages.fill(Color.BLACK);page_texture=ImageTexture.create_from_image(pages)
 material.set_shader_parameter("mud_pages",page_texture);material.set_shader_parameter("mud_enabled",true)
func sync_materials()->void:
 for uniform in ground_material.shader.get_shader_uniform_list():
  var name:String=uniform.name
  if name.begins_with("mud_"):continue
  var value=ground_material.get_shader_parameter(name)
  if parameters.has(name) and parameters[name]==value:continue
  parameters[name]=value
  for tile in tiles.values():tile.node.material_override.set_shader_parameter(name,value)
