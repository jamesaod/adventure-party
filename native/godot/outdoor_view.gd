extends Node3D
const Field=preload("res://outdoor_field.gd")
# Native presentation adjustment; source-to-hex calibration remains in map data.
const TREE_PRESENTATION_SCALE=1.0
const TREEGEN_TEST=preload("res://treegen_forest.gd")
var treegen_test_enabled: bool=TREEGEN_TEST.ENABLED
var tree_materials=preload("res://tree_materials.gd").new()
var stream_sediment
var mud_footprints
var map_data: Dictionary
var water_effects: Node3D
var season: String="Summer"
const PROFILES=preload("res://ground_profiles.gd")
var ground_profile:=0
var grass_construction:=0
var textured_grass_mode:=0
var tree_lod_mode:=0
var grass_height:=1.0
var wind_intensity:=0.0
var rain_intensity:=0.0
var object_snow:Node
var snow_system:Node3D
var rain_state=preload("res://rain_state.gd").new()
var ground_material: ShaderMaterial
var last_grass_lod: float=-1.0
var ground_profile_setup_ms:=0
var canopy_image: Image
var canopy_texture: ImageTexture
func prepare(field: Dictionary) -> void:
 mud_footprints=preload("res://mud_footprints.gd").new();mud_footprints.name="MudFootprints";add_child(mud_footprints)
 map_data=field
 var image:=Image.create_from_data(int(field.size),int(field.size),false,Image.FORMAT_RGBAF,FileAccess.get_file_as_bytes("res://generated/outdoor/stream.bin"))
 var texture:=ImageTexture.create_from_image(image)
 mud_footprints.channel=texture
 stream_sediment=preload("res://stream_sediment.gd").new();stream_sediment.name="StreamSediment";add_child(stream_sediment);stream_sediment.prepare(field,texture)
 mud_footprints.foot_disturbed.connect(stream_sediment.emit_step)
 mud_footprints.water_step.connect(stream_sediment.splashes.emit_step)
 var wear_texture:=ImageTexture.create_from_image(Image.create_from_data(1024,1024,false,Image.FORMAT_RGBA8,Field.wear))
 # Original clipped floor fragments with source eight-way subdivision; no camera-following detail patch, baked locally.
 var mesh:ArrayMesh=load("res://generated/outdoor/snow-surface.res")
 var ground:=MeshInstance3D.new();ground.mesh=mesh;ground.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var material:=ShaderMaterial.new(); material.shader=load("res://outdoor_ground.gdshader"); material.set_shader_parameter("channel",texture); material.set_shader_parameter("stream_bounds",Field.field_bounds); material.set_shader_parameter("wear_map",wear_texture)
 material.set_shader_parameter("grass",load("res://generated/outdoor/grass-short-v1.png")); material.set_shader_parameter("soil",load("res://generated/outdoor/dirt-path-v1.png")); ground_material=material
 mud_footprints.prepare(material)
 material.set_shader_parameter("snow_grain_texture",load("res://generated/outdoor/grass-short-v1.png"))
 ground.free()
 for chunk in JSON.parse_string(FileAccess.get_file_as_string("res://generated/outdoor/snow-chunks.json")):
  var tile:=MeshInstance3D.new();tile.mesh=Field.Contours.deform(load("res://generated/outdoor/"+chunk+".res"));tile.material_override=material;tile.extra_cull_margin=0.3;tile.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(tile)
 var water:=MeshInstance3D.new(); water.mesh=mesh
 var wet:=ShaderMaterial.new(); wet.shader=load("res://outdoor_water.gdshader"); wet.set_shader_parameter("channel",texture); wet.set_shader_parameter("stream_bounds",Field.field_bounds); wet.set_shader_parameter("water_level",float(field.settings.level)); wet.set_shader_parameter("vertical_scale",preload("res://render_scale.gd").AUTHORED_TO_WORLD); wet.set_shader_parameter("shore_map",ImageTexture.create_from_image(Image.create_from_data(int(field.size),int(field.size),false,Image.FORMAT_RF,FileAccess.get_file_as_bytes("res://generated/outdoor/shore.bin")))); wet.set_shader_parameter("soil",load("res://generated/outdoor/dirt-path-v1.png")); wet.set_shader_parameter("flow_speed",float(field.settings.speed)); wet.set_shader_parameter("fringe_strength",float(field.settings.ripple)); wet.set_shader_parameter("fringe_opacity",0.50); stream_sediment.splashes.bind_water(wet)
 water.material_override=wet; water.name="Water"; water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(water)
 water_effects=preload("res://water_effects.gd").new(); water.add_child(water_effects); water_effects.prepare(texture)
 stream_sediment.splashes.impulses.flow.prepare(field)
 water_effects.circular_waves=stream_sediment.splashes.impulses
 wet.set_shader_parameter("contact_map",water_effects.contact_mask.texture)
 add_vegetation()
 snow_system=preload("res://snow_system.gd").new();snow_system.name="Snow";add_child(snow_system);snow_system.prepare(field)
 object_snow=preload("res://object_snow.gd").new();object_snow.name="ObjectSnowSystem";add_child(object_snow);object_snow.prepare(self)
 set_wind(0.5)

