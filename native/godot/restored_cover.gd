extends Node3D
var worker:=Thread.new()
var generator=preload("res://restored_cover_worker.gd").new()
var meshes:Dictionary={}
var reduced_meshes:Dictionary={}
var material:ShaderMaterial
var ground:ShaderMaterial
var batches:Array=[]
var pending:Dictionary={}
var keys:Array=[]
var cursor:=0
var setup_complete:=false
var started:int
var setup_ms:=0
var instance_total:=0
var species:Dictionary={}
var detail:=0
var shadow_mode:=1
var frozen:=false
var representation:=0
var saved_trees:Array=[]
var saved_clearance:Texture2D
func prepare(clearance:Texture2D,trees:Array,ground_material:ShaderMaterial):
 started=Time.get_ticks_msec();ground=ground_material
 saved_trees=trees;saved_clearance=clearance
 material=ShaderMaterial.new();material.shader=load("res://restored_cover.gdshader");material.set_shader_parameter("unit_clearance",clearance)
 for kind in [0,1,2,3,4,5]:
  for variant in 4:
   var levels:Array=[]
   for prefix in ["high","lod1","lod2"]:levels.append(load("res://restored_cover_assets/%s_%s_%s.res"%[prefix,kind,variant]))
   meshes[kind*4+variant]=levels
 if reduced_meshes.is_empty():
  for mode in [3,4]:
   reduced_meshes[mode]={}
   var keep=[0,1,3,5,7,9,10] if mode==3 else [0,1,4,7,10]
   for variant in 4:
    var levels=[]
    for level in 3:levels.append(preload("res://reduced_clump_mesh.gd").reduce(meshes[variant][level],keep))
    reduced_meshes[mode][variant]=levels
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 preload("res://restored_cover_leaf.gd").new().leaf(st,Vector3.ZERO,Vector3.FORWARD,0.035,0.23,0.08,0.045,2.0,8)
 var leaf_mesh=st.commit();meshes[24]=[leaf_mesh,leaf_mesh,leaf_mesh]
 var bounds:Dictionary={}
 for key in meshes:bounds[key]=meshes[key][0].get_aabb()
 worker.start(generator.build.bind(trees.duplicate(true),bounds,representation if representation<3 else 0))
func _process(_delta:float):
 material.set_shader_parameter("wind",get_parent().wind_intensity*0.32)
 material.set_shader_parameter("freeze_wind",frozen)
 if setup_complete:return
 if worker.is_started():
  if worker.is_alive():return
  var data:Dictionary=worker.wait_to_finish();pending=data.groups;keys=pending.keys();species=data.species
  ground.set_shader_parameter("cover_weights",ImageTexture.create_from_image(data.weights))
  ground.set_shader_parameter("restored_cover",true)
 var deadline=Time.get_ticks_usec()+3000
 while cursor<keys.size():
  var key:Vector3i=keys[cursor];var data:Dictionary=pending[key]
  var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true;mm.mesh=mesh_for(key.z,detail);mm.instance_count=data.count;mm.buffer=data.buffer
  var node=MultiMeshInstance3D.new();node.multimesh=mm;node.material_override=material;node.position=Vector3(key.x*4+2,0,key.y*4+2);node.custom_aabb=data.bounds.grow(0.8);node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
  if key.z==24:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  node.visible=false;add_child(node)
  var proxy:MultiMeshInstance3D
  if key.z/4!=2 and key.z!=24:
   proxy=MultiMeshInstance3D.new();proxy.multimesh=MultiMesh.new();proxy.multimesh.transform_format=MultiMesh.TRANSFORM_3D;proxy.multimesh.use_custom_data=true;proxy.multimesh.mesh=mesh_for(key.z,2);proxy.multimesh.instance_count=data.count;proxy.multimesh.buffer=data.buffer;proxy.material_override=material;proxy.position=node.position;proxy.custom_aabb=node.custom_aabb;proxy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY;add_child(proxy)
  var batch={"node":node,"proxy":proxy,"index":key.z};batches.append(batch);apply_shadow(batch)
  instance_total+=data.count;cursor+=1
  if Time.get_ticks_usec()>=deadline:return
 pending.clear();keys.clear();setup_complete=true
 for batch in batches:batch.node.visible=true;apply_shadow(batch)
 setup_ms=Time.get_ticks_msec()-started
 print("RESTORED_COVER_READY plants=",instance_total," species=",species," setup_ms=",setup_ms)
func apply_shadow(batch:Dictionary):
 batch.node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow_mode==2 and batch.index!=24 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 if batch.proxy:batch.proxy.visible=setup_complete and shadow_mode==1
func set_shadows(mode:int):
 shadow_mode=clampi(mode,0,2)
 for batch in batches:apply_shadow(batch)
func set_detail(level:int):
 detail=clampi(level,0,2)
 for batch in batches:
  batch.node.multimesh.mesh=mesh_for(batch.index,detail)
  if batch.proxy:batch.proxy.multimesh.mesh=mesh_for(batch.index,2)
func mesh_for(index:int,level:int)->Mesh:
 if index<4 and representation>=3:return reduced_meshes[representation][index][level]
 return meshes[index][level]
func set_representation(mode:int):
 mode=clampi(mode,0,4)
 if representation==mode:return
 if setup_complete and representation in [0,3,4] and mode in [0,3,4]:
  representation=mode;set_detail(detail);return
 if worker.is_started():worker.wait_to_finish()
 var old_height=material.get_shader_parameter("grass_height")
 representation=mode
 for batch in batches:
  batch.node.free()
  if batch.proxy:batch.proxy.free()
 batches.clear();pending.clear();keys.clear();cursor=0;instance_total=0;setup_complete=false
 prepare(saved_clearance,saved_trees,ground)
 material.set_shader_parameter("grass_height",old_height)
func _exit_tree():
 if worker.is_started():worker.wait_to_finish()
 if ground:ground.set_shader_parameter("restored_cover",false)
