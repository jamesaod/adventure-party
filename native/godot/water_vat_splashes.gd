extends Node3D
# Shared half-float VAT textures; no per-impact node/material allocations.
const SCALE=preload("res://render_scale.gd").AUTHORED_TO_WORLD
const LIMIT:=48
const PER_VARIANT:=48
var variants:Dictionary={}
var active:Array=[]
var emitted:=0
var culled:=0
var sequence:=0
var texture_bytes:=0
func prepare(channel:Texture2D,bounds:Vector4,level:float)->void:
 var manifest:Array=JSON.parse_string(FileAccess.get_file_as_string("res://generated/water-vat/manifest.json"))
 for meta in manifest:
  var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
  var vertices:=PackedVector3Array();var normals:=PackedVector3Array();var ids:=PackedVector2Array()
  for i in int(meta.vertices):
   vertices.append(Vector3(float(i%3)*.001,float((i+1)%3)*.001,0));normals.append(Vector3.UP);ids.append(Vector2(i,0))
  arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TEX_UV2]=ids
  var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
  mesh.custom_aabb=AABB(Vector3(-1.,0.,-1.5),Vector3(2.,2.,3.))
  var material:=ShaderMaterial.new();material.shader=preload("res://water_vat.gdshader");material.render_priority=1
  for kind in ["position","normal"]:
   var bytes:=FileAccess.get_file_as_bytes("res://generated/water-vat/"+str(meta.id)+"/splash-"+kind+".bin")
   texture_bytes+=bytes.size()
   var image:=Image.create_from_data(int(meta.width),int(meta.height),false,Image.FORMAT_RGBAH,bytes)
   material.set_shader_parameter("positions" if kind=="position" else "normals",ImageTexture.create_from_image(image))
  material.set_shader_parameter("texture_size",Vector2(meta.width,meta.height));material.set_shader_parameter("rows",float(meta.rows))
  material.set_shader_parameter("channel",channel);material.set_shader_parameter("stream_bounds",bounds)
  material.set_shader_parameter("water_level",level);material.set_shader_parameter("vertical_scale",SCALE)
  var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true;mm.mesh=mesh;mm.instance_count=PER_VARIANT;mm.visible_instance_count=0
  var view:=MultiMeshInstance3D.new();view.multimesh=mm;view.material_override=material;view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;view.extra_cull_margin=2.
  add_child(view);variants[str(meta.id)]={"meta":meta,"view":view}
 set_process(false)
func emit_at(point:Vector3,velocity:Vector3,area:float,_depth:float,_withdrawal:bool=false)->void:
 var camera:=get_viewport().get_camera_3d()
 if camera!=null and camera.global_position.distance_squared_to(point)>10000.:culled+=1;return
 if camera!=null and camera.projection==Camera3D.PROJECTION_ORTHOGONAL and camera.size>60.:culled+=1;return
 var key:String="lab-run"
 var meta:Dictionary=variants[key].meta
 var start:int=int(meta.active_start)
 var end:int=int(meta.active_end)
 var same:Array=active.filter(func(e):return e.key==key)
 if same.size()>=PER_VARIANT:active.erase(same[0])
 if active.size()>=LIMIT:active.pop_front()
 # Typical 0.19 x 0.38 m foot proxy, scaled to the actual posed foot area.
 var scale_factor:float=clampf(sqrt(maxf(area,.0001)/(.19*.38)),SCALE*.4,SCALE*4.)
 var heading:float=atan2(-velocity.x,-velocity.z)
 active.append({"offset":Vector2.ZERO,"key":key,"age":0.,"start":start,"life":float(end-start+1)/float(meta.fps),"transform":Transform3D(Basis(Vector3.UP,heading).scaled(Vector3.ONE*scale_factor),point)})
 emitted+=1;set_process(true);sync()
func _process(delta:float)->void:
 for event in active:event.age+=delta
 active=active.filter(func(event):return event.age<event.life)
 sync();set_process(not active.is_empty())
func sync()->void:
 var counts:Dictionary={}
 for key in variants:counts[key]=0
 for event in active:
  var data:Dictionary=variants[event.key];var mm:MultiMesh=data.view.multimesh;var index:int=counts[event.key]
  mm.set_instance_transform(index,event.transform)
  var fade:float=minf(1.,(event.life-event.age)*12.)
  mm.set_instance_custom_data(index,Color(event.start+floor(event.age*float(data.meta.fps)),fade,event.offset.x,event.offset.y))
  counts[event.key]+=1
 for key in variants:variants[key].view.multimesh.visible_instance_count=counts[key]