func add_vegetation() -> void:
 var definition: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://generated/outdoor/grass.json"))
 var arrays:=[]; arrays.resize(Mesh.ARRAY_MAX)
 var positions:=PackedVector3Array(); var normals:=PackedVector3Array(); var uv:=PackedVector2Array()
 for i in range(0,definition.position.size(),3): positions.append(Vector3(definition.position[i],definition.position[i+1],definition.position[i+2])); normals.append(Vector3(definition.normal[i],definition.normal[i+1],definition.normal[i+2]))
 for i in range(0,definition.uv.size(),2): uv.append(Vector2(definition.uv[i],definition.uv[i+1]))
 arrays[Mesh.ARRAY_VERTEX]=positions; arrays[Mesh.ARRAY_NORMAL]=normals; arrays[Mesh.ARRAY_TEX_UV]=uv; arrays[Mesh.ARRAY_INDEX]=PackedInt32Array(definition.index)
 var mesh:=ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 var material:=ShaderMaterial.new(); material.shader=load("res://outdoor_grass.gdshader"); material.set_shader_parameter("profile",ground_profile); mesh.surface_set_material(0,material)
 var roots:=FileAccess.get_file_as_bytes("res://generated/outdoor/grass-instances.bin").to_float32_array()
 var chunks: Dictionary={}
 # Finer culling for original full-density grass; retain trial profile LOD subsets.
 var chunk_span:=4.0 if ground_profile==0 else 8.0
 var twigs: Array[Transform3D]=[]
 for i in range(0,roots.size(),5):
  var x:=roots[i]; var z:=roots[i+2]; var seed:=roots[i+3]
  var key:=Vector2i(int(floor(x/chunk_span)),int(floor(z/chunk_span)))
  if not chunks.has(key): chunks[key]=[]
  var field_value:=clampf(roots[i+4],0.0,1.0)
  var patch: float=PROFILES.patch(x,z) if ground_profile!=0 else 0.0
  var cover: float=canopy_image.get_pixel(clampi(int((x+64)*2),0,255),clampi(int((z+64)*2),0,255)).r if ground_profile==3 else 0.0
  var rank: float=PROFILES.rank(x,z) if ground_profile!=0 else 0.0
  var density: float=PROFILES.density(ground_profile,patch,cover)
  if ground_profile==3 and cover>0.5 and rank<0.004:
   twigs.append(Transform3D(Basis(Vector3.UP,seed*TAU)*Basis(Vector3.RIGHT,PI*0.5),Vector3(x,roots[i+1]*preload("res://render_scale.gd").AUTHORED_TO_WORLD+Field.Contours.lift(x,z)+0.008,z)))
  if rank>=density:continue
  # Retain the established footprint; restore independent height variation.
  var width: float=(0.28+seed*0.12)*(1.8 if ground_profile!=0 else 1.0)
  var basis:=Basis(Vector3.UP,seed*TAU).scaled(Vector3(width,PROFILES.height(ground_profile,patch,cover)*lerpf(0.65,1.35,field_value),width))
  chunks[key].append([Transform3D(basis,Vector3(x,roots[i+1]*preload("res://render_scale.gd").AUTHORED_TO_WORLD+Field.Contours.lift(x,z),z)),Color(seed,field_value,patch,1),rank/maxf(density,0.0001)])
 var grass_root:=Node3D.new(); grass_root.name="Grass"; add_child(grass_root)
 for key in chunks:
  var transforms: Array=chunks[key]
  if transforms.is_empty():continue
  if ground_profile!=0:transforms.sort_custom(func(a,b):return a[2]<b[2])
  var batch:=MultiMesh.new(); batch.transform_format=MultiMesh.TRANSFORM_3D; batch.mesh=mesh; batch.use_custom_data=true; batch.instance_count=transforms.size()
  for i in transforms.size():
   batch.set_instance_transform(i,transforms[i][0])
   batch.set_instance_custom_data(i,transforms[i][1])
  var instance:=MultiMeshInstance3D.new(); instance.multimesh=batch; instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; grass_root.add_child(instance)
 if not twigs.is_empty():
  var twig_mesh:=CylinderMesh.new(); twig_mesh.top_radius=0.003;twig_mesh.bottom_radius=0.008;twig_mesh.height=0.22;twig_mesh.radial_segments=5;twig_mesh.rings=0
  var bark:=StandardMaterial3D.new();bark.albedo_color=Color("62503b");bark.roughness=1.0;twig_mesh.material=bark
  var batch:=MultiMesh.new();batch.transform_format=MultiMesh.TRANSFORM_3D;batch.mesh=twig_mesh;batch.instance_count=twigs.size()
  for i in twigs.size():batch.set_instance_transform(i,twigs[i])
  var scatter:=MultiMeshInstance3D.new();scatter.name="Twigs";scatter.multimesh=batch;scatter.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;grass_root.add_child(scatter)
 if not get_node_or_null("Trees"):set_season("Summer")
 last_grass_lod=-1.0
 set_grass_height(grass_height)
 if textured_grass_mode>0:set_textured_grass(textured_grass_mode)

