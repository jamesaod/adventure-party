extends Node3D
## Shared, event-driven outdoor lighting. Artistic energy units, not a weather simulator.
## Latitude is a lighting convention only; gameplay map coordinates remain hexes.
var meadow_reference:=true
var game_environment:Environment
var lab_environment:Environment
var hour:=12.0
var cloud_cover:=0.0
var cloud_opacity:=1.0
var cloud_sharpness:=0.85
var cloud_shadows:Node3D
var season:="Summer"
var revision:=0
var video_shadows:=true
var sun:=DirectionalLight3D.new()
var moon:=DirectionalLight3D.new()
var world:=WorldEnvironment.new()
var sky_material:=ProceduralSkyMaterial.new()
var last_state:Dictionary={}
var snow_ambient_irradiance:=Vector3.ZERO

func _ready()->void:
 name="Daylight"
 add_child(sun);add_child(moon);add_child(world)
 moon.name="Moon";moon.light_color=Color("b9caff")
 moon.shadow_blur=1.;moon.directional_shadow_fade_start=1.
 moon.shadow_normal_bias=.25;moon.shadow_bias=.03;moon.light_angular_distance=0.
 moon.directional_shadow_max_distance=80.
 sun.name="Sun";sun.shadow_enabled=video_shadows;sun.shadow_blur=1.0;sun.directional_shadow_fade_start=1.0
 sun.directional_shadow_max_distance=80;sun.shadow_normal_bias=0.25;sun.shadow_bias=0.03;sun.light_angular_distance=0.0
 # Fixed PCF filtering avoids the noisy contact-hardening penumbra on snow.
 RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
 RenderingServer.directional_shadow_atlas_set_size(4096,false)
 var environment:=Environment.new()
 environment.background_mode=Environment.BG_COLOR
 environment.background_color=Color("202c32")
 environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 environment.reflected_light_source=Environment.REFLECTION_SOURCE_BG
 environment.ambient_light_sky_contribution=1.0
 environment.ambient_light_color=Color("c7d5df")
 environment.ambient_light_energy=0.36
 environment.tonemap_exposure=1.0
 environment.tonemap_mode=Environment.TONE_MAPPER_FILMIC
 configure_meadow_ao(environment)
 var sky:=Sky.new();sky.sky_material=sky_material
 sky.radiance_size=Sky.RADIANCE_SIZE_128
 sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
 environment.sky=sky;world.environment=environment;game_environment=environment
 # Direct sunlight is supplied by the light, not a large painted solar halo.
 sky_material.sun_angle_max=0.5
 apply()
 cloud_shadows=preload("res://cloud_shadows.gd").new();add_child(cloud_shadows);cloud_shadows.prepare(self)

static func evaluate(time:float,clouds:float,season_name:String)->Dictionary:
 var h:=fposmod(time,24.0);var c:=clampf(clouds,0.0,1.0)
 var latitude:=deg_to_rad(40.0)
 var declination:=deg_to_rad(23.44 if season_name=="Summer" else (-23.44 if season_name=="Winter" else 0.0))
 var angle:=(h-12.0)*PI/12.0
 var elevation:=asin(clampf(sin(latitude)*sin(declination)+cos(latitude)*cos(declination)*cos(angle),-1.0,1.0))
 var azimuth:=atan2(sin(angle),cos(angle)*sin(latitude)-tan(declination)*cos(latitude))
 var degrees:=rad_to_deg(elevation)
 var daylight:=smoothstep(-6.0,12.0,degrees)
 var direct:=smoothstep(-0.8,4.0,degrees)*exp(-0.12/maxf(sin(elevation),0.035))*1.15
 var warmth:=smoothstep(0.0,25.0,degrees)
 return {"elevation":degrees,"azimuth":rad_to_deg(azimuth),"direct":direct*lerpf(1.0,0.06,c),
 "sun_color":Color(1.0,0.52,0.27).lerp(Color(1.0,0.97,0.91),warmth),
 "moon":smoothstep(0.0,15.0,-degrees)*(1.-daylight)*lerpf(1.,.15,c),
 "diffuse":0.008+daylight*lerpf(0.75,0.90,c),"daylight":daylight,"clouds":c,"warmth":warmth}

func set_conditions(time:float,clouds:float,season_name:String=season)->void:
 if not is_finite(time) or not is_finite(clouds):return
 if season_name not in ["Summer","Fall","Winter"]:return
 var h:=fposmod(time,24.0);var c:=clampf(clouds,0.0,1.0)
 if is_equal_approx(hour,h) and is_equal_approx(cloud_cover,c) and season==season_name:return
 hour=h;cloud_cover=c;season=season_name
 if is_node_ready():apply()

