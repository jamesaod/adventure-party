extends Node3D
var particles:=MultiMeshInstance3D.new()
var material:=ShaderMaterial.new()
var clock:=0.
var environment:Environment
func _ready()->void:
 var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D
 var quad:=QuadMesh.new();quad.size=Vector2.ONE;mm.mesh=quad;mm.instance_count=16384
 for i in mm.instance_count:mm.set_instance_transform(i,Transform3D.IDENTITY)
 particles.multimesh=mm;particles.material_override=material
 material.shader=load("res://heavy_snow.gdshader")
 particles.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 particles.custom_aabb=AABB(Vector3(-100,-10,-100),Vector3(200,30,200))
 add_child(particles)
func update(delta:float,snow:Node,camera:Camera3D,light:Node)->void:
 var active:bool=snow.show_flakes and snow.intensity>0. and snow.snowfall_style>=4
 visible=active
 if environment!=null and environment!=light.world.environment:environment.fog_enabled=false
 environment=light.world.environment
 environment.fog_enabled=active
 if not active:return
 if not snow.paused:clock+=delta
 var target=Plane(Vector3.UP,0.).intersects_ray(camera.global_position,-camera.global_basis.z)
 if target==null:target=Vector3.ZERO
 var extent:float=clampf(camera.size*1.1,5.,35.)
 material.set_shader_parameter("anchor",target)
 material.set_shader_parameter("extent",extent)
 material.set_shader_parameter("pixels_per_unit",camera.get_viewport().get_visible_rect().size.x/camera.size)
 material.set_shader_parameter("storm_clock",clock)
 material.set_shader_parameter("strength",snow.intensity)
 material.set_shader_parameter("blizzard",snow.snowfall_style==5)
 environment.fog_density=(.012 if snow.snowfall_style==5 else .004)*minf(snow.intensity,3.)
 environment.fog_light_color=Color("c5d4e3")
 environment.fog_light_energy=clampf(light.sun.light_energy*.4+light.moon.light_energy*.7+.005,.005,.7)
 environment.fog_sun_scatter=.1
func _exit_tree()->void:
 if environment:environment.fog_enabled=false