func set_season(value: String) -> bool:
 if value not in ["Summer","Fall","Winter"]:return false
 var previous:=get_node_or_null("Trees")
 if previous and value==season:return true
 # Build the replacement before removing the current forest. Only the active season is retained.
 var trees:=Node3D.new();trees.name="Trees"
 var next_materials=preload("res://tree_materials.gd").new()
 if tree_materials!=null:next_materials.cover_materials=tree_materials.cover_materials
 for site_index in map_data.trees.size():
  var site: Dictionary=map_data.trees[site_index]
  var source_index:int=site.get("treegen_index",site_index)
  var species:String=site.species
  var suffix: String="" if value=="Summer" else "/"+value.to_lower()
  var asset_path: String=TREEGEN_TEST.site_asset(site,value) if treegen_test_enabled else "res://generated/outdoor/"+species+suffix+"/tree.gltf"
  var scene=load(asset_path)
  if not scene is PackedScene:
   trees.free();return false
  var tree:Node3D=scene.instantiate()
  tree.scale=Vector3.ONE*(TREEGEN_TEST.WORLD_SCALE if treegen_test_enabled else float(map_data.tree_scale_per_hex)*1.5*TREE_PRESENTATION_SCALE)
  tree.set_meta("tree_asset",asset_path)
  tree.set_meta("treegen_index",source_index)
  tree.set_meta("snow_id",TREEGEN_TEST.site_snow(site))
  tree.set_meta("species",species)
  tree.set_meta("evergreen",(species in ["pine","spruce"] if site.has("pack_species") else TREEGEN_TEST.is_fir(source_index)) if treegen_test_enabled else species=="fir")
  tree.position=Vector3(site.x,Field.elevation(site.x,site.z),site.z);tree.rotation.y=site.yaw
  trees.add_child(tree)
  for child in tree.find_children("*","MeshInstance3D",true,false):next_materials.prepare(child,species,value=="Winter")
  var height:=0.0
  for child in tree.find_children("*","MeshInstance3D",true,false):
   var transform:=Transform3D.IDENTITY;var ancestor:Node3D=child
   while ancestor!=tree:
    transform=ancestor.transform*transform;ancestor=ancestor.get_parent()
   var box:AABB=transform*child.get_aabb()
   height=maxf(height,box.end.y*tree.scale.y)
  for child in tree.find_children("*","MeshInstance3D",true,false):
   child.set_instance_shader_parameter("wind_origin",tree.position)
   child.set_instance_shader_parameter("wind_height",height)
   child.extra_cull_margin=maxf(0.8,height*0.05)
 if previous:
  remove_child(previous);previous.free()
 add_child(trees);tree_materials=next_materials;season=value
 if tree_lod_mode>0:preload("res://tree_lod_experiment.gd").apply(self,tree_lod_mode)
 if is_instance_valid(object_snow):object_snow.rebind()
 return true

