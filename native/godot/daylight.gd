extends Node3D
## Shared, event-driven outdoor lighting. Artistic energy units, not a weather simulator.
## Latitude is a lighting convention only; gameplay map coordinates remain hexes.
var hour:=11.0
var cloud_cover:=0.0
var season:="Summer"
var revision:=0
var sun:=DirectionalLight3D.new()
var world:=WorldEnvironment.new()
var sky_material:=ProceduralSkyMaterial.new()
var last_state:Dictionary={}

func _ready()->void:
 name="Daylight"
 add_child(sun);add_child(world)
 sun.name="Sun";sun.shadow_enabled=true;sun.shadow_blur=0.5
 var environment:=Environment.new()
 environment.background_mode=Environment.BG_COLOR
 environment.background_color=Color("15202d")
 environment.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
 environment.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
 environment.ambient_light_sky_contribution=1.0
 environment.ambient_light_energy=1.0
 environment.tonemap_exposure=1.0
 var sky:=Sky.new();sky.sky_material=sky_material
 sky.radiance_size=Sky.RADIANCE_SIZE_128
 sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
 environment.sky=sky;world.environment=environment
 # Direct sunlight is supplied by the light, not a large painted solar halo.
 sky_material.sun_angle_max=0.5
 apply()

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
 "diffuse":0.008+daylight*lerpf(0.75,0.90,c),"daylight":daylight,"clouds":c,"warmth":warmth}

func set_conditions(time:float,clouds:float,season_name:String=season)->void:
 if not is_finite(time) or not is_finite(clouds):return
 if season_name not in ["Summer","Fall","Winter"]:return
 var h:=fposmod(time,24.0);var c:=clampf(clouds,0.0,1.0)
 if is_equal_approx(hour,h) and is_equal_approx(cloud_cover,c) and season==season_name:return
 hour=h;cloud_cover=c;season=season_name
 if is_node_ready():apply()

func apply()->void:
 last_state=evaluate(hour,cloud_cover,season);revision+=1
 var s:=last_state
 sun.rotation_degrees=Vector3(-s.elevation,s.azimuth-30.0,0)
 sun.light_color=s.sun_color;sun.light_energy=s.direct
 sun.shadow_enabled=s.direct>0.001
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


