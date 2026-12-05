extends Node
# One selector and one incident snowfall history. Retention is method-specific.
# Meshes are cached calibration snapshots;
# ground snow and its authoritative GPU textures are never read or rewritten.
const ROOT="res://generated/object-snow/"
const LEVELS=[1.,3.,6.,12.,18.]
var method:=0
var records:Dictionary={}
var cache:Dictionary={}
var calibration:Dictionary={}
var materials:Array[ShaderMaterial]=[]
var outdoor:Node3D
var clock:=0.
func prepare(owner_view:Node3D)->void:
 outdoor=owner_view
 for i in 5:
  var material:=ShaderMaterial.new();material.shader=load("res://object_snow.gdshader");materials.append(material)
 rebind()
func rebind()->void:
 if not is_instance_valid(outdoor) or not outdoor.has_node("Trees"):return
 var index:=0
 for tree in outdoor.get_node("Trees").get_children():
  var source_index:int=tree.get_meta("treegen_index",index)
  if not records.has(index):records[index]={"inches":0.,"mesh":null,"seed":preload("res://treegen_forest.gd").SEEDS[source_index%5],"key":""}
  var record:Dictionary=records[index]
  record.mesh=null;record.key=""
  record.snow_id=tree.get_meta("snow_id",preload("res://treegen_forest.gd").snow_key(source_index))
  if not record.snow_id.is_empty() and (outdoor.season=="Winter" or tree.get_meta("evergreen",false)) and outdoor.treegen_test_enabled:
   var instance:=MeshInstance3D.new();instance.name="ObjectSnow";tree.add_child(instance);instance.material_override=materials[index%5];instance.extra_cull_margin=1.
   instance.set_instance_shader_parameter("wind_origin",tree.position)
   for child in tree.find_children("*","MeshInstance3D",true,false):
    if child!=instance:
     instance.set_instance_shader_parameter("wind_height",child.get_instance_shader_parameter("wind_height"));break
   record.mesh=instance
  index+=1
 refresh()
func select(value:int)->void:
 if value not in [0,1]:return
 method=value;refresh()
func command(kind:String,value:Variant=null)->void:
 for record in records.values():
  if kind=="clear":record.inches=0.
  elif kind=="depth" and is_instance_valid(record.mesh):record.inches=clampf(float(record.inches)+float(value)*6.,0.,18.)
 refresh()
func _process(delta:float)->void:
 if not is_instance_valid(outdoor) or not is_instance_valid(outdoor.snow_system):return
 var snow=outdoor.snow_system
 if not snow.ready_field or snow.paused:return
 var dose:float=minf(delta,.25)*snow.intensity*.01
 if dose<=0:return
 for record in records.values():
  if is_instance_valid(record.mesh):record.inches=minf(18.,float(record.inches)+dose)
 clock+=delta
 if clock>=.1:clock=0.;refresh()
func mesh_for(key:String)->ArrayMesh:
 if cache.has(key):return cache[key]
 var mesh:ArrayMesh=load(ROOT+key+".res")
 assert(mesh!=null and mesh.get_surface_count()==1)
 cache[key]=mesh;return mesh
func volume_at(seed:Variant,depth:float)->float:
 var id:String=seed if seed is String else "maple-%d"%seed
 if not calibration.has(id):calibration[id]=JSON.parse_string(FileAccess.get_file_as_string(ROOT+id+".json")).levels
 var previous_depth:=0.;var previous_volume:=0.
 for entry in calibration[id]:
  var upper:float=entry.inches;var amount:float=entry.retainedVolume if method==0 else entry.roundedVolume
  if depth<=upper:return lerpf(previous_volume,amount,clampf((depth-previous_depth)/(upper-previous_depth),0.,1.))
  previous_depth=upper;previous_volume=amount
 return previous_volume
func refresh()->void:
 for record in records.values():
  if not is_instance_valid(record.mesh):continue
  var depth:float=record.inches;record.mesh.visible=depth>.001
  if depth<=.001:continue
  var level:=0
  while level<LEVELS.size()-1 and depth>LEVELS[level]:level+=1
  var key:String="%s-%s-%d"%[record.snow_id,"settled" if method==0 else "rounded",int(LEVELS[level])]
  if record.key!=key:record.mesh.mesh=mesh_for(key);record.key=key
  record.mesh.set_instance_shader_parameter("snow_fraction",clampf(volume_at(record.snow_id,depth)/maxf(.00000001,volume_at(record.snow_id,LEVELS[level])),0.,1.))
func total_dose()->float:
 var amount:=0.
 for record in records.values():amount+=float(record.inches)
 return amount