func set_cloud_opacity(value:float)->void:
 if not is_finite(value):return
 var next:=clampf(value,0.,1.)
 if is_equal_approx(next,cloud_opacity):return
 cloud_opacity=next
 if is_node_ready():apply()

func apply()->void:
 last_state=evaluate(hour,cloud_cover,season);revision+=1
 var s:=last_state
 # Match the accepted reference exactly at clear summer noon.
 var noon=evaluate(12.0,0.0,"Summer")
 sun.rotation_degrees=Vector3(-s.elevation*52.0/noon.elevation,s.azimuth-35.0,0)
 sun.light_color=Color(1.0,0.52,0.27).lerp(Color.WHITE,s.warmth)
 sun.light_energy=1.7*(evaluate(hour,0.,season).direct if cloud_shadows!=null and sun.global_basis.z.y>.12 else s.direct)/noon.direct
 game_environment.ambient_light_energy=0.36*s.diffuse/noon.diffuse
 game_environment.ambient_light_color=Color("465574").lerp(Color("c7d5df"),s.daylight)
 game_environment.background_color=Color("080d18").lerp(Color("202c32"),s.daylight)
 sun.shadow_enabled=video_shadows and sun.light_energy>0.001
 # Exactly antipodal light direction, deliberately ignoring orbital phase.
 moon.basis=sun.basis*Basis(Vector3.RIGHT,PI)
 moon.light_energy=.055*s.moon
 moon.shadow_enabled=video_shadows and moon.light_energy>.001
 game_environment.ambient_light_energy+=.012*s.moon
 var night:=Color(0.025,0.035,0.065)
 var top:=Color(0.65,0.76,0.93).lerp(Color(0.78,0.8,0.84),s.clouds)
 var horizon:=Color(0.9,0.56,0.35).lerp(Color(0.82,0.88,0.96),s.warmth).lerp(Color(0.78,0.8,0.84),s.clouds)
 sky_material.sky_top_color=night.lerp(top,s.daylight)
 sky_material.sky_horizon_color=night.lerp(horizon,s.daylight)
 sky_material.sky_energy_multiplier=s.diffuse
 # Cheap hemispherical ground-bounce approximation, not computed GI.
 sky_material.ground_bottom_color=Color(0.30,0.28,0.22)
 sky_material.ground_horizon_color=sky_material.sky_horizon_color
 sky_material.ground_energy_multiplier=s.diffuse*0.35
 apply_meadow_reference()
 update_snow_headroom()



func set_meadow_reference(enabled:bool)->void:
 meadow_reference=enabled
 apply()

func apply_meadow_reference()->void:
 if not meadow_reference:
  world.environment=game_environment
  return
 if lab_environment==null:
  lab_environment=Environment.new()
  lab_environment.background_mode=Environment.BG_COLOR
  lab_environment.background_color=Color("202c32")
  lab_environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
  lab_environment.ambient_light_color=Color("c7d5df")
  lab_environment.ambient_light_energy=0.36
  lab_environment.tonemap_mode=Environment.TONE_MAPPER_FILMIC
  configure_meadow_ao(lab_environment)
 moon.light_energy=0.;moon.shadow_enabled=false
 world.environment=lab_environment
 sun.rotation_degrees=Vector3(-52,-35,0)
 sun.light_color=Color.WHITE;sun.light_energy=1.7;sun.shadow_enabled=video_shadows

func configure_meadow_ao(environment:Environment)->void:
 environment.ssao_enabled=true
 environment.ssao_radius=0.65;environment.ssao_intensity=1.5;environment.ssao_power=1.3

func update_snow_headroom()->void:
 # White snow must retain highlight headroom under the reference lighting rig.
 # Normalize only excess flat-ground irradiance; dusk/night remain light-driven.
 var direct:=sun.light_energy*maxf(0.0,sun.global_basis.z.y)
 direct+=moon.light_energy*maxf(0.,moon.global_basis.z.y)
 var ambient:float=world.environment.ambient_light_energy
 var color:Color=world.environment.ambient_light_color.srgb_to_linear()
 var cool:=Vector3(color.r*0.5,color.g*0.65,color.b*0.85)*ambient
 snow_ambient_irradiance=cool
 RenderingServer.global_shader_parameter_set("snow_ambient_irradiance",cool)
 RenderingServer.global_shader_parameter_set("snow_light_normalization",maxf(1.0,direct+ambient))
