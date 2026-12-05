shader_type spatial;
render_mode cull_disabled;
#include "tree_wind.gdshaderinc"
global uniform vec3 snow_ambient_irradiance;
global uniform float snow_light_normalization;
instance uniform float snow_fraction=1.;
void vertex(){
 VERTEX.y-=clamp(VERTEX.y-UV.x,0.,.2)*(1.-snow_fraction);
 vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 vec3 normal=normalize(transpose(inverse(mat3(MODEL_MATRIX)))*NORMAL);
 NORMAL=normalize(transpose(mat3(MODEL_MATRIX))*tree_wind_normal(world,normal,TIME));
 VERTEX=(inverse(MODEL_MATRIX)*vec4(tree_wind(world,TIME),1.)).xyz;
}
void fragment(){ALBEDO=vec3(.902,.916,.930)/snow_light_normalization;ROUGHNESS=.94;SPECULAR=.2;IRRADIANCE=vec4(snow_ambient_irradiance,1.);}