func set_ground_profile(mode: int) -> bool:
 hex_trial_enabled=false;ground_material.set_shader_parameter("hex_trial",false)
 if mode<0 or mode>=PROFILES.NAMES.size():return false
 if mode==ground_profile:return true
 var started:=Time.get_ticks_msec()
 grass_construction=0
 ground_profile=mode
 var old:=get_node("Grass"); remove_child(old); old.free()
 ground_material.set_shader_parameter("profile",mode)
 if mode!=0:
  for prefix in ["field","litter"]:
   var asset: String="sparse_grass" if prefix=="field" else "forest_leaves_04"
   for pair in [["color","Diffuse"],["normal","nor_gl"],["roughness","rough"]]:
    ground_material.set_shader_parameter(prefix+"_"+pair[0],load("res://ground_trials/"+asset+"-"+pair[1]+".jpg"))
  if mode==3 and canopy_image==null:
   canopy_image=Image.create(256,256,false,Image.FORMAT_R8)
   for y in 256:
    for x in 256:canopy_image.set_pixel(x,y,Color(PROFILES.canopy((x+0.5)*0.5-64,(y+0.5)*0.5-64,map_data.trees),0,0,1))
   canopy_texture=ImageTexture.create_from_image(canopy_image)
  ground_material.set_shader_parameter("canopy_map",canopy_texture)
 else:
  for prefix in ["field","litter"]:
   for suffix in ["color","normal","roughness"]:ground_material.set_shader_parameter(prefix+"_"+suffix,null)
  ground_material.set_shader_parameter("canopy_map",null)
 add_vegetation()
 ground_profile_setup_ms=Time.get_ticks_msec()-started
 return true

func set_grass_construction(mode:int)->bool:
 if mode!=2:
  hex_trial_enabled=false;ground_material.set_shader_parameter("hex_trial",false)
 if mode<0 or mode>=preload("res://grass_constructions.gd").NAMES.size():return false
 if mode==grass_construction:return true
 var old:=get_node("Grass");var was_visible:bool=old.visible
 remove_child(old);old.free();grass_construction=mode
 if mode==0:add_vegetation()
 elif mode==7:
  var next=preload("res://restored_cover.gd").new();next.name="Grass";add_child(next);next.prepare(null,map_data.trees,ground_material)
 elif mode==6:
  var next=preload("res://fresh_grass.gd").new();next.name="Grass";add_child(next);next.prepare(null)
 else:
  var next=preload("res://grass_constructions.gd").new();next.name="Grass";add_child(next);next.prepare(mode,null)
 get_node("Grass").visible=was_visible
 set_grass_height(grass_height)
 if textured_grass_mode>0:set_textured_grass(textured_grass_mode)
 return true

func set_grass_height(value:float)->void:
 if not is_finite(value):return
 grass_height=clampf(value,0.25,2.0)
 var grass:=get_node_or_null("Grass")
 if not grass:return
 if grass_construction in [6,7]:
  grass.material.set_shader_parameter("grass_height",grass_height);return
 var materials:Dictionary={}
 for instance in grass.get_children():
  if not instance is GeometryInstance3D:continue
  instance.extra_cull_margin=0.8
  var material=instance.material_override
  if material==null and instance is MultiMeshInstance3D:material=instance.multimesh.mesh.surface_get_material(0)
  if material is ShaderMaterial and not materials.has(material):
   material.set_shader_parameter("grass_height",grass_height);materials[material]=true

func update_grass_lod(camera_size: float,pixels: float) -> void:
 if grass_construction!=0:return
 var fraction: float=PROFILES.visible_fraction(ground_profile,camera_size,pixels)
 if is_equal_approx(last_grass_lod,fraction):return
 last_grass_lod=fraction
 for chunk in get_node("Grass").get_children():
  chunk.multimesh.visible_instance_count=int(ceil(chunk.multimesh.instance_count*fraction))

