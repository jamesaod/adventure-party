shader_type spatial;
render_mode cull_disabled;
global uniform vec3 snow_ambient_irradiance;
global uniform float snow_light_normalization;
void fragment(){ALBEDO=vec3(.902,.916,.930)/snow_light_normalization;ROUGHNESS=.94;SPECULAR=.2;IRRADIANCE=vec4(snow_ambient_irradiance,1.);}
