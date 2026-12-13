extends Node3D
## Baked scene and shared height sampler; no procedural geometry generation on load.
@export var recipe:Dictionary={}
var generator
var empty_snow:ImageTexture
func _ready():
 # Combat particle shaders share snow samplers. Authored fields have no snow
 # simulation yet, so bind valid zero-valued textures instead of empty paths.
 var empty=Image.create(1,1,false,Image.FORMAT_RGBAF);empty.fill(Color(0,0,0,0))
 empty_snow=ImageTexture.create_from_image(empty)
 for uniform in ["snow_track_bank","ground_snow","snow_constraints","snow_local_history"]:
  RenderingServer.global_shader_parameter_set(uniform,empty_snow)
 RenderingServer.global_shader_parameter_set("snow_baseline_trial",false)
 RenderingServer.global_shader_parameter_set("snow_uniform_baseline",0.)
 RenderingServer.global_shader_parameter_set("grass_snow_empty",true)
 generator=preload("res://world_maps/terrain_generator.gd").new()
 generator.cells=recipe.get("cells",{}).duplicate(true)
func elevation(x:float,z:float)->float:
 var p=Vector3(x,0,z)
 return generator.height(generator.from_world(p),p)
