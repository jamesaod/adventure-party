extends Node3D
## Optional native-volume test. No screen overlay, extra noise or geometry rebuild.
var clouds:Node3D
var volume:FogVolume
var material:ShaderMaterial
var strength:=0.0
var source_environment:Environment
var test_environment:Environment
var active:=false
var original_fog_energy:=1.0

func prepare(owner_clouds:Node3D)->void:
 clouds=owner_clouds
 name="CloudLightShaftsController"
 material=ShaderMaterial.new()
 material.shader=load("res://cloud_shafts.gdshader")
 volume=FogVolume.new();volume.name="BoundedSunlight"
 volume.shape=RenderingServer.FOG_VOLUME_SHAPE_BOX
 volume.size=Vector3(256,25,256);volume.position.y=11.5
 volume.material=material;volume.visible=false;add_child(volume)

func set_strength(value:float)->void:
 if not is_finite(value):return
 strength=clampf(value,0.,1.)
 material.set_shader_parameter("strength",strength)
 sync()

func _process(_delta:float)->void:sync()

func sync()->void:
 if not is_instance_valid(clouds):return
 var lighting=clouds.lighting
 var enabled_now:bool=strength>0. and clouds.coverage>0. and not lighting.meadow_reference and lighting.sun.global_basis.z.y>.12 and lighting.sun.light_energy>.001
 if not enabled_now:
  restore();return
 var current:Environment=lighting.world.environment
 if current!=test_environment:
  source_environment=current
  test_environment=current.duplicate()
  test_environment.volumetric_fog_enabled=true
  test_environment.volumetric_fog_density=0.0
  test_environment.volumetric_fog_ambient_inject=0.0
  test_environment.volumetric_fog_gi_inject=0.0
  test_environment.volumetric_fog_sky_affect=0.0
  test_environment.volumetric_fog_anisotropy=0.2
  test_environment.volumetric_fog_length=128.0
  test_environment.volumetric_fog_temporal_reprojection_enabled=true
  test_environment.volumetric_fog_temporal_reprojection_amount=0.85
  lighting.world.environment=test_environment
 if not active:
  original_fog_energy=lighting.sun.light_volumetric_fog_energy
  lighting.sun.light_volumetric_fog_energy=original_fog_energy*8.0
 active=true;volume.visible=true

func restore()->void:
 if active and is_instance_valid(clouds):clouds.lighting.sun.light_volumetric_fog_energy=original_fog_energy
 if is_instance_valid(clouds) and clouds.lighting.world.environment==test_environment and source_environment!=null:
  clouds.lighting.world.environment=source_environment
 active=false
 if is_instance_valid(volume):volume.visible=false
 test_environment=null;source_environment=null

func _exit_tree()->void:restore()