func set_wind(value:float)->void:
 if not is_finite(value):return
 wind_intensity=clampf(value,0,1)
 if is_instance_valid(get_parent().lighting.cloud_shadows):get_parent().lighting.cloud_shadows.wind=wind_intensity
 RenderingServer.global_shader_parameter_set("weather_wind",wind_intensity)

func set_rain(value:float)->void:
 if not is_finite(value):return
 rain_intensity=clampf(value,0,1)
 water_effects.rain_intensity=rain_intensity

func _process(_delta: float) -> void:
 var stamp:int=preload("res://combat_profiler.gd").start()
 _profiled_process(_delta)
 preload("res://combat_profiler.gd").finish("Outdoor update (inclusive)",stamp)

func _profiled_process(_delta: float)->void:
 if OS.get_cmdline_user_args().has("--snow-methods") and get_parent().get("ready_for_test") == true and not is_instance_valid(snow_methods):
  snow_methods=preload("res://snow_methods.gd").new();add_child(snow_methods);snow_methods.prepare(self)
 if is_instance_valid(snow_methods) and has_node("Trees"):
  for tree in get_node("Trees").get_children():
   if tree.position.distance_to(snow_methods.position)<5.:tree.visible=false
 if OS.get_cmdline_user_args().has("--branch-fork-prototype") and get_parent().get("ready_for_test") == true and not is_instance_valid(branch_fork_prototype):
  branch_fork_prototype=preload("res://branch_pillow.gd").new();add_child(branch_fork_prototype);branch_fork_prototype.prepare(self)
 if is_instance_valid(branch_fork_prototype) and has_node("Trees"):
  for tree in get_node("Trees").get_children():
   if tree.position.distance_to(branch_fork_prototype.position)<5.:tree.visible=false
 if rain_state.advance(_delta,rain_intensity):
  ground_material.set_shader_parameter("rain_wetness",rain_state.wet)
  ground_material.set_shader_parameter("basin_water",rain_state.water)
  water_effects.basin_water=rain_state.water
  for effect in [water_effects.ring_view,water_effects.drop_view]:effect.material_override.set_shader_parameter("basin_water",rain_state.water)
 var camera:=get_viewport().get_camera_3d()
 if camera:update_grass_lod(camera.size,get_viewport().get_visible_rect().size.y)
 if get_parent() and get_parent().get("views")!=null:
  mud_footprints.update_actors(get_parent().views.values(),_delta)
  stream_sediment.splashes.update_actors(get_parent().views.values(),_delta)

func _exit_tree() -> void:
 RenderingServer.global_shader_parameter_set("weather_wind",0.0)



var hex_trial_enabled:=false
var hex_trial=preload("res://hex_surface_trial.gd").new()
func set_hex_trial(enabled:bool)->void:
 if hex_trial.texture==null:hex_trial.build()
 set_grass_construction(2)
 hex_trial_enabled=enabled
 ground_material.set_shader_parameter("hex_trial",enabled)
 ground_material.set_shader_parameter("hex_weights",hex_trial.texture)
 for chunk in get_node("Grass").get_children():
  if chunk is MultiMeshInstance3D:
   chunk.material_override.set_shader_parameter("hex_trial",enabled)
   chunk.material_override.set_shader_parameter("hex_weights",hex_trial.texture)
   chunk.material_override.set_shader_parameter("hex_wear",ground_material.get_shader_parameter("wear_map"))

var bare_snow_trial:Node3D

var bare_snow_caps:Array=[]

var branch_fork_prototype:Node3D

var snow_methods:Node3D

func set_textured_grass(mode:int)->void:
 textured_grass_mode=clampi(mode,0,2)
 ground_material.set_shader_parameter("textured_grass",mode>0)
 if mode>0:
  ground_material.set_shader_parameter("textured_grass_color",load("res://ground_trials/textured-grass-color.png"))
  ground_material.set_shader_parameter("textured_grass_normal",load("res://ground_trials/textured-grass-normal.png"))
 var grass=get_node_or_null("Grass")
 if grass==null:return
 for child in grass.get_children():
  if child is GeometryInstance3D and child.name!="Twigs":child.visible=mode!=1
 # Synchronize existing mud patch duplicates; future patches clone this material.
 if is_instance_valid(mud_footprints):mud_footprints.sync_materials()
